extends SceneTree
## Runs every test_ method below and exits 1 if any check or script fails.


class ErrorCounter extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			errors += 1


const LATCH: Fighter = preload("res://fighters/latch.tres")
const SWEEPER: Fighter = preload("res://fighters/rail_sweeper.tres")

var checks := 0
var failures := 0


func _initialize() -> void:
	var log_errors := ErrorCounter.new()
	OS.add_logger(log_errors)
	for method in get_method_list():
		if method.name.begins_with("test_"):
			print(method.name)
			await call(method.name)
	OS.remove_logger(log_errors)
	# Let the audio dummy driver release stopped playbacks before quitting.
	await create_timer(0.15).timeout
	for i in 4:
		await process_frame
	print("%d checks, %d failed, %d errors" % [checks, failures, log_errors.errors])
	quit(1 if checks == 0 or failures > 0 or log_errors.errors > 0 else 0)


func check(actual: Variant, expected: Variant, label: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("  FAIL %s: expected %s, got %s" % [label, expected, actual])


func check_near(actual: float, expected: float, epsilon: float, label: String) -> void:
	checks += 1
	if absf(actual - expected) > epsilon:
		failures += 1
		printerr("  FAIL %s: expected %s (+-%s), got %s" % [label, expected, epsilon, actual])


# ---- fixtures --------------------------------------------------------------

## A stage with no spawns and no phase changes, for small rule fixtures.
func bare_stage() -> LaunchRail:
	var stage := LaunchRail.new()
	stage.spawns = []
	stage.calm_tick = 100000000
	stage.clamps_tick = 100000000
	return stage


## A stage with one stationary enemy. hover_ticks 0 keeps it at (x, y).
func target_stage(kind: StringName = &"sentry", at: Vector2 = Vector2(180, 400), health: int = 1000,
		extra: Dictionary = {}) -> LaunchRail:
	var stage := bare_stage()
	stage.hover_ticks = 0
	match kind:
		&"sentry":
			stage.sentry_health = health
		&"battery":
			stage.battery_health = health
		&"scout":
			stage.scout_health = health
		&"skiff":
			stage.skiff_health = health
	var entry := {"tick": 0, "kind": kind, "move": &"hover", "x": at.x, "y": at.y}
	entry.merge(extra, true)
	stage.spawns = [entry]
	return stage


func step_until(encounter: Encounter, tick: int) -> void:
	while encounter.ticks < tick and encounter.outcome == Encounter.Outcome.RUNNING:
		encounter.step(Vector2.ZERO)


func collect_events(encounter: Encounter) -> Array[Dictionary]:
	return encounter.events.duplicate()


func events_of(events: Array[Dictionary], type: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event in events:
		if event.get("type", &"") == type:
			found.append(event)
	return found


# ---- step 1 and 2 behaviour ------------------------------------------------

func test_each_step_is_one_tick() -> void:
	var encounter := Encounter.new()
	check(encounter.ticks, 0, "a new run starts at tick 0")
	for i in 3:
		encounter.step(Vector2.ZERO)
	check(encounter.ticks, 3, "three steps are three ticks")


func test_every_phone_gets_the_same_arena() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	# Phone screen in pixels, then where the 360x640 arena must land on it.
	var phones: Dictionary[Vector2i, Rect2] = {
		Vector2i(720, 1280): Rect2(0, 0, 720, 1280),
		Vector2i(720, 1600): Rect2(0, 160, 720, 1280),
		Vector2i(1080, 2400): Rect2(0, 240, 1080, 1920),
	}
	for screen in phones:
		root.size = screen
		await process_frame
		var arena: Node2D = main.get_node("Arena")
		var to_screen := root.get_final_transform() * arena.get_global_transform_with_canvas()
		check(to_screen * Rect2(0, 0, 360, 640), phones[screen], "arena on %s" % screen)
		check(root.get_final_transform() * root.get_visible_rect(), Rect2(Vector2.ZERO, screen), "scenery fills %s" % screen)
	main.free()


func test_reversing_at_an_edge_moves_latch_at_once() -> void:
	# Push far past the edge, then where 10 units back must leave the ship.
	var edges: Dictionary[Vector2, Vector2] = {
		Vector2(-252, 0): Vector2(38, 520),
		Vector2(252, 0): Vector2(322, 520),
		Vector2(0, -400): Vector2(180, 230),
		Vector2(0, 150): Vector2(180, 560),
	}
	for push in edges:
		var encounter := Encounter.new(bare_stage())
		encounter.step(push)
		encounter.step(-push.normalized() * 10)
		check(encounter.ship, edges[push], "10 back after pushing %s" % push)


func test_latch_fires_every_twelve_ticks_for_two_damage() -> void:
	var encounter := Encounter.new(target_stage(&"sentry", Vector2(180, 400), 5), LATCH)
	step_until(encounter, 9)
	check(encounter.enemies[0].health, 5, "the first shot is still in the air")
	step_until(encounter, 24)
	check(encounter.enemies[0].health, 1, "two shots landed")
	step_until(encounter, 36)
	check(encounter.enemies.size(), 0, "the third destroys it")
	step_until(encounter, 60)
	check(encounter.friendly_shots.size() > 1, true, "shots now fly past where it was")


func test_a_shot_beside_the_target_flies_on() -> void:
	for offset: float in [18.0, 19.0]:
		var stage := target_stage(&"sentry", Vector2(180, 400), 1000)
		stage.start = Vector2(180 + offset, 520)
		var encounter := Encounter.new(stage, LATCH)
		step_until(encounter, 30)
		check(encounter.enemies[0].health < 1000, offset == 18.0, "aimed %s off center" % offset)


func test_a_destroyed_sentry_keeps_its_shot_in_the_air() -> void:
	# The sentry fires at tick 37 and takes four Latch volleys to break at tick 48.
	var stage := target_stage(&"sentry", Vector2(180, 400), 8, {"flashes": PackedInt32Array([1])})
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 50)
	check(encounter.enemies.size(), 0, "sentry destroyed")
	check(encounter.enemy_shots.size(), 1, "only the shot already fired is in the air")
	check(encounter.hull, 3, "the shot has not arrived yet")
	step_until(encounter, 80)
	check(encounter.hull, 2, "the shot already fired still hits")


func test_sentry_destroyed_during_its_flash_never_fires() -> void:
	# Six health: Latch breaks it on the third volley at tick 36, before its shot at tick 56.
	var stage := target_stage(&"sentry", Vector2(180, 400), 6, {"flashes": PackedInt32Array([20])})
	var encounter := Encounter.new(stage, LATCH)
	var fired := 0
	for i in 80:
		encounter.step(Vector2.ZERO)
		fired += events_of(encounter.events, &"sentry_fired").size()
	check(encounter.enemies.size(), 0, "sentry destroyed during its flash")
	check(encounter.enemy_shots.size(), 0, "it never fired")
	check(fired, 0, "no sentry_fired event")
	check(encounter.hull, 3, "no damage taken")


func test_center_hits_within_a_second_cost_one_hull_point() -> void:
	# A sentry at y 460 fires at flash + 36; its 240 u/s shot arrives 12 ticks later.
	var cases: Dictionary = {
		PackedInt32Array([10]): 2,
		PackedInt32Array([10, 58]): 2,
		PackedInt32Array([10, 70]): 2,
		PackedInt32Array([10, 71]): 1,
	}
	for flashes: PackedInt32Array in cases:
		var stage := target_stage(&"sentry", Vector2(180, 460), 1000, {"flashes": flashes})
		var encounter := Encounter.new(stage, LATCH)
		step_until(encounter, 180)
		check(encounter.hull, cases[flashes], "hull after flashes %s" % [flashes])


func test_only_the_center_can_be_hit() -> void:
	# The sentry locks straight down at x 180 on tick 10. Move sideways at tick 11.
	for side: float in [-1.0, 1.0]:
		for case: Array in [[12.0, 2], [13.0, 3], [20.0, 3]]:
			var stage := target_stage(&"sentry", Vector2(180, 460), 1000, {"flashes": PackedInt32Array([10])})
			var encounter := Encounter.new(stage, LATCH)
			step_until(encounter, 11)
			encounter.step(Vector2(side * case[0], 0))
			step_until(encounter, 100)
			check(encounter.hull, case[1], "hull with the shot %s off center" % (side * case[0]))


func test_touching_the_target_is_harmless() -> void:
	var stage := target_stage(&"sentry", Vector2(180, 520), 1000)
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 120)
	check(encounter.hull, 3, "hull while sitting on the target")


func test_the_third_hit_ends_the_run() -> void:
	var stage := target_stage(&"sentry", Vector2(180, 460), 1000, {"flashes": PackedInt32Array([10, 71, 132])})
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 170)
	check(encounter.outcome, Encounter.Outcome.RUNNING, "still flying with one hull point")
	check(encounter.hull, 1, "two hits so far")
	step_until(encounter, 200)
	check(encounter.hull, 0, "no hull left")
	check(encounter.outcome, Encounter.Outcome.LOST, "the run is lost")
	var ended := encounter.ticks
	check(ended, 180, "lost on the tick the third shot arrives")
	encounter.step(Vector2(10, 0))
	check(encounter.ticks, ended, "a lost run no longer moves")


# ---- step 3: fighters, cells and hit events --------------------------------

func test_rank_patterns_match_trd_for_both_fighters() -> void:
	# Expected literal shots per volley: (x offset, damage, is_diagonal).
	var expectations: Dictionary = {
		"latch": {
			1: [[0.0, 2, false]],
			2: [[0.0, 2, false], [-20.0, 1, true], [20.0, 1, true]],
			3: [[-4.0, 2, false], [4.0, 2, false], [-20.0, 1, true], [20.0, 1, true]],
		},
		"sweeper": {
			1: [[-12.0, 1, false], [12.0, 1, false]],
			2: [[-12.0, 1, false], [12.0, 1, false], [-20.0, 1, true], [20.0, 1, true]],
			3: [[-15.0, 1, false], [-9.0, 1, false], [9.0, 1, false], [15.0, 1, false], [-20.0, 1, true], [20.0, 1, true]],
		},
	}
	for fighter: Fighter in [LATCH, SWEEPER]:
		for rank: int in [1, 2, 3]:
			var encounter := Encounter.new(bare_stage(), fighter)
			encounter.rank = rank
			encounter.step(Vector2.ZERO)
			var actual: Array = []
			for shot in encounter.friendly_shots:
				actual.append([shot.offset_x, shot.damage, shot.diagonal])
				if shot.diagonal:
					var angle: float = rad_to_deg(atan2(absf(shot.velocity.x), -shot.velocity.y))
					check_near(angle, 16.0, 0.01, "%s rank %d diagonal angle" % [fighter.id, rank])
					check_near(shot.velocity.length(), 600.0, 0.01, "%s rank %d diagonal speed" % [fighter.id, rank])
				else:
					check_near(shot.velocity.x, 0.0, 0.001, "%s rank %d forward is straight up" % [fighter.id, rank])
					check_near(shot.velocity.y, -600.0, 0.01, "%s rank %d forward speed" % [fighter.id, rank])
			check(actual, expectations["latch" if fighter == LATCH else "sweeper"][rank],
					"%s rank %d volley" % [fighter.id, rank])


func test_damage_per_rank_is_equal_for_both_fighters() -> void:
	for rank: int in [1, 2, 3]:
		var totals: Array[int] = []
		for fighter: Fighter in [LATCH, SWEEPER]:
			var forward_total := 0
			for v: Vector3 in fighter.forward_shots(rank):
				forward_total += int(roundf(v.y))
			var expected_forward: int = 2 if rank < 3 else 4
			check(forward_total, expected_forward, "%s rank %d forward damage" % [fighter.id, rank])
			totals.append(forward_total)
		check(totals[0], totals[1], "equal forward damage at rank %d" % rank)


func test_hit_events_group_sweeper_pair_and_single_latch() -> void:
	# A clamp-sized (64x80) stationary battery target, no warnings.
	var make_stage := func() -> LaunchRail:
		var stage := bare_stage()
		stage.hover_ticks = 0
		stage.battery_size = Vector2(64, 80)
		stage.battery_health = 1000
		stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 140.0, "warnings": PackedInt32Array()}]
		return stage
	# Latch: one heavy shot per landing.
	var latch := Encounter.new(make_stage.call(), LATCH)
	var latch_hits: Array[Dictionary] = []
	for i in 50:
		latch.step(Vector2.ZERO)
		latch_hits.append_array(events_of(latch.events, &"shot_hit"))
	check(latch_hits.size(), 2, "two Latch volleys landed in 50 ticks")
	check(latch_hits[0].damage, 2, "Latch hit is 2 damage")
	check(latch_hits[0].offset_x, 0.0, "Latch shot is centered")
	# Sweeper centered: two 1-damage shots with the same volley and group.
	var sweeper := Encounter.new(make_stage.call(), SWEEPER)
	var pair_at_tick: Array[Dictionary] = []
	for i in 50:
		sweeper.step(Vector2.ZERO)
		var hits := events_of(sweeper.events, &"shot_hit")
		if not hits.is_empty() and pair_at_tick.is_empty():
			pair_at_tick = hits
	check(pair_at_tick.size(), 2, "both Sweeper shots land on one tick")
	if pair_at_tick.size() == 2:
		check(pair_at_tick[0].volley, pair_at_tick[1].volley, "same volley")
		check(pair_at_tick[0].group, pair_at_tick[1].group, "same spark group")
		check(int(pair_at_tick[0].group) >= 0, true, "forward group is non-negative")
		check(pair_at_tick[0].offset_x, -12.0, "left barrel")
		check(pair_at_tick[1].offset_x, 12.0, "right barrel")
		check(pair_at_tick[0].damage + pair_at_tick[1].damage, 2, "joined damage is 2")
		check_near(pair_at_tick[1].at.x - pair_at_tick[0].at.x, 24.0, 0.001, "sparks are 24 units apart")
	# Sweeper rank 3: four forward shots, two per barrel group, plus separate diagonals.
	var r3 := Encounter.new(make_stage.call(), SWEEPER)
	r3.rank = 3
	r3.step(Vector2.ZERO)
	for i in 39:
		r3.step(Vector2.ZERO)
		var hits := events_of(r3.events, &"shot_hit")
		if not hits.is_empty():
			var forward_groups: Dictionary = {}
			var offsets: Array[float] = []
			for hit in hits:
				if not bool(hit.diagonal):
					offsets.append(float(hit.offset_x))
					forward_groups[hit.group] = int(forward_groups.get(hit.group, 0)) + 1
			check(offsets, [-15.0, -9.0, 9.0, 15.0], "four forward barrels at rank 3")
			check(forward_groups.size(), 2, "two barrel pairs")
			check(forward_groups.values().min(), 2, "each pair has two shots")
			check(forward_groups.values().max(), 2, "each pair has two shots")
			break


func test_latch_rank3_heavy_shots_keep_separate_groups() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.battery_size = Vector2(64, 80)
	stage.battery_health = 1000
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 140.0, "warnings": PackedInt32Array()}]
	var encounter := Encounter.new(stage, LATCH)
	encounter.rank = 3
	for i in 60:
		encounter.step(Vector2.ZERO)
		var hits := events_of(encounter.events, &"shot_hit")
		if not hits.is_empty():
			check(hits.size(), 2, "two heavy shots land together")
			check(hits[0].damage, 2, "heavy damage")
			check(hits[0].group != hits[1].group, true, "heavy shots do not join")
			check(hits[0].volley, hits[1].volley, "same volley")
			break


func test_sweeper_centered_equals_latch_and_one_barrel_is_half() -> void:
	# Clamp-sized target at rank 1: fixed 64x80 box, stationary.
	var make_stage := func() -> LaunchRail:
		var stage := bare_stage()
		stage.hover_ticks = 0
		stage.battery_size = Vector2(64, 80)
		stage.battery_health = 1000
		stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 150.0, "warnings": PackedInt32Array()}]
		return stage
	var latch := Encounter.new(make_stage.call(), LATCH)
	step_until(latch, 100)
	var latch_damage: int = 1000 - latch.enemies[0].health
	check(latch_damage, 12, "Latch centered lands six 2-damage volleys by tick 100")
	var sweeper := Encounter.new(make_stage.call(), SWEEPER)
	step_until(sweeper, 100)
	var sweeper_damage: int = 1000 - sweeper.enemies[0].health
	check(sweeper_damage, latch_damage, "centered Sweeper equals centered Latch")
	# One barrel on target: ship 28 units off center, so only the inner barrel lands.
	for side: float in [-1.0, 1.0]:
		var offset_stage: LaunchRail = make_stage.call()
		offset_stage.start = Vector2(180 + side * 28.0, 520)
		var single := Encounter.new(offset_stage, SWEEPER)
		step_until(single, 100)
		var single_damage: int = 1000 - single.enemies[0].health
		check(single_damage * 2, sweeper_damage, "one Sweeper barrel does half (%s)" % side)
	var latch_off: LaunchRail = make_stage.call()
	latch_off.start = Vector2(180 + 33.0, 520)
	var latch_miss := Encounter.new(latch_off, LATCH)
	step_until(latch_miss, 100)
	check(latch_miss.enemies[0].health, 1000, "Latch 33 off center misses the 64-wide target")


func test_sweeper_kills_off_center_scout_in_three_volleys_where_latch_misses() -> void:
	# Scout-sized target 20 units off center: 28x28 box, 3 health.
	for side: float in [-1.0, 1.0]:
		var target := Vector2(180, 400)
		var sweeper_stage := target_stage(&"scout", target, 3)
		sweeper_stage.start = Vector2(180 + side * 20.0, 520)
		var sweeper := Encounter.new(sweeper_stage, SWEEPER)
		var hit_ticks: Array[int] = []
		var hits: Array[Dictionary] = []
		for i in 45:
			sweeper.step(Vector2.ZERO)
			for event in events_of(sweeper.events, &"shot_hit"):
				hit_ticks.append(sweeper.ticks)
				hits.append(event)
		check(sweeper.enemies.size(), 0, "Sweeper destroys the scout by tick 45 (%s)" % side)
		check(hit_ticks.size(), 3, "three single-barrel hits (%s)" % side)
		check(hit_ticks, [11, 23, 35] as Array[int], "three volleys, one every 12 ticks (%s)" % side)
		check(hits.size() == 3 and hits[0].damage == 1, true, "one light shot per landing")
		var latch_stage := target_stage(&"scout", target, 3)
		latch_stage.start = Vector2(180 + side * 20.0, 520)
		var latch := Encounter.new(latch_stage, LATCH)
		var latch_hits := 0
		for i in 60:
			latch.step(Vector2.ZERO)
			latch_hits += events_of(latch.events, &"shot_hit").size()
		check(latch_hits, 0, "Latch misses 20 units off center (%s)" % side)
		check(latch.enemies[0].health, 3, "scout untouched by Latch (%s)" % side)


func test_single_sweeper_barrel_hit_leaves_the_other_shot_flying() -> void:
	# Sweeper at x 206: left barrel x 194 hits a skiff at 180 (half-width 24); right at 218 misses.
	var stage := target_stage(&"skiff", Vector2(180, 300), 8)
	stage.start = Vector2(206, 520)
	var encounter := Encounter.new(stage, SWEEPER)
	step_until(encounter, 25)
	check(encounter.enemies[0].health, 7, "only the left barrel hit")
	var flying_other := false
	for shot in encounter.friendly_shots:
		if shot.volley == 1 and shot.offset_x == 12.0 and not shot.diagonal:
			flying_other = true
	check(flying_other, true, "the right-barrel shot from the same volley flew on")
	step_until(encounter, 110)
	check(encounter.enemies.size(), 0, "eight single-barrel hits destroy the skiff")
	check(encounter.rank, 1, "a drop is not collected away from the ship")


func test_two_shots_at_one_health_make_one_kill_and_one_drop() -> void:
	var stage := target_stage(&"skiff", Vector2(180, 300), 8)
	stage.start = Vector2(206, 520)
	var encounter := Encounter.new(stage, SWEEPER)
	# Volleys fired at ticks 1, 13, 25, 37 and 49 single-barrel; they land at
	# ticks 20, 32, 44, 56 and 68, leaving 3 health.
	step_until(encounter, 50)
	check(encounter.enemies[0].health, 5, "three single-barrel hits by tick 50")
	encounter.step(Vector2(180 - encounter.ship.x, 0))
	step_until(encounter, 70)
	check(encounter.enemies[0].health, 3, "five single-barrel hits by tick 70")
	step_until(encounter, 81)
	check(encounter.enemies[0].health, 1, "the first double volley lands (3 - 2 = 1)")
	check(encounter.cells.size(), 0, "no drop yet")
	var tick_events: Array[Dictionary] = []
	for i in 12:
		encounter.step(Vector2.ZERO)
		if events_of(encounter.events, &"enemy_destroyed").size() > 0:
			tick_events = collect_events(encounter)
			break
	check(encounter.ticks, 92, "the double volley from tick 73 lands at tick 92")
	check(encounter.enemies.size(), 0, "the double volley destroys it")
	check(events_of(tick_events, &"shot_hit").size(), 2, "both shots are removed as hits")
	check(events_of(tick_events, &"enemy_destroyed").size(), 1, "exactly one kill")
	check(events_of(tick_events, &"cell_dropped").size(), 1, "exactly one drop")
	check(encounter.cells.size(), 1, "one cell dropped")
	var remaining_from_volley := 0
	for shot in encounter.friendly_shots:
		if shot.volley == 7:
			remaining_from_volley += 1
	check(remaining_from_volley, 0, "no shot of the killing volley remains in the air")


func test_skiff_at_flight_area_top_delays_the_cell_half_a_second() -> void:
	# Skiff at the top edge (y 220); Latch destroys it on the fourth volley.
	var stage := target_stage(&"skiff", Vector2(180, 220), 8)
	stage.start = Vector2(180, 220)
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 36)
	check(encounter.enemies.size(), 1, "still alive before the fourth volley")
	encounter.step(Vector2.ZERO)
	check(encounter.enemies.size(), 0, "fourth volley destroys the skiff at tick 37")
	check(encounter.cells.size(), 1, "one cell dropped")
	var cell := encounter.cells[0]
	check(cell.position, Vector2(180, 220), "cell starts at the skiff")
	# Follow the falling cell exactly. It may be collected at age 30, not before.
	var collected_tick := -1
	for k in range(38, 80):
		var target_y: float = 220.0 + 2.5 * float(k - 37)
		var extra := Vector2(0, target_y - encounter.ship.y)
		encounter.step(extra)
		if encounter.rank > 1 and collected_tick < 0:
			collected_tick = k
	check(collected_tick, 67, "cell can be collected 30 ticks (0.5 s) after the drop")
	check(encounter.rank, 2, "rank 2 after collecting the first cell")


func test_cell_speed_and_miss_are_straight_down() -> void:
	var stage := target_stage(&"skiff", Vector2(180, 220), 8)
	stage.start = Vector2(180, 220)
	stage.cell_collect_radius = 0.0
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 37)
	check(encounter.cells.size(), 1, "cell dropped")
	var start := encounter.cells[0].position
	step_until(encounter, 47)
	check(encounter.cells.size(), 1, "cell missed and still falling")
	check_near(encounter.cells[0].position.x, start.x, 0.001, "cell falls straight down in x")
	check_near(encounter.cells[0].position.y, start.y + 25.0, 0.001, "150 units/s for 10 ticks is 25 units")
	step_until(encounter, 47 + 250)
	check(encounter.cells.size(), 0, "missed cell leaves the arena")
	check(encounter.rank, 1, "missed cell costs only the upgrade")


func test_skiff_at_arena_edge_drops_cell_inside_reach() -> void:
	for case: Array in [[10.0, 28.0], [350.0, 332.0]]:
		var left: bool = case[1] == 28.0
		var stage := target_stage(&"skiff", Vector2(case[0], 300), 8, {"tick": 0})
		stage.start = Vector2(28.0 if left else 332.0, 520)
		var encounter := Encounter.new(stage, LATCH if left else SWEEPER)
		if not left:
			# Latch at the far right hits a skiff centered at 350 (edge 336).
			stage.start = Vector2(332.0, 520)
			encounter = Encounter.new(stage, LATCH)
		step_until(encounter, 8)
		if encounter.enemies.size() > 0:
			# Latch at 332 hits 350 (box 336..364), but at 28 vs box -14..34 also hits; both need 4 volleys.
			step_until(encounter, 100)
		check(encounter.enemies.size(), 0, "edge skiff destroyed for drop x %s" % case[0])
		check(encounter.cells.size(), 1, "one cell for drop x %s" % case[0])
		check(encounter.cells[0].position.x, case[1], "cell x clamped inside 28..332 for drop x %s" % case[0])


func test_collecting_neither_second_or_both_cells_gives_rank_1_2_3() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		var ranks: Dictionary = {}
		for mode: String in ["neither", "second", "both"]:
			var stage := bare_stage()
			stage.start = Vector2(100, 520)
			stage.hover_ticks = 0
			stage.cell_fall_speed = 0.0
			stage.spawns = [
				{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 100.0, "y": 300.0},
				{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 260.0, "y": 300.0},
			]
			var encounter := Encounter.new(stage, fighter)
			# Skiff A dies at tick 56 at x 100 (four 2-damage volleys).
			step_until(encounter, 57)
			check(encounter.cells.size(), 1, "%s cell A dropped at tick 56 (%s)" % [fighter.id, mode])
			check(encounter.rank, 1, "%s still rank 1 at tick 57" % fighter.id)
			if mode == "neither":
				# Move under skiff B; neither cell is ever flown through.
				encounter.step(Vector2(160.0, 0.0))
				step_until(encounter, 220)
				check(encounter.rank, 1, "%s collects neither cell" % fighter.id)
				check(encounter.cells.size(), 2, "%s missed cells stay on screen" % fighter.id)
			elif mode == "second":
				# Miss cell A, destroy skiff B, then collect only cell B.
				encounter.step(Vector2(160.0, 0.0))
				step_until(encounter, 175)
				check(encounter.rank, 1, "%s missed cell A" % fighter.id)
				check(encounter.cells.size(), 2, "%s cell B dropped at tick 116" % fighter.id)
				encounter.step(Vector2(0.0, -220.0))
				step_until(encounter, 220)
				check(encounter.rank, 2, "%s collects only the second cell" % fighter.id)
				check(encounter.cells.size(), 1, "%s cell A still on screen" % fighter.id)
			else:
				# Collect cell A at tick 86, then sit on skiff B to destroy it and collect B.
				encounter.step(Vector2(0.0, -220.0))
				step_until(encounter, 86)
				check(encounter.rank, 2, "%s collects cell A at tick 86" % fighter.id)
				encounter.step(Vector2(160.0, 0.0))
				step_until(encounter, 180)
				check(encounter.rank, 3, "%s collects both cells" % fighter.id)
				check(encounter.cells.size(), 0, "%s no cells left" % fighter.id)
			check(encounter.enemies.size(), 0, "%s both skiffs destroyed (%s)" % [fighter.id, mode])
			ranks[mode] = encounter.rank
		check([ranks["neither"], ranks["second"], ranks["both"]], [1, 2, 3],
				"%s ranks for neither, second, both" % fighter.id)


func test_cell_collected_between_shots_changes_next_shot_only() -> void:
	var stage := bare_stage()
	stage.start = Vector2(100, 520)
	stage.hover_ticks = 0
	stage.cell_fall_speed = 0.0
	stage.spawns = [{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 100.0, "y": 300.0}]
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 57)
	check(encounter.cells.size(), 1, "cell dropped at tick 56")
	# Move onto the drop point; the cell is not collectible until tick 86.
	encounter.step(Vector2(0.0, 300.0 - encounter.ship.y))
	step_until(encounter, 85)
	check(encounter.rank, 1, "still rank 1 on tick 85")
	var volley_at_85 := 0
	for shot in encounter.friendly_shots:
		if shot.volley == encounter.next_volley - 1:
			volley_at_85 += 1
	check(volley_at_85, 1, "the tick-85 shot was fired at rank 1")
	check(encounter.cells.size(), 1, "the cell sits under the ship but is not collectible yet")
	encounter.step(Vector2.ZERO)
	check(encounter.rank, 2, "tick 86 collects the cell")
	check(events_of(encounter.events, &"cell_collected").size(), 1, "one collection event")
	var shot_from_85 := 0
	for shot in encounter.friendly_shots:
		if shot.volley == 8:
			check(shot.diagonal, false, "shots fired at tick 85 are not changed")
			shot_from_85 += 1
	check(shot_from_85, 1, "the tick-85 shot is still in flight alone")
	step_until(encounter, 97)
	var volley_at_97: Array = []
	for shot in encounter.friendly_shots:
		if shot.volley == 9:
			volley_at_97.append([shot.offset_x, shot.diagonal])
	check(volley_at_97, [[0.0, false], [-20.0, true], [20.0, true]], "the next shot uses the rank 2 pattern")


func test_hull_hit_keeps_rank_and_pattern() -> void:
	var stage := bare_stage()
	stage.start = Vector2(100, 520)
	stage.hover_ticks = 0
	stage.cell_fall_speed = 0.0
	stage.sentry_health = 1000
	stage.spawns = [
		{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 100.0, "y": 300.0},
		{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 300.0, "y": 460.0, "flashes": PackedInt32Array([88])},
	]
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 57)
	encounter.step(Vector2(0.0, 300.0 - encounter.ship.y))
	step_until(encounter, 86)
	check(encounter.rank, 2, "rank 2 from tick 86")
	step_until(encounter, 195)
	check(encounter.hull, 2, "sentry shot hit the ship at (100, 300)")
	check(encounter.rank, 2, "a hull hit never lowers the rank")
	# The next volley still carries the diagonals.
	for i in 14:
		encounter.step(Vector2.ZERO)
	var saw_diagonal := false
	for shot in encounter.friendly_shots:
		if shot.diagonal:
			saw_diagonal = true
	check(saw_diagonal, true, "the rank 2 pattern continues after the hit")


func test_cell_collected_and_hull_hit_on_one_tick_both_apply() -> void:
	var stage := bare_stage()
	stage.start = Vector2(100, 520)
	stage.hover_ticks = 0
	stage.cell_fall_speed = 0.0
	stage.spawns = [
		{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 100.0, "y": 300.0},
		# Warning starts tick 26, strike ticks 86..100. Ship at x 100 sits in lane 120.
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0, "strike_side": &"left", "warnings": PackedInt32Array([26])},
	]
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 57)
	check(encounter.cells.size(), 1, "cell dropped at tick 56")
	# Move up to the cell; shots keep firing upward at x 100 (battery is at 300,130).
	encounter.step(Vector2(0.0, 300.0 - encounter.ship.y))
	step_until(encounter, 85)
	check(encounter.hull, 3, "no hit before the strike")
	check(encounter.rank, 1, "no collection before half a second")
	step_until(encounter, 86)
	check(encounter.hull, 2, "the lane strike hits on tick 86")
	check(encounter.rank, 2, "the cell is collected on the same tick")
	var types: Array = []
	for event in encounter.events:
		types.append(event.type)
	check(types.has(&"hull_hit"), true, "hull_hit on tick 86")
	check(types.has(&"cell_collected"), true, "cell_collected on tick 86")
	check(types.has(&"stripe_strike"), true, "stripe_strike on tick 86")


# ---- step 4a: the opening --------------------------------------------------

func test_opening_spawn_list_matches_trd_at_listed_ticks() -> void:
	var expected: Array = [
		[0, &"scout", &"cross_left", 20.0], [0, &"scout", &"cross_right", 340.0],
		[150, &"sentry", &"hover", 230.0], [210, &"scout", &"cross_right", 340.0], [300, &"scout", &"cross_left", 20.0],
		[570, &"sentry", &"hover", 130.0], [750, &"scout", &"drop", 80.0], [798, &"scout", &"drop", 110.0], [846, &"scout", &"drop", 80.0],
		[1200, &"skiff", &"skiff_cross", -24.0],
		[1800, &"scout", &"drop", 95.0], [1800, &"scout", &"drop", 265.0],
		[1980, &"scout", &"drop", 95.0], [1980, &"scout", &"drop", 265.0],
	]
	var encounter := Encounter.new()
	var actual: Array = []
	for event in encounter.events:
		if event.type == &"enemy_entered":
			actual.append([encounter.ticks, event.kind, event.move, event.x])
	for i in 2040:
		encounter.step(Vector2.ZERO)
		for event in encounter.events:
			if event.type == &"enemy_entered":
				actual.append([encounter.ticks, event.kind, event.move, event.x])
	check(actual.size(), expected.size(), "opening has 14 entries")
	check(actual, expected, "opening entries at their listed ticks")


func test_w1_mixes_crossing_scouts_and_one_sentry_shot() -> void:
	var encounter := Encounter.new()
	var entered: Array[Dictionary] = []
	for event in encounter.events:
		if event.type == &"enemy_entered":
			entered.append(event)
	var fired := 0
	for i in 540:
		encounter.step(Vector2.ZERO)
		for event in encounter.events:
			if event.type == &"enemy_entered":
				entered.append(event)
			elif event.type == &"sentry_fired":
				fired += 1
	var kinds: Array = []
	var moves: Array = []
	for event in entered:
		kinds.append(event.kind)
		if event.kind == &"scout":
			moves.append(event.move)
	check(kinds.count(&"scout"), 4, "W1 has four scouts")
	check(kinds.count(&"sentry"), 1, "W1 has one sentry")
	check(moves.has(&"cross_left") and moves.has(&"cross_right"), true, "W1 scouts cross from both sides")
	check(fired, 1, "W1's only attack is the sentry's single shot before W2")
	check(encounter.hull, 2, "the one aimed shot reaches a parked ship")


func test_real_w1_sentry_destroyed_before_flash_never_fires() -> void:
	var encounter := Encounter.new(null, LATCH)
	encounter.ship = Vector2(230, 520)
	var destroyed_tick := -1
	var fired := 0
	for i in 600:
		encounter.step(Vector2.ZERO)
		for event in events_of(encounter.events, &"enemy_destroyed"):
			if event.kind == &"sentry":
				destroyed_tick = encounter.ticks
		fired += events_of(encounter.events, &"sentry_fired").size()
	check(destroyed_tick > 150 and destroyed_tick < 300, true, "W1 sentry destroyed before its 0:05 flash (tick %s)" % destroyed_tick)
	check(fired, 0, "a sentry destroyed before its flash never fires")
	check(encounter.hull, 3, "no damage taken")


func test_w2_parked_sweeper_clears_all_three_scouts_and_latch_clears_none() -> void:
	var results: Dictionary = {}
	for fighter: Fighter in [SWEEPER, LATCH]:
		var encounter := Encounter.new(null, fighter)
		var w2_ids: Dictionary = {}
		var destroyed: Dictionary = {}
		for i in 1200:
			var drag := Vector2(95.0 - encounter.ship.x, 0.0) if i == 0 else Vector2.ZERO
			encounter.step(drag)
			encounter.hull = 3  # hits ignored for this rule check
			for event in encounter.events:
				if event.type == &"enemy_entered" and event.kind == &"scout" and int(event.tick) in [750, 798, 846]:
					w2_ids[event.enemy_id] = true
				elif event.type == &"enemy_destroyed" and w2_ids.has(event.enemy_id):
					destroyed[event.enemy_id] = encounter.ticks
		results[fighter.id] = [w2_ids.size(), destroyed.size()]
	check(results[&"rail_sweeper"], [3, 3], "Sweeper at x 95 destroys all three W2 scouts")
	check(results[&"latch"], [3, 0], "Latch at x 95 destroys none of the W2 scouts")


func test_rank2_at_start_destroys_w4_first_pair_with_diagonals_before_34s() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		var encounter := Encounter.new(null, fighter)
		encounter.rank = 2
		var pair_ids: Dictionary = {}
		var destroyed_at: Dictionary = {}
		var diagonal_hits: Dictionary = {}
		for i in 2040:
			encounter.step(Vector2.ZERO)
			for event in encounter.events:
				if event.type == &"enemy_entered" and event.kind == &"scout" and int(event.tick) == 1800:
					pair_ids[event.enemy_id] = true
				elif event.type == &"shot_hit" and pair_ids.has(event.target_id):
					if bool(event.diagonal):
						diagonal_hits[event.target_id] = int(diagonal_hits.get(event.target_id, 0)) + 1
				elif event.type == &"enemy_destroyed" and pair_ids.has(event.enemy_id):
					destroyed_at[event.enemy_id] = encounter.ticks
		check(pair_ids.size(), 2, "%s W4 first pair enters at tick 1800" % fighter.id)
		check(destroyed_at.size(), 2, "%s destroys both scouts of W4's first pair" % fighter.id)
		for id: int in pair_ids:
			check(destroyed_at.has(id) and int(destroyed_at[id]) < 2040, true,
				"%s destroys W4 scout before 0:34 (tick %s)" % [fighter.id, destroyed_at.get(id)])
			check(diagonal_hits.get(id, 0), 3, "%s side shots alone land three 1-damage hits" % fighter.id)
		check(encounter.outcome, Encounter.Outcome.RUNNING, "%s run still running at 0:34" % fighter.id)


func test_opening_practice_stops_at_34s_then_retry_restarts_clean() -> void:
	var main: Node = await start_main()
	main._debug_fighter = 1
	main._debug_rank = 3
	main.start_opening()
	await process_frame
	check(main.screen, Main.Screen.PLAYING, "opening starts directly in flight at W1")
	check(main.encounter.fighter, SWEEPER, "opening uses the fighter picked by the debug switch")
	check(main.encounter.rank, 1, "opening forces rank 1 even after the debug rank shortcut")
	check(main.opening_mode, true, "opening practice active")
	# First drag at tick 1 moves to x 170 and is logged.
	touch(0, Vector2(100, 600), true)
	drag_event(0, Vector2(90, 600), Vector2(-10, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(170, 520), "first drag steers")
	check(main._opening_first_drag_logged, true, "first drag was logged")
	tick_main(main, 2039)
	check(main.encounter.ticks, 2040, "stops at 0:34")
	check(main.screen, Main.Screen.LOST, "opening end uses the LOST hold state")
	check(main.state_ticks, 0, "hold starts at 0")
	check(main.encounter.outcome, Encounter.Outcome.RUNNING, "opening cannot be lost")
	check(main.encounter.hull, 1, "only the two opening shots land by 0:34")
	check(main.paused, false, "opening end is not pause")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(main.paused, false, "losing focus after the end does not pause the hold")
	tick_main(main, 30)
	check(main.encounter.ticks, 2040, "encounter stays frozen during the hold")
	check(main.state_ticks, 30, "hold advanced 30 ticks")
	var retry: Vector2 = main.hud.menu.hit_rect(&"retry").get_center()
	check(main.hud.menu.hit_rect(&"map"), Rect2(), "opening end offers Retry only (no Map)")
	var old_encounter: Encounter = main.encounter
	touch(1, retry, true)
	touch(1, retry, false)
	check(main.encounter, old_encounter, "Retry is not live before the hold ends")
	tick_main(main, 18)
	check(main.state_ticks, 48, "hold lasts as long as LOST (0.8 s)")
	touch(2, retry, true)
	var fresh: Encounter = main.encounter
	check(fresh != old_encounter, true, "Retry creates a new encounter on the tap")
	check(main.screen, Main.Screen.PLAYING, "Retry goes straight back to W1")
	check(main._finger, Main.NO_FINGER, "the Retry finger is not a steering finger")
	check_fresh_run(main, SWEEPER, "opening retry")
	check(main.arena.effects.size(), 0, "no carry-over effects")
	check(main.opening_mode, true, "opening practice continues on Retry")
	# The finger that tapped Retry stays down and drags: it must never steer.
	drag_event(2, retry + Vector2(-40, 0), Vector2(-40, 0))
	tick_main(main, 1)
	check(main.encounter.ticks, 1, "new run ticks")
	check(main.encounter.ship, Vector2(180, 520), "the Retry finger never steers")
	check(main.encounter.enemy_shots.size(), 0, "no leftover enemy shots")
	check(main.encounter.cells.size(), 0, "no leftover cells")
	check(main.encounter.stripes.size(), 0, "no leftover stripes")
	touch(2, retry, false)
	# A new touch steers the fresh run.
	touch(0, Vector2(100, 600), true)
	drag_event(0, Vector2(115, 600), Vector2(15, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(195, 520), "a new touch steers the retried run")
	check(main.opening_mode, true, "opening practice continues on Retry")
	main.free()


func test_opening_parked_at_start_is_never_lost_and_freezes() -> void:
	var main: Node = await start_main()
	main.start_opening()
	tick_main(main, 2040)
	check(main.encounter.outcome, Encounter.Outcome.RUNNING, "parked at start: not lost by 0:34")
	check(main.encounter.hull, 1, "two opening shots hit")
	check(main.screen, Main.Screen.LOST, "opening ended into the LOST hold")
	tick_main(main, 200)
	check(main.encounter.ticks, 2040, "no more ticks after 0:34")
	check(main.state_ticks, 48, "hold caps at LOST hold length")
	check(main.screen, Main.Screen.LOST, "opening stays on the Retry screen")
	main.free()


# ---- step 4b: the rest of the nine waves ----------------------------------

const PILOT = preload("res://test/pilot.gd")


func expected_full_spawn_list() -> Array:
	return [
		[0, &"scout", &"cross_left", 20.0], [0, &"scout", &"cross_right", 340.0],
		[150, &"sentry", &"hover", 230.0], [210, &"scout", &"cross_right", 340.0], [300, &"scout", &"cross_left", 20.0],
		[570, &"sentry", &"hover", 130.0], [750, &"scout", &"drop", 80.0], [798, &"scout", &"drop", 110.0], [846, &"scout", &"drop", 80.0],
		[1200, &"skiff", &"skiff_cross", -24.0],
		[1800, &"scout", &"drop", 95.0], [1800, &"scout", &"drop", 265.0],
		[1980, &"scout", &"drop", 95.0], [1980, &"scout", &"drop", 265.0],
		[2280, &"sentry", &"hover", 180.0],
		[2490, &"scout", &"drop", 95.0], [2490, &"scout", &"drop", 265.0],
		[2730, &"scout", &"drop", 95.0], [2730, &"scout", &"drop", 265.0],
		[3120, &"battery", &"hover", 300.0], [3330, &"scout", &"drop", 90.0], [3420, &"scout", &"cross_right", 340.0],
		[3570, &"scout", &"drop", 120.0], [3660, &"scout", &"cross_left", 20.0],
		[3900, &"battery", &"hover", 60.0], [3900, &"battery", &"hover", 300.0], [3990, &"scout", &"drop", 180.0],
		[4110, &"scout", &"cross_left", 20.0], [4230, &"scout", &"drop", 160.0], [4320, &"scout", &"cross_right", 340.0],
		[4440, &"scout", &"drop", 200.0], [4560, &"scout", &"cross_left", 20.0],
		[4800, &"sentry", &"hover", 120.0], [4860, &"skiff", &"skiff_down", 300.0], [5160, &"scout", &"drop", 70.0],
		[5340, &"scout", &"cross_right", 340.0], [5460, &"scout", &"drop", 110.0], [5580, &"scout", &"cross_left", 20.0],
		[5880, &"battery", &"hover", 120.0], [5940, &"sentry", &"hover", 260.0], [5970, &"scout", &"cross_left", 20.0],
		[6060, &"scout", &"cross_right", 340.0], [6150, &"scout", &"drop", 180.0], [6240, &"scout", &"cross_left", 20.0],
		[6300, &"scout", &"cross_right", 340.0], [6360, &"scout", &"drop", 200.0],
	]


func test_full_spawn_list_matches_trd_at_listed_ticks_in_both_fighters_and_ranks() -> void:
	var expected: Array = expected_full_spawn_list()
	check(expected.size(), 46, "T9 lists 46 entries")
	for fighter: Fighter in [LATCH, SWEEPER]:
		for rank: int in [1, 3]:
			var encounter := Encounter.new(null, fighter)
			encounter.rank = rank
			var actual: Array = []
			for event in encounter.events:
				if event.type == &"enemy_entered":
					actual.append([0, event.kind, event.move, event.x])
			for i in 6600:
				encounter.step(Vector2.ZERO)
				encounter.hull = 3
				for event in encounter.events:
					if event.type == &"enemy_entered":
						actual.append([encounter.ticks, event.kind, event.move, event.x])
			check(actual.size(), 46, "%s rank %d: 46 entries before 1:50" % [fighter.id, rank])
			check(actual, expected, "%s rank %d: entries at listed ticks" % [fighter.id, rank])
			var kinds := {&"scout": 0, &"sentry": 0, &"battery": 0, &"skiff": 0}
			for item: Array in actual:
				kinds[item[1]] += 1
			check(kinds, {&"scout": 35, &"sentry": 5, &"battery": 4, &"skiff": 2}, "%s rank %d: 35/5/4/2 mix" % [fighter.id, rank])
			check(encounter.phase, Encounter.Phase.CALM, "%s rank %d enters CALM at 1:50" % [fighter.id, rank])


func test_pressure_ceilings_and_warning_spacing_hold_when_nothing_is_destroyed() -> void:
	var encounter := Encounter.new(null, LATCH)
	var entered_tick: Dictionary = {}
	var entered_kind: Dictionary = {}
	var max_enemies := 0
	var max_armed := 0
	var warnings := 0
	var sentry_ticks: Array[int] = []
	var prev_attack_end := -1000
	for i in 6600:
		encounter.step(Vector2.ZERO)
		encounter.hull = 3
		for enemy in encounter.enemies:
			enemy.health = enemy.max_health
		max_enemies = maxi(max_enemies, encounter.enemies.size())
		var armed := 0
		for enemy in encounter.enemies:
			if enemy.kind == &"sentry" or enemy.kind == &"battery":
				armed += 1
		max_armed = maxi(max_armed, armed)
		var active_warnings := 0
		for enemy in encounter.enemies:
			if enemy.kind == &"sentry" and enemy.flashing:
				active_warnings += 1
		for stripe in encounter.stripes:
			if stripe.harmful:
				active_warnings += 1
		if active_warnings > 1:
			check(active_warnings, 1, "at most one warning on tick %d" % encounter.ticks)
		for event in encounter.events:
			match event.type:
				&"enemy_entered":
					entered_tick[event.enemy_id] = event.tick
					entered_kind[event.enemy_id] = event.kind
				&"sentry_flash":
					sentry_ticks.append(encounter.ticks)
					warnings += 1
					check(encounter.ticks - int(entered_tick[event.enemy_id]) >= 150, true,
						"sentry flashes >= 2.5 s after entry at tick %d" % encounter.ticks)
					check(encounter.ticks >= prev_attack_end + 15, true, "warning starts >= 0.25 s after last ended (tick %d)" % encounter.ticks)
					prev_attack_end = encounter.ticks + encounter.stage.sentry_flash_ticks
				&"stripe_warning":
					if bool(event.harmful):
						warnings += 1
						check(encounter.ticks - int(entered_tick[event.owner_id]) >= 60, true,
							"battery settles 1.0 s before warning at tick %d" % encounter.ticks)
						check(encounter.ticks >= prev_attack_end + 15, true, "warning starts >= 0.25 s after last ended (tick %d)" % encounter.ticks)
						prev_attack_end = encounter.ticks + encounter.stage.stripe_warning_ticks + encounter.stage.stripe_strike_ticks
	check(max_enemies <= 6, true, "at most six enemies on screen (saw %d)" % max_enemies)
	check(max_armed <= 2, true, "at most two armed enemies on screen (saw %d)" % max_armed)
	check(max_enemies, 6, "W6/W8 reach six enemies on screen")
	check(max_armed, 2, "W6/W8 reach two armed enemies")
	check(warnings, 19, "12 stripes + 7 sentry flashes in W1-W8")
	check(sentry_ticks, [300, 720, 2430, 4950, 5190, 6090, 6315], "T9 sentry flash schedule, including 1:45.25")


func test_lone_battery_warns_on_fighters_side_then_alternates() -> void:
	for start_x: float in [100.0, 260.0]:
		var stage := bare_stage()
		stage.start = Vector2(start_x, 520)
		stage.hover_ticks = 0
		stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
			"strike_side": &"alternate", "warnings": PackedInt32Array([100, 220, 340])}]
		var encounter := Encounter.new(stage, LATCH)
		var lanes: Array = []
		var ends: Array = []
		for i in 360:
			encounter.step(Vector2.ZERO)
			encounter.hull = 3
			for event in events_of(encounter.events, &"stripe_warning"):
				lanes.append(int(event.lane))
				ends.append(int(event.center_x))
		var expected_lanes: Array = [1, 2, 1] if start_x < 180.0 else [3, 2, 3]
		check(lanes, expected_lanes, "lone battery lanes for start x %s" % start_x)
		check(ends, [120, 180, 120] if start_x < 180.0 else [240, 180, 240], "lane centers for start x %s" % start_x)


func test_stripe_keeps_its_lane_after_the_ship_moves() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
		"strike_side": &"alternate", "warnings": PackedInt32Array([50])}]
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 50)
	check(encounter.stripes.size(), 1, "warning started")
	var center: float = encounter.stripes[0].center_x
	var lane: int = encounter.stripes[0].lane
	check(center, 180.0, "ship at x 180 on the left side gets lane 180")
	encounter.step(Vector2(-120, 0))
	step_until(encounter, 70)
	check(encounter.stripes[0].center_x, center, "lane center stays put")
	check(encounter.stripes[0].lane, lane, "lane index stays put")
	check(encounter.hull, 3, "ship left the lane before the strike")


func test_two_batteries_strike_their_own_sides() -> void:
	var stage := bare_stage()
	stage.start = Vector2(300, 520)
	stage.hover_ticks = 0
	# Both batteries sit away from the ship's column so neither is shot down.
	stage.spawns = [
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "strike_side": &"left", "warnings": PackedInt32Array([100, 260])},
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "strike_side": &"right", "warnings": PackedInt32Array([180, 340])},
	]
	var encounter := Encounter.new(stage, LATCH)
	var lanes: Array = []
	for i in 360:
		encounter.step(Vector2.ZERO)
		encounter.hull = 3
		for event in events_of(encounter.events, &"stripe_warning"):
			lanes.append(int(event.lane))
	check(lanes, [2, 4, 2, 4], "left battery uses lanes 1-3, right battery lanes 3-5")


func test_battery_destroyed_mid_warning_never_strikes() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 220.0,
		"strike_side": &"left", "warnings": PackedInt32Array([60])}]
	var encounter := Encounter.new(stage, LATCH)
	var destroyed_tick := -1
	var strike_count := 0
	var warning_tick := -1
	for i in 200:
		encounter.step(Vector2.ZERO)
		for event in encounter.events:
			if event.type == &"enemy_destroyed":
				destroyed_tick = encounter.ticks
			elif event.type == &"stripe_warning":
				warning_tick = encounter.ticks
			elif event.type == &"stripe_strike":
				strike_count += 1
		if encounter.ticks == 100:
			check(encounter.enemies.size(), 1, "battery alive during its warning")
			check(encounter.stripes.size(), 1, "stripe still warning at tick 100")
	check(warning_tick, 60, "warning started at tick 60")
	check(destroyed_tick, 112, "battery destroyed during the warning")
	check(strike_count, 0, "no strike after the battery died")
	check(encounter.stripes.size(), 0, "stripe canceled")
	check(encounter.hull, 3, "no damage from the canceled strike")


func test_battery_destroyed_on_strike_tick_does_not_undo_that_hit() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 380.0,
		"strike_side": &"left", "warnings": PackedInt32Array([36])}]
	var encounter := Encounter.new(stage, LATCH)
	var events_at_96: Array[Dictionary] = []
	for i in 97:
		encounter.step(Vector2.ZERO)
		if encounter.ticks == 96:
			events_at_96 = collect_events(encounter)
	check(events_of(events_at_96, &"enemy_destroyed").size(), 1, "battery destroyed on tick 96")
	check(events_of(events_at_96, &"stripe_strike").size(), 1, "strike began on tick 96")
	check(encounter.hull, 2, "strike still hits on the tick its battery dies")
	check(encounter.stripes.size(), 0, "stripe is gone after the tick")
	step_until(encounter, 120)
	check(encounter.hull, 2, "no further strike damage")


## R17/T7: at one hull, a battery that dies on the tick its stripe lands
## still costs the last hull point (damage resolves before cancellation). The
## view keeps the lethal lane on the frozen hit through the loss hold while
## the canceled attack is gone from live state, and Retry drops it. A clamp
## break on the same tick keeps the same lane reference.
func test_lethal_stripe_on_battery_break_holds_lane_through_hold_and_clears_on_retry() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(300.0, 520.0)
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
		"strike_side": &"right", "warnings": PackedInt32Array([61])}]
	var main: Node = await start_main()
	main._select_fighter(0)
	main._start_run(LATCH, stage, 1, false, false)
	await process_frame
	main.encounter.hull = 1
	var warning_center := -1.0
	var warning_top := -1.0
	var fatal_events: Array[Dictionary] = []
	for i in 121:
		main.advance_tick()
		for event in main.encounter.events:
			if event.type == &"stripe_warning" and int(event.get("strike_tick", 0)) == 121:
				warning_center = float(event.center_x)
				warning_top = float(event.top)
		if main.encounter.ticks == 121:
			fatal_events = collect_events(main.encounter)
	check([warning_center, warning_top], [300.0, 150.0], "battery warning uses lane 300 from y 150")
	check(main.screen, Main.Screen.LOST, "the lethal strike and battery break enter LOST")
	check(main.encounter.outcome, Encounter.Outcome.LOST, "outcome LOST")
	check(main.encounter.hull, 0, "last hull point lost on the battery's break tick")
	check(events_of(fatal_events, &"enemy_destroyed").size(), 1, "battery destroyed on tick 121")
	check(events_of(fatal_events, &"stripe_strike").size(), 1, "strike began on tick 121")
	check(main.encounter.stripes.size(), 0, "destroyed battery cancels the live stripe")
	check(main.encounter.enemies.size(), 0, "destroyed battery leaves the arena")
	var lost_hit: Dictionary = {}
	for fx in main.arena.effects:
		if fx.kind == &"hull_hit":
			lost_hit = fx
	check(lost_hit.get("cause", &""), &"stripe", "hull effect records the stripe cause")
	var lethal: Encounter.LaneStripe = lost_hit.get("lethal_stripe")
	check(lethal != null, true, "hull effect keeps the lethal stripe reference")
	if lethal != null:
		check([lethal.center_x, lethal.top], [warning_center, warning_top], "lethal stripe keeps the warning's center and top")
		check(main.encounter.stripes.has(lethal), false, "lethal lane is only a held reference, not a live stripe")
	var lost_enc: Encounter = main.encounter
	for hold_tick in 48:
		main.advance_tick()
		check(main.screen, Main.Screen.LOST, "hold tick %d keeps LOST" % (hold_tick + 1))
		check(main.encounter.ticks, 121, "hold tick %d freezes the encounter" % (hold_tick + 1))
		check(main.encounter.stripes.size(), 0, "hold tick %d has no live stripe" % (hold_tick + 1))
		var held: Dictionary = {}
		for fx in main.arena.effects:
			if fx.kind == &"hull_hit":
				held = fx
		var held_stripe: Encounter.LaneStripe = held.get("lethal_stripe")
		check(held_stripe != null and held_stripe.center_x == warning_center and held_stripe.top == warning_top,
			true, "hold tick %d keeps the lethal lane center/top on the hull effect" % (hold_tick + 1))
	check(main.state_ticks, 48, "hold lasts 48 ticks (0.8 s)")
	check(main.hud.menu.lost_ready, true, "Retry is live after the hold")
	var retry: Vector2 = main.hud.menu.hit_rect(&"retry").get_center()
	tap(0, retry)
	check(main.screen, Main.Screen.PLAYING, "Retry starts W1 immediately")
	var fresh: Encounter = main.encounter
	check(fresh != lost_enc, true, "Retry drops the lost encounter")
	check_fresh_run(main, LATCH, "retry after lethal stripe loss")
	check(main.arena.effects.size(), 0, "Retry clears the held hull effect")
	check(main.encounter.stripes.size(), 0, "Retry has no carried-over stripe")
	tick_main(main, 1)
	check(main.encounter.stripes.size(), 0, "fresh W1 has no inherited stripe")
	for fx in main.arena.effects:
		check(fx.kind != &"hull_hit", true, "fresh W1 has no inherited hull effect")
	main.free()
	# Clamp path: clamp and stripe warn from tick 1; five rank 1 volleys land
	# on tick 61, breaking the clamp on the same tick its stripe strikes.
	var clamp_stage: LaunchRail = PILOT.boss_stage(270.0, 0)
	clamp_stage.clamp_health = 10
	var clamp_run := Encounter.new(clamp_stage, LATCH)
	clamp_run.hull = 1
	var clamp_fatal: Array[Dictionary] = []
	for i in 61:
		clamp_run.step(Vector2.ZERO)
		if clamp_run.ticks == 61:
			clamp_fatal = collect_events(clamp_run)
	check(clamp_run.ticks, 61, "clamp fixture reaches the shared tick")
	check(events_of(clamp_fatal, &"clamp_broken").size(), 1, "clamp breaks on the strike tick")
	check(events_of(clamp_fatal, &"stripe_strike").size(), 1, "clamp stripe strikes on the break tick")
	var clamp_hit_events := events_of(clamp_fatal, &"hull_hit")
	check(clamp_hit_events.size(), 1, "lethal clamp stripe costs the last hull point")
	if clamp_hit_events.size() == 1:
		var clamp_lethal: Encounter.LaneStripe = clamp_hit_events[0].get("lethal_stripe")
		check(clamp_lethal != null, true, "clamp-break hit keeps the lethal stripe reference")
		if clamp_lethal != null:
			check([clamp_lethal.center_x, clamp_lethal.top], [60.0, 140.0], "lethal clamp lane keeps center 60 and top 140")
	check(clamp_run.outcome, Encounter.Outcome.LOST, "clamp break and last hull on one tick loses")
	check(clamp_run.phase, Encounter.Phase.TILT, "clamp still breaks into TILT")
	check(clamp_run.stripes.size(), 0, "clamp break clears the live stripe")


func test_calm_clears_active_attack_and_cell_without_upgrade_or_damage() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.calm_tick = 80
	stage.clamps_tick = 100000
	stage.calm_preview_offsets = PackedInt32Array()
	stage.spawns = [
		{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 180.0, "y": 260.0},
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "strike_side": &"left", "warnings": PackedInt32Array([30])},
	]
	var encounter := Encounter.new(stage, LATCH)
	# Skiff dies at tick 60 (four hits). Move up to the falling cell path at tick 71.
	step_until(encounter, 70)
	encounter.step(Vector2(0.0, 310.0 - 520.0))
	step_until(encounter, 79)
	check(encounter.cells.size(), 1, "cell active at 1:19 (would be collectible later)")
	check(encounter.stripes.size(), 1, "stripe active at 1:19")
	check(encounter.hull, 3, "no damage before calm")
	check(encounter.rank, 1, "no upgrade before calm")
	check(encounter.enemies.size(), 1, "only the battery remains before calm")
	check(encounter.enemies[0].kind, &"battery", "the skiff was destroyed at tick 60")
	encounter.step(Vector2.ZERO)  # tick 80: CALM starts
	check(encounter.phase, Encounter.Phase.CALM, "entered calm")
	check(encounter.cells.size(), 0, "cell removed at 1:50 without upgrade")
	check(encounter.stripes.size(), 0, "stripe removed at 1:50")
	check(encounter.enemy_shots.size(), 0, "enemy shots removed at 1:50")
	check(encounter.friendly_shots.size(), 0, "friendly shots removed at 1:50")
	check(encounter.enemies.size(), 0, "battery removed at 1:50")
	step_until(encounter, 120)
	check(encounter.rank, 1, "no upgrade from a cell still active at 1:50")
	check(encounter.hull, 3, "no damage from an attack still active at 1:50")


func test_real_w9_calm_previews_are_harmless_and_clamps_start_at_2_00() -> void:
	var encounter := Encounter.new(null, LATCH)
	var guard := 0
	while encounter.ticks < 6600 and encounter.outcome == Encounter.Outcome.RUNNING and guard < 7000:
		encounter.step(PILOT.approach_drag(encounter, true))
		guard += 1
	check(encounter.ticks, 6600, "reached 1:50")
	check(encounter.phase, Encounter.Phase.CALM, "CALM starts at 1:50")
	check([encounter.enemies.size(), encounter.enemy_shots.size(), encounter.cells.size(), encounter.friendly_shots.size()], [0, 0, 0, 0], "1:50 clears enemies, shots and cells")
	check(encounter.stripes.size(), 0, "no stripes remain entering 1:50")
	check(encounter.hull, 3, "reached 1:50 without losing hull")
	check(encounter.rank, 1, "pilot kept rank 1 by skipping cells")
	# Park in the middle lane; previews pick lane 180 and must do no damage.
	encounter.step(Vector2(180.0 - encounter.ship.x, 520.0 - encounter.ship.y))
	var previews: Array = []
	var strikes: Array = []
	var preview_ticks: Array = []
	while encounter.ticks < 7200:
		encounter.step(Vector2.ZERO)
		for event in encounter.events:
			if event.type == &"stripe_warning" and not bool(event.harmful):
				previews.append(event)
				preview_ticks.append([encounter.ticks, int(event.lane), bool(event.harmful)])
			elif event.type == &"stripe_strike" and not bool(event.harmful):
				strikes.append(event)
	check(encounter.phase, Encounter.Phase.CLAMPS, "CLAMPS starts at 2:00")
	check(encounter.hull, 3, "preview stripes do no damage")
	check(encounter.rank, 1, "no upgrade in calm")
	check(preview_ticks, [[6900, 2, false], [7020, 2, false]], "harmless previews at 1:55 and 1:57 in lane 180")
	check(strikes.size(), 2, "both preview stripes strike harmlessly")
	for event in strikes:
		check(event.harmful, false, "preview strike is harmless")
	check(encounter.stripes.size(), 1, "2:00 starts the first real clamp warning")
	check(encounter.stripes[0].source, &"clamp", "2:00 stripe comes from Deadbolt")
	check(encounter.stripes[0].owner_id, 0, "the left clamp warns first")
	check(encounter.stripes[0].harmful, true, "clamp warning is harmful")


func test_rank1_pilot_dodging_only_after_warnings_reaches_2_00_in_both_fighters() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		var encounter := Encounter.new(null, fighter)
		var hull_hits := 0
		var hits_taken_by := 0
		var guard := 0
		while encounter.ticks < 7200 and encounter.outcome == Encounter.Outcome.RUNNING and guard < 8000:
			var drag: Vector2 = PILOT.approach_drag(encounter, true)
			encounter.step(drag)
			for event in events_of(encounter.events, &"hull_hit"):
				hull_hits += 1
				hits_taken_by += 1
			guard += 1
		check(encounter.ticks, 7200, "%s pilot reaches 2:00" % fighter.id)
		check(encounter.outcome, Encounter.Outcome.RUNNING, "%s run alive at 2:00" % fighter.id)
		check(hull_hits, 0, "%s takes no hull hits through the approach" % fighter.id)
		check(encounter.hull, 3, "%s keeps all 3 hull" % fighter.id)
		check(encounter.rank, 1, "%s stays rank 1" % fighter.id)


# ---- step 5: Deadbolt ------------------------------------------------------

func test_breaking_each_clamp_stops_both_guns_and_exposes_the_drive() -> void:
	for side in 2:
		var stage: LaunchRail = PILOT.boss_stage(520.0, side)
		stage.clamp_health = 4
		var encounter := Encounter.new(stage, LATCH)
		var broke_tick := -1
		var broke_clamp := -1
		for i in 50:
			encounter.step(Vector2.ZERO)
			for event in events_of(encounter.events, &"clamp_broken"):
				broke_tick = encounter.ticks
				broke_clamp = int(event.clamp)
		var label: String = "side %d" % side
		check(broke_tick, 50, label + ": clamp breaks on the second Latch volley")
		check(broke_clamp, side, label + ": the damaged clamp is the one that breaks")
		check(encounter.phase, Encounter.Phase.TILT, label + ": TILT starts")
		check(encounter.broken_clamp, side, label + ": broken clamp recorded")
		check(encounter.clamp_health[side], 0, label + ": broken clamp at zero")
		check(encounter.clamp_health[1 - side], 4, label + ": the other clamp stays shut at full fixture health")
		check(encounter.stripes.size(), 0, label + ": stripes canceled on clamp break")
		check(encounter.friendly_shots.size() + encounter.enemy_shots.size(), 0, label + ": shots removed on clamp break")
		check(encounter.tilt_end_tick, 110, label + ": tilt lasts 60 ticks")
		# During DRIVE, parking under the remaining clamp must not damage it.
		var other_x: float = stage.clamp_positions[1 - side].x
		var post_warnings := 0
		var post_strikes := 0
		var other_hits := 0
		for i in 170:
			var drag := Vector2.ZERO
			if encounter.ticks == 111:
				drag = Vector2(other_x - encounter.ship.x, 0.0)
			encounter.step(drag)
			post_warnings += events_of(encounter.events, &"stripe_warning").size()
			post_strikes += events_of(encounter.events, &"stripe_strike").size()
			for event in events_of(encounter.events, &"shot_hit"):
				if event.target == (&"clamp_right" if side == 0 else &"clamp_left"):
					other_hits += 1
		check(encounter.ticks, 220, label + ": stepped past tick 196 (the next clamp turn)")
		check(encounter.phase, Encounter.Phase.DRIVE, label + ": DRIVE started at tick 110")
		check(encounter.events.size() >= 0, true, label + ": events readable")
		check(post_warnings, 0, label + ": no clamp warning after one clamp broke")
		check(post_strikes, 0, label + ": no clamp strike after one clamp broke")
		check(encounter.clamp_health[1 - side], 4, label + ": remaining clamp takes no damage in DRIVE")
		check(other_hits, 0, label + ": no shot_hit events for the remaining clamp")
		check(encounter.hull, 3, label + ": pilot stayed safe")


func test_stripe_edge_escape_between_82_and_98_still_lands_shots() -> void:
	# Left clamp: warning tick 1 picks lane 60 (covers x 30..90). Step to 94.
	var left: LaunchRail = PILOT.boss_stage(520.0, 0)
	var e_left := Encounter.new(left, LATCH)
	e_left.step(Vector2.ZERO)
	check(e_left.stripes.size(), 1, "left clamp warning at tick 1")
	check(e_left.stripes[0].lane, 0, "ship at 90 gets lane 1 (center 60)")
	check(e_left.stripes[0].center_x, 60.0, "lane 60 band ends at x 90")
	e_left.step(Vector2(4.0, 0.0))  # x 94, inside 82..98
	step_until(e_left, 80)
	check(e_left.ship, Vector2(94, 520), "parked at x 94")
	check(e_left.hull, 3, "x 94 escapes lane 60's strike (tick 61..75)")
	check(e_left.clamp_health[0] < 160, true, "shots at x 94 still land on the left clamp")
	# Next left turn (tick 391): x 94 now gets lane 120 (covers 90..150). Step to 86.
	var warnings_seen: Array = []
	for i in 315:
		e_left.step(Vector2.ZERO)
		for event in events_of(e_left.events, &"stripe_warning"):
			warnings_seen.append([e_left.ticks, int(event.owner_id), int(event.lane)])
	check(warnings_seen.has([391, 0, 1]), true, "next left turn at tick 391 picks lane 120 for x 94")
	e_left.step(Vector2(-8.0, 0.0))  # x 86
	step_until(e_left, 480)
	check(e_left.hull, 3, "x 86 escapes lane 120's strike (tick 451..465)")
	check(e_left.clamp_health[0] < 160, true, "left clamp still damaged")

	# Right clamp mirror: x 270 gets lane 240 (covers 210..270). Step to 274.
	var right: LaunchRail = PILOT.boss_stage(520.0, 1)
	var e_right := Encounter.new(right, LATCH)
	step_until(e_right, 195)
	check(e_right.hull, 3, "left clamp's lane 180 misses x 270")
	e_right.step(Vector2.ZERO)  # tick 196 right clamp warning
	check(e_right.stripes.size(), 1, "right clamp warning at tick 196")
	check(e_right.stripes[0].owner_id, 1, "right clamp owns the stripe")
	check(e_right.stripes[0].center_x, 240.0, "x 270 gets lane 240 (band ends at 270)")
	check(e_right.ship, Vector2(270, 520), "at x 270")
	e_right.step(Vector2(4.0, 0.0))  # x 274, inside mirrored 262..278
	step_until(e_right, 280)
	check(e_right.ship, Vector2(274, 520), "parked at x 274")
	check(e_right.hull, 3, "x 274 escapes lane 240's strike (tick 256..270)")
	check(e_right.clamp_health[1] < 160, true, "shots at x 274 still land on the right clamp")
	# Next right turn at tick 586: x 274 gets lane 300 (270..330). Step to 266.
	warnings_seen.clear()
	for i in 320:
		e_right.step(Vector2.ZERO)
		for event in events_of(e_right.events, &"stripe_warning"):
			warnings_seen.append([e_right.ticks, int(event.owner_id), int(event.lane)])
	check(warnings_seen.has([586, 1, 4]), true, "next right turn at tick 586 picks lane 300 for x 274")
	e_right.step(Vector2(-8.0, 0.0))  # x 266
	step_until(e_right, 675)
	check(e_right.hull, 3, "x 266 escapes lane 300's strike (tick 646..660)")


func test_clamp_turns_warn_strike_and_rest_in_order() -> void:
	var stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	var encounter := Encounter.new(stage, LATCH)
	var warnings: Array = []
	var strikes: Array = []
	for i in 520:
		encounter.step(Vector2.ZERO)
		encounter.hull = 3
		for event in events_of(encounter.events, &"stripe_warning"):
			warnings.append([encounter.ticks, event.source, int(event.owner_id), int(event.lane)])
		for event in events_of(encounter.events, &"stripe_strike"):
			strikes.append([encounter.ticks, int(event.owner_id), int(event.lane)])
	check(warnings, [
		[1, &"clamp", 0, 0], [196, &"clamp", 1, 2], [391, &"clamp", 0, 0],
	], "clamps alternate every 195 ticks (60 warn + 15 strike + 120 rest)")
	check(strikes, [
		[61, 0, 0], [256, 1, 2], [451, 0, 0],
	], "each strike lands 60 ticks after its warning")


func test_both_clamps_at_zero_on_one_tick_counts_left_as_broken() -> void:
	var stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	stage.clamp_health = 2
	# Small fixture: the right clamp sits 120 lower so volleys fired 12 ticks
	# apart reach both clamps on tick 38 together.
	stage.clamp_positions = [Vector2(90, 100), Vector2(270, 220)]
	var encounter := Encounter.new(stage, LATCH)
	encounter.step(Vector2.ZERO)                   # tick 1: volley at x 90
	encounter.step(Vector2(180.0, 0.0))            # tick 2: at x 270; next volley tick 13
	check(encounter.ship, Vector2(270, 520), "under the right clamp")
	step_until(encounter, 37)
	check(encounter.clamp_health[0], 2, "left clamp still holding before tick 38")
	check(encounter.clamp_health[1], 2, "right clamp still holding before tick 38")
	encounter.step(Vector2.ZERO)                   # tick 38: both shots land
	var broke := events_of(encounter.events, &"clamp_broken")
	check(encounter.clamp_health[0], 0, "left clamp reaches zero")
	check(encounter.clamp_health[1], 0, "right clamp reaches zero on the same tick")
	check(broke.size(), 1, "one clamp_broken event")
	if broke.size() == 1:
		check(int(broke[0].clamp), 0, "the left clamp counts as broken")
	check(encounter.broken_clamp, 0, "broken_clamp is the left")
	check(encounter.phase, Encounter.Phase.TILT, "one phase change to TILT")
	check(encounter.tilt_end_tick, 98, "tilt scheduled once (38 + 60)")
	encounter.step(Vector2.ZERO)
	check(encounter.phase, Encounter.Phase.TILT, "still TILT on the next tick")
	check(encounter.broken_clamp, 0, "right stays shut (not broken) until victory")
	step_until(encounter, 98)
	check(encounter.phase, Encounter.Phase.DRIVE, "DRIVE starts at tick 98")
	check(encounter.broken_clamp, 0, "left remains the broken clamp through the fight")


func test_drive_takes_no_damage_in_phase1_or_while_closed() -> void:
	# Phase 1: parked under the drive in CLAMPS. Shots fly through the closed drive.
	var stage := PILOT.boss_stage(520.0, 0)
	stage.start = Vector2(180, 520)
	var phase1 := Encounter.new(stage, LATCH)
	var phase1_hits := 0
	for i in 80:
		phase1.step(Vector2.ZERO)
		for event in events_of(phase1.events, &"shot_hit"):
			if event.target == &"drive":
				phase1_hits += 1
	check(phase1.phase, Encounter.Phase.CLAMPS, "still CLAMPS")
	check(phase1.drive_health, 90, "phase 1 drive health unchanged")
	check(phase1_hits, 0, "no drive hit event (so no damage flash) in phase 1")
	check(phase1.clamp_health[0] + phase1.clamp_health[1], 320, "shots at x 180 pass between both clamps")
	check(phase1.friendly_shots.size() > 0, true, "shots were not consumed by the closed drive")

	# Phase 2: break the left clamp, then fire at the closed drive through warning, wall and parting.
	var stage2 := PILOT.boss_stage(520.0, 0)
	stage2.clamp_health = 2
	var encounter := Encounter.new(stage2, LATCH)
	var timeline: Dictionary = {}
	encounter.step(Vector2.ZERO)                # tick 1: volley at x 90, warning starts
	encounter.step(Vector2(90.0, 0.0))          # tick 2: move under the drive at x 180
	check(encounter.ship, Vector2(180, 520), "under the drive")
	var drive_hit_ticks: Array[int] = []
	var closed_hits := 0
	var hull_hits := 0
	for i in 400:
		if encounter.outcome != Encounter.Outcome.RUNNING:
			break
		encounter.step(Vector2.ZERO)
		for event in encounter.events:
			match event.type:
				&"clamp_broken": timeline["tilt"] = encounter.ticks
				&"drive_warning":
					if not timeline.has("drive"): timeline["drive"] = encounter.ticks
				&"drive_wall": timeline["wall"] = encounter.ticks
				&"drive_parting": timeline["parting"] = encounter.ticks
				&"drive_open": timeline["open"] = encounter.ticks
				&"hull_hit": hull_hits += 1
				&"shot_hit":
					if event.target == &"drive":
						drive_hit_ticks.append(encounter.ticks)
						if encounter.drive_step != Encounter.DriveStep.OPEN:
							closed_hits += 1
		if encounter.ticks == 350:
			check(encounter.drive_step, Encounter.DriveStep.OPEN, "tick 350 opens the drive")
		if encounter.ticks >= 410:
			break
	check(timeline.get("tilt"), 38, "left clamp breaks at tick 38")
	check(timeline.get("drive"), 98, "DRIVE starts at tick 98")
	check(timeline.get("wall"), 128, "wall spawns at tick 128 (warning 30 ticks)")
	check(timeline.get("parting"), 326, "parting starts at tick 326")
	check(timeline.get("open"), 350, "drive opens at tick 350 (252 ticks after DRIVE starts)")
	check(closed_hits, 0, "no shot_hit on the drive while closed (no damage flash)")
	check(drive_hit_ticks.size() >= 5, true, "drive takes hits once open")
	check(drive_hit_ticks[0], 351, "first open hit at tick 351")
	check(drive_hit_ticks.slice(0, 5), [351, 363, 375, 387, 399], "hits arrive every 12 ticks while open")
	check(encounter.drive_health, 90 - 2 * drive_hit_ticks.size(), "only open hits reduce drive health")
	check(hull_hits, 0, "ship in the gap of wall 1 takes no hits")
	check(encounter.hull, 3, "hull intact")


func test_drive_wall_gap_timing_and_moving_gap() -> void:
	var stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	stage.clamp_health = 2
	stage.drive_health = 100000
	var encounter := Encounter.new(stage, LATCH)
	encounter.step(Vector2.ZERO)               # tick 1: volley at x 90
	encounter.step(Vector2(90.0, 0.0))         # tick 2: move for drive line
	var cycles: Array = []
	var hull_hits := 0
	var wall_min_gap: Array = []
	var shot_count_per_wall: Array = []
	while encounter.ticks < 2650 and encounter.outcome == Encounter.Outcome.RUNNING:
		encounter.step(PILOT.boss_drag(encounter, 0, false, 520.0))
		for event in encounter.events:
			match event.type:
				&"drive_warning":
					cycles.append({"gap": float(event.gap_center), "index": int(event.wall_index), "warning": encounter.ticks})
				&"drive_wall":
					var cycle: Dictionary = cycles[cycles.size() - 1]
					cycle["wall"] = encounter.ticks
					var nearest := 999.0
					var xs: Array = []
					for shot in encounter.enemy_shots:
						xs.append(shot.position.x)
						nearest = minf(nearest, absf(shot.position.x - encounter.drive_gap_center))
					wall_min_gap.append(nearest)
					shot_count_per_wall.append(encounter.enemy_shots.size())
					# Gap zone (center +- 40) is empty and no shot is closer than 53.
					for x: float in xs:
						check(absf(x - encounter.drive_gap_center) >= 53.0, true, "wall shot outside gap exclusion")
					check(nearest >= 53.0, true, "nearest wall shot at least 53 units from gap center")
				&"drive_parting":
					cycles[cycles.size() - 1]["parting"] = encounter.ticks
				&"drive_open":
					cycles[cycles.size() - 1]["open"] = encounter.ticks
				&"hull_hit":
					hull_hits += 1
		if encounter.phase == Encounter.Phase.DRIVE and not cycles.is_empty():
			check(encounter.drive_gap_center, float(cycles[cycles.size() - 1].gap), "gap center fixed inside a cycle")
	check(hull_hits, 0, "pilot crosses every wall through the marked gap without a hit")
	check(encounter.hull, 3, "hull stays 3 over 7 walls")
	check(cycles.size() >= 7, true, "saw at least seven walls")
	var d: int = cycles[0].warning
	check(d, 98, "DRIVE starts at tick 98")
	var gaps: Array = []
	for k in 7:
		var c: Dictionary = cycles[k]
		gaps.append(c.gap)
		check(c.warning, d + 372 * k, "warning starts every 372 ticks (cycle %d)" % k)
		check(c.wall, d + 372 * k + 30, "wall spawns 30 ticks after warning (cycle %d)" % k)
		check(c.parting, d + 372 * k + 228, "parting starts 24 ticks after the 198-tick wall (cycle %d)" % k)
		check(c.open, d + 372 * k + 252, "drive opens 120 ticks after parting starts (cycle %d)" % k)
	check(gaps, [180.0, 125.0, 235.0, 290.0, 180.0, 70.0, 180.0], "gap center follows 180, 125, 235, 290, 180, 70 and loops")
	for k in range(1, gaps.size()):
		check(absf(float(gaps[k]) - float(gaps[k - 1])) <= 110.0, true, "gap move no more than 110 units (step %d)" % k)


func _same_tick_stage(drive_health_value: int) -> LaunchRail:
	var stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	stage.clamp_health = 2
	stage.drive_health = drive_health_value
	# Fixture: after the boss starts, a sentry spawns at (200, 520) and flashes at
	# tick 313. Its horizontal shot reaches the parked ship (x 180) at tick 351,
	# the same tick volley 313 reaches the open drive.
	stage.spawns = [{"tick": 200, "kind": &"sentry", "move": &"hover", "x": 200.0, "y": 520.0,
		"leave_tick": 2000, "flashes": PackedInt32Array([313])}]
	return stage


func test_drive_and_last_hull_on_one_tick_wins_but_hull_alone_loses() -> void:
	for variant: Dictionary in [{"drive_health": 2, "expected": Encounter.Outcome.WON}, {"drive_health": 6, "expected": Encounter.Outcome.LOST}]:
		var stage: LaunchRail = _same_tick_stage(int(variant.drive_health))
		var encounter := Encounter.new(stage, LATCH)
		encounter.step(Vector2.ZERO)                # tick 1: volley at x 90
		encounter.step(Vector2(90.0, 0.0))          # tick 2: at x 180
		loop_tick(encounter, 150)
		check(encounter.phase, Encounter.Phase.DRIVE, "in DRIVE by tick 150")
		encounter.hull = 1
		var fatal_events: Array[Dictionary] = []
		var fatal_tick := -1
		var outcome_tick := -1
		for i in 240:
			if encounter.outcome != Encounter.Outcome.RUNNING:
				break
			encounter.step(Vector2.ZERO)
			if encounter.outcome != Encounter.Outcome.RUNNING and outcome_tick < 0:
				outcome_tick = encounter.ticks
				fatal_events = collect_events(encounter)
		check(encounter.ticks, 351, "both fatal hits land on tick 351")
		check(outcome_tick, 351, "outcome decided on tick 351")
		check(events_of(fatal_events, &"hull_hit").size(), 1, "hull hit on tick 351")
		check(events_of(fatal_events, &"shot_hit").size() >= 1, true, "drive shot hit on tick 351")
		var drive_damaged_on_tick := 0
		for event in events_of(fatal_events, &"shot_hit"):
			if event.target == &"drive":
				drive_damaged_on_tick += int(event.damage)
		check(drive_damaged_on_tick, 2, "drive takes its last 2 damage on tick 351")
		check(encounter.outcome, variant.expected, "outcome for drive_health %d" % variant.drive_health)
		check(encounter.hull, 0, "last hull point was spent")
		if variant.expected == Encounter.Outcome.WON:
			check(encounter.drive_health, 0, "drive broke on the win tick")
			check(encounter.friendly_shots.size() + encounter.enemy_shots.size() + encounter.stripes.size(), 0,
				"a win clears every shot and stripe")
		else:
			check(encounter.drive_health, 4, "drive survived with 4 health")
		var ended := encounter.ticks
		encounter.step(Vector2(20, 0))
		check(encounter.ticks, ended, "ended run no longer steps")


func loop_tick(encounter: Encounter, until_tick: int) -> void:
	while encounter.ticks < until_tick and encounter.outcome == Encounter.Outcome.RUNNING:
		encounter.step(Vector2.ZERO)


func run_boss_script(fighter: Fighter, rank: int, side: int, one_barrel: bool, ship_y: float) -> Dictionary:
	var stage: LaunchRail = PILOT.boss_stage(ship_y, side)
	var encounter := Encounter.new(stage, fighter)
	encounter.rank = rank
	var volleys_by_open: Dictionary = {}
	var dmg_by_open: Dictionary = {}
	var hull_hits := 0
	var clamp_break_tick := -1
	var drive_start_tick := -1
	var pre_phase := -1
	var guard := 0
	while encounter.outcome == Encounter.Outcome.RUNNING and guard < 12000:
		var drag: Vector2 = PILOT.boss_drag(encounter, side, one_barrel, ship_y)
		encounter.step(drag)
		guard += 1
		if encounter.phase == Encounter.Phase.TILT and pre_phase == Encounter.Phase.CLAMPS:
			clamp_break_tick = encounter.ticks
		if encounter.phase == Encounter.Phase.DRIVE and pre_phase == Encounter.Phase.TILT:
			drive_start_tick = encounter.ticks
		pre_phase = encounter.phase
		for event: Dictionary in encounter.events:
			if event.type == &"hull_hit":
				hull_hits += 1
			elif event.type == &"shot_hit" and event.target == &"drive":
				var opening: int = encounter.drive_openings
				if not volleys_by_open.has(opening):
					volleys_by_open[opening] = {}
				volleys_by_open[opening][event.volley] = true
				dmg_by_open[opening] = int(dmg_by_open.get(opening, 0)) + int(event.damage)
	var volley_counts: Array = []
	var damage_counts: Array = []
	for opening in range(1, encounter.drive_openings + 1):
		volley_counts.append(volleys_by_open.get(opening, {}).size())
		damage_counts.append(int(dmg_by_open.get(opening, 0)))
	var end_ticks: int = encounter.ticks
	encounter.step(Vector2.ZERO)
	return {
		"outcome": encounter.outcome, "win_tick": end_ticks, "frozen": encounter.ticks == end_ticks,
		"clamp_break": clamp_break_tick, "drive_start": drive_start_tick,
		"drive_ticks": end_ticks - drive_start_tick, "openings": encounter.drive_openings,
		"volleys": volley_counts, "damage": damage_counts, "hull": encounter.hull, "hull_hits": hull_hits,
	}


func test_scripted_boss_fights_win_from_either_side_and_height() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for side in [0, 1]:
			for rank in [1, 3]:
				for ship_y in [520.0, 220.0]:
					var r: Dictionary = run_boss_script(fighter, rank, side, false, ship_y)
					var label: String = "%s r%d side%d y%d" % [fighter.id, rank, side, int(ship_y)]
					check(r.outcome, Encounter.Outcome.WON, label + " wins")
					check(r.frozen, true, label + " stops after winning")
					check(r.hull, 3, label + " hull intact")
					check(r.hull_hits, 0, label + " pilot took no hits")
					if rank == 1:
						check(r.openings, 5, label + " breaks the drive in the 5th opening")
						check(r.volleys, [10, 10, 10, 10, 5], label + " volleys per opening")
						check(r.damage, [20, 20, 20, 20, 10], label + " damage per opening")
						check(r.clamp_break >= 950 and r.clamp_break <= 1010, true, label + " clamp breaks near 16 s (tick %d)" % r.clamp_break)
						check(r.drive_ticks >= 1770 and r.drive_ticks <= 1810, true, label + " drive falls near 30 s (%d ticks)" % r.drive_ticks)
					else:
						check(r.openings, 3, label + " breaks the drive in the 3rd opening")
						check(r.volleys, [10, 10, 3], label + " volleys per opening at rank 3")
						check(r.damage, [40, 40, 12], label + " damage per opening at rank 3")
						check(r.drive_ticks >= 1000 and r.drive_ticks <= 1060, true, label + " rank 3 drive falls near 17 s (%d ticks)" % r.drive_ticks)
					if side == 0:
						print("BOSSFIG %s win_tick=%d clamp_break=%d drive_start=%d drive_ticks=%d openings=%d volleys=%s damage=%s" % [
							label, r.win_tick, r.clamp_break, r.drive_start, r.drive_ticks, r.openings, str(r.volleys), str(r.damage)])


func test_scripted_one_barrel_sweeper_still_wins_at_rank_1() -> void:
	var r: Dictionary = run_boss_script(SWEEPER, 1, 0, true, 520.0)
	check(r.outcome, Encounter.Outcome.WON, "one-barrel Sweeper wins at rank 1")
	check(r.frozen, true, "run freezes after the win")
	check(r.hull, 3, "hull intact")
	check(r.hull_hits, 0, "one-barrel pilot takes no hits")
	check(r.openings, 9, "one Sweeper barrel needs 9 openings")
	check(r.volleys, [10, 10, 10, 10, 10, 10, 10, 10, 10], "one barrel lands 10 single hits per opening")
	check(r.damage, [10, 10, 10, 10, 10, 10, 10, 10, 10], "one barrel does 10 damage per opening")
	check(r.clamp_break >= 1920 and r.clamp_break <= 2000, true, "one-barrel clamp breaks near 32 s (tick %d)" % r.clamp_break)
	check(r.drive_ticks >= 3320 and r.drive_ticks <= 3360, true, "one-barrel drive phase near 56 s (%d ticks)" % r.drive_ticks)
	print("BOSSFIG one-barrel sweeper rank1 side0 y520 win_tick=%d clamp_break=%d drive_start=%d drive_ticks=%d openings=%d volleys=%s" % [
		r.win_tick, r.clamp_break, r.drive_start, r.drive_ticks, r.openings, str(r.volleys)])


func test_debug_boss_and_rank_shortcuts() -> void:
	var main: Node = await start_main()
	main._debug_fighter = 0
	main._debug_rank = 2
	main._debug_key(KEY_F3)
	check(main.screen, Main.Screen.PLAYING, "boss shortcut starts in flight")
	check(main._debug_at_boss, true, "debug boss shortcut active")
	check(main.encounter.rank, 2, "boss starts at the debug rank")
	check(main.encounter.fighter, LATCH, "boss uses the debug fighter")
	check(main.encounter.ticks, 0, "boss shortcut starts at 0:00")
	tick_main(main, 1)
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "boss run reaches CLAMPS on tick 1")
	check(main.encounter.enemies.size(), 0, "no approach waves in the boss shortcut")
	main._debug_key(KEY_F2)
	check(main.encounter.rank, 3, "F2 cycles to rank 3 and restarts the boss")
	check(main.encounter.ticks, 0, "restarted boss clock at 0:00")
	tick_main(main, 1)
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "restarted boss still at CLAMPS")
	await process_frame
	check(main.hud.gun_label.text, "GUN 3", "HUD shows GUN 3")
	main._debug_key(KEY_F1)
	check(main._debug_fighter, 1, "F1 switches the debug fighter switch")
	check(main.encounter.fighter, SWEEPER, "F1 restarts the boss in the debug fighter")
	check(main.encounter.rank, 3, "rank kept on F1")
	tick_main(main, 1)
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "restarted Sweeper boss reaches CLAMPS")
	main.free()


# ---- touch, pause and HUD (step 2 behaviour kept) --------------------------

func start_main() -> Node:
	root.size = Vector2i(720, 1280)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_physics_process(false)
	await process_frame
	return main


## Starts the real Main scene and goes through Choose, Launch and the 2 s drop.
func start_flight(fighter_pick: int = 0, debug_rank: int = 1) -> Node:
	var main: Node = await start_main()
	main._select_fighter(fighter_pick)
	main._choose()
	main._debug_rank = debug_rank
	main._launch()
	tick_main(main, 120)
	await process_frame
	return main


func check_fresh_run(main: Node, fighter: Fighter, label: String) -> void:
	check(main.screen, Main.Screen.PLAYING, label + ": in flight")
	var enc: Encounter = main.encounter
	check(enc != null, true, label + ": encounter exists")
	if enc == null:
		return
	check(enc.fighter, fighter, label + ": keeps the chosen fighter")
	check(enc.ticks, 0, label + ": clock at 0:00")
	check(enc.hull, 3, label + ": hull 3")
	check(enc.rank, 1, label + ": rank 1")
	check(enc.outcome, Encounter.Outcome.RUNNING, label + ": running")
	check(enc.phase, Encounter.Phase.APPROACH, label + ": back at W1 approach")
	check(enc.enemy_shots.size() + enc.cells.size() + enc.stripes.size() + enc.friendly_shots.size(), 0,
		label + ": no leftover shots, cells or stripes")
	check(enc.enemies.size(), 2, label + ": only W1's two 0:00 scouts exist")
	for enemy in enc.enemies:
		check(enemy.entry_tick, 0, label + ": no late enemies carried over")
	var pending_skiffs := 0
	var next_tick := 999999
	for idx in range(enc.next_spawn, enc._spawn_queue.size()):
		var entry: Dictionary = enc._spawn_queue[idx]
		next_tick = mini(next_tick, int(entry.tick))
		if entry.kind == &"skiff":
			pending_skiffs += 1
	check(pending_skiffs, 2, label + ": both skiffs are due again")
	check(next_tick, 150, label + ": next spawn is the W1 sentry at 0:02.5")
	check(main._finger, Main.NO_FINGER, label + ": no steering finger carried over")
	check(main._drag, Vector2.ZERO, label + ": no pending drag")
	check(main.paused, false, label + ": not paused")
	check(main.state_ticks, 0, label + ": state timer at 0")


## Plays the current PLAYING run with the scripted pilot until it leaves PLAYING.
func run_scripted_stage(main: Node, collect_cells: bool = true) -> Dictionary:
	var info: Dictionary = {"collects": [], "hull_hits": 0, "ticks": 0}
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 12000:
		var enc: Encounter = main.encounter
		var drag: Vector2
		if enc.phase == Encounter.Phase.CLAMPS or enc.phase == Encounter.Phase.TILT or enc.phase == Encounter.Phase.DRIVE:
			drag = PILOT.boss_drag(enc, 0, false, enc.ship.y)
		else:
			drag = PILOT.approach_drag(enc, not collect_cells, collect_cells)
		main._drag = drag
		main.advance_tick()
		guard += 1
		for event in enc.events:
			if event.type == &"cell_collected":
				info.collects.append([enc.ticks, int(event.rank)])
			elif event.type == &"hull_hit":
				info.hull_hits += 1
	info.ticks = guard
	return info


## Touches are in screen pixels, two for each unit on this 720-pixel-wide phone.
func touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at * 2
	event.pressed = down
	root.push_input(event)


func drag_event(finger: int, to: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = to * 2
	event.relative = by * 2
	root.push_input(event)


func tick_main(main: Node, count: int = 1) -> void:
	for i in count:
		main._physics_process(1.0 / 60.0)


func tap(finger: int, at: Vector2) -> void:
	touch(finger, at, true)
	touch(finger, at, false)


func test_main_steps_once_per_physics_tick() -> void:
	check(Engine.physics_ticks_per_second, 60, "ticks a second")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	main._select_fighter(0)
	main._choose()
	main._launch()
	for i in 120:
		await physics_frame
	check(main.screen, Main.Screen.PLAYING, "real physics loop finishes the launch drop")
	check(main.encounter.ticks, 0, "clock at 0:00 when flight begins")
	var before: int = main.encounter.ticks
	for i in 60:
		await physics_frame
	check(main.encounter.ticks - before, 60, "one second of play is 60 steps")
	main.free()


func test_a_thumb_steers_and_regrips_without_a_jump() -> void:
	var main: Node = await start_flight()
	touch(0, Vector2(60, 600), true)
	drag_event(0, Vector2(60, 600), Vector2.ZERO)
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(180, 520), "touching down doesn't move Latch")
	touch(0, Vector2(60, 600), false)
	var fired: int = main.encounter.friendly_shots.size()
	tick_main(main, 30)
	check(main.encounter.ship, Vector2(180, 520), "lifting doesn't move Latch")
	check(main.encounter.friendly_shots.size() > fired or main.encounter.rank > 1, true, "Latch still fires")

	for edge: Array in [[-400.0, 28.0, 38.0], [600.0, 332.0, 322.0]]:
		touch(0, Vector2(180, 600), true)
		drag_event(0, Vector2(180, 600), Vector2(edge[0], 0))
		tick_main(main, 1)
		check(main.encounter.ship, Vector2(edge[1], 520), "at the edge")
		touch(0, Vector2(180, 600), false)
		touch(0, Vector2(300, 400), true)
		drag_event(0, Vector2(300, 400), Vector2.ZERO)
		tick_main(main, 1)
		check(main.encounter.ship, Vector2(edge[1], 520), "regripping doesn't move Latch")
		drag_event(0, Vector2(300, 400), Vector2(signf(-edge[0]) * 10, 0))
		tick_main(main, 1)
		check(main.encounter.ship, Vector2(edge[2], 520), "the new grip steers")
		touch(0, Vector2(300, 400), false)
	main.free()


func test_a_second_finger_never_takes_over() -> void:
	var main: Node = await start_flight()
	touch(0, Vector2(100, 600), true)
	touch(1, Vector2(300, 500), true)
	drag_event(1, Vector2(300, 480), Vector2(0, -20))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(180, 520), "the second finger doesn't steer")
	drag_event(0, Vector2(110, 600), Vector2(10, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(190, 520), "the first still does")
	touch(0, Vector2(110, 600), false)
	drag_event(1, Vector2(300, 460), Vector2(0, -20))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(190, 520), "the second doesn't take over")
	touch(0, Vector2(50, 600), true)
	drag_event(0, Vector2(55, 600), Vector2(5, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(195, 520), "a new touch steers")
	main.free()


func test_an_interruption_freezes_the_run_until_resume() -> void:
	var main: Node = await start_flight()
	var guard := 0
	while main.encounter.enemy_shots.is_empty() and guard < 900:
		tick_main(main, 1)
		guard += 1
	check(main.encounter.enemy_shots.is_empty(), false, "a shot is in flight")
	touch(0, Vector2(100, 600), true)
	drag_event(0, Vector2(100, 600), Vector2(-5, 0))
	tick_main(main, 1)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var frozen := [main.encounter.ticks, main.encounter.ship]
	var shot_pos: Vector2 = main.encounter.enemy_shots[0].position
	main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	drag_event(0, Vector2(150, 600), Vector2(50, 0))
	tick_main(main, 30)
	check(main.encounter.ticks, frozen[0], "nothing moves after returning until Resume")
	check(main.encounter.ship, frozen[1], "ship frozen")
	check(main.encounter.enemy_shots[0].position, shot_pos, "shot frozen")

	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(1, resume, true)
	touch(1, Vector2(20, 600), false)
	drag_event(1, resume, Vector2.ZERO)
	check(main.paused, true, "sliding off Resume doesn't resume")
	touch(1, resume, true)
	touch(1, resume, false)
	drag_event(0, Vector2(200, 600), Vector2(50, 0))
	tick_main(main, 1)
	check(main.encounter.ticks > frozen[0], true, "Resume continues the run")
	check(main.encounter.ship, frozen[1], "the thumb held through the pause has to touch again")
	main.free()


func test_pause_works_beside_a_steering_thumb_and_from_back() -> void:
	var main: Node = await start_flight()
	touch(0, Vector2(100, 600), true)
	var pause: Vector2 = main.hud.pause_rect().get_center()
	touch(1, pause, true)
	await process_frame
	check(main.paused, true, "Pause works while the thumb is down")
	check(main.hud.resume_button.is_visible_in_tree(), true, "Resume is on screen")
	touch(1, pause, false)
	touch(0, Vector2(100, 600), false)

	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(0, resume, true)
	check(main.paused, true, "Resume waits for the finger to lift")
	touch(0, resume, false)
	check(main.paused, false, "resumed")
	touch(0, pause, true)
	drag_event(0, pause + Vector2(-50, 0), Vector2(-50, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(180, 520), "a touch that starts on Pause never steers")
	touch(0, pause, false)
	touch(0, resume, true)
	touch(0, resume, false)

	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.paused, true, "Back pauses during play")
	main.free()


func test_hud_gun_labels_follow_rank_and_hide_off_run() -> void:
	var off: Node = await start_main()
	await process_frame
	check(off.hud.status.visible, false, "run HUD hidden on the fighter screen")
	check(off.hud.pause_button.visible, false, "Pause hidden on the fighter screen")
	off.free()
	for rank in [1, 2, 3]:
		var main: Node = await start_flight(0, rank)
		check(main.encounter.rank, rank, "debug launch starts at rank %d" % rank)
		check(main.hud.gun_label.text, "GUN %d" % rank, "HUD shows GUN %d" % rank)
		check(main.hud.status.visible, true, "HUD shown in flight")
		check(main.hud.pause_button.visible, true, "Pause shown in flight")
		main.free()


func test_the_hud_is_reachable_and_clear_of_deadbolt() -> void:
	var main: Node = await start_flight()
	for screen: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1600), Vector2i(1080, 2400)]:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for button: Rect2 in [main.hud.pause_rect(), main.hud.resume_rect()]:
			check(button.size.x >= 48 and button.size.y >= 48, true, "button size on %s" % screen)
			check(view.encloses(button), true, "button on screen on %s" % screen)
		var status: Rect2 = main.hud.get_node("Safe/Status").get_global_rect()
		check(status.intersects(main.hud.pause_rect()), false, "status beside Pause on %s" % screen)
		var arena_top: float = main.get_node("Arena").position.y
		check(maxf(status.end.y, main.hud.pause_rect().end.y) <= arena_top + 60, true, "above the clamps on %s" % screen)
	# A 1080x2400 screen shows three pixels a unit. A 100-pixel cutout ends at y 33.3.
	var safe: Rect2 = main.hud.safe_rect(root.get_visible_rect(), root.get_final_transform(), Rect2(0, 100, 1080, 2300))
	check(safe.is_equal_approx(Rect2(0, 100 / 3.0, 360, 2300 / 3.0)), true, "the cutout is left out, got %s" % safe)
	main.free()


func test_a_cutout_never_pushes_the_hud_onto_the_clamps() -> void:
	var main: Node = await start_flight()
	# Deadbolt's parts from TRD T9 and the lowest place Latch can be, on a
	# 720x1280 phone whose cutout is 24 to 68 viewport pixels tall.
	var keep_clear: Array[Rect2] = [
		Rect2(58, 60, 64, 80), Rect2(238, 60, 64, 80), Rect2(144, 82, 72, 56), Rect2(0, 542, 360, 56),
	]
	for cutout: float in [24.0, 28.0, 29.0, 48.0, 68.0]:
		var area := Rect2(0, cutout, 360, 640 - cutout)
		main.hud.fit(area, 1.0)
		await process_frame
		for part: Control in [main.hud.get_node("Safe/Status"), main.hud.pause_button]:
			var rect := part.get_global_rect()
			check(area.encloses(rect), true, "%s is clear of a %s cutout" % [part.name, cutout])
			for box in keep_clear:
				check(rect.intersects(box), false, "%s covers %s with a %s cutout" % [part.name, box, cutout])
	main.free()


func test_buttons_stay_48_dp_when_the_display_is_enlarged() -> void:
	var main: Node = await start_flight()
	# 720 pixels wide at 400 dpi: 48 dp is 120 pixels, or 60 units.
	main.hud.fit(Rect2(0, 0, 360, 640), 1.25)
	await process_frame
	touch(0, main.hud.pause_button.get_global_rect().get_center() + Vector2(-29, 0), true)
	check(main.paused, true, "Pause takes a touch 29 units from its center")
	touch(0, Vector2.ZERO, false)
	var below: Vector2 = main.hud.resume_button.get_global_rect().get_center() + Vector2(0, 29)
	touch(0, below, true)
	touch(0, below, false)
	check(main.paused, false, "Resume takes a touch 29 units from its center")
	for button: Rect2 in [main.hud.pause_rect(), main.hud.resume_rect()]:
		check(button.size.x >= 60 and button.size.y >= 60, true, "touch size")
		check(Rect2(0, 0, 360, 640).encloses(button), true, "touch area on screen")
	main.free()


# ---- step 6: screens, endings and the full loop ----------------------------

func test_fresh_start_opens_on_fighter_with_latch_and_scrap_belt_hidden() -> void:
	var main: Node = await start_main()
	check(main.screen, Main.Screen.FIGHTER, "app opens on the fighter screen")
	check(main.fighter_index, 0, "Latch is selected first")
	check(main.scrap_belt_revealed, false, "Scrap Belt hidden on a fresh start")
	check(main.encounter, null, "no encounter exists before launch")
	check(main.hud.status.visible, false, "run HUD hidden on the fighter screen")
	check(main.hud.pause_button.visible, false, "Pause hidden on the fighter screen")
	check(main.hud.menu.card_rects.size(), 2, "two fighter cards")
	for action: StringName in [&"choose", &"card_0", &"card_1"]:
		var r: Rect2 = main.hud.menu.hit_rect(action)
		check(r.size.x >= 48 and r.size.y >= 48, true, "%s touch size >= 48 dp" % action)
		check(Rect2(0, 0, 360, 640).encloses(r), true, "%s inside 360x640" % action)
	check(main.hud.button_at(main.hud.menu.hit_rect(&"choose").get_center()), &"choose", "Choose hit test")
	check(main.hud.button_at(main.hud.menu.hit_rect(&"card_1").get_center()), &"card_1", "Sweeper card hit test")
	check(main.hud.menu.scrap_belt_revealed, false, "menu knows Scrap Belt is hidden")
	var before: int = main.preview_ticks
	tick_main(main, 5)
	check(main.preview_ticks - before, 5, "fighter preview animates on the physics clock")
	check(main.encounter, null, "fighter screen never steps a run")
	main.free()


func test_fighter_cards_select_and_double_choose_moves_once() -> void:
	var main: Node = await start_main()
	var c1: Vector2 = main.hud.menu.hit_rect(&"card_1").get_center()
	tap(0, c1)
	check(main.fighter_index, 1, "tapping the Rail Sweeper card selects it")
	check(main.screen, Main.Screen.FIGHTER, "selecting stays on the fighter screen")
	await process_frame
	check(main.hud.menu.selected_fighter, 1, "menu draws the Sweeper selected")
	var c0: Vector2 = main.hud.menu.hit_rect(&"card_0").get_center()
	tap(0, c0)
	check(main.fighter_index, 0, "tapping Latch selects it again")
	var choose: Vector2 = main.hud.menu.hit_rect(&"choose").get_center()
	touch(1, choose, true)
	check(main.screen, Main.Screen.MAP, "Choose changes screen on the first tap")
	touch(1, choose, false)
	touch(1, choose, true)
	touch(1, choose, false)
	check(main.screen, Main.Screen.MAP, "a second tap at the old Choose spot does nothing")
	check(main.encounter, null, "still no run created")
	main.free()


func test_map_controls_launch_double_tap_and_launch_drop_thumb() -> void:
	var main: Node = await start_main()
	main._select_fighter(1)
	main._choose()
	await process_frame
	check(main.screen, Main.Screen.MAP, "Choose goes to the orbital map")
	for action: StringName in [&"launch", &"back"]:
		var r: Rect2 = main.hud.menu.hit_rect(action)
		check(r.size.x >= 48 and r.size.y >= 48, true, "%s >= 48 dp" % action)
		check(Rect2(0, 0, 360, 640).encloses(r), true, "%s inside the screen" % action)
	check(main.hud.menu.hit_rect(&"launch").intersects(main.hud.menu.hit_rect(&"back")), false, "Launch and Back do not overlap")
	check(main.hud.menu.scrap_belt_revealed, false, "Scrap Belt tag hidden before the first clear")
	# Back returns to the fighter screen and keeps the choice.
	tap(0, main.hud.menu.hit_rect(&"back").get_center())
	check(main.screen, Main.Screen.FIGHTER, "Back on MAP returns to the fighter screen")
	check(main.fighter_index, 1, "choice kept on Back")
	main._choose()
	# Launch double tap: one run, one screen change.
	var launch: Vector2 = main.hud.menu.hit_rect(&"launch").get_center()
	touch(0, launch, true)
	check(main.screen, Main.Screen.LAUNCH, "Launch changes screen on the first tap")
	var enc: Encounter = main.encounter
	check(enc != null and enc.fighter == SWEEPER, true, "launch creates the chosen Sweeper run")
	check(enc.ticks, 0, "clock 0:00 while dropping")
	touch(0, launch, false)
	touch(0, launch, true)
	check(main.screen, Main.Screen.LAUNCH, "second Launch tap does nothing")
	check(main.encounter, enc, "still one run")
	touch(0, launch, false)
	tick_main(main, 60)
	check(main.encounter.ticks, 0, "encounter clock stays 0:00 during LAUNCH")
	check(main.state_ticks, 60, "LAUNCH runs its own drop timer")
	# A thumb lands during the drop and stays down.
	touch(5, Vector2(100, 600), true)
	drag_event(5, Vector2(85, 600), Vector2(-15, 0))
	tick_main(main, 60)
	check(main.screen, Main.Screen.PLAYING, "drop ends after 2.0 s (120 ticks)")
	check(main.encounter.ticks, 0, "encounter clock starts at 0:00")
	check(main.encounter.ship, Vector2(180, 520), "drag before 0:00 is discarded: no jump")
	check(main._finger, 5, "thumb landed during drop owns steering")
	drag_event(5, Vector2(70, 600), Vector2(-15, 0))
	tick_main(main, 1)
	check(main.encounter.ticks, 1, "W1 starts on the first flight tick")
	check(main.encounter.ship, Vector2(165, 520), "the same thumb steers from 0:00 without lifting")
	touch(5, Vector2(70, 600), false)
	main.free()


func test_finger_left_on_launch_button_never_steers() -> void:
	var main: Node = await start_main()
	main._select_fighter(0)
	main._choose()
	await process_frame
	var launch: Vector2 = main.hud.menu.hit_rect(&"launch").get_center()
	touch(3, launch, true)  # finger stays down after the tap
	check(main.screen, Main.Screen.LAUNCH, "finger on Launch starts the run")
	tick_main(main, 120)
	check(main.screen, Main.Screen.PLAYING, "launch drop finished")
	check(main._finger, Main.NO_FINGER, "finger that pressed Launch never owns steering")
	drag_event(3, launch + Vector2(-25, 0), Vector2(-25, 0))
	tick_main(main, 1)
	check(main.encounter.ticks, 1, "W1 ticks")
	check(main.encounter.ship, Vector2(180, 520), "the finger left on Launch never steers")
	touch(3, launch + Vector2(-25, 0), false)
	touch(4, Vector2(100, 600), true)
	drag_event(4, Vector2(110, 600), Vector2(10, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(190, 520), "a new touch steers")
	main.free()


func test_pause_only_in_pausable_states_and_freezes_launch() -> void:
	var main: Node = await start_main()
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.paused, false, "no pause on the fighter screen")
	main._choose()
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(main.paused, false, "no pause on the map")
	main._launch()
	tick_main(main, 40)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(main.paused, true, "Pause notification freezes LAUNCH")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.paused, true, "calling pause twice or twice together stays one pause")
	var held: int = main.state_ticks
	tick_main(main, 50)
	check(main.state_ticks, held, "launch timer frozen while paused")
	await process_frame
	check(main.hud.resume_button.visible, true, "Resume shown for paused LAUNCH")
	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(1, resume, true)
	check(main.paused, true, "Resume waits for the finger to lift")
	touch(1, Vector2(10, 600), false)
	check(main.paused, true, "sliding off Resume does not resume")
	tick_main(main, 5)
	check(main.state_ticks, held, "still frozen after a missed Resume")
	touch(1, resume, true)
	touch(1, resume, false)
	check(main.paused, false, "Resume touch resumes LAUNCH")
	tick_main(main, 120 - held)
	check(main.screen, Main.Screen.PLAYING, "launch completes after resume")
	check(main.encounter.ticks, 0, "encounter clock starts at 0:00")
	main.free()


func test_pause_mid_warning_resumes_with_the_same_ticks_left() -> void:
	var main: Node = await start_flight()
	var guard := 0
	while main.encounter.stripes.is_empty() and main.encounter.outcome == Encounter.Outcome.RUNNING and guard < 5000:
		main._drag = PILOT.approach_drag(main.encounter, true)
		main.advance_tick()
		guard += 1
	check(main.encounter.stripes.size(), 1, "a battery warning is active")
	var stripe: Encounter.LaneStripe = main.encounter.stripes[0]
	check(stripe.harmful, true, "harmful battery warning")
	check(stripe.start_tick, 3240, "first W5 warning at 0:54")
	var warn_ticks: int = main.encounter.stage.stripe_warning_ticks
	for i in 20:
		main._drag = PILOT.approach_drag(main.encounter, true)
		main.advance_tick()
	check(main.encounter.ticks, 3260, "20 ticks into the warning")
	var ticks_before: int = main.encounter.ticks
	var left_before: int = warn_ticks - (ticks_before - stripe.start_tick)
	check(left_before, 40, "40 warning ticks left at pause")
	var pause_btn: Vector2 = main.hud.pause_rect().get_center()
	touch(1, pause_btn, true)
	check(main.paused, true, "Pause tapped mid-warning")
	touch(1, pause_btn, false)
	tick_main(main, 45)
	check(main.encounter.ticks, ticks_before, "warning clock frozen while paused")
	check(main.encounter.stripes.size(), 1, "stripe still shown")
	check(warn_ticks - (main.encounter.ticks - stripe.start_tick), left_before, "same ticks left while paused")
	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(1, resume, true)
	touch(1, resume, false)
	check(main.paused, false, "Resume lifted")
	var left_after_resume: int = warn_ticks - (main.encounter.ticks - stripe.start_tick)
	check(left_after_resume, 40, "resumes with the same 40 ticks left")
	var strike_at := -1
	for i in 40:
		main._drag = PILOT.approach_drag(main.encounter, true)
		main.advance_tick()
		for event in events_of(main.encounter.events, &"stripe_strike"):
			if int(event.lane) >= 0:
				strike_at = main.encounter.ticks
	check(strike_at, 3300, "strike starts 40 ticks after resume")
	check(main.encounter.hull, 3, "pilot stepped out of the lane after resume")
	for i in 15:
		main._drag = PILOT.approach_drag(main.encounter, true)
		main.advance_tick()
	check(main.encounter.stripes.size(), 0, "warning and strike finished")
	check(main.encounter.hull, 3, "still no hull lost")
	main.free()


func test_clear_victory_pause_reveal_map_and_latch_launch() -> void:
	var main: Node = await start_main()
	main._debug_fighter = 0
	main._debug_rank = 3
	main._debug_key(KEY_F3)
	await process_frame
	check(main.screen, Main.Screen.PLAYING, "boss shortcut starts in flight")
	run_scripted_stage(main)
	check(main.screen, Main.Screen.VICTORY, "drive broken enters the VICTORY convoy sequence")
	check(main.encounter.outcome, Encounter.Outcome.WON, "outcome is WON")
	check(main.scrap_belt_revealed, false, "Scrap Belt not revealed before CLEAR")
	check(main.encounter.friendly_shots.size() + main.encounter.enemy_shots.size() + main.encounter.stripes.size(), 0, "win removes every shot")
	var won_enc: Encounter = main.encounter
	tick_main(main, 120)
	check(main.state_ticks, 120, "convoy animation runs")
	check(main.hud.pause_button.visible, true, "Pause is available during VICTORY")
	var pause_btn: Vector2 = main.hud.pause_rect().get_center()
	tap(0, pause_btn)
	check(main.paused, true, "Pause tap works during the victory sequence")
	tick_main(main, 100)
	check(main.state_ticks, 120, "convoy animation frozen while paused")
	check(main.screen, Main.Screen.VICTORY, "still in VICTORY while paused")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(main.paused, true, "second pause is harmless")
	main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(main.paused, true, "resuming the app never clears pause")
	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(0, resume, true)
	touch(0, resume, false)
	check(main.paused, false, "Resume continues the convoy sequence")
	tick_main(main, 300)
	check(main.screen, Main.Screen.CLEAR, "convoy sequence reaches CLEAR after 7 s (420 ticks)")
	check(main.state_ticks, 0, "CLEAR starts fresh")
	check(main.scrap_belt_revealed, true, "entering CLEAR reveals Scrap Belt")
	check(main.encounter, won_enc, "CLEAR keeps the won encounter")
	await process_frame
	check(main.hud.status.visible, false, "run HUD hidden on CLEAR")
	check(main.hud.pause_button.visible, false, "Pause hidden on CLEAR")
	var replay_rect: Rect2 = main.hud.menu.hit_rect(&"replay")
	var map_rect: Rect2 = main.hud.menu.hit_rect(&"map")
	check(replay_rect.size.x >= 48 and replay_rect.size.y >= 48, true, "Replay >= 48 dp")
	check(map_rect.size.x >= 48 and map_rect.size.y >= 48, true, "Map >= 48 dp")
	# Map from CLEAR; a second tap at the same pixel on MAP must do nothing.
	var map_btn: Vector2 = map_rect.get_center()
	touch(1, map_btn, true)
	check(main.screen, Main.Screen.MAP, "Map changes screen on the first tap")
	check(main.encounter, null, "MAP drops the encounter")
	touch(1, map_btn, false)
	touch(1, map_btn, true)
	touch(1, map_btn, false)
	check(main.screen, Main.Screen.MAP, "double tap on Map stays on MAP")
	check(main.scrap_belt_revealed, true, "reveal stays on MAP")
	check(main.hud.menu.scrap_belt_revealed, true, "MAP shows the Scrap Belt tag")
	# Scrap Belt tag is not a button.
	var tag_pt: Vector2 = main.hud.menu.scrap_tag_rect().get_center()
	check(main.hud.button_at(tag_pt), &"", "Scrap Belt tag has no action")
	tap(2, tag_pt)
	check(main.screen, Main.Screen.MAP, "tapping Scrap Belt launches nothing")
	check(main.encounter, null, "still no run")
	# Back to FIGHTER, change fighter, Launch from the map.
	tap(2, main.hud.menu.hit_rect(&"back").get_center())
	check(main.screen, Main.Screen.FIGHTER, "Back on MAP returns to FIGHTER")
	check(main.fighter_index, 0, "Latch still selected")
	tap(2, main.hud.menu.hit_rect(&"card_1").get_center())
	check(main.fighter_index, 1, "picked Sweeper")
	tap(2, main.hud.menu.hit_rect(&"card_0").get_center())
	check(main.fighter_index, 0, "picked Latch again")
	tap(2, main.hud.menu.hit_rect(&"choose").get_center())
	check(main.screen, Main.Screen.MAP, "Choose goes to MAP")
	check(main.hud.menu.scrap_belt_revealed, true, "Scrap Belt stays revealed on MAP")
	main._debug_rank = 1
	tap(2, main.hud.menu.hit_rect(&"launch").get_center())
	check(main.screen, Main.Screen.LAUNCH, "Launch Rail launches after a clear")
	check(main.encounter != null and main.encounter.fighter == LATCH, true, "Latch run created at rank 1")
	tick_main(main, 120)
	check(main.screen, Main.Screen.PLAYING, "launch drop finishes")
	check_fresh_run(main, LATCH, "launch after clear")
	check(main.scrap_belt_revealed, true, "reveal carries over in memory")
	main.free()


func test_replay_and_retry_reset_runs_and_double_taps_start_one() -> void:
	var main: Node = await start_main()
	main._debug_fighter = 1
	main._debug_rank = 3
	main._debug_key(KEY_F3)
	await process_frame
	run_scripted_stage(main)
	tick_main(main, 420)
	check(main.screen, Main.Screen.CLEAR, "reached CLEAR")
	var won: Encounter = main.encounter
	check(won.fighter, SWEEPER, "won with the Rail Sweeper")
	var replay: Vector2 = main.hud.menu.hit_rect(&"replay").get_center()
	touch(0, replay, true)  # tap Replay and keep the finger down
	check(main.screen, Main.Screen.PLAYING, "Replay starts W1 immediately")
	var first: Encounter = main.encounter
	check(first != won, true, "Replay creates a new encounter")
	check(main._finger, Main.NO_FINGER, "the Replay finger does not steer")
	check_fresh_run(main, SWEEPER, "replay")
	check(main.scrap_belt_revealed, true, "reveal stays in memory while replaying")
	# Second Replay tap (same pixel) while already flying: one run only.
	touch(1, replay, true)
	check(main.screen, Main.Screen.PLAYING, "second Replay tap changes no screen")
	check(main.encounter, first, "second Replay tap creates no second run")
	check(main.encounter.ticks, 0, "still the same fresh run")
	touch(1, replay, false)
	touch(0, replay, false)
	# Lose the replayed run by parking at x 180 (sweepers cover every lane there? use parked start).
	# Park at the starting position and ignore the touch: three sentry shots end the run.
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 4000:
		tick_main(main, 1)
		guard += 1
	check(main.screen, Main.Screen.LOST, "parked fresh run is lost")
	check(main.encounter.outcome, Encounter.Outcome.LOST, "outcome LOST")
	check(main.encounter.hull, 0, "all three hull points spent")
	check(main.arena.effects.size() > 0, true, "final hit stays on screen during the hold")
	var lost_enc: Encounter = main.encounter
	var retry: Vector2 = main.hud.menu.hit_rect(&"retry").get_center()
	tap(2, retry)
	check(main.screen, Main.Screen.LOST, "Retry is not live before the hold ends")
	tick_main(main, 47)
	tap(2, retry)
	check(main.screen, Main.Screen.LOST, "Retry still not live at 47 ticks")
	var frozen_tick: int = main.encounter.ticks
	tick_main(main, 1)
	check(main.state_ticks, 48, "hold is 48 ticks (0.8 s)")
	check(main.encounter.ticks, frozen_tick, "final hit frame held")
	check(main.hud.menu.lost_ready, true, "Retry and Map are live after the hold")
	touch(3, retry, true)
	check(main.screen, Main.Screen.PLAYING, "Retry starts W1 immediately")
	var second: Encounter = main.encounter
	check(second != lost_enc, true, "Retry creates a new encounter")
	check_fresh_run(main, SWEEPER, "retry")
	check(main.arena.effects.size(), 0, "final hit effect dropped on Retry")
	# The Retry finger never steers.
	drag_event(3, retry + Vector2(-20, 0), Vector2(-20, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(180, 520), "the Retry finger never steers")
	touch(3, retry, false)
	# Double tap Retry: lose again (parked), wait out the hold, tap twice fast.
	guard = 0
	while main.screen == Main.Screen.PLAYING and guard < 4000:
		tick_main(main, 1)
		guard += 1
	check(main.screen, Main.Screen.LOST, "second parked loss")
	check(main.encounter, second, "new encounter ran and lost")
	tick_main(main, 48)
	check(main.hud.menu.lost_ready, true, "buttons live")
	touch(4, retry, true)
	check(main.screen, Main.Screen.PLAYING, "first Retry tap starts a run")
	var third: Encounter = main.encounter
	check(third != second, true, "one new encounter for Retry")
	touch(5, retry, true)
	check(main.encounter, third, "second Retry tap starts no second run")
	check(main.encounter.ticks, 0, "still at 0:00")
	check(main._finger, 5, "second tap is just a fresh flight touch")
	touch(4, retry, false)
	touch(5, retry, false)
	main.free()


func test_fresh_start_forgets_choice_and_reveal() -> void:
	var main: Node = await start_main()
	main._debug_fighter = 1
	main._debug_rank = 3
	main._debug_key(KEY_F3)
	run_scripted_stage(main)
	tick_main(main, 420)
	check(main.screen, Main.Screen.CLEAR, "first session reached CLEAR")
	check(main.scrap_belt_revealed, true, "Scrap Belt revealed in this session")
	main.free()
	await process_frame
	var fresh: Node = await start_main()
	check(fresh.screen, Main.Screen.FIGHTER, "fresh app opens on the fighter screen")
	check(fresh.fighter_index, 0, "Latch is selected on a fresh start")
	check(fresh.scrap_belt_revealed, false, "Scrap Belt hidden on a fresh start")
	check(fresh.encounter, null, "no encounter on a fresh start")
	await process_frame
	check(fresh.hud.menu.scrap_belt_revealed, false, "menu shows no reveal on a fresh start")
	fresh.free()


func test_flow_choose_sweeper_both_cells_loss_retry_win_replay() -> void:
	# One continuous sitting in the real Main scene using touch events.
	var main: Node = await start_main()
	check(main.screen, Main.Screen.FIGHTER, "opens on the fighter screen")
	check(main.fighter_index, 0, "Latch preselected")
	check(main.scrap_belt_revealed, false, "Scrap Belt hidden")
	await process_frame
	# 1. Choose the Rail Sweeper with a real tap, then Choose.
	tap(0, main.hud.menu.hit_rect(&"card_1").get_center())
	check(main.fighter_index, 1, "Rail Sweeper chosen")
	tap(0, main.hud.menu.hit_rect(&"choose").get_center())
	check(main.screen, Main.Screen.MAP, "Choose goes to the map")
	# 2. Launch with a real tap and play the 2 s drop.
	var launch: Vector2 = main.hud.menu.hit_rect(&"launch").get_center()
	touch(0, launch, true)
	touch(0, launch, false)
	check(main.screen, Main.Screen.LAUNCH, "Launch goes to the drop")
	check(main.encounter != null and main.encounter.fighter == SWEEPER, true, "launch creates a Sweeper run")
	tick_main(main, 120)
	check(main.screen, Main.Screen.PLAYING, "drop ends in flight")
	check(main.encounter.ticks, 0, "W1 begins at 0:00")
	check(main._finger, Main.NO_FINGER, "the Launch finger never steers")
	# 3. Play the approach, collecting both cells with the scripted thumb.
	var collects: Array = []
	var hits := 0
	var guard := 0
	while main.screen == Main.Screen.PLAYING and main.encounter.ticks < 7200 and guard < 7500:
		main._drag = PILOT.approach_drag(main.encounter, false, true)
		main.advance_tick()
		guard += 1
		for event in main.encounter.events:
			if event.type == &"cell_collected":
				collects.append([main.encounter.ticks, int(event.rank)])
			elif event.type == &"hull_hit":
				hits += 1
	check(main.encounter.ticks, 7200, "reached 2:00")
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "Deadbolt's clamp phase begins")
	check(collects, [[1584, 2], [5106, 3]], "collected both cells: rank 2, then rank 3")
	check(main.encounter.rank, 3, "fought the boss at rank 3")
	check(hits, 0, "approach cleared without a hit")
	check(main.encounter.hull, 3, "full hull at the boss")
	await process_frame
	check(main.hud.gun_label.text, "GUN 3", "HUD shows GUN 3")
	# 4. Lose at the boss by parking at x 180 through the clamp stripes.
	var old_loss_enc: Encounter = main.encounter
	main._drag = Vector2(180.0 - main.encounter.ship.x, 520.0 - main.encounter.ship.y)
	main.advance_tick()
	guard = 0
	while main.screen == Main.Screen.PLAYING and guard < 900:
		main._drag = Vector2.ZERO
		main.advance_tick()
		guard += 1
	check(main.screen, Main.Screen.LOST, "parked ship loses to Deadbolt's clamps")
	check(main.encounter, old_loss_enc, "LOST keeps the final frame")
	check(main.encounter.outcome, Encounter.Outcome.LOST, "outcome LOST")
	check(main.encounter.hull, 0, "third hit spent the hull")
	check(main.encounter.rank, 3, "hits never lower the gun rank")
	check(main.arena.effects.size() > 0, true, "final hit frozen on screen during the hold")
	var lost_tick: int = main.encounter.ticks
	var retry: Vector2 = main.hud.menu.hit_rect(&"retry").get_center()
	tap(1, retry)
	check(main.screen, Main.Screen.LOST, "Retry not live during the hold")
	tick_main(main, 47)
	tap(1, retry)
	check(main.screen, Main.Screen.LOST, "Retry not live at 47 ticks")
	tick_main(main, 1)
	check(main.encounter.ticks, lost_tick, "final hit frame held through the hold")
	check(main.hud.menu.lost_ready, true, "Retry and Map live after 48 ticks")
	# 5. Retry with a real tap: fresh Sweeper run, no leftovers, Retry finger inert.
	touch(2, retry, true)
	check(main.screen, Main.Screen.PLAYING, "Retry starts W1 immediately")
	var retried: Encounter = main.encounter
	check(retried != old_loss_enc, true, "Retry creates a new encounter")
	check_fresh_run(main, SWEEPER, "retry after rank 3 loss at the boss")
	check(main.arena.effects.size(), 0, "no leftover hit effect")
	drag_event(2, retry + Vector2(-20, 0), Vector2(-20, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(180, 520), "the Retry finger never steers")
	touch(2, retry, false)
	check(main.encounter.ticks, 1, "retried run ticked once")
	# 6. Win the retried run: both cells again, then Deadbolt's drive.
	var win_info: Dictionary = run_scripted_stage(main, true)
	check(win_info.collects, [[1584, 2], [5106, 3]], "retried run collects both cells again")
	check(win_info.hull_hits, 0, "retried run takes no hits")
	check(main.screen, Main.Screen.VICTORY, "winning enters the convoy sequence")
	check(main.encounter.outcome, Encounter.Outcome.WON, "the retried Sweeper run wins")
	check(main.encounter.fighter, SWEEPER, "still the Rail Sweeper")
	check(main.encounter.rank, 3, "won with both upgrades")
	check(main._boss_volleys, 66, "3 right, 40 left and 23 drive volleys counted once at rank 3")
	check(main._paired_volleys, 66, "both forward banks landed in each centered volley")
	check(main.encounter.friendly_shots.size() + main.encounter.enemy_shots.size() + main.encounter.stripes.size(), 0, "all shots removed on the win")
	tick_main(main, 420)
	check(main.screen, Main.Screen.CLEAR, "convoy sequence ends on CLEAR")
	check(main.scrap_belt_revealed, true, "Scrap Belt revealed after the clear")
	await process_frame
	check(main.hud.menu.scrap_belt_revealed, true, "CLEAR draws the Scrap Belt reveal")
	# 7. Replay with a real tap: fresh Sweeper run, reveal stays in memory.
	var replay: Vector2 = main.hud.menu.hit_rect(&"replay").get_center()
	touch(3, replay, true)
	touch(3, replay, false)
	check(main.screen, Main.Screen.PLAYING, "Replay starts W1 immediately")
	var replayed: Encounter = main.encounter
	check(replayed != retried, true, "Replay creates a new encounter")
	check(main._boss_volleys + main._paired_volleys, 0, "Replay clears debug aim statistics")
	check(replayed.fighter, SWEEPER, "Replay keeps the Rail Sweeper")
	check_fresh_run(main, SWEEPER, "replay after clear")
	check(main.scrap_belt_revealed, true, "reveal stays in memory after Replay")
	main.free()


func test_menu_buttons_fit_short_and_tall_viewports() -> void:
	var sizes: Array[Vector2i] = [Vector2i(720, 1280), Vector2i(1080, 2400)]
	var main: Node = await start_main()
	for screen in sizes:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for action: StringName in [&"choose", &"card_0", &"card_1"]:
			var r: Rect2 = main.hud.menu.hit_rect(action)
			check(r.size.x >= 48 and r.size.y >= 48, true, "fighter %s >= 48 dp on %s" % [action, screen])
			check(Rect2(Vector2.ZERO, view.size).encloses(r), true, "fighter %s on screen %s" % [action, screen])
		check(main.hud.menu.hit_rect(&"choose").intersects(main.hud.menu.hit_rect(&"card_0")), false, "Choose clear of card on %s" % screen)
	main.free()
	main = await start_main()
	main._choose()
	for screen in sizes:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for action: StringName in [&"launch", &"back"]:
			var r: Rect2 = main.hud.menu.hit_rect(action)
			check(r.size.x >= 48 and r.size.y >= 48, true, "map %s >= 48 dp on %s" % [action, screen])
			check(Rect2(Vector2.ZERO, view.size).encloses(r), true, "map %s on screen %s" % [action, screen])
		check(main.hud.menu.hit_rect(&"launch").intersects(main.hud.menu.hit_rect(&"back")), false, "Launch clear of Back on %s" % screen)
	main.free()
	# LOST: parked ship under the boss takes three clamp strikes.
	main = await start_main()
	main._debug_key(KEY_F3)
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 700:
		main.advance_tick()
		guard += 1
	check(main.screen, Main.Screen.LOST, "parked boss-debug ship loses to clamp stripes")
	tick_main(main, 48)
	for screen in sizes:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for action: StringName in [&"retry", &"map"]:
			var r: Rect2 = main.hud.menu.hit_rect(action)
			check(r.size.x >= 48 and r.size.y >= 48, true, "lost %s >= 48 dp on %s" % [action, screen])
			check(Rect2(Vector2.ZERO, view.size).encloses(r), true, "lost %s on screen %s" % [action, screen])
	main.free()
	# CLEAR
	main = await start_main()
	main._debug_fighter = 0
	main._debug_rank = 3
	main._debug_key(KEY_F3)
	run_scripted_stage(main)
	tick_main(main, 420)
	check(main.screen, Main.Screen.CLEAR, "reached CLEAR for its button layout")
	for screen in sizes:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for action: StringName in [&"replay", &"map"]:
			var r: Rect2 = main.hud.menu.hit_rect(action)
			check(r.size.x >= 48 and r.size.y >= 48, true, "clear %s >= 48 dp on %s" % [action, screen])
			check(Rect2(Vector2.ZERO, view.size).encloses(r), true, "clear %s on screen %s" % [action, screen])
	main.free()


func test_back_notification_paths() -> void:
	var main: Node = await start_main()
	main._choose()
	check(main.screen, Main.Screen.MAP, "on MAP")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.screen, Main.Screen.FIGHTER, "Back on MAP returns to FIGHTER")
	main._choose()
	main._launch()
	tick_main(main, 30)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.screen, Main.Screen.LAUNCH, "Back on LAUNCH keeps the screen")
	check(main.paused, true, "Back pauses LAUNCH")
	main.free()
	# LOST -> MAP via Back, even during the hold.
	main = await start_main()
	main._debug_key(KEY_F3)
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 700:
		main.advance_tick()
		guard += 1
	check(main.screen, Main.Screen.LOST, "boss park loss")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.screen, Main.Screen.MAP, "Back on LOST goes to MAP")
	main.free()
	# VICTORY -> Back pauses; CLEAR -> Back goes to MAP.
	main = await start_main()
	main._debug_fighter = 0
	main._debug_rank = 3
	main._debug_key(KEY_F3)
	run_scripted_stage(main)
	check(main.screen, Main.Screen.VICTORY, "reached VICTORY")
	tick_main(main, 50)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.paused, true, "Back pauses VICTORY")
	check(main.state_ticks, 50, "victory timer frozen by Back pause")
	tick_main(main, 20)
	check(main.state_ticks, 50, "still frozen while paused")
	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(0, resume, true)
	touch(0, resume, false)
	check(main.paused, false, "resumed after Back pause")
	tick_main(main, 370)
	check(main.screen, Main.Screen.CLEAR, "victory finished after resume")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.screen, Main.Screen.MAP, "Back on CLEAR goes to MAP")
	check(main.scrap_belt_revealed, true, "reveal kept after Back to MAP")
	main.free()


func test_two_enemy_shots_on_one_tick_cost_one_hull_point() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.spawns = [
		{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 460.0, "flashes": PackedInt32Array([10])},
		{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 460.0, "flashes": PackedInt32Array([10])},
	]
	var encounter := Encounter.new(stage, LATCH)
	var hit_tick := -1
	var hits := 0
	for i in 70:
		encounter.step(Vector2.ZERO)
		for event in events_of(encounter.events, &"hull_hit"):
			hit_tick = encounter.ticks
			hits += 1
	check(hits, 1, "two shots landing on one tick give one hull_hit event")
	check(hit_tick, 58, "both shots arrive together at tick 58")
	check(encounter.hull, 2, "only one hull point is lost")
	check(encounter.enemy_shots.size(), 0, "both hitting shots are removed")
