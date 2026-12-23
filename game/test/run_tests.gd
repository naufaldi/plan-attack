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
const FIELD_LOG = preload("res://field_log.gd")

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


func test_solid_hull_hit_area_and_cosmetic_graze() -> void:
	# A sentry at (180, 460) flashes at tick 10 and locks straight down.
	# Move sideways after the lock: strict under 15 + 5 = 20 hits; 20+ grazes.
	for side: float in [-1.0, 1.0]:
		for case: Array in [[12.0, 2], [17.0, 2], [19.0, 2], [20.0, 3], [24.0, 3]]:
			var stage := target_stage(&"sentry", Vector2(180, 460), 1000, {"flashes": PackedInt32Array([10])})
			var encounter := Encounter.new(stage, LATCH)
			step_until(encounter, 11)
			encounter.step(Vector2(side * case[0], 0))
			step_until(encounter, 100)
			check(encounter.hull, case[1], "hull with the shot %s off center" % (side * case[0]))
	# Direct stationary contacts around the shared solid capsule.
	var hit_points: Array[Vector2] = [Vector2(180, 520), Vector2(197, 497), Vector2(180, 487), Vector2(163, 520)]
	for at in hit_points:
		var enc := _stationary_sentry_shot(at)
		enc.step(Vector2.ZERO)
		check(enc.hull, 2, "solid hull hit at %s" % at)
		check(events_of(enc.events, &"hull_hit").size(), 1, "one hull_hit at %s" % at)
	var safe_points: Array[Vector2] = [Vector2(180, 486), Vector2(200, 520), Vector2(160, 520), Vector2(204, 520), Vector2(180, 548)]
	for at in safe_points:
		var enc := _stationary_sentry_shot(at)
		enc.step(Vector2.ZERO)
		check(enc.hull, 3, "cosmetic graze at %s stays safe" % at)
		check(events_of(enc.events, &"hull_hit").size(), 0, "no hull_hit at %s" % at)


func _stationary_sentry_shot(at: Vector2) -> Encounter:
	var enc := Encounter.new(bare_stage(), LATCH)
	var shot := Encounter.EnemyShot.new()
	shot.position = at
	shot.prev_position = at
	shot.velocity = Vector2.ZERO
	shot.radius = 5.0
	shot.kind = &"sentry"
	enc.enemy_shots.append(shot)
	return enc


func test_touching_an_enemy_body_costs_one_hull_per_continuous_ram() -> void:
	# Sentry body overlaps the core below the ship (y 540), away from the
	# upward friendly shot at y 510, so any damage is from the ram alone.
	var stage := target_stage(&"sentry", Vector2(180, 540), 1000)
	var encounter := Encounter.new(stage, LATCH)
	encounter.step(Vector2.ZERO)
	check(encounter.hull, 2, "first continuous ram costs one hull point")
	check(encounter.immune_ticks, 60, "the ram grants 60 ticks of immunity")
	check(encounter.enemies[0].health, 1000, "ramming never damages the enemy")
	check(encounter.enemies[0].destroyed, false, "ramming never destroys the enemy")
	check(encounter.enemies[0].in_body_contact, true, "body contact is tracked")
	var hit_events := events_of(encounter.events, &"hull_hit")
	check(hit_events.size(), 1, "one hull_hit for the ram")
	if hit_events.size() == 1:
		check(hit_events[0].cause, &"body", "ram uses the body cause")
		check(hit_events[0].at, Vector2(180, 522), "causal spark sits at the body contact point")
		check(int(hit_events[0].enemy_id), encounter.enemies[0].id, "hull_hit names the colliding enemy")
	var hits := 1
	for i in 120:
		encounter.step(Vector2.ZERO)
		hits += events_of(encounter.events, &"hull_hit").size()
	check(hits, 1, "one continuous contact never hurts again, even after immunity ends")
	check(encounter.hull, 2, "hull stays at two through the continuous contact")
	check(encounter.enemies[0].health, 1000, "the enemy remains intact and alive")
	# Separate, wait out immunity, then touch again: a fresh ram hurts again.
	encounter.step(Vector2(120, 0))
	check(encounter.enemies[0].in_body_contact, false, "separation clears the contact flag")
	encounter.step(Vector2.ZERO)
	encounter.step(Vector2(-120, 0))
	check(encounter.hull, 1, "a fresh ram outside immunity costs another hull point")
	check(events_of(encounter.events, &"hull_hit").size(), 1, "returning overlap emits a new hull_hit")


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
	check(ended, 175, "lost on the tick the third shot reaches the solid nose")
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
		for mode in [0, 1]:
			var label: String = "%s mode %d" % [fighter.id, mode]
			var encounter := Encounter.new(null, fighter, mode)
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
			check(pair_ids.size(), 2, label + " W4 first pair enters at tick 1800")
			check(destroyed_at.size(), 2, label + " destroys both scouts of W4's first pair")
			for id: int in pair_ids:
				check(destroyed_at.has(id) and int(destroyed_at[id]) < 2040, true,
					"%s destroys W4 scout before 0:34 (tick %s)" % [label, destroyed_at.get(id)])
				check(diagonal_hits.get(id, 0), 3, label + " side shots alone land three 1-damage hits")
			check(encounter.outcome, Encounter.Outcome.RUNNING, label + " run still running at 0:34")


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
		[0, &"scout", &"cross_left", 20.0, &""], [0, &"scout", &"cross_right", 340.0, &""],
		[150, &"sentry", &"hover", 230.0, &""], [210, &"scout", &"cross_right", 340.0, &""], [300, &"scout", &"cross_left", 20.0, &""],
		[570, &"sentry", &"hover", 130.0, &""], [750, &"scout", &"drop", 80.0, &""], [798, &"scout", &"drop", 110.0, &""], [846, &"scout", &"drop", 80.0, &""],
		[1200, &"skiff", &"skiff_cross", -24.0, &""],
		[1800, &"scout", &"drop", 95.0, &""], [1800, &"scout", &"drop", 265.0, &""],
		[1980, &"scout", &"drop", 95.0, &""], [1980, &"scout", &"drop", 265.0, &""],
		[2280, &"sentry", &"hover", 180.0, &"twin_sentry"],
		[2490, &"scout", &"drop", 95.0, &"weaver"], [2490, &"scout", &"drop", 265.0, &"weaver"],
		[2730, &"scout", &"drop", 95.0, &"weaver"], [2730, &"scout", &"drop", 265.0, &"weaver"],
		[3120, &"battery", &"hover", 300.0, &""], [3330, &"scout", &"drop", 110.0, &"bulwark"],
		[3420, &"scout", &"cross_right", 340.0, &""], [3570, &"scout", &"drop", 120.0, &""], [3660, &"scout", &"drop", 95.0, &"weaver"],
		[3900, &"battery", &"hover", 60.0, &""], [3900, &"battery", &"hover", 300.0, &"carriage_battery"],
		[3990, &"scout", &"drop", 180.0, &""], [4110, &"scout", &"cross_left", 20.0, &""],
		[4230, &"scout", &"drop", 160.0, &"weaver"], [4320, &"scout", &"cross_right", 340.0, &""],
		[4440, &"scout", &"drop", 200.0, &"weaver"], [4560, &"scout", &"cross_left", 20.0, &""],
		[4800, &"sentry", &"hover", 120.0, &"twin_sentry"], [4860, &"skiff", &"skiff_down", 300.0, &"escort"],
		[5160, &"scout", &"drop", 90.0, &"bulwark"], [5340, &"scout", &"cross_right", 340.0, &""],
		[5460, &"scout", &"drop", 110.0, &"weaver"], [5580, &"scout", &"cross_left", 20.0, &""],
		[5880, &"battery", &"hover", 120.0, &"carriage_battery"], [5940, &"sentry", &"hover", 260.0, &"twin_sentry"],
		[5970, &"scout", &"cross_left", 20.0, &""], [6060, &"scout", &"cross_right", 340.0, &""],
		[6150, &"scout", &"drop", 180.0, &"bulwark"], [6240, &"scout", &"cross_left", 20.0, &""],
		[6300, &"scout", &"drop", 265.0, &"weaver"], [6360, &"scout", &"drop", 200.0, &"weaver"],
	]


func test_full_spawn_list_matches_trd_at_listed_ticks_in_both_fighters_and_ranks() -> void:
	var expected: Array = expected_full_spawn_list()
	check(expected.size(), 46, "T9 lists 46 entries")
	for fighter: Fighter in [LATCH, SWEEPER]:
		for mode in [0, 1]:
			for rank: int in [1, 3]:
				var encounter := Encounter.new(null, fighter, mode)
				encounter.rank = rank
				var actual: Array = []
				var variants: Dictionary = {}
				for event in encounter.events:
					if event.type == &"enemy_entered":
						actual.append([0, event.kind, event.move, event.x, event.variant])
						variants[event.variant] = int(variants.get(event.variant, 0)) + 1
				for i in 6600:
					encounter.step(Vector2.ZERO)
					encounter.hull = 3
					for event in encounter.events:
						if event.type == &"enemy_entered":
							actual.append([encounter.ticks, event.kind, event.move, event.x, event.variant])
							variants[event.variant] = int(variants.get(event.variant, 0)) + 1
				var label: String = "%s mode %d rank %d" % [fighter.id, mode, rank]
				check(actual.size(), 46, label + ": 46 entries before 1:50")
				check(actual, expected, label + ": entries at listed ticks")
				var kinds := {&"scout": 0, &"sentry": 0, &"battery": 0, &"skiff": 0}
				for item: Array in actual:
					kinds[item[1]] += 1
				check(kinds, {&"scout": 35, &"sentry": 5, &"battery": 4, &"skiff": 2}, label + ": 35/5/4/2 mix")
				check(variants, {&"": 27, &"weaver": 10, &"bulwark": 3, &"twin_sentry": 3, &"carriage_battery": 2, &"escort": 1},
					label + ": subtype counts")
				check(encounter.phase, Encounter.Phase.CALM, label + ": enters CALM at 1:50")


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
	check(strikes.size(), 2, "both local preview strikes stay harmless")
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


## Steps for `ticks` from the current state, applying drags keyed by the tick
## that starts, and records clamp hit offsets per volley plus the x each volley
## was fired from.
func _run_clamp_hits(encounter: Encounter, target: StringName, ticks: int,
		actions: Dictionary = {}) -> Dictionary:
	var hits: Dictionary = {}
	var fire_x: Dictionary = {}
	var warnings: Array = []
	for i in ticks:
		var drag: Vector2 = actions.get(encounter.ticks + 1, Vector2.ZERO)
		encounter.step(drag)
		for event in encounter.events:
			if event.type == &"volley_fired":
				fire_x[int(event.volley)] = encounter.ship.x
			elif event.type == &"stripe_warning" and bool(event.harmful):
				warnings.append([event.source, int(event.owner_id), float(event.center_x)])
			elif event.type == &"shot_hit" and event.target == target:
				var volley: int = int(event.volley)
				if not hits.has(volley):
					hits[volley] = []
				hits[volley].append(float(event.offset_x))
	return {"hits": hits, "fire_x": fire_x, "warnings": warnings}


func _had_volley_at(result: Dictionary, x: float, offsets: Array) -> bool:
	var hits: Dictionary = result.hits
	var fire_x: Dictionary = result.fire_x
	for volley in hits:
		if absf(float(fire_x.get(volley, -999.0)) - x) > 0.01:
			continue
		var got: Array = hits[volley]
		var all := true
		for offset in offsets:
			if not got.has(float(offset)):
				all = false
		if all:
			return true
	return false


func test_stripe_edge_escape_and_both_barrels_stay_on_target() -> void:
	# Left clamp at x 90. Its warning at tick 1 picks lane 60 (center 60,
	# hits ship centers strictly within 45). Escape to x 105 and keep firing.
	var left_stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	var e_left := Encounter.new(left_stage, SWEEPER)
	var res_left := _run_clamp_hits(e_left, &"clamp_left", 80, {2: Vector2(15, 0)})
	check(e_left.ship, Vector2(105, 520), "x 105 sits on the solid edge of lane 60")
	check(e_left.hull, 3, "x 105 escapes lane 60's strike (ticks 61..75)")
	check(e_left.clamp_health[0] < 160, true, "both Sweeper barrels still hit the left clamp from x 105")
	check(_had_volley_at(res_left, 105.0, [-12.0, 12.0]), true, "a volley fired at x 105 lands both barrels")
	# Next left turn at tick 391: x 105 gets lane 120 (center 120). Escape to 75.
	for i in 311:
		e_left.step(Vector2.ZERO)
	check(e_left.ticks, 391, "reached the next left clamp warning")
	check(e_left.stripes.size(), 1, "left clamp warns at tick 391")
	if e_left.stripes.size() == 1:
		check(e_left.stripes[0].center_x, 120.0, "x 105 gets lane 120")
	e_left.step(Vector2(-30, 0))  # x 75
	var res_left2 := _run_clamp_hits(e_left, &"clamp_left", 480 - e_left.ticks)
	check(e_left.ship, Vector2(75, 520), "x 75 sits on the solid edge of lane 120")
	check(e_left.hull, 3, "x 75 escapes lane 120's strike (ticks 451..465)")
	check(e_left.clamp_health[0] < 160, true, "left clamp remains damaged from x 75")
	check(_had_volley_at(res_left2, 75.0, [-12.0, 12.0]), true, "a volley fired at x 75 lands both barrels")

	# Right clamp mirror at x 270. Left warning lane 180 misses x 270.
	var right_stage: LaunchRail = PILOT.boss_stage(520.0, 1)
	var e_right := Encounter.new(right_stage, SWEEPER)
	for i in 195:
		e_right.step(Vector2.ZERO)
	check(e_right.ticks, 195, "reached the right clamp's first warning tick")
	check(e_right.hull, 3, "left clamp lane 180 misses x 270")
	e_right.step(Vector2.ZERO)  # tick 196: right clamp warning, lane 240
	check(e_right.stripes.size(), 1, "right clamp warns at tick 196")
	if e_right.stripes.size() == 1:
		check(e_right.stripes[0].owner_id, 1, "right clamp owns the stripe")
		check(e_right.stripes[0].center_x, 240.0, "x 270 gets lane 240")
	e_right.step(Vector2(15, 0))  # tick 197: x 285
	var res_right := _run_clamp_hits(e_right, &"clamp_right", 280 - e_right.ticks)
	check(e_right.ship, Vector2(285, 520), "x 285 sits on the solid edge of lane 240")
	check(e_right.hull, 3, "x 285 escapes lane 240's strike (ticks 256..270)")
	check(e_right.clamp_health[1] < 160, true, "both barrels hit the right clamp from x 285")
	check(_had_volley_at(res_right, 285.0, [-12.0, 12.0]), true, "a volley fired at x 285 lands both barrels")
	for i in 306:
		e_right.step(Vector2.ZERO)
	check(e_right.ticks, 586, "reached the next right clamp warning")
	check(e_right.stripes.size(), 1, "right clamp warns again at tick 586")
	if e_right.stripes.size() == 1:
		check(e_right.stripes[0].center_x, 300.0, "x 285 gets lane 300")
	e_right.step(Vector2(-30, 0))  # x 255
	var res_right2 := _run_clamp_hits(e_right, &"clamp_right", 675 - e_right.ticks)
	check(e_right.ship, Vector2(255, 520), "x 255 sits on the solid edge of lane 300")
	check(e_right.hull, 3, "x 255 escapes lane 300's strike (ticks 646..660)")
	check(_had_volley_at(res_right2, 255.0, [-12.0, 12.0]), true, "a volley fired at x 255 lands both barrels")

	# Both Sweeper Twin barrels stay on the 64-wide clamp at edge offsets
	# of 16 units (x 106 / 74 / 286 / 254). Use rank 3 for four barrels.
	var edge_cases: Array = [
		[0, Vector2(90, 520), &"clamp_left", 2, Vector2(16, 0), 106.0, 60.0],
		[0, Vector2(100, 520), &"clamp_left", 2, Vector2(-26, 0), 74.0, 120.0],
		[1, Vector2(270, 520), &"clamp_right", 197, Vector2(16, 0), 286.0, 240.0],
		[1, Vector2(280, 520), &"clamp_right", 197, Vector2(-26, 0), 254.0, 300.0],
	]
	for edge: Array in edge_cases:
		var stage: LaunchRail = PILOT.boss_stage(520.0, int(edge[0]))
		stage.start = edge[1]
		var enc := Encounter.new(stage, SWEEPER)
		enc.rank = 3
		var actions: Dictionary = {int(edge[3]): edge[4]}
		var res := _run_clamp_hits(enc, edge[2], 280, actions)
		var user: StringName = edge[2]
		var expected_stripe: float = float(edge[6])
		check(enc.ship, Vector2(float(edge[5]), 520), "edge case reaches x %s" % edge[5])
		check(enc.hull, 3, "edge offset x %s escapes the beam" % edge[5])
		check(enc.clamp_health[int(edge[0])] < 148, true, "all rank 3 barrels land on %s from x %s" % [user, edge[5]])
		check(_had_volley_at(res, float(edge[5]), [-15.0, -9.0, 9.0, 15.0]), true,
			"rank 3 volley at x %s lands all four barrels on the clamp" % edge[5])
		# Confirm the warning lane chosen for this edge really was the lane escaped.
		var expected_owner: int = int(edge[0])
		var saw_lane := false
		for warning in res.warnings:
			if int(warning[1]) == expected_owner and absf(float(warning[2]) - expected_stripe) < 0.01:
				saw_lane = true
		check(saw_lane, true, "edge offset x %s is outside its picked lane %s" % [edge[5], expected_stripe])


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
					var prev_at_150 := true
					var moved_on_spawn := true
					for shot in encounter.enemy_shots:
						xs.append(shot.position.x)
						nearest = minf(nearest, absf(shot.position.x - encounter.drive_gap_center))
						if absf(shot.prev_position.y - 150.0) > 0.001:
							prev_at_150 = false
						if absf(shot.position.y - 152.5) > 0.001:
							moved_on_spawn = false
					wall_min_gap.append(nearest)
					shot_count_per_wall.append(encounter.enemy_shots.size())
					check(prev_at_150, true, "wall shots remember their spawn row y 150 before sweeping")
					check(moved_on_spawn, true, "wall shots sweep from y 150 to 152.5 on their spawn tick")
					# Exclusion is 80/2 + 15 + 5 = 60 from the gap center.
					for x: float in xs:
						check(absf(x - encounter.drive_gap_center) >= 60.0, true, "wall shot outside gap exclusion 60")
					check(nearest >= 60.0, true, "nearest wall shot at least 60 units from gap center")
					var nearest_left := -999.0
					var nearest_right := 999.0
					for x: float in xs:
						if x <= encounter.drive_gap_center:
							nearest_left = maxf(nearest_left, x)
						else:
							nearest_right = minf(nearest_right, x)
					check(nearest_left > 0.0 and nearest_right < 360.0, true, "red pellets remain on both sides of every gap center")
					check(nearest_right - nearest_left - 40.0 >= 80.0, true,
						"natural gap keeps at least an 80-unit clear ship-center path")
				&"drive_parting":
					cycles[cycles.size() - 1]["parting"] = encounter.ticks
				&"drive_open":
					cycles[cycles.size() - 1]["open"] = encounter.ticks
				&"hull_hit":
					hull_hits += 1
		if encounter.phase == Encounter.Phase.DRIVE and not cycles.is_empty():
			check(encounter.drive_gap_center, float(cycles[cycles.size() - 1].gap), "gap center fixed inside a cycle")
	check(hull_hits, 0, "pilot crosses every wall through the natural pellet gap without a hit")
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
	# Fixture: after the boss starts, a sentry spawns at (240, 520), outside
	# the ship's solid hull, and flashes at tick 304. Its horizontal shot hits
	# the solid hull at x 200 on tick 351, the same tick volley 313 reaches the
	# open drive.
	stage.spawns = [{"tick": 200, "kind": &"sentry", "move": &"hover", "x": 240.0, "y": 520.0,
		"leave_tick": 2000, "flashes": PackedInt32Array([304])}]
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


func run_boss_script(fighter: Fighter, rank: int, side: int, one_barrel: bool, ship_y: float, mode: int = 0) -> Dictionary:
	var stage: LaunchRail = PILOT.boss_stage(ship_y, side)
	var encounter := Encounter.new(stage, fighter, mode)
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
	check(main.encounter.sector_index(), 3, "debug boss route starts in Clamp Head")
	check(main.encounter.gun_mode, 0, "debug boss defaults to mode 0")
	tick_main(main, 1)
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "boss run reaches CLAMPS on tick 1")
	check(main.encounter.sector_index(), 3, "debug boss route stays in Clamp Head")
	check(events_of(main.encounter.events, &"sector_entered").size(), 0, "debug boss route emits no route chime")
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
	main._debug_mode = 1
	main._debug_key(KEY_F3)
	check(main.encounter.gun_mode, 1, "debug --mode=alt reaches the encounter")
	check(main.encounter.sector_index(), 3, "alternate-mode boss shortcut starts in Clamp Head")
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
	check(collects, [[1416, 2], [5100, 3]], "collected both cells: rank 2, then rank 3")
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
	check(win_info.collects, [[1416, 2], [5100, 3]], "retried run collects both cells again")
	check(win_info.hull_hits, 0, "retried run takes no hits")
	check(main.screen, Main.Screen.VICTORY, "winning enters the convoy sequence")
	check(main.encounter.outcome, Encounter.Outcome.WON, "the retried Sweeper run wins")
	check(main.encounter.fighter, SWEEPER, "still the Rail Sweeper")
	check(main.encounter.rank, 3, "won with both upgrades")
	check(main._boss_volleys, 63, "all 63 boss volleys counted once at rank 3")
	check(main._paired_volleys, 63, "both forward banks landed in every boss volley")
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
	check(hit_tick, 53, "both shots reach the solid nose together at tick 53")
	check(encounter.hull, 2, "only one hull point is lost")
	check(encounter.enemy_shots.size(), 0, "both hitting shots are removed")


# ---- orbit-rich: sectors, gun modes and subtypes ---------------------------

func volley_shots(encounter: Encounter, volley_id: int) -> Array:
	var out: Array = []
	for shot in encounter.friendly_shots:
		if shot.volley == volley_id:
			out.append([shot.offset_x, shot.damage, shot.diagonal, shot.group])
	return out


func test_sector_index_and_route_chime_only_at_boundary_ticks() -> void:
	var stage := LaunchRail.new()
	check(stage.sector_ticks, PackedInt32Array([0, 1200, 3900, 6600]), "sector boundaries")
	check(stage.sector_names, PackedStringArray(["BERTH YARD", "CAPACITOR SPINE", "LOCKDOWN GATE", "CLAMP HEAD"]), "sector names")
	check(stage.sector_labels, PackedStringArray(["0:00", "0:20", "1:05", "1:50"]), "sector labels")
	stage.spawns = []
	var encounter := Encounter.new(stage, LATCH)
	check(encounter.sector_index(), 0, "sector 0 at tick 0")
	var boundaries: Array = []
	var clamps_tick := -1
	while encounter.ticks < 7200:
		encounter.step(Vector2.ZERO)
		for event in events_of(encounter.events, &"sector_entered"):
			boundaries.append([encounter.ticks, int(event.sector), event.name])
		if encounter.events.any(func(e: Dictionary) -> bool: return e.type == &"clamps_started"):
			clamps_tick = encounter.ticks
		match encounter.ticks:
			1199: check(encounter.sector_index(), 0, "still sector 0 at tick 1199")
			1200: check(encounter.sector_index(), 1, "sector 1 at tick 1200")
			3899: check(encounter.sector_index(), 1, "still sector 1 at tick 3899")
			3900: check(encounter.sector_index(), 2, "sector 2 at tick 3900")
			6599: check(encounter.sector_index(), 2, "still sector 2 at tick 6599")
			6600: check(encounter.sector_index(), 3, "sector 3 at tick 6600")
			7200: check(encounter.sector_index(), 3, "sector 3 at boss start 7200")
	check(boundaries, [[1200, 1, "CAPACITOR SPINE"], [3900, 2, "LOCKDOWN GATE"], [6600, 3, "CLAMP HEAD"]],
		"route chime events only on boundary ticks")
	check(clamps_tick, 7200, "boss clamps start at 2:00")
	for i in 10:
		encounter.step(Vector2.ZERO)
		check(events_of(encounter.events, &"sector_entered").size(), 0, "no repeated chime at tick %d" % encounter.ticks)
	# Debug boss route starts in Clamp Head at tick 0 with no route chime.
	var boss_stage := LaunchRail.new()
	boss_stage.spawns = []
	boss_stage.calm_tick = 0
	boss_stage.clamps_tick = 0
	boss_stage.calm_preview_offsets = PackedInt32Array()
	var boss := Encounter.new(boss_stage, LATCH)
	check(boss.sector_index(), 3, "debug boss route starts in sector 3")
	var boss_chimes := 0
	for i in 5:
		boss.step(Vector2.ZERO)
		boss_chimes += events_of(boss.events, &"sector_entered").size()
	check(boss.sector_index(), 3, "debug boss route stays in sector 3")
	check(boss.phase, Encounter.Phase.CLAMPS, "debug boss route enters CLAMPS")
	check(boss_chimes, 0, "debug boss route emits no route chime")


func test_fighter_mode_data_and_backward_compatible_shots() -> void:
	check(LATCH.mode_count(), 2, "Latch has two modes")
	check([LATCH.mode_title(0), LATCH.mode_title(1)], ["SPEAR", "SLUG"], "Latch mode titles")
	check([LATCH.mode_id(0), LATCH.mode_id(1)], [&"spear", &"slug"], "Latch mode ids")
	check([LATCH.forward_interval(0), LATCH.forward_interval(1)], [12, 18], "Latch forward intervals")
	check([LATCH.alternates_forward(0), LATCH.alternates_forward(1)], [false, false], "Latch modes do not alternate")
	check([SWEEPER.mode_title(0), SWEEPER.mode_title(1)], ["TWIN", "RAPID"], "Sweeper mode titles")
	check([SWEEPER.mode_id(0), SWEEPER.mode_id(1)], [&"twin", &"rapid"], "Sweeper mode ids")
	check([SWEEPER.forward_interval(0), SWEEPER.forward_interval(1)], [12, 6], "Sweeper forward intervals")
	check([SWEEPER.alternates_forward(0), SWEEPER.alternates_forward(1)], [false, true], "only Rapid alternates")
	for rank in [1, 2, 3]:
		check(Array(LATCH.forward_shots(rank)), Array(LATCH.forward_shots(rank, 0, 0)), "Latch rank %d mode 0 default" % rank)
		check(Array(SWEEPER.forward_shots(rank)), Array(SWEEPER.forward_shots(rank, 0, 1)), "Sweeper rank %d mode 0 ignores parity" % rank)
	check(Array(LATCH.forward_shots(1)), [Vector3(0, 2, 0)], "Latch Spear R1")
	check(Array(LATCH.forward_shots(3)), [Vector3(-4, 2, 0), Vector3(4, 2, 1)], "Latch Spear R3")
	check(Array(SWEEPER.forward_shots(1)), [Vector3(-12, 1, 0), Vector3(12, 1, 0)], "Sweeper Twin R1")
	check(Array(SWEEPER.forward_shots(3)), [Vector3(-15, 1, 0), Vector3(-9, 1, 0), Vector3(9, 1, 1), Vector3(15, 1, 1)], "Sweeper Twin R3")
	var latch_slug: Dictionary = {
		1: [Vector3(0, 3, 0)],
		2: [Vector3(0, 3, 0)],
		3: [Vector3(-5, 3, 0), Vector3(5, 3, 1)],
	}
	for rank in [1, 2, 3]:
		check(Array(LATCH.forward_shots(rank, 1)), latch_slug[rank], "Latch Slug R%d" % rank)
		check(Array(LATCH.forward_shots(rank, 1, 1)), latch_slug[rank], "Slug R%d ignores parity" % rank)
	for rank in [1, 2]:
		check(Array(SWEEPER.forward_shots(rank, 1, 0)), [Vector3(-10, 1, 0)], "Rapid R%d left volley" % rank)
		check(Array(SWEEPER.forward_shots(rank, 1, 1)), [Vector3(10, 1, 1)], "Rapid R%d right volley" % rank)
	check(Array(SWEEPER.forward_shots(3, 1, 0)), [Vector3(-14, 1, 0), Vector3(-8, 1, 0)], "Rapid R3 left bank")
	check(Array(SWEEPER.forward_shots(3, 1, 1)), [Vector3(8, 1, 1), Vector3(14, 1, 1)], "Rapid R3 right bank")
	check(Array(LATCH.forward_shots(1, 9)), Array(LATCH.forward_shots(1, 1)), "mode index clamps high")
	check(LATCH.forward_interval(-3), 12, "interval clamps low")
	check(Encounter.new(bare_stage(), LATCH).gun_mode, 0, "default gun mode 0")
	check(Encounter.new(bare_stage(), LATCH, 1).gun_mode, 1, "gun mode 1")
	check(Encounter.new(bare_stage(), LATCH, 5).gun_mode, 1, "gun mode clamps high")
	check(Encounter.new(bare_stage(), SWEEPER, -2).gun_mode, 0, "gun mode clamps low")
	var default_event := Encounter.new(bare_stage(), LATCH, 0)
	check(default_event.gun_mode, 0, "default encounter keeps mode 0")
	default_event.step(Vector2.ZERO)
	var fired0 := events_of(default_event.events, &"volley_fired")
	check([int(fired0[0].mode), fired0[0].style, bool(fired0[0].forward), bool(fired0[0].diagonal)],
		[0, &"spear", true, false], "default volley event carries mode 0 flags and style")
	var sweeper_event := Encounter.new(bare_stage(), SWEEPER, 0)
	sweeper_event.step(Vector2.ZERO)
	var fired_sw := events_of(sweeper_event.events, &"volley_fired")
	check([int(fired_sw[0].mode), fired_sw[0].style, Array(fired_sw[0].offsets)],
		[0, &"twin", [-12.0, 12.0]], "Twin volley event lists both offsets")


func test_all_four_modes_deal_equal_dps_at_each_rank() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for mode in [0, 1]:
			for rank in [1, 2, 3]:
				var stage := bare_stage()
				stage.hover_ticks = 0
				stage.battery_size = Vector2(64, 80)
				stage.battery_health = 100000
				stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 140.0, "warnings": PackedInt32Array()}]
				var encounter := Encounter.new(stage, fighter, mode)
				encounter.rank = rank
				var damage := 0
				# Hits on ticks 34..1833 are all shots fired on ticks 1..1800.
				for i in 1833:
					encounter.step(Vector2.ZERO)
					if encounter.ticks >= 34 and encounter.ticks <= 1833:
						for event in events_of(encounter.events, &"shot_hit"):
							if event.target == &"enemy":
								damage += int(event.damage)
				check(damage, 300 if rank < 3 else 600,
					"%s mode %d rank %d: 10 dps at R1-2, 20 dps at R3" % [fighter.id, mode, rank])


func test_diagonal_cycle_stays_12_ticks_with_independent_forward_cadence() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for rank in [2, 3]:
			var encounter := Encounter.new(bare_stage(), fighter, 1)
			encounter.rank = rank
			var forward_count := 0
			var diagonal_count := 0
			var forward_ticks: Array[int] = []
			var diagonal_ticks: Array[int] = []
			var both_ticks: Array[int] = []
			var parity := 0
			var expected_volley := 1
			for i in 120:
				encounter.step(Vector2.ZERO)
				var events := events_of(encounter.events, &"volley_fired")
				var forward_due: bool = (encounter.ticks - 1) % fighter.forward_interval(1) == 0
				var diagonal_due: bool = (encounter.ticks - 1) % 12 == 0
				check(events.size(), 1 if forward_due or diagonal_due else 0,
					"%s rank %d one volley event on tick %d" % [fighter.id, rank, encounter.ticks])
				if events.is_empty():
					continue
				var event: Dictionary = events[0]
				check(event.volley, expected_volley, "volley ids increase once per firing tick")
				expected_volley += 1
				check(event.mode, 1, "event records mode 1")
				check(event.style, fighter.mode_id(1), "event records style")
				check(event.rank, rank, "event records rank")
				check(bool(event.forward), forward_due, "forward flag on tick %d" % encounter.ticks)
				check(bool(event.diagonal), diagonal_due, "diagonal flag on tick %d" % encounter.ticks)
				var expected_offsets := PackedFloat32Array()
				if forward_due:
					forward_count += 1
					forward_ticks.append(encounter.ticks)
					var shots: PackedVector3Array = fighter.forward_shots(rank, 1, parity)
					for v in shots:
						expected_offsets.append(v.x)
					if parity == 0:
						if fighter == LATCH:
							check(Array(event.forward_offsets), [-5.0, 5.0] if rank == 3 else [0.0], "Slug forward offsets")
						else:
							check(Array(event.forward_offsets), [-14.0, -8.0] if rank == 3 else [-10.0], "Rapid left offsets")
					else:
						check(Array(event.forward_offsets), [8.0, 14.0] if rank == 3 else [10.0], "Rapid right offsets")
					if fighter == SWEEPER:
						parity = 1 - parity
					if diagonal_due:
						both_ticks.append(encounter.ticks)
				else:
					check(event.forward_offsets, PackedFloat32Array(), "no forward offsets on diagonal-only tick")
				if diagonal_due:
					diagonal_count += 1
					diagonal_ticks.append(encounter.ticks)
					check(Array(event.diagonal_offsets), [-20.0, 20.0], "diagonals start at x -20 and +20")
					expected_offsets.append_array(PackedFloat32Array([-20.0, 20.0]))
				else:
					check(event.diagonal_offsets, PackedFloat32Array(), "no diagonal offsets on forward-only tick")
				check(event.offsets, expected_offsets, "volley event lists every offset for its muzzles")
				check(int(event.count), expected_offsets.size(), "event count matches offsets")
			check(diagonal_ticks, [1, 13, 25, 37, 49, 61, 73, 85, 97, 109], "%s rank %d diagonals every 12 ticks" % [fighter.id, rank])
			check(diagonal_count, 10, "%s rank %d ten diagonal volleys in 120 ticks" % [fighter.id, rank])
			if fighter == LATCH:
				check(forward_ticks, [1, 19, 37, 55, 73, 91, 109], "Slug forward every 18 ticks")
				check(both_ticks, [1, 37, 73, 109], "Slug overlap ticks keep one volley")
			else:
				check(forward_ticks, [1, 7, 13, 19, 25, 31, 37, 43, 49, 55, 61, 67, 73, 79, 85, 91, 97, 103, 109, 115], "Rapid forward every 6 ticks")
				check(both_ticks, [1, 13, 25, 37, 49, 61, 73, 85, 97, 109], "Rapid overlap ticks keep one volley")
	# Actual shots created on overlap, diagonal-only and forward-only ticks.
	var slug := Encounter.new(bare_stage(), LATCH, 1)
	slug.rank = 2
	slug.step(Vector2.ZERO)
	check(volley_shots(slug, 1), [[0.0, 3, false, 0], [-20.0, 1, true, -1], [20.0, 1, true, -2]], "Slug R2 tick 1 creates forward plus diagonals")
	step_until(slug, 13)
	check(volley_shots(slug, 2), [[-20.0, 1, true, -1], [20.0, 1, true, -2]], "Slug tick 13 creates diagonals only")
	step_until(slug, 19)
	check(volley_shots(slug, 3), [[0.0, 3, false, 0]], "Slug tick 19 creates forward only")
	slug.rank = 3
	slug.friendly_shots.clear()
	slug.step(Vector2.ZERO)  # tick 20
	step_until(slug, 37)
	check(volley_shots(slug, 5), [[-5.0, 3, false, 0], [5.0, 3, false, 1], [-20.0, 1, true, -1], [20.0, 1, true, -2]],
		"Slug R3 overlap tick creates two barrels plus diagonals")
	var rapid := Encounter.new(bare_stage(), SWEEPER, 1)
	rapid.rank = 3
	rapid.step(Vector2.ZERO)
	check(volley_shots(rapid, 1), [[-14.0, 1, false, 0], [-8.0, 1, false, 0], [-20.0, 1, true, -1], [20.0, 1, true, -2]],
		"Rapid R3 tick 1 fires left bank plus diagonals")
	step_until(rapid, 7)
	check(volley_shots(rapid, 2), [[8.0, 1, false, 1], [14.0, 1, false, 1]], "Rapid R3 tick 7 fires right bank only")
	step_until(rapid, 13)
	check(volley_shots(rapid, 3), [[-14.0, 1, false, 0], [-8.0, 1, false, 0], [-20.0, 1, true, -1], [20.0, 1, true, -2]],
		"Rapid R3 tick 13 fires left bank plus diagonals")


func test_rapid_parity_survives_cell_pickup_and_resets_on_new_encounter() -> void:
	var stage := bare_stage()
	stage.start = Vector2(100, 520)
	stage.hover_ticks = 0
	stage.spawns = [{"tick": 0, "kind": &"skiff", "move": &"hover", "x": 100.0, "y": 250.0}]
	var encounter := Encounter.new(stage, SWEEPER, 1)
	encounter.rank = 2
	var forward_by_tick: Dictionary = {}
	var pickup_tick := -1
	var pickup_rank := 0
	var destroyed_tick := -1
	for i in 140:
		var drag := Vector2.ZERO
		if not encounter.cells.is_empty():
			var cell: Encounter.Cell = encounter.cells[0]
			drag = Vector2(cell.position.x - encounter.ship.x, cell.position.y + 2.5 - encounter.ship.y)
		encounter.step(drag)
		for event in events_of(encounter.events, &"enemy_destroyed"):
			if event.kind == &"skiff":
				destroyed_tick = encounter.ticks
		for event in events_of(encounter.events, &"cell_collected"):
			pickup_tick = encounter.ticks
			pickup_rank = int(event.rank)
		for event in events_of(encounter.events, &"volley_fired"):
			if bool(event.forward):
				forward_by_tick[encounter.ticks] = [int(event.rank), Array(event.forward_offsets)]
	check(destroyed_tick, 67, "escort-free skiff fixture breaks on tick 67")
	check(pickup_tick, 97, "cell is collected on tick 97, after the tick-97 volley")
	check(pickup_rank, 3, "cell raises rank 2 to 3")
	check(forward_by_tick.get(61), [2, [-10.0]], "Rapid tick 61 left volley at rank 2")
	check(forward_by_tick.get(91), [2, [10.0]], "Rapid tick 91 right volley at rank 2")
	check(forward_by_tick.get(97), [2, [-10.0]], "tick 97 fires before pickup, still rank 2 and left")
	check(forward_by_tick.get(103), [3, [8.0, 14.0]], "next volley after pickup uses rank 3 and keeps odd parity")
	check(forward_by_tick.get(109), [3, [-14.0, -8.0]], "parity continues after the pickup volley")
	var fresh := Encounter.new(stage, SWEEPER, 1)
	fresh.rank = 2
	fresh.step(Vector2.ZERO)
	var fresh_events := events_of(fresh.events, &"volley_fired")
	check(fresh_events.size(), 1, "new encounter fires once on tick 1")
	check(Array(fresh_events[0].forward_offsets), [-10.0], "new encounter resets Rapid parity to the left side")
	check(fresh.forward_parity, 1, "new encounter starts at parity 0 then toggles")


func test_rank1_warning_only_pilot_reaches_2_00_in_all_four_modes() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for mode in [0, 1]:
			var encounter := Encounter.new(null, fighter, mode)
			var hull_hits := 0
			var guard := 0
			while encounter.ticks < 7200 and encounter.outcome == Encounter.Outcome.RUNNING and guard < 8000:
				encounter.step(PILOT.approach_drag(encounter, true))
				hull_hits += events_of(encounter.events, &"hull_hit").size()
				guard += 1
			var label: String = "%s mode %d" % [fighter.id, mode]
			check(encounter.ticks, 7200, label + ": pilot reaches 2:00")
			check(encounter.outcome, Encounter.Outcome.RUNNING, label + ": run alive at 2:00")
			check(hull_hits, 0, label + ": takes no hull hits through the approach")
			check(encounter.hull, 3, label + ": keeps all 3 hull")
			check(encounter.rank, 1, label + ": stays rank 1")


func test_all_four_modes_win_boss_from_both_sides_at_ranks_1_and_3() -> void:
	var modes: Array = [
		[LATCH, 0, "latch-spear"],
		[LATCH, 1, "latch-slug"],
		[SWEEPER, 0, "sweeper-twin"],
		[SWEEPER, 1, "sweeper-rapid"],
	]
	for entry: Array in modes:
		var fighter: Fighter = entry[0]
		var mode: int = entry[1]
		for rank in [1, 3]:
			for side in [0, 1]:
				var r: Dictionary = run_boss_script(fighter, rank, side, false, 520.0, mode)
				var label: String = "%s r%d side%d" % [entry[2], rank, side]
				check(r.outcome, Encounter.Outcome.WON, label + " wins")
				check(r.frozen, true, label + " freezes after win")
				check(r.hull, 3, label + " hull intact")
				check(r.hull_hits, 0, label + " took no hits")
				if rank == 1:
					check(r.openings, 5, label + " breaks the drive in the 5th opening")
					check(r.clamp_break >= 950 and r.clamp_break <= 1010, true, label + " clamp breaks near 16 s (tick %d)" % r.clamp_break)
					check(r.drive_ticks >= 1770 and r.drive_ticks <= 1810, true, label + " drive falls near 30 s (%d ticks)" % r.drive_ticks)
				else:
					check(r.openings, 3, label + " breaks the drive in the 3rd opening")
					check(r.drive_ticks >= 1000 and r.drive_ticks <= 1060, true, label + " rank 3 drive falls near 17 s (%d ticks)" % r.drive_ticks)
				if side == 0:
					print("MODEBOSS %s win_tick=%d clamp_break=%d drive_start=%d drive_ticks=%d openings=%d volleys=%s damage=%s" % [
						label, r.win_tick, r.clamp_break, r.drive_start, r.drive_ticks, r.openings, str(r.volleys), str(r.damage)])


func test_weaver_variant_motion_health_and_no_attack() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(300, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 95.0, "y": 0.0}]
	var encounter := Encounter.new(stage, LATCH)
	var enemy: Encounter.Enemy = encounter.enemies[0]
	check([enemy.kind, enemy.variant, enemy.health, enemy.size], [&"scout", &"weaver", 3, Vector2(28, 28)], "weaver stats")
	var fired := 0
	for i in 240:
		encounter.step(Vector2.ZERO)
		fired += events_of(encounter.events, &"sentry_fired").size()
		match encounter.ticks:
			1:
				check_near(enemy.position.x, 95.0 + 40.0 * sin(TAU / 90.0), 0.001, "weaver x at tick 1")
				check_near(enemy.position.y, 160.0 / 60.0, 0.001, "weaver descends at 160 u/s")
			23:
				check_near(enemy.position.x, 95.0 + 40.0 * sin(TAU * 23.0 / 90.0), 0.001, "weaver swings right")
			45:
				check_near(enemy.position.x, 95.0, 0.001, "weaver returns to base x at tick 45")
				check_near(enemy.position.y, 120.0, 0.001, "weaver y at 2 s")
			68:
				check_near(enemy.position.x, 95.0 + 40.0 * sin(TAU * 68.0 / 90.0), 0.001, "weaver swings left")
			239:
				check(encounter.enemies.size(), 1, "weaver still present at tick 239")
	check(encounter.enemies.size(), 0, "weaver leaves at y 640 on tick 240")
	check(fired, 0, "weaver never fires")
	check(encounter.enemy_shots.size(), 0, "weaver creates no shots")
	check(encounter.hull, 3, "unrammed weaver never damages the ship")


func test_pressure_ceilings_hold_in_every_gun_mode() -> void:
	# Health is huge so no subtype can die mid-step in any mode.
	var high_health := LaunchRail.new()
	high_health.scout_health = 100000
	high_health.sentry_health = 100000
	high_health.battery_health = 100000
	high_health.skiff_health = 100000
	high_health.bulwark_health = 100000
	for fighter: Fighter in [LATCH, SWEEPER]:
		for mode in [0, 1]:
			var encounter := Encounter.new(high_health, fighter, mode)
			var max_enemies := 0
			var max_armed := 0
			var warnings := 0
			var sentry_ticks: Array[int] = []
			for i in 6600:
				encounter.step(Vector2.ZERO)
				encounter.hull = 3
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
						&"sentry_flash":
							warnings += 1
							sentry_ticks.append(encounter.ticks)
						&"stripe_warning":
							if bool(event.harmful):
								warnings += 1
			var label: String = "%s mode %d" % [fighter.id, mode]
			check(max_enemies, 6, label + ": W1-W8 reaches six at most")
			check(max_armed, 2, label + ": W1-W8 reaches two armed at most")
			check(warnings, 19, label + ": 12 stripes and 7 sentry flashes")
			check(sentry_ticks, [300, 720, 2430, 4950, 5190, 6090, 6315], label + ": sentry flash schedule")
			check(encounter.phase, Encounter.Phase.CALM, label + ": enters CALM at 1:50")
			check([encounter.enemies.size(), encounter.stripes.size(), encounter.enemy_shots.size()], [0, 0, 0], label + ": calm clears the arena")


func test_bulwark_health_size_slow_drop_and_solid_body() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(300, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "variant": &"bulwark", "move": &"drop", "x": 180.0, "y": 0.0}]
	var enc := Encounter.new(stage, LATCH)
	var b: Encounter.Enemy = enc.enemies[0]
	check([b.kind, b.variant, b.health, b.max_health, b.size], [&"scout", &"bulwark", 6, 6, Vector2(48, 40)], "bulwark stats")
	check(b.position, Vector2(180, 0), "bulwark starts at entry")
	step_until(enc, 60)
	check_near(b.position.y, 60.0, 0.001, "bulwark drops at 60 u/s (1 s)")
	check(b.position.x, 180.0, "bulwark keeps its column")
	step_until(enc, 639)
	check(enc.enemies.size(), 1, "bulwark still present at tick 639")
	step_until(enc, 640)
	check(enc.enemies.size(), 0, "bulwark leaves at y 640 on tick 640")
	check(enc.hull, 3, "bulwark never shoots")
	var hit_stage := bare_stage()
	hit_stage.hover_ticks = 0
	hit_stage.start = Vector2(180, 520)
	hit_stage.spawns = [{"tick": 0, "kind": &"scout", "variant": &"bulwark", "move": &"hover", "x": 180.0, "y": 520.0}]
	var hit_enc := Encounter.new(hit_stage, LATCH)
	check(hit_enc.enemies[0].health, 6, "bulwark fixture health 6")
	var destroyed_tick := -1
	for i in 40:
		hit_enc.step(Vector2.ZERO)
		for event in events_of(hit_enc.events, &"enemy_destroyed"):
			if event.variant == &"bulwark":
				destroyed_tick = hit_enc.ticks
	check(destroyed_tick, 25, "three 2-damage Latch volleys break a bulwark on tick 25")
	check(hit_enc.hull, 2, "ramming a bulwark for 25 ticks costs one hull point")
	check(hit_enc.enemies.size(), 0, "destroyed bulwark leaves the arena")


func test_slug_can_land_the_two_w2_edge_shots_without_a_lane_change() -> void:
	# The two firing positions from the original recorded flight.
	var enc := Encounter.new(null, LATCH, 1)
	var entered: Dictionary = {}
	var kills: Array = []
	var damage := 0
	while enc.ticks < 1000 and enc.outcome == Encounter.Outcome.RUNNING:
		var aim := 160.5 if enc.ticks < 732 else 141.0
		enc.step(Vector2(aim - enc.ship.x, 0))
		for event in enc.events:
			if event.type == &"enemy_entered":
				entered[event.enemy_id] = event.tick
			elif event.type == &"shot_hit" and entered.get(event.enemy_id) == 570:
				damage += event.damage
			elif event.type == &"enemy_destroyed" and entered.get(event.enemy_id, 0) >= 570:
				kills.append(entered[event.enemy_id])
		if enc.ticks == 720:
			check(damage, 12, "four Slugs reach the 10 HP sentry before its flash, 30.5 off center")
	check(kills, [570, 798], "31 off center hits the scout, both scouts 61 away stay out of reach")


func test_slug_corrects_once_and_keeps_the_rank_three_pair_parallel() -> void:
	for side in [-1, 1]:
		var stage := target_stage(&"sentry", Vector2(180 + side * 36, 300))
		var enc := Encounter.new(stage, LATCH, 1)
		enc.rank = 3
		enc.step(Vector2.ZERO)
		var heading := enc.friendly_shots[0].velocity
		check(heading.x * side > 0, true, "Slug banks toward the near target on either side")
		check_near(heading.length(), 600.0, 0.01, "banking preserves speed")
		check(absf(Vector2.UP.angle_to(heading)) <= deg_to_rad(8.01), true, "limited to eight degrees")
		enc.step(Vector2(-90 * side, 0))
		check(enc.friendly_shots[0].velocity, heading, "steering cannot redirect an old shot")
		check(enc.friendly_shots[1].velocity, heading, "second barrel stays parallel")
		check_near(enc.friendly_shots[1].position.x - enc.friendly_shots[0].position.x, 10, 0.01, "barrel spacing")
		check_near(rad_to_deg(absf(Vector2.UP.angle_to(enc.friendly_shots[2].velocity))), 16.0, 0.01, "diagonal unaffected")
	for p in [Vector2(217, 200), Vector2(150, 550), Vector2(180, 150)]:
		var enc := Encounter.new(target_stage(&"sentry", p), LATCH, 1)
		enc.step(Vector2.ZERO)
		check(enc.friendly_shots[0].velocity, Vector2(0, -600), "straight for distant, behind or centered " + str(p))


func test_twin_arc_lock_pair_symmetry_and_fire_match() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(230, 520)
	stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "flashes": PackedInt32Array([10])}]
	var enc := Encounter.new(stage, LATCH)
	var sentry: Encounter.Enemy = enc.enemies[0]
	check([sentry.kind, sentry.variant, sentry.health, sentry.size], [&"sentry", &"twin_sentry", 10, Vector2(36, 36)], "twin sentry stats")
	step_until(enc, 9)
	check(sentry.flashing, false, "not flashing before tick 10")
	enc.step(Vector2.ZERO)
	check(sentry.flashing, true, "flash starts at tick 10")
	var delta := Vector2(230 - 180, 520 - 150)
	var base_angle := atan2(delta.x, delta.y)
	var spread := deg_to_rad(14.0)
	var d0 := Vector2(sin(base_angle - spread), cos(base_angle - spread))
	var d1 := Vector2(sin(base_angle + spread), cos(base_angle + spread))
	check(sentry.lock_directions.size(), 2, "two locked directions")
	check_near(sentry.lock_directions[0].x, d0.x, 0.001, "left twin direction x")
	check_near(sentry.lock_directions[0].y, d0.y, 0.001, "left twin direction y")
	check_near(sentry.lock_directions[1].x, d1.x, 0.001, "right twin direction x")
	check_near(sentry.lock_directions[1].y, d1.y, 0.001, "right twin direction y")
	check_near(rad_to_deg(atan2(d0.x, d0.y) - base_angle), -14.0, 0.001, "first shot is -14 deg from base")
	check_near(rad_to_deg(atan2(d1.x, d1.y) - base_angle), 14.0, 0.001, "second shot is +14 deg from base")
	check_near(sentry.lock_direction.x, sin(base_angle), 0.001, "base lock direction x")
	check_near(sentry.lock_direction.y, cos(base_angle), 0.001, "base lock direction y")
	check(Array(enc.sentry_aim_directions(sentry)), Array(sentry.lock_directions), "helper exposes both locked directions")
	var flash_events := events_of(enc.events, &"sentry_flash")
	check(flash_events.size(), 1, "one twin flash event")
	check(bool(flash_events[0].twin), true, "flash event marks twin")
	check(int(flash_events[0].fires_tick), 46, "twin fires 36 ticks after flash")
	check(Array(flash_events[0].directions), Array(sentry.lock_directions), "flash event carries both directions")
	step_until(enc, 45)
	check(sentry.flashing, true, "guns keep glowing until release")
	check(enc.enemy_shots.size(), 0, "no shot before flash ends")
	check(Array(enc.sentry_aim_directions(sentry)), Array(sentry.lock_directions), "directions unchanged during flash")
	enc.step(Vector2.ZERO)
	check(sentry.flashing, false, "flash ends at tick 46")
	check(enc.enemy_shots.size(), 2, "twin fires two shots at flash end")
	var fired_events := events_of(enc.events, &"sentry_fired")
	check(fired_events.size(), 1, "one twin fired event")
	check(int(fired_events[0].count), 2, "fired event count 2")
	check(Array(fired_events[0].directions), Array(sentry.lock_directions), "fired event matches the locked directions")
	if enc.enemy_shots.size() == 2:
		check_near(enc.enemy_shots[0].velocity.x, d0.x * 240.0, 0.01, "left shot vx matches lock")
		check_near(enc.enemy_shots[0].velocity.y, d0.y * 240.0, 0.01, "left shot vy matches lock")
		check_near(enc.enemy_shots[1].velocity.x, d1.x * 240.0, 0.01, "right shot vx matches lock")
		check_near(enc.enemy_shots[1].velocity.y, d1.y * 240.0, 0.01, "right shot vy matches lock")
	step_until(enc, 200)
	check(enc.hull, 3, "symmetric V misses a ship on the locked base line")
	check(enc.sentry_aim_directions(sentry), PackedVector2Array(), "helper empty after flash")


func test_twin_arc_clamps_aim_down_at_lane_edges_and_cancels_when_destroyed() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(332, 220)
	stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 120.0, "y": 150.0, "flashes": PackedInt32Array([5])}]
	var enc := Encounter.new(stage, LATCH)
	step_until(enc, 5)
	var sentry: Encounter.Enemy = enc.enemies[0]
	check(sentry.flashing, true, "corner twin flashes at tick 5")
	check_near(rad_to_deg(atan2(sentry.lock_direction.x, sentry.lock_direction.y)), 70.0, 0.001, "base aim clamps to 70 deg from down")
	check(sentry.lock_directions.size(), 2, "clamped pair has two directions")
	check_near(rad_to_deg(atan2(sentry.lock_directions[0].x, sentry.lock_directions[0].y)), 56.0, 0.001, "low line is 14 deg left of base")
	check_near(rad_to_deg(atan2(sentry.lock_directions[1].x, sentry.lock_directions[1].y)), 84.0, 0.001, "high line is 14 deg right of base")
	check(sentry.lock_directions[0].y > 0.0 and sentry.lock_directions[1].y > 0.0, true, "both directions point down at lane edge")
	step_until(enc, 41)
	check(enc.enemy_shots.size(), 2, "clamped twin fires both shots")
	for shot in enc.enemy_shots:
		check(shot.velocity.y > 0.0, true, "clamped twin shots travel downward")
	var cancel_stage := bare_stage()
	cancel_stage.hover_ticks = 0
	cancel_stage.start = Vector2(180, 520)
	cancel_stage.sentry_health = 4
	cancel_stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "flashes": PackedInt32Array([40])}]
	var ce := Encounter.new(cancel_stage, LATCH)
	var fired_count := 0
	var destroyed_tick := -1
	var flashing_at_40 := false
	for i in 100:
		ce.step(Vector2.ZERO)
		fired_count += events_of(ce.events, &"sentry_fired").size()
		for event in events_of(ce.events, &"enemy_destroyed"):
			if event.variant == &"twin_sentry":
				destroyed_tick = ce.ticks
		if ce.ticks == 40:
			flashing_at_40 = ce.enemies.size() == 1 and ce.enemies[0].flashing
	check(flashing_at_40, true, "twin sentry alive and flashing at tick 40")
	check(destroyed_tick >= 40 and destroyed_tick < 76, true, "twin sentry destroyed during its flash (tick %s)" % destroyed_tick)
	check(ce.enemies.size(), 0, "twin sentry removed")
	check(fired_count, 0, "destroyed twin fires neither shot")
	check(ce.enemy_shots.size(), 0, "no twin shots in the air")
	check(ce.hull, 3, "no damage from the canceled twin")


func test_carriage_battery_glides_between_warnings_and_locks() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(28, 520)
	stage.spawns = [{"tick": 0, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 300.0, "y": 130.0, "leave_tick": 100000, "strike_side": &"right", "warnings": PackedInt32Array([120, 300]), "rail_xs": PackedFloat32Array([240.0, 300.0])}]
	var enc := Encounter.new(stage, LATCH)
	var battery: Encounter.Enemy = enc.enemies[0]
	check([battery.kind, battery.variant, battery.health, battery.size], [&"battery", &"carriage_battery", 16, Vector2(40, 40)], "carriage battery stats")
	var warning_ticks: Array = []
	var strike_ticks: Array = []
	while enc.ticks < 400:
		enc.step(Vector2.ZERO)
		for event in events_of(enc.events, &"stripe_warning"):
			warning_ticks.append([enc.ticks, int(event.owner_id), event.source])
		for event in events_of(enc.events, &"stripe_strike"):
			strike_ticks.append([enc.ticks, int(event.owner_id)])
		match enc.ticks:
			59: check_near(battery.position.x, 241.0, 0.001, "carriage glides left at 1 unit per tick")
			60: check_near(battery.position.x, 240.0, 0.001, "carriage waits at first rail x")
			120: check_near(battery.position.x, 240.0, 0.001, "carriage locks on warning tick")
			160: check_near(battery.position.x, 240.0, 0.001, "carriage frozen mid warning")
			194: check_near(battery.position.x, 240.0, 0.001, "carriage frozen through strike")
			195: check_near(battery.position.x, 241.0, 0.001, "carriage resumes glide after lock")
			254: check_near(battery.position.x, 300.0, 0.001, "carriage reaches second rail x")
			300: check_near(battery.position.x, 300.0, 0.001, "carriage second warning locks at 300")
			360: check_near(battery.position.x, 300.0, 0.001, "carriage frozen at 300 through second strike")
	check(warning_ticks, [[120, 1, &"battery"], [300, 1, &"battery"]], "two carriage warnings on schedule")
	check(strike_ticks, [[180, 1], [360, 1]], "carriage stripes strike 60 ticks after warning")
	check(enc.hull, 3, "right-side carriage stripes miss ship at x 28")


func test_carriage_battery_destroyed_mid_warning_cancels_stripe() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.battery_size = Vector2(64, 80)
	stage.battery_health = 4
	stage.spawns = [{"tick": 0, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 180.0, "y": 130.0, "warnings": PackedInt32Array([40]), "strike_side": &"left", "rail_xs": PackedFloat32Array([180.0])}]
	var enc := Encounter.new(stage, LATCH)
	var stripes_at_40 := 0
	var strike_count := 0
	var destroyed_tick := -1
	for i in 120:
		enc.step(Vector2.ZERO)
		if enc.ticks == 40:
			stripes_at_40 = enc.stripes.size()
		for event in enc.events:
			if event.type == &"stripe_strike":
				strike_count += 1
			elif event.type == &"enemy_destroyed":
				destroyed_tick = enc.ticks
	check(stripes_at_40, 1, "warning active at tick 40")
	check(destroyed_tick >= 40 and destroyed_tick < 100, true, "carriage battery destroyed during its warning (tick %s)" % destroyed_tick)
	check(strike_count, 0, "canceled stripe never strikes")
	check(enc.stripes.size(), 0, "stripe removed on destruction")
	check(enc.hull, 3, "no damage")


func test_real_w6_w8_carriage_glide_and_w7_escort_clears_before_w8() -> void:
	var stage := LaunchRail.new()
	stage.start = Vector2(28, 520)
	var enc := Encounter.new(stage, LATCH)
	var escort_ys: Dictionary = {}
	var escort_gone_tick := -1
	var escort_seen := false
	var escort_x_ok := true
	var carriage_x: Dictionary = {}
	var twin_flash_dirs := -1
	var w7_start_ok := true
	for i in 6600:
		enc.step(Vector2.ZERO)
		enc.hull = 3
		enc.rank = 1
		var escort_alive := false
		for enemy in enc.enemies:
			if enemy.variant == &"escort":
				escort_alive = true
				escort_seen = true
				escort_ys[enc.ticks] = enemy.position.y
				if enemy.position.x != 300.0:
					escort_x_ok = false
			elif enemy.variant == &"carriage_battery" and enemy.entry_tick == 3900:
				if enc.ticks in [4110, 4184, 4185, 4244, 4410, 4484]:
					carriage_x[enc.ticks] = enemy.position.x
			elif enemy.variant == &"carriage_battery" and enemy.entry_tick == 5880:
				if enc.ticks in [6000, 6074, 6075, 6134, 6210, 6284, 6344, 6420, 6484]:
					carriage_x[enc.ticks] = enemy.position.x
		if escort_seen and not escort_alive and escort_gone_tick < 0:
			escort_gone_tick = enc.ticks
		if enc.ticks == 2430:
			for event in events_of(enc.events, &"sentry_flash"):
				if bool(event.twin):
					twin_flash_dirs = Array(event.directions).size()
		if enc.ticks == 5880:
			for enemy in enc.enemies:
				if enemy.entry_tick < 5880:
					w7_start_ok = false
	check_near(carriage_x.get(4110, -1.0), 240.0, 0.001, "W6 carriage locked at 240 on first warning")
	check_near(carriage_x.get(4184, -1.0), 240.0, 0.001, "W6 carriage stays 240 through strike")
	check_near(carriage_x.get(4185, -1.0), 241.0, 0.001, "W6 carriage resumes glide after lock")
	check_near(carriage_x.get(4244, -1.0), 300.0, 0.001, "W6 carriage arrives at 300")
	check_near(carriage_x.get(4410, -1.0), 300.0, 0.001, "W6 carriage locked at 300 on second warning")
	check_near(carriage_x.get(4484, -1.0), 300.0, 0.001, "W6 carriage stays 300 through second strike")
	check_near(carriage_x.get(6000, -1.0), 120.0, 0.001, "W8 carriage warning 1 at 120")
	check_near(carriage_x.get(6074, -1.0), 120.0, 0.001, "W8 carriage locked at 120")
	check_near(carriage_x.get(6075, -1.0), 121.0, 0.001, "W8 carriage resumes toward 180")
	check_near(carriage_x.get(6134, -1.0), 180.0, 0.001, "W8 carriage arrives at 180")
	check_near(carriage_x.get(6210, -1.0), 180.0, 0.001, "W8 carriage warning 2 at 180")
	check_near(carriage_x.get(6284, -1.0), 180.0, 0.001, "W8 carriage locked at 180")
	check_near(carriage_x.get(6344, -1.0), 120.0, 0.001, "W8 carriage returns to 120")
	check_near(carriage_x.get(6420, -1.0), 120.0, 0.001, "W8 carriage warning 3 at 120")
	check_near(carriage_x.get(6484, -1.0), 120.0, 0.001, "W8 carriage stays 120 through strike")
	check(escort_seen, true, "W7 escort skiff appeared")
	check(escort_x_ok, true, "W7 escort keeps x 300")
	check(escort_gone_tick, 5405, "W7 escort leaves on tick 5405 (1:30.08)")
	check_near(escort_ys.get(5031, -1.0), 219.6667, 0.001, "escort still descending before pause")
	check_near(escort_ys.get(5032, -1.0), 221.0833, 0.001, "escort reaches pause height on tick 5032")
	check_near(escort_ys.get(5092, -1.0), 221.0833, 0.001, "escort still paused at tick 5092")
	check_near(escort_ys.get(5093, -1.0), 222.5, 0.001, "escort resumes on tick 5093")
	check_near(escort_ys.get(5404, -1.0), 663.0833, 0.001, "escort last visible y at tick 5404")
	var held := 0
	for t in range(5033, 5093):
		if is_equal_approx(float(escort_ys.get(t, -1.0)), float(escort_ys.get(t - 1, -2.0))):
			held += 1
	check(held, 60, "escort pauses for 60 ticks")
	check(w7_start_ok, true, "no W7 or earlier enemy remains when W8 starts at tick 5880")
	check(twin_flash_dirs, 2, "real W4 twin-arc flash carries two directions")


func test_escort_pause_still_allows_cell_pickup() -> void:
	var stage := bare_stage()
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0}]
	var enc := Encounter.new(stage, LATCH)
	var first_skiff: Encounter.Enemy = enc.enemies[0]
	check([first_skiff.kind, first_skiff.variant, first_skiff.health, first_skiff.size],
		[&"skiff", &"escort", 8, Vector2(48, 48)], "escort skiff stats")
	var unchanged := 0
	var prev_y := 0.0
	var has_prev := false
	var destroyed_tick := -1
	var collect_tick := -1
	for i in 420:
		var drag := Vector2(120.0, 0.0) if enc.ticks == 180 else Vector2.ZERO
		enc.step(drag)
		if not enc.enemies.is_empty() and enc.enemies[0].variant == &"escort":
			var y: float = enc.enemies[0].position.y
			if has_prev and is_equal_approx(y, prev_y):
				unchanged += 1
			prev_y = y
			has_prev = true
			if enc.ticks == 181:
				check_near(y, -24.0 + 173.0 * 85.0 / 60.0, 0.001, "escort holds at y 221.08 during pause")
		for event in enc.events:
			if event.type == &"enemy_destroyed" and event.variant == &"escort":
				destroyed_tick = enc.ticks
			elif event.type == &"cell_collected":
				collect_tick = enc.ticks
	check(unchanged, 60, "escort holds still for 60 ticks")
	check(destroyed_tick > 181, true, "escort destroyed while paused or after (tick %s)" % destroyed_tick)
	check(collect_tick > destroyed_tick and enc.rank == 2, true, "escort cell drops and raises rank")
	check(enc.cells.size(), 0, "escort cell collected")


func test_main_gun_mode_toggle_persists_and_retry_replay_keep_it() -> void:
	var main: Node = await start_main()
	check([main.fighter_index, main.gun_mode], [0, 0], "fresh Main: Latch with Spear")
	main._fighter_action(&"mode")
	check(main.gun_mode, 1, "mode action toggles Latch to Slug")
	main._fighter_action(&"card_1")
	check([main.fighter_index, main.gun_mode], [1, 0], "Sweeper card loads its own default Twin")
	main._fighter_action(&"mode")
	check(main.gun_mode, 1, "mode action toggles Sweeper to Rapid")
	main._fighter_action(&"card_0")
	check([main.fighter_index, main.gun_mode], [0, 1], "Latch remembers Slug")
	main._fighter_action(&"card_1")
	check([main.fighter_index, main.gun_mode], [1, 1], "Sweeper remembers Rapid")
	main._fighter_action(&"choose")
	check(main.screen, Main.Screen.MAP, "Choose goes to MAP")
	main._map_action(&"launch")
	check(main.screen, Main.Screen.LAUNCH, "Launch goes to LAUNCH")
	check(main.encounter.fighter, SWEEPER, "launch uses the selected fighter")
	check(main.encounter.gun_mode, 1, "launch passes the selected Rapid mode")
	tick_main(main, 120)
	check(main.screen, Main.Screen.PLAYING, "drop finishes")
	main.advance_tick()
	var first_volley := events_of(main.encounter.events, &"volley_fired")
	check(first_volley.size(), 1, "tick 1 fires one volley")
	check(Array(first_volley[0].forward_offsets), [-10.0], "Rapid starts on the left side")
	check(main.encounter.forward_parity, 1, "parity toggles after the first volley")
	# Retry keeps the fighter and mode, resets parity.
	main._enter_lost()
	tick_main(main, 48)
	main._retry()
	check(main.screen, Main.Screen.PLAYING, "Retry starts W1 immediately")
	check(main.encounter.fighter, SWEEPER, "Retry keeps the Rail Sweeper")
	check(main.encounter.gun_mode, 1, "Retry keeps Rapid")
	check(main.encounter.forward_parity, 0, "Retry resets Rapid parity")
	check(main.encounter.rank, 1, "Retry resets rank to 1")
	main.advance_tick()
	first_volley = events_of(main.encounter.events, &"volley_fired")
	check(Array(first_volley[0].forward_offsets), [-10.0], "Retry Rapid starts on the left side")
	# Replay keeps the fighter and mode, resets parity.
	main._enter_clear()
	main._replay()
	check(main.screen, Main.Screen.PLAYING, "Replay starts W1 immediately")
	check(main.encounter.gun_mode, 1, "Replay keeps Rapid")
	check(main.encounter.forward_parity, 0, "Replay resets Rapid parity")
	main.advance_tick()
	first_volley = events_of(main.encounter.events, &"volley_fired")
	check(Array(first_volley[0].forward_offsets), [-10.0], "Replay Rapid starts on the left side")
	main.free()


func test_main_field_log_actions_block_map_and_reset() -> void:
	var main: Node = await start_main()
	main._choose()
	check(main.screen, Main.Screen.MAP, "on MAP")
	check([main.log_open, main.log_tab, main.log_sector], [false, 0, 0], "log starts closed")
	main._map_action(&"log")
	check([main.log_open, main.log_tab, main.log_sector], [true, 0, 0], "Log opens Route on sector 0")
	main._map_action(&"craft")
	check(main.log_tab, 1, "Craft tab selects 1")
	main._map_action(&"threats")
	check(main.log_tab, 2, "Threats tab selects 2")
	main._map_action(&"route")
	check(main.log_tab, 0, "Route tab selects 0")
	main._map_action(&"launch")
	check(main.screen, Main.Screen.MAP, "launch behind the log does nothing")
	check(main.encounter, null, "no run created behind the log")
	main._map_action(&"back")
	check(main.screen, Main.Screen.MAP, "back behind the log does nothing")
	check(main.log_open, true, "log stays open after blocked taps")
	main._launch()
	check(main.screen, Main.Screen.MAP, "direct launch is blocked while the log is open")
	check(main.encounter, null, "still no run")
	main._map_action(&"sector_2")
	check(main.log_sector, 0, "sector pins behind the log do nothing")
	main._map_action(&"close")
	check([main.log_open, main.log_tab, main.log_sector], [false, 0, 0], "Close shuts the log and clears tabs")
	for i in 4:
		main._map_action(StringName("sector_%d" % i))
		check([main.log_open, main.log_tab, main.log_sector], [true, 0, i], "sector pin %d opens Route on that sector" % i)
		main._map_action(&"close")
		check(main.log_open, false, "closed after sector %d" % i)
	main._map_action(&"log")
	main._map_action(&"threats")
	check([main.log_open, main.log_tab, main.log_sector], [true, 2, 0], "log open on Threats")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.screen, Main.Screen.MAP, "Back closes the log and stays on MAP")
	check([main.log_open, main.log_tab, main.log_sector], [false, 0, 0], "Back resets log state")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.screen, Main.Screen.FIGHTER, "Back on the plain map returns to FIGHTER")
	main._choose()
	main._map_action(&"sector_3")
	main._map_action(&"craft")
	check([main.log_open, main.log_tab, main.log_sector], [true, 1, 3], "overlay state set before reset checks")
	main._enter_map()
	check([main.log_open, main.log_tab, main.log_sector], [false, 0, 0], "entering MAP resets the overlay")
	main._map_action(&"log")
	check(main.log_open, true, "log reopened on MAP")
	main._enter_fighter()
	check([main.log_open, main.log_tab, main.log_sector], [false, 0, 0], "entering FIGHTER resets the overlay")
	main._choose()
	main._map_action(&"log")
	main._start_run(LATCH, LaunchRail.new(), 1, false, false)
	check([main.log_open, main.log_tab, main.log_sector], [false, 0, 0], "new run resets the overlay")
	check(main.encounter.gun_mode, 0, "new run without mode arg uses Main.gun_mode 0")
	main._enter_map()
	main._map_action(&"sector_1")
	main._map_action(&"close")
	main._map_action(&"launch")
	check(main.screen, Main.Screen.LAUNCH, "Launch works after closing the log")
	main.free()


func test_fresh_start_has_default_gun_mode_and_closed_log() -> void:
	var main: Node = await start_main()
	check([main.gun_mode, main.log_open, main.log_tab, main.log_sector], [0, false, 0, 0], "fresh Main defaults")
	main._fighter_action(&"mode")
	main._choose()
	main._map_action(&"sector_3")
	check(main.gun_mode, 1, "state changed before restart")
	check(main.log_open, true, "log opened before restart")
	main.free()
	await process_frame
	var fresh: Node = await start_main()
	check([fresh.fighter_index, fresh.gun_mode], [0, 0], "fresh app forgets gun mode")
	check([fresh.log_open, fresh.log_tab, fresh.log_sector], [false, 0, 0], "fresh app closes the log")
	fresh.free()


func test_sfx_has_mode_and_route_cues() -> void:
	var main: Node = await start_main()
	var streams: Dictionary = main.sfx._streams
	for id: StringName in [&"shot1", &"shot2", &"shot3", &"shot_slug1", &"shot_slug2", &"shot_slug3",
			&"shot_rapid1", &"shot_rapid2", &"shot_rapid3", &"sector_chime", &"warn", &"warn_low"]:
		check(streams.has(id), true, "sfx stream %s exists" % id)
	var slug_event: Array[Dictionary] = [{"type": &"volley_fired", "rank": 2, "style": &"slug"}]
	main.sfx.play_events(slug_event)
	var saw_slug := false
	for player in main.sfx._players:
		if player.stream == streams.get(&"shot_slug2"):
			saw_slug = true
	check(saw_slug, true, "slug volley plays shot_slug2")
	var rapid_event: Array[Dictionary] = [{"type": &"volley_fired", "rank": 3, "style": &"rapid"}]
	main.sfx.play_events(rapid_event)
	var saw_rapid := false
	for player in main.sfx._players:
		if player.stream == streams.get(&"shot_rapid3"):
			saw_rapid = true
	check(saw_rapid, true, "rapid volley plays shot_rapid3")
	var route_event: Array[Dictionary] = [{"type": &"sector_entered", "sector": 1}]
	main.sfx.play_events(route_event)
	var saw_chime := false
	for player in main.sfx._players:
		if player.stream == streams.get(&"sector_chime"):
			saw_chime = true
	check(saw_chime, true, "sector_entered plays sector_chime")
	main.free()


func test_gun_selector_touches_update_both_live_previews() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	var alternate: Rect2 = menu.hit_rect(&"mode")
	check(alternate.size.y >= 48, true, "gun mode is a thumb-sized control")
	tap(0, alternate.get_center())
	tap(0, alternate.get_center())
	check(main.screen, Main.Screen.FIGHTER, "double tap on a mode never chooses the ship")
	check(menu.gun_mode, 1, "second tap on the selected gun keeps the choice")
	tap(0, menu.hit_rect(&"card_1").get_center())
	check([menu.gun_mode, menu.other_mode], [0, 1], "the inactive Latch still previews Slug")
	tap(0, menu.hit_rect(&"mode").get_center())
	tap(0, menu.hit_rect(&"card_0").get_center())
	check([menu.gun_mode, menu.other_mode], [1, 1], "both previews reflect the last choice")
	check(main.encounter, null, "a preview never starts a run")
	tap(0, menu.hit_rect(&"choose").get_center())
	tap(0, menu.hit_rect(&"launch").get_center())
	check(main.encounter.gun_mode, 1, "Launch equips the gun shown in the hangar")
	main.free()


func test_map_pins_log_and_back_never_launch_under_an_open_page() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	main._choose()
	var launch: Vector2 = menu.hit_rect(&"launch").get_center()
	for i in 4:
		var pin: Rect2 = menu.hit_rect(StringName("sector_%d" % i))
		check(pin.size.x >= 48 and pin.size.y >= 48, true, "sector pin %d has a full hit target" % i)
		tap(0, pin.get_center())
		check(menu.log_open, true, "pin opens log")
		check(menu.log_sector, i, "pin focuses the right place in the story")
		check(menu.log_tab, 0, "sector defaults to Route")
		check(menu.hit_rect(&"launch"), Rect2(), "no Launch hit target under the log")
		tap(0, launch)
		check(main.encounter, null, "tap on the old Launch area cannot start a run")
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(main.screen, Main.Screen.MAP, "Back from the log only closes it")
		check(menu.log_open, false, "Back returns to the map")
	tap(0, menu.hit_rect(&"log").get_center())
	for i in [1, 2, 0]:
		var action: StringName = [&"route", &"craft", &"threats"][i]
		tap(0, menu.hit_rect(action).get_center())
		check(menu.log_tab, i, "log switches to " + str(action))
		check(menu.scrap_belt_revealed, false, "a page change cannot reveal the ending")
	tap(0, menu.hit_rect(&"close").get_center())
	check(menu.log_open, false, "Close returns to map")
	tap(0, launch)
	check(main.screen, Main.Screen.LAUNCH, "launch works in one tap after leaving the log")
	main._enter_clear()
	tap(0, menu.hit_rect(&"map").get_center())
	tap(0, menu.hit_rect(&"log").get_center())
	check(menu.log_open and menu.scrap_belt_revealed, true, "clearing adds the recorder to the log")
	main.free()


func test_log_controls_clear_cutouts_and_neighboring_buttons() -> void:
	for h in [640, 800]:
		var main: Node = await start_main()
		root.size = Vector2i(720, h * 2)
		await process_frame
		await process_frame
		var safe_area := Rect2(4, 30, 352, h - 46)
		main.hud.fit(safe_area, 1.25)
		main._choose()
		_check_menu_targets(main.hud.menu, safe_area, [&"log", &"launch", &"back",
			&"sector_0", &"sector_1", &"sector_2", &"sector_3"])
		tap(0, main.hud.menu.hit_rect(&"log").get_center())
		_check_menu_targets(main.hud.menu, safe_area, [&"close", &"craft", &"route", &"threats"])
		main.free()


func _check_menu_targets(menu: Control, safe_area: Rect2, actions: Array[StringName]) -> void:
	var neighbors: Array[Rect2] = []
	for action in actions:
		var rect: Rect2 = menu.hit_rect(action)
		check(rect.size.x >= 60 and rect.size.y >= 60, true, "%s >= 48 dp at 1.25 scale" % action)
		check(safe_area.encloses(rect), true, "%s clear of cutout" % action)
		for other in neighbors:
			check(rect.intersects(other), false, "no overlapping tap target for %s" % action)
		neighbors.append(rect)


func test_alternate_muzzle_and_sound_match_the_actual_ports() -> void:
	var main: Node = await start_main()
	main._toggle_gun_mode()
	main._choose()
	main._launch()
	tick_main(main, main.LAUNCH_TICKS)
	main.encounter.rank = 2
	tick_main(main, 13)
	# Tick 13 is a side-only volley. The heavy Slug is still reloading.
	var ports := PackedFloat32Array()
	for fx: Dictionary in main.arena.effects:
		if fx.kind == &"muzzle":
			ports.append(fx.pos.x - main.encounter.ship.x)
	check(ports, PackedFloat32Array([-20, 20]), "only the two diagonal ports light on tick 13")
	var player: AudioStreamPlayer = main.sfx._players[posmod(main.sfx._next_voice - 1, main.sfx._players.size())]
	check(player.stream, main.sfx._streams[&"shot_side"], "a side-only tick has no heavy Slug sound")
	tick_main(main, 6)
	ports.clear()
	for fx: Dictionary in main.arena.effects:
		if fx.kind == &"muzzle":
			ports.append(fx.pos.x - main.encounter.ship.x)
	check(ports, PackedFloat32Array([0]), "only the center port fires at tick 19")
	main.free()


# ---- orbit-contact: solid hull, swept contact and local cues ---------------

func _add_static_shot(enc: Encounter, kind: StringName, at: Vector2) -> Encounter.EnemyShot:
	var shot := Encounter.EnemyShot.new()
	shot.position = at
	shot.prev_position = at
	shot.velocity = Vector2.ZERO
	shot.radius = 5.0
	shot.kind = kind
	enc.enemy_shots.append(shot)
	return shot


func _static_shot_fixture(start: Vector2, kind: StringName, at: Vector2, fighter: Fighter) -> Encounter:
	var stage := bare_stage()
	stage.start = start
	var enc := Encounter.new(stage, fighter)
	_add_static_shot(enc, kind, at)
	return enc


func _active_stripe(center_x: float, top: float, harmful: bool, source: StringName = &"battery") -> Encounter.LaneStripe:
	var stripe := Encounter.LaneStripe.new()
	stripe.lane = 2
	stripe.center_x = center_x
	stripe.top = top
	stripe.start_tick = -59
	stripe.source = source
	stripe.owner_id = 1
	stripe.harmful = harmful
	return stripe


func test_solid_hull_tuning_and_drive_exclusion_literals() -> void:
	var stage := LaunchRail.new()
	check(stage.hit_radius, 15.0, "shared solid hull radius is 15")
	check(stage.nose_offset, 14.0, "nose extends 14 units above the core")
	check(stage.enemy_shot_radius, 5.0, "enemy shot radius is 5")
	check(stage.lane_width, 60.0, "lane width stays 60")
	check(stage.immunity_ticks, 60, "immunity lasts 60 ticks")
	check(stage.drive_gap_width, 80.0, "drive gap stays 80")
	check(stage.drive_gap_width / 2.0 + stage.hit_radius + stage.enemy_shot_radius, 60.0,
		"drive gap exclusion is 40 + 15 + 5 = 60")


func test_sentry_and_wall_at_dx17_cost_one_hull_on_both_fighters() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for kind: StringName in [&"sentry", &"wall"]:
			for side: float in [-1.0, 1.0]:
				var at := Vector2(180.0 + side * 17.0, 520.0)
				var enc := _static_shot_fixture(Vector2(180, 520), kind, at, fighter)
				enc.step(Vector2.ZERO)
				var label: String = "%s %s dx %.0f" % [fighter.id, kind, side * 17.0]
				check(enc.hull, 2, label + ": costs one hull point")
				var hits := events_of(enc.events, &"hull_hit")
				check(hits.size(), 1, label + ": one hull_hit")
				if hits.size() == 1:
					check(hits[0].cause, kind, label + ": cause is the hazard")
					check(hits[0].at, at, label + ": causal point")


func test_fast_drag_across_pellet_beam_and_body_cannot_tunnel() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for kind: StringName in [&"sentry", &"wall"]:
			# Actual drag x 101 -> 259 across a pellet at x 180.
			var enc := _static_shot_fixture(Vector2(101, 520), kind, Vector2(180, 520), fighter)
			enc.step(Vector2(158, 0))
			check(enc.ship, Vector2(259, 520), "%s %s drag ends at x 259" % [fighter.id, kind])
			check(enc.hull, 2, "%s %s pellet hit on a fast drag" % [fighter.id, kind])
			var hits := events_of(enc.events, &"hull_hit")
			check(hits.size(), 1, "%s %s fast drag emits one hull_hit" % [fighter.id, kind])
			if hits.size() == 1:
				check(hits[0].cause, kind, "%s %s fast drag cause" % [fighter.id, kind])
			# Same drag in reverse.
			var rev := _static_shot_fixture(Vector2(259, 520), kind, Vector2(180, 520), fighter)
			rev.step(Vector2(-158, 0))
			check(rev.hull, 2, "%s %s reverse fast drag also hits" % [fighter.id, kind])
		# Fast vertical drag from y 220 to 570 across a pellet at y 520.
		var vert := _static_shot_fixture(Vector2(180, 220), &"sentry", Vector2(180, 520), fighter)
		vert.step(Vector2(0, 350))
		check(vert.hull, 2, "%s vertical fast drag across pellet hits" % fighter.id)
		# Fast drag x 101 -> 259 across a live scout body at x 180.
		var bstage := bare_stage()
		bstage.start = Vector2(101, 520)
		bstage.hover_ticks = 0
		bstage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 520.0}]
		var body_enc := Encounter.new(bstage, fighter)
		body_enc.step(Vector2(158, 0))
		check(body_enc.hull, 2, "%s fast drag across enemy body hits" % fighter.id)
		var body_hits := events_of(body_enc.events, &"hull_hit")
		check(body_hits.size(), 1, "%s body hit emits hull_hit" % fighter.id)
		if body_hits.size() == 1:
			check(body_hits[0].cause, &"body", "%s fast drag body cause" % fighter.id)
		check(body_enc.enemies[0].health, 3, "%s ram left the scout intact" % fighter.id)
		# Reproduced active beam drag x 65 -> 285 across lane 180.
		var bst := bare_stage()
		bst.start = Vector2(65, 520)
		var beam := Encounter.new(bst, fighter)
		beam.stripes.append(_active_stripe(180.0, 150.0, true))
		beam.step(Vector2(220, 0))
		check(beam.ship, Vector2(285, 520), "%s beam drag ends at x 285" % fighter.id)
		check(beam.hull, 2, "%s active beam hit on a fast drag" % fighter.id)
		var beam_hits := events_of(beam.events, &"hull_hit")
		check(beam_hits.size(), 1, "%s beam fast drag emits one hull_hit" % fighter.id)
		if beam_hits.size() == 1:
			check(beam_hits[0].cause, &"stripe", "%s beam fast drag cause" % fighter.id)
			check(beam_hits[0].at, Vector2(210, 520), "%s impact stays on the beam when the swipe ends beyond it" % fighter.id)
		check(beam.immune_ticks, 60, "%s beam hit grants 60 ticks immunity" % fighter.id)
		# The drag's bounding box overlaps this beam, but the ship crosses
		# above it. Independent tests of x and y would report a phantom hit.
		var diagonal := Encounter.new(bst, fighter)
		diagonal.stripes.append(_active_stripe(180.0, 490.0, true))
		diagonal.step(Vector2(220, -300))
		check(diagonal.hull, 3, "%s diagonal clear of the beam corner is safe" % fighter.id)
		# A harmless preview or a charging warning never hurts across the same drag.
		var harmless_stage := bare_stage()
		harmless_stage.start = Vector2(65, 520)
		var harmless := Encounter.new(harmless_stage, fighter)
		harmless.stripes.append(_active_stripe(180.0, 140.0, false, &"preview"))
		harmless.step(Vector2(220, 0))
		check(harmless.hull, 3, "%s harmless preview beam deals no damage" % fighter.id)
		var charging_stage := bare_stage()
		charging_stage.start = Vector2(65, 520)
		var charging := Encounter.new(charging_stage, fighter)
		var charge_stripe := _active_stripe(180.0, 150.0, true)
		charge_stripe.start_tick = 0  # age 1 on tick 1: still charging
		charging.stripes.append(charge_stripe)
		charging.step(Vector2(220, 0))
		check(charging.hull, 3, "%s charging warning beam deals no damage" % fighter.id)


func test_fast_vertical_drag_cannot_tunnel_through_live_wall_row() -> void:
	var stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	stage.clamp_health = 2
	stage.drive_health = 100000
	var encounter := Encounter.new(stage, LATCH)
	encounter.step(Vector2.ZERO)          # tick 1: volley from the left clamp edge
	encounter.step(Vector2(90, 0))        # tick 2: line up under the closed drive
	var guard := 0
	while encounter.phase != Encounter.Phase.DRIVE and encounter.outcome == Encounter.Outcome.RUNNING and guard < 500:
		encounter.step(Vector2.ZERO)
		guard += 1
	while encounter.drive_step != Encounter.DriveStep.WALL and encounter.outcome == Encounter.Outcome.RUNNING and guard < 700:
		encounter.step(Vector2.ZERO)
		guard += 1
	check(encounter.drive_step, Encounter.DriveStep.WALL, "first wall is falling")
	check(encounter.drive_gap_center, 180.0, "first gap center is 180")
	encounter.step(Vector2(110.0 - encounter.ship.x, 560.0 - encounter.ship.y))
	check(encounter.hull, 3, "moving below the high wall row is safe")
	check(encounter.ship, Vector2(110, 560), "ship waits below the wall row")
	guard = 0
	while guard < 220 and encounter.outcome == Encounter.Outcome.RUNNING:
		var wall_y := -1.0
		for shot in encounter.enemy_shots:
			if shot.kind == &"wall":
				wall_y = maxf(wall_y, shot.position.y)
		if wall_y >= 500.0:
			break
		encounter.step(Vector2.ZERO)
		guard += 1
	check(encounter.hull, 3, "ship at x 110 below the row has no endpoint overlap yet")
	encounter.step(Vector2(0, 400 - encounter.ship.y))
	check(encounter.ship, Vector2(110, 400), "fast vertical drag ends above the row")
	check(encounter.hull, 2, "fast vertical drag tunnels not through the live wall row")
	var hits := events_of(encounter.events, &"hull_hit")
	check(hits.size(), 1, "one hull_hit through the live wall row")
	if hits.size() == 1:
		check(hits[0].cause, &"wall", "live wall row hit uses the wall cause")


func test_every_enemy_kind_body_hurts_once_per_continuous_ram() -> void:
	var kinds: Array = [
		[&"scout", &""], [&"scout", &"weaver"], [&"scout", &"bulwark"],
		[&"sentry", &""], [&"sentry", &"twin_sentry"],
		[&"battery", &""], [&"battery", &"carriage_battery"],
		[&"skiff", &""], [&"skiff", &"escort"],
	]
	for fighter: Fighter in [LATCH, SWEEPER]:
		for pair: Array in kinds:
			var kind: StringName = pair[0]
			var variant: StringName = pair[1]
			var stage := bare_stage()
			stage.hover_ticks = 0
			stage.start = Vector2(180, 520)
			var spawn := {"tick": 0, "kind": kind, "move": &"hover", "x": 180.0, "y": 540.0}
			if variant != &"":
				spawn["variant"] = variant
			stage.spawns = [spawn]
			var enc := Encounter.new(stage, fighter)
			var enemy: Encounter.Enemy = enc.enemies[0]
			enemy.health = 100000
			enemy.max_health = 100000
			var label: String = "%s %s/%s" % [fighter.id, kind, variant]
			enc.step(Vector2.ZERO)
			check(enc.hull, 2, label + ": body contact costs one hull point")
			var first_hits := events_of(enc.events, &"hull_hit")
			check(first_hits.size(), 1, label + ": one hull_hit on first contact")
			if first_hits.size() == 1:
				check(first_hits[0].cause, &"body", label + ": body cause")
				check(int(first_hits[0].get("enemy_id", -1)), enemy.id, label + ": enemy id")
			check(enemy.health, 100000, label + ": ram leaves enemy health alone")
			check(enemy.destroyed, false, label + ": enemy survives the ram")
			var total_hits := first_hits.size()
			for i in 70:
				enc.step(Vector2.ZERO)
				total_hits += events_of(enc.events, &"hull_hit").size()
			check(total_hits, 1, label + ": one uninterrupted ram never hurts twice")
			check(enc.hull, 2, label + ": hull stays at two during continuous contact")
			check(enc.enemies.has(enemy), true, label + ": colliding enemy stays visible")


func test_same_tick_friendly_kill_beats_body_contact() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.scout_health = 2
	stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 520.0}]
	var enc := Encounter.new(stage, LATCH)
	enc.step(Vector2.ZERO)
	check(events_of(enc.events, &"enemy_destroyed").size(), 1, "friendly fire destroys the overlapping scout")
	check(events_of(enc.events, &"hull_hit").size(), 0, "an enemy destroyed this tick never hurts on contact")
	check(enc.hull, 3, "hull intact after the same-tick kill")
	check(enc.enemies.size(), 0, "destroyed overlapping scout is removed")


func test_immune_overlap_passes_shots_with_visible_block_and_no_hull() -> void:
	var enc := _static_shot_fixture(Vector2(180, 520), &"sentry", Vector2(180, 520), LATCH)
	enc.step(Vector2.ZERO)
	check(enc.hull, 2, "first overlapping shot costs one hull")
	check(enc.enemy_shots.size(), 0, "the hitting shot is removed")
	check(enc.immune_ticks, 60, "hit grants 60 ticks of immunity")
	var passing_shot := _add_static_shot(enc, &"sentry", Vector2(180, 520))
	enc.step(Vector2.ZERO)
	check(enc.hull, 2, "overlap while immune costs no hull")
	check(passing_shot.passing, true, "overlapping shot is marked passing")
	check(enc.enemy_shots.size(), 1, "the passing shot stays in flight")
	var blocks := events_of(enc.events, &"immune_block")
	check(blocks.size(), 1, "one visible immune block event")
	if blocks.size() == 1:
		check(blocks[0].cause, &"sentry", "immune block names the shot hazard")
		check(blocks[0].at, Vector2(180, 520), "immune block sits at the contact point")
	enc.step(Vector2.ZERO)
	check(events_of(enc.events, &"immune_block").size(), 0, "a passing shot does not repeat the block")
	var guard := 0
	while enc.immune_ticks > 0 and guard < 100:
		enc.step(Vector2.ZERO)
		guard += 1
	check(enc.immune_ticks, 0, "immunity runs out after 60 ticks")
	check(enc.hull, 2, "the passing shot never hurts later")
	_add_static_shot(enc, &"sentry", Vector2(180, 520))
	enc.step(Vector2.ZERO)
	check(enc.hull, 1, "a fresh shot outside immunity hurts again")
	check(events_of(enc.events, &"hull_hit").size(), 1, "fresh shot emits one hull_hit")


func test_body_contact_started_under_immunity_is_absorbed_until_separation() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 540.0}]
	var enc := Encounter.new(stage, LATCH)
	var enemy: Encounter.Enemy = enc.enemies[0]
	enemy.health = 100000
	enc.immune_ticks = 60
	enc.step(Vector2.ZERO)
	check(enc.hull, 3, "body contact starting while immune costs no hull")
	check(enemy.in_body_contact, true, "the continuous contact is tracked")
	var blocks := events_of(enc.events, &"immune_block")
	check(blocks.size(), 1, "body contact under immunity shows one local reaction")
	if blocks.size() == 1:
		check(blocks[0].cause, &"body", "body immune block cause")
	var total_hits := 0
	var total_blocks := blocks.size()
	for i in 70:
		enc.step(Vector2.ZERO)
		total_hits += events_of(enc.events, &"hull_hit").size()
		total_blocks += events_of(enc.events, &"immune_block").size()
	check(total_hits, 0, "a contact begun under immunity never hurts later in the same ram")
	check(total_blocks, 1, "continuous immune contact does not spam reactions")
	check(enc.hull, 3, "hull stays full through the absorbed ram")
	enc.step(Vector2(120, 0))
	check(enemy.in_body_contact, false, "separation clears the contact flag")
	enc.step(Vector2.ZERO)
	enc.step(Vector2(-120, 0))
	check(enc.hull, 2, "a fresh body contact outside immunity hurts")
	check(events_of(enc.events, &"hull_hit").size(), 1, "fresh ram emits one hull_hit")


func test_stripe_overlap_while_immune_marks_once_and_hurts_nothing() -> void:
	var stage := bare_stage()
	stage.start = Vector2(180, 520)
	var unshielded := Encounter.new(stage, LATCH)
	unshielded.stripes.append(_active_stripe(180.0, 150.0, true))
	unshielded.step(Vector2.ZERO)
	check(unshielded.hull, 2, "the live beam hits an unshielded fighter")
	unshielded.step(Vector2.ZERO)
	check(events_of(unshielded.events, &"immune_block").size(), 0, "the same beam does not show a block after dealing damage")
	var enc := Encounter.new(stage, LATCH)
	enc.immune_ticks = 60
	enc.stripes.append(_active_stripe(180.0, 150.0, true))
	enc.step(Vector2.ZERO)
	check(enc.hull, 3, "active beam overlap while immune costs no hull")
	var blocks := events_of(enc.events, &"immune_block")
	check(blocks.size(), 1, "beam overlap under immunity shows one local reaction")
	if blocks.size() == 1:
		check(blocks[0].cause, &"stripe", "beam immune block cause")
	enc.step(Vector2.ZERO)
	check(events_of(enc.events, &"immune_block").size(), 0, "stripe immune reaction does not repeat every tick")
	check(enc.hull, 3, "beam again costs no hull while immune")


func test_simultaneous_bullet_body_and_active_beam_cost_one_hull() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 540.0}]
	var enc := Encounter.new(stage, LATCH)
	enc.enemies[0].health = 100000
	_add_static_shot(enc, &"sentry", Vector2(180, 520))
	enc.stripes.append(_active_stripe(180.0, 150.0, true))
	enc.step(Vector2.ZERO)
	check(enc.hull, 2, "bullet + body + active beam cost one hull point")
	check(enc.immune_ticks, 60, "simultaneous hit grants 60 ticks of immunity")
	check(events_of(enc.events, &"hull_hit").size(), 1, "one hull_hit event for simultaneous hazards")
	check(enc.enemies[0].destroyed, false, "the colliding enemy stays intact")
	enc.step(Vector2.ZERO)
	check(enc.hull, 2, "the next immune tick loses no more hull")


func test_lost_body_frame_keeps_enemy_frozen_and_new_run_is_clean() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 540.0, "leave_tick": 1}]
	var enc := Encounter.new(stage, LATCH)
	enc.enemies[0].health = 100000
	enc.hull = 1
	enc.step(Vector2.ZERO)
	check(enc.outcome, Encounter.Outcome.LOST, "fatal body ram loses the run")
	check(enc.hull, 0, "last hull point is spent")
	check(enc.enemies.size(), 1, "lethal colliding enemy stays even past its leave tick")
	if enc.enemies.size() == 1:
		check(enc.enemies[0].health, 100000, "held enemy is intact")
	var fatal := events_of(enc.events, &"hull_hit")
	check(fatal.size(), 1, "one fatal hull_hit")
	if fatal.size() == 1:
		check(fatal[0].cause, &"body", "fatal hit names the body cause")
		check(int(fatal[0].get("enemy_id", -1)), enc.enemies[0].id, "fatal hit names the held enemy")
	var ended := enc.ticks
	var frozen_events := enc.events.size()
	for i in 20:
		enc.step(Vector2(60, 0))
	check(enc.ticks, ended, "LOST freezes the clock")
	check(enc.hull, 0, "LOST never takes phantom hits")
	check(enc.enemies.size(), 1, "held enemy stays through frozen steps")
	check(enc.events.size(), frozen_events, "no phantom events after LOST")
	var fresh := Encounter.new(stage, LATCH)
	check(fresh.hull, 3, "new encounter restores full hull")
	check(fresh.immune_ticks, 0, "new encounter clears immunity")
	check(fresh.prev_ship, fresh.ship, "new encounter resets prev_ship")
	check(fresh.enemies[0].in_body_contact, false, "new encounter clears body contact")


func test_main_holds_body_loss_enemy_and_clears_on_retry() -> void:
	var main: Node = await start_main()
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 540.0, "leave_tick": 1}]
	main._select_fighter(0)
	main._start_run(LATCH, stage, 1, false, false, 0)
	await process_frame
	main.encounter.hull = 1
	main.advance_tick()
	check(main.screen, Main.Screen.LOST, "fatal body contact enters LOST")
	check(main.encounter.outcome, Encounter.Outcome.LOST, "outcome is LOST")
	check(main.encounter.enemies.size(), 1, "colliding enemy is visible during the loss hold")
	var held_fx := 0
	var cause: StringName = &""
	for fx in main.arena.effects:
		if fx.kind == &"hull_hit":
			held_fx += 1
			cause = fx.get("cause", &"")
	check(held_fx, 1, "one causal hull_hit spark on the loss frame")
	check(cause, &"body", "held spark records the body cause")
	var lost_tick: int = main.encounter.ticks
	for i in 48:
		main.advance_tick()
	check(main.screen, Main.Screen.LOST, "hold stays on the LOST screen")
	check(main.encounter.ticks, lost_tick, "encounter stays frozen through the hold")
	check(main.encounter.enemies.size(), 1, "colliding enemy remains on the held frame")
	check(main.hud.menu.lost_ready, true, "Retry becomes live after the hold")
	var retry: Vector2 = main.hud.menu.hit_rect(&"retry").get_center()
	tap(0, retry)
	check(main.screen, Main.Screen.PLAYING, "Retry starts W1 immediately")
	check(main.encounter.hull, 3, "Retry restores full hull")
	check(main.encounter.immune_ticks, 0, "Retry clears immunity")
	check(main.arena.effects.size(), 0, "Retry drops the held hit effect")
	check(main.encounter.stripes.size(), 0, "Retry has no leftover stripe")
	main.free()


func test_opening_parked_start_survives_but_ramming_a_scout_loses_before_0_34() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		var parked := Encounter.new(null, fighter, 0)
		var guard := 0
		while parked.ticks < 2040 and parked.outcome == Encounter.Outcome.RUNNING and guard < 2040:
			parked.step(Vector2.ZERO)
			guard += 1
		check(parked.outcome, Encounter.Outcome.RUNNING, "%s parked at start is alive at 0:34" % fighter.id)
		check(parked.hull, 1, "%s parked at start takes only the two opening shots" % fighter.id)
		var ram := Encounter.new(null, fighter, 0)
		ram.step(Vector2(-90, 0))  # move to x 90 over the crossing scout line
		var rams := 0
		guard = 0
		while ram.outcome == Encounter.Outcome.RUNNING and ram.ticks < 2040 and guard < 2040:
			ram.step(Vector2.ZERO)
			guard += 1
			for event in events_of(ram.events, &"hull_hit"):
				if event.cause == &"body":
					rams += 1
		check(ram.outcome, Encounter.Outcome.LOST, "%s deliberate opening crash can lose before 0:34" % fighter.id)
		check(ram.ticks < 2040, true, "%s deliberate loss happens before 0:34 (tick %d)" % [fighter.id, ram.ticks])
		check(rams >= 2, true, "%s opening loss includes body ram damage" % fighter.id)


func test_direct_scout_pass_at_x200_through_ship_at_x180_hurts_and_can_lose() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		var one_stage := bare_stage()
		one_stage.start = Vector2(180, 520)
		one_stage.scout_health = 100000
		one_stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"drop", "x": 200.0, "y": 0.0}]
		var one := Encounter.new(one_stage, fighter)
		var guard := 0
		var one_hits: Array = []
		while one.ticks < 240 and one.outcome == Encounter.Outcome.RUNNING and guard < 300:
			one.step(Vector2.ZERO)
			guard += 1
			for event in events_of(one.events, &"hull_hit"):
				one_hits.append(event.cause)
		check(one.hull, 2, "%s: scout falling at x 200 through ship x 180 hurts" % fighter.id)
		check(one_hits, [&"body"], "%s: one direct pass gives exactly one body hit" % fighter.id)
		check(one.outcome, Encounter.Outcome.RUNNING, "%s: one direct pass costs one hull point" % fighter.id)
		# Three separated direct passes cost all three hull points and can lose.
		var stage := bare_stage()
		stage.start = Vector2(180, 520)
		stage.scout_health = 100000
		stage.spawns = [
			{"tick": 0, "kind": &"scout", "move": &"drop", "x": 200.0, "y": 0.0},
			{"tick": 250, "kind": &"scout", "move": &"drop", "x": 200.0, "y": 0.0},
			{"tick": 500, "kind": &"scout", "move": &"drop", "x": 200.0, "y": 0.0},
		]
		var enc := Encounter.new(stage, fighter)
		var causes: Array = []
		guard = 0
		while enc.outcome == Encounter.Outcome.RUNNING and enc.ticks < 900 and guard < 900:
			enc.step(Vector2.ZERO)
			guard += 1
			for event in events_of(enc.events, &"hull_hit"):
				causes.append(event.cause)
		check(enc.outcome, Encounter.Outcome.LOST, "%s: three scout passes at x 200 can lose the run" % fighter.id)
		check(enc.hull, 0, "%s: all three hull points are spent by the passes" % fighter.id)
		check(causes, [&"body", &"body", &"body"], "%s: each pass is a body hit" % fighter.id)
		check(enc.ticks < 900, true, "%s: loss by direct scout passes is bounded" % fighter.id)


func test_prev_positions_reset_on_spawn_and_new_encounter() -> void:
	var stage := bare_stage()
	stage.spawns = [
		{"tick": 0, "kind": &"scout", "move": &"drop", "x": 100.0, "y": 0.0},
		{"tick": 1, "kind": &"scout", "move": &"drop", "x": 200.0, "y": 0.0},
	]
	var enc := Encounter.new(stage, LATCH)
	check(enc.prev_ship, enc.ship, "prev_ship starts at the ship")
	var first: Encounter.Enemy = enc.enemies[0]
	check(first.position, Vector2(100, 0), "first enemy spawns at its entry point")
	check(first.prev_position, Vector2(100, 0), "spawned enemy prev_position is its position, not zero")
	enc.step(Vector2.ZERO)
	check(enc.enemies.size(), 2, "second enemy spawns on tick 1")
	check(first.prev_position, Vector2(100, 0), "existing enemy swept from its spawn row")
	check_near(first.position.y, 160.0 / 60.0, 0.001, "existing enemy moved one tick")
	var second: Encounter.Enemy = enc.enemies[1]
	check(second.prev_position, Vector2(200, 0), "newly spawned enemy records its own spawn position")
	check_near(second.position.y, 160.0 / 60.0, 0.001, "newly spawned enemy moved once")
	var fresh := Encounter.new(stage, LATCH)
	check(fresh.prev_ship, fresh.ship, "fresh encounter resets prev_ship")
	check(fresh.enemies[0].prev_position, fresh.enemies[0].position, "fresh encounter resets enemy prev_position")
	check(fresh.hull, 3, "fresh encounter hull is full")
	check(fresh.immune_ticks, 0, "fresh encounter immunity is zero")


func test_sentry_fire_tick_shot_has_no_origin_sweep_and_hits_swept_muzzle() -> void:
	# A shot fired on the fire tick stores prev_position = position, not zero.
	var far_stage := bare_stage()
	far_stage.hover_ticks = 0
	far_stage.start = Vector2(330, 300)
	far_stage.spawns = [{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 300.0,
		"flashes": PackedInt32Array([1])}]
	var far_enc := Encounter.new(far_stage, LATCH)
	for i in 37:
		far_enc.step(Vector2.ZERO)
	check(far_enc.ticks, 37, "reached the sentry fire tick")
	check(far_enc.enemy_shots.size(), 1, "sentry fired one shot")
	if far_enc.enemy_shots.size() == 1:
		var fired: Encounter.EnemyShot = far_enc.enemy_shots[0]
		check(fired.prev_position, fired.position, "new shot prev_position equals its spawn position")
		check(fired.position, Vector2(180, 300), "shot spawns at the sentry muzzle")
	check(far_enc.hull, 3, "no phantom sweep from the origin on the fire tick")
	# Same sentry firing at a ship that sweeps across the muzzle on that tick.
	var sweep_stage := bare_stage()
	sweep_stage.hover_ticks = 0
	sweep_stage.start = Vector2(100, 300)
	sweep_stage.spawns = [{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 300.0,
		"flashes": PackedInt32Array([1])}]
	var sweep_enc := Encounter.new(sweep_stage, LATCH)
	for i in 36:
		sweep_enc.step(Vector2.ZERO)
	check(sweep_enc.enemy_shots.size(), 0, "no shot before the flash ends")
	sweep_enc.step(Vector2(65, 0))  # tick 37: ship x 100 -> 165, shot fires at x 180
	check(sweep_enc.ticks, 37, "fire tick with swept drag")
	check(sweep_enc.hull, 2, "shot fired at the muzzle hits a ship sweeping across it")
	var hits := events_of(sweep_enc.events, &"hull_hit")
	check(hits.size(), 1, "one hull_hit on fire-tick muzzle sweep")
	if hits.size() == 1:
		check(hits[0].cause, &"sentry", "muzzle shot wins cause over simultaneous body contact")
		check(hits[0].at, Vector2(180, 300), "fire-tick causal point is the muzzle")


func test_field_log_threats_copy_matches_solid_hull_and_local_charge() -> void:
	var threats: Array = Array(FIELD_LOG.THREATS)
	check(threats.size(), 5, "five threat dossier rows remain")
	var all := ""
	for entry: Array in threats:
		var body: String = String(entry[1])
		all += " " + body
		check(body.find("CLEAR THE STRIPED LANE") < 0, true, "%s no longer says clear the striped lane" % entry[0])
		check(body.find("STRIPED") < 0, true, "%s has no striped-lane wording" % entry[0])
		var lines: PackedStringArray = FIELD_LOG._wrap(body, 13, 234.0)
		check(lines.size() <= 4, true, "%s copy fits 360px width in <=4 lines at 13px (%d)" % [entry[0], lines.size()])
	check(all.find("CONTACT") >= 0, true, "threat copy explains solid body contact")
	check(all.find("GLOWS") >= 0, true, "threat copy explains the local charge glow")
	check(all.find("BEAM") >= 0, true, "threat copy explains the active lane beam")
