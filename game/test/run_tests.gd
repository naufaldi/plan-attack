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


func test_main_steps_once_per_physics_tick() -> void:
	check(Engine.physics_ticks_per_second, 60, "ticks a second")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var before: int = main.encounter.ticks
	for i in 60:
		await physics_frame
	check(main.encounter.ticks - before, 60, "one second of play")
	main.free()


func test_every_phone_gets_the_same_arena() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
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
	main.fighter_index = 1
	main.start_opening()
	await process_frame
	check(main.encounter.fighter, SWEEPER, "opening uses the fighter picked by the debug switch")
	check(main.opening_mode, true, "opening practice active")
	# First drag at tick 1 moves to x 170 and is logged.
	touch(0, Vector2(100, 600), true)
	drag_event(0, Vector2(90, 600), Vector2(-10, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(170, 520), "first drag steers")
	check(main._opening_first_drag_logged, true, "first drag was logged")
	tick_main(main, 2039)
	check(main.encounter.ticks, 2040, "stops at 0:34")
	check(main.opening_done, true, "opening end hold started")
	check(main.encounter.outcome, Encounter.Outcome.RUNNING, "opening cannot be lost")
	check(main.encounter.hull, 1, "only the two opening shots land by 0:34")
	check(main.paused, false, "opening end is not pause")
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(main.paused, false, "losing focus after the end does not pause the hold")
	tick_main(main, 30)
	check(main.encounter.ticks, 2040, "encounter stays frozen during the hold")
	check(main.opening_hold, 30, "hold advanced 30 ticks")
	var retry: Vector2 = main.opening_retry_rect().get_center()
	var old_encounter: Encounter = main.encounter
	touch(1, retry, true)
	touch(1, retry, false)
	check(main.encounter, old_encounter, "Retry is not live before the hold ends")
	tick_main(main, 18)
	check(main.opening_hold, 48, "hold lasts as long as LOST (0.8 s)")
	touch(2, retry, true)
	var fresh: Encounter = main.encounter
	check(fresh != old_encounter, true, "Retry creates a new encounter on the tap")
	check(fresh.fighter, SWEEPER, "Retry keeps the chosen fighter")
	check(fresh.ticks, 0, "new run starts at 0:00")
	check(fresh.hull, 3, "hull restored")
	check(fresh.rank, 1, "rank restored to 1")
	check(fresh.enemies.size(), 2, "only W1's tick-0 scouts exist at 0:00")
	check(main.arena.effects.size(), 0, "no carry-over effects")
	check(main.paused, false, "not paused")
	# The finger that tapped Retry stays down and drags: it must never steer.
	drag_event(2, retry + Vector2(-40, 0), Vector2(-40, 0))
	tick_main(main, 1)
	check(main.encounter.ticks, 1, "new run ticks")
	check(main.encounter.ship, Vector2(180, 520), "the Retry finger never steers")
	check(main.encounter.enemy_shots.size(), 0, "no leftover enemy shots")
	check(main.encounter.cells.size(), 0, "no leftover cells")
	check(main.encounter.stripes.size(), 0, "no leftover stripes")
	var pending_skiffs := 0
	var next_tick: int = 999999
	for idx in range(main.encounter.next_spawn, main.encounter._spawn_queue.size()):
		var entry: Dictionary = main.encounter._spawn_queue[idx]
		next_tick = mini(next_tick, int(entry.tick))
		if entry.kind == &"skiff":
			pending_skiffs += 1
	check(pending_skiffs, 2, "both skiffs (W3 and W7) are due again")
	check(next_tick, 150, "next spawn is W1's sentry at 0:02.5")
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
	check(main.opening_done, true, "opening ended")
	tick_main(main, 200)
	check(main.encounter.ticks, 2040, "no more ticks after 0:34")
	check(main.opening_hold, 48, "hold caps at LOST hold length")
	main.free()


func test_map_sketch_toggle_hides_hud_and_turns_off() -> void:
	var main: Node = await start_main()
	main._debug_key(KEY_F5)
	main._process(0.0)
	check(main.sketch_mode, true, "debug map sketch on")
	check(main.hud.visible, false, "HUD hidden for the still sketch")
	main._debug_key(KEY_F5)
	main._process(0.0)
	check(main.sketch_mode, false, "debug map sketch off")
	check(main.hud.visible, true, "HUD visible again")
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


func test_pause_mid_warning_resumes_with_the_same_ticks_left() -> void:
	var main: Node = await start_main()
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
	var strike_at := -1
	var left_after_resume: int = warn_ticks - (main.encounter.ticks - stripe.start_tick)
	check(left_after_resume, 40, "resumes with the same 40 ticks left")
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
	main._debug_rank = 2
	main._debug_key(KEY_F3)
	check(main._debug_at_boss, true, "debug boss shortcut active")
	check(main.encounter.rank, 2, "boss starts at the debug rank")
	check(main.encounter.fighter, LATCH, "boss uses the debug fighter")
	tick_main(main, 1)
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "boss run reaches CLAMPS on tick 1")
	check(main.encounter.enemies.size(), 0, "no approach waves in the boss shortcut")
	main._debug_key(KEY_F2)
	tick_main(main, 1)
	check(main.encounter.rank, 3, "F2 cycles to rank 3 and restarts the boss")
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "restarted boss still at CLAMPS")
	await process_frame
	check(main.hud.gun_label.text, "GUN 3", "HUD shows GUN 3")
	main._debug_key(KEY_F1)
	tick_main(main, 1)
	check(main.encounter.fighter, SWEEPER, "F1 switches fighter and keeps the boss shortcut")
	check(main.encounter.rank, 3, "rank kept")
	main.free()


# ---- touch, pause and HUD (step 2 behaviour kept) --------------------------

func start_main() -> Node:
	root.size = Vector2i(720, 1280)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.set_physics_process(false)
	await process_frame
	return main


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


func test_a_thumb_steers_and_regrips_without_a_jump() -> void:
	var main: Node = await start_main()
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
	var main: Node = await start_main()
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
	var main: Node = await start_main()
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
	var main: Node = await start_main()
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
	check(main.paused, true, "Back pauses")
	main.free()


func test_hud_gun_label_and_debug_fighter_switch() -> void:
	var main: Node = await start_main()
	await process_frame
	check(main.hud.gun_label.text, "GUN 1", "starts at GUN 1")
	check(main.encounter.fighter, LATCH, "Latch first")
	main._debug_key(KEY_F2)
	tick_main(main, 1)
	await process_frame
	check(main.encounter.rank, 2, "debug rank switch restarts at rank 2")
	check(main.hud.gun_label.text, "GUN 2", "GUN label follows the rank")
	main._debug_key(KEY_F2)
	tick_main(main, 1)
	await process_frame
	check(main.hud.gun_label.text, "GUN 3", "GUN 3 label")
	main._debug_key(KEY_F1)
	await process_frame
	check(main.encounter.fighter, SWEEPER, "debug fighter switch selects the Rail Sweeper")
	check(main.encounter.rank, 3, "debug rank stays until changed")
	main.free()


func test_the_hud_is_reachable_and_clear_of_deadbolt() -> void:
	var main: Node = await start_main()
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
	var main: Node = await start_main()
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
	var main: Node = await start_main()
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
