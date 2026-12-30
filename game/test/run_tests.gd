extends SceneTree
## Runs every test_ method below and exits 1 if any check or script fails.


class ErrorCounter extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			errors += 1


const SHIPPED: Array[Fighter] = [
	preload("res://fighters/latch.tres"),
	preload("res://fighters/rail_sweeper.tres"),
	preload("res://fighters/viper.tres"),
]
const DIFFICULTY_LIST: Array[Difficulty] = [
	preload("res://difficulties/easy.tres"),
	preload("res://difficulties/normal.tres"),
	preload("res://difficulties/hard.tres"),
]
const FIELD_LOG = preload("res://field_log.gd")
const BOUNDED = preload("res://test/bounded_pilot.gd")

## Rule fixtures fly these rigs: the shipped guns on a three-hull craft with no
## speed limit, so one drag can place the ship. Real hull and speed limits are
## tested on SHIPPED.
var LATCH := _rig(SHIPPED[0])
var SWEEPER := _rig(SHIPPED[1])

var checks := 0
var failures := 0


static func _rig(fighter: Fighter) -> Fighter:
	var rig: Fighter = fighter.duplicate()
	rig.max_hull = 3
	rig.speed_percent = 100000
	return rig


## Runs every test. After `--`, `--shard=2/4` runs every fourth test from the
## second, so four processes cover the suite, and `--only=text` filters by name.
func _initialize() -> void:
	var log_errors := ErrorCounter.new()
	OS.add_logger(log_errors)
	var shard := 0
	var shards := 1
	var only := ""
	var isolated := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shard="):
			var parts := arg.trim_prefix("--shard=").split("/")
			if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() \
					or int(parts[0]) <= 0 or int(parts[0]) > int(parts[1]):
				printerr("Use --shard=N/M with 1 <= N <= M.")
				quit(1)
				return
			shard = int(parts[0]) - 1
			shards = int(parts[1])
		elif arg.begins_with("--suite="):
			isolated = arg.trim_prefix("--suite=")
			if not isolated.is_valid_identifier() or not isolated.ends_with("_tests"):
				printerr("Use --suite=name_tests for res://test/name_tests.gd.")
				quit(1)
				return
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	# Let the tree start first, so no scene under test ticks on its own.
	root.size = Vector2i(720, 1280)
	for i in 2:
		await process_frame
	var index := 0
	var suites: Array[Object] = []
	var names := registered_suites()
	if isolated.is_empty():
		suites.append(self)
	else:
		names.assign([isolated])
	for suite_name in names:
		var script: GDScript = load("res://test/%s.gd" % suite_name)
		if script == null or not script.can_instantiate():
			printerr("%s.gd does not load" % suite_name)
			quit(1)
			return
		var instance: RefCounted = script.new()
		instance.t = self
		suites.append(instance)
	for suite in suites:
		for method in suite.get_method_list():
			if method.name.begins_with("test_"):
				index += 1
				if (index - 1) % shards != shard or (only != "" and not only in method.name):
					continue
				var began := Time.get_ticks_msec()
				await suite.call(method.name)
				print("%s %d ms" % [method.name, Time.get_ticks_msec() - began])
	OS.remove_logger(log_errors)
	# Let the audio dummy driver release stopped playbacks before quitting.
	await create_timer(0.15).timeout
	for i in 4:
		await process_frame
	print("%d checks, %d failed, %d errors" % [checks, failures, log_errors.errors])
	quit(1 if checks == 0 or failures > 0 or log_errors.errors > 0 else 0)


## Test-only manifest. Never load test code from the production catalog.
static func registered_suites() -> Array[String]:
	return [
		"campaign_tests", "foundation_tests", "progress_tests",
		"solar_furnace_tests", "ghost_fleet_tests", "event_horizon_tests",
		"challenge_tests", "arcade_data_tests", "session_notes_tests",
		"impact_tests", "arcade_flow_tests", "arcade_layout_tests", "keyboard_tests",
	]


## Factories create a fresh untuned stage and a pilot with drag(encounter) per run.
func fly_rank_one(stage_factory: Callable, pilot_factory: Callable, level: int) -> void:
	var difficulty := DIFFICULTY_LIST[level]
	for fighter in SHIPPED:
		for mode in 2:
			var stage := difficulty.tune_stage(stage_factory.call())
			var enc := Encounter.new(stage, fighter, mode)
			var pilot: RefCounted = pilot_factory.call()
			var peak := 0.0
			while enc.outcome == Encounter.Outcome.RUNNING and enc.ticks < 14400:
				var drag: Vector2 = pilot.drag(enc)
				peak = maxf(peak, drag.length())
				enc.step(drag)
			var label := "%s %s gun %d %s" % [stage.title, fighter.id, mode, difficulty.id]
			check(peak <= 6.001, true, label + " pilot respects 360 units/s")
			check([enc.outcome, enc.rank], [Encounter.Outcome.WON, 1], label + " wins at rank 1")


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
	main.progress_store = ProgressStore.memory()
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
		var encounter := Encounter.new(bare_stage(), LATCH)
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


func test_relative_shot_sweeps_include_target_edges_in_both_directions() -> void:
	var low := Vector2(30, 20)
	var high := Vector2(40, 50)
	for pair in [
		[Vector2(35, 40), Vector2(35, 40), true], # stationary inside
		[Vector2(40, 50), Vector2(40, 50), true], # stationary corner
		[Vector2(40.001, 50), Vector2(40.001, 50), false],
		[Vector2(25, 50), Vector2(55, 50), true], # sliding on an edge
		[Vector2(25, 50.01), Vector2(55, 50.01), false],
		[Vector2(24, 26), Vector2(35, 15), true], # touches just the upper left
		[Vector2(24, 25.99), Vector2(35, 14.99), false],
		[Vector2(35, -90), Vector2(35, 200), true], # tunnels across the target
		[Vector2(10, 0), Vector2(80, 90), true],
		[Vector2(15, 55), Vector2(45, 49.5), false], # boxes overlap, paths miss
	]:
		check(Encounter._segment_intersects_rect(pair[0], pair[1], low, high), pair[2], str(pair))
		check(Encounter._segment_intersects_rect(pair[1], pair[0], low, high), pair[2], "reverse " + str(pair))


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
	# Muzzle at y 482: each shot fires 36 ticks after its flash and hits 2 ticks later.
	var stage := target_stage(&"sentry", Vector2(180, 460), 1000, {"flashes": PackedInt32Array([10, 71, 132])})
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 169)
	check(encounter.outcome, Encounter.Outcome.RUNNING, "still flying with one hull point")
	check(encounter.hull, 1, "two hits so far")
	step_until(encounter, 170)
	check(encounter.hull, 0, "no hull left")
	check(encounter.outcome, Encounter.Outcome.LOST, "the run is lost")
	var ended := encounter.ticks
	check(ended, 170, "lost on the tick the third shot reaches the solid nose")
	var fatal := events_of(encounter.events, &"hull_hit")
	check(fatal.size(), 1, "one fatal hull_hit")
	if fatal.size() == 1:
		check(fatal[0].cause, &"sentry", "fatal cause names the sentry shot")
		check(fatal[0].damage, 1, "fatal standard shot damage 1")
		check(fatal[0].has("lethal_shot"), true, "lethal sentry shot stays referenced on the loss frame")
		if fatal[0].has("lethal_shot"):
			var lethal: Encounter.EnemyShot = fatal[0].lethal_shot
			check(lethal.kind, &"sentry", "lethal shot kind sentry")
			check(lethal.position, fatal[0].at, "lethal shot sits at its hit point")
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
		# Warning starts tick 26, strike ticks 86..100 from the battery muzzle at (100, 150).
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 100.0, "y": 130.0, "warnings": PackedInt32Array([26])},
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
		[1370, &"scout", &"flank", 244.0], [1590, &"scout", &"flank", 116.0],
		[1800, &"scout", &"drop", 95.0], [1800, &"scout", &"drop", 265.0],
		[1800, &"sentry", &"hover", 332.0],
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
	check(actual.size(), expected.size(), "opening has 17 entries")
	check(actual, expected, "opening entries at their listed ticks")


func test_sentry_pose_tracks_then_holds_through_reversal_and_kick() -> void:
	var enc := Encounter.new(null, SHIPPED[0])
	step_until(enc, 208)
	var gun: Encounter.Enemy = enc.enemies.filter(func(n): return n.kind == &"sentry")[0]
	var approach := gun.position.y - gun.prev_position.y
	enc.step(Vector2.ZERO)
	check(gun.position.y, 150.0, "settles at the authored height")
	check(approach > 150.0 - gun.prev_position.y and approach < 0.5, true, "brakes into hover")
	var muzzle := enc.enemy_muzzles(gun)[0]
	for i in 20:
		enc.step(Vector2(-6, 0))
		check(enc.sentry_pose(gun, muzzle, 0), (enc.ship - muzzle).normalized(), "tracks before lock")
	step_until(enc, 299)
	var locked := (enc.ship - muzzle).normalized()
	for tick in range(300, 343):
		enc.step(Vector2(6, 0))
		check(enc.sentry_pose(gun, muzzle, 0), locked, "holds the old bearing at %d" % tick)
		check(gun.flashing, tick < 336, "warning ends exactly on release")
		if tick == 336:
			check(enc.enemy_shots[0].position, muzzle, "emits at the visible socket")
			check(enc.enemy_shots[0].velocity, locked * enc.stage.sentry_shot_speed, "no late retarget")
	step_until(enc, 356)
	check(enc.sentry_pose(gun, muzzle, 0).x > 0, true, "reacquires after recoil")
	enc.ship = muzzle
	check(enc.sentry_pose(gun, muzzle, 0), Vector2.DOWN, "finite coincident fallback")


func test_flank_split_sweeps_and_exits_without_firing() -> void:
	var stage := bare_stage()
	stage.spawns = [
		{"tick": 0, "kind": &"scout", "move": &"flank", "x": 116.0},
		{"tick": 0, "kind": &"scout", "move": &"flank", "x": 244.0},
	]
	var enc := Encounter.new(stage, SHIPPED[0])
	var left := enc.enemies[0]
	var right := enc.enemies[1]
	var velocity := Vector2(0, 2)
	var fastest := 0.0
	var middle := Vector2.ZERO
	var motion := Vector2.ZERO
	while enc.enemies.size() == 2 and enc.ticks < 214:
		enc.step(Vector2.ZERO)
		enc.friendly_shots.clear()
		var delta := left.position - left.prev_position
		check_near(left.position.x + right.position.x, 360.0, 0.001, "mirrored split")
		check(delta.distance_to(velocity) < 0.25, true, "continuous turns at age %d" % left.move_ticks)
		velocity = delta
		if delta.length() > fastest:
			fastest = delta.length()
			middle = (left.position + left.prev_position) * 0.5
			motion = delta
		check(enc.enemy_shots.size(), 0, "unarmed")
	check(enc.enemies.size(), 0, "both peel through the edges")
	check(left.position.x <= 0 and right.position.x >= 360 and fastest > 5, true, "fast lateral exit")
	# Tangent graze of the nose at the fastest segment. Neither endpoint hits.
	var normal := Vector2(-motion.y, motion.x).normalized()
	var corner := Vector2(-14, -14 - stage.nose_offset) + normal * (stage.hit_radius - 0.05)
	enc.ship = middle - corner
	enc.prev_ship = enc.ship
	left.position = middle - motion * 0.5
	left.prev_position = left.position
	check(enc._body_touches(left), false, "before graze")
	left.position += motion
	check(enc._body_touches(left), true, "sweep catches the intervening contact")
	check(left.in_body_contact, false, "after graze")


func test_flank_replay_through_two_retries() -> void:
	var main: Node = await start_flight()
	var reference := []
	var inputs := PackedVector2Array()
	var pilot := BOUNDED.new()
	pilot.collects = true
	for run in 3:
		var trace := []
		var covered := false
		for tick in 2600:
			if run == 0:
				if tick < 2250:
					inputs.append(pilot.drag(main.encounter))
				else:
					var lane := 45.0 if tick < 2590 else 165.0
					inputs.append(Vector2(clampf(lane - main.encounter.ship.x, -6, 6), 0))
			main._drag = inputs[tick]
			main.advance_tick()
			if tick % (30 + run * 13) == 0:
				await process_frame
			if tick >= 2459:
				var positions := PackedVector2Array()
				for enemy in main.encounter.enemies:
					if enemy.motion == &"flank":
						positions.append(enemy.position)
				trace.append([positions, main.encounter.events.duplicate()])
				for event in main.encounter.events:
					if event.type == &"sentry_fired":
						covered = not positions.is_empty()
		check(covered, true, "live dive during the twin release")
		check(main.encounter.ticks, 2600, "replay survives through the dive")
		if run == 0:
			reference = trace
		else:
			check(trace == reference, true, "same paths and events at a different redraw cadence")
		if run < 2:
			main._enter_lost()
			tick_main(main, main.LOST_HOLD_TICKS)
			main._retry()
	main.free()


func test_skiff_followup_and_parked_release() -> void:
	for fighter in SHIPPED:
		for mode in 2:
			var parked := Encounter.new(null, fighter, mode)
			var releases := []
			var flashes := []
			while parked.ticks < 2040 and parked.outcome == Encounter.Outcome.RUNNING:
				parked.step(Vector2.ZERO)
				for event in parked.events:
					if event.type == &"sentry_flash":
						flashes.append(parked.ticks)
					elif event.type == &"sentry_fired":
						releases.append(parked.ticks)
			check([parked.ticks, parked.max_hull - parked.hull], [2040, 2], "two parked hits")
			check(flashes, [300, 720, 1950], "third warning with autofire on")
			check(releases, [336, 756, 1986], "third release before practice ends")
			var enc := Encounter.new(null, fighter, mode)
			var hunter := BOUNDED.new()
			hunter.dodges = false
			hunter.collects = true
			var empty := 0
			var longest := 0
			while enc.ticks < 1799 and enc.outcome == Encounter.Outcome.RUNNING:
				enc.step(hunter.drag(enc))
				if enc.ticks < 1200:
					continue
				empty += 1
				for enemy in enc.enemies:
					if enc._enemy_hittable(enemy) and enemy.position.y < enc.ship.y:
						empty = 0
						break
				longest = maxi(empty, longest)
			check([enc.ticks, enc.rank], [1799, 2], "cell caught before W4")
			check(longest <= 180, true, "%s longest W3 lull %d" % [fighter.mode_id(mode), longest])


func test_w1_mixes_crossing_scouts_and_one_sentry_shot() -> void:
	var encounter := Encounter.new(null, LATCH)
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
	check(main.encounter.fighter, SHIPPED[1], "opening uses the fighter picked by the debug switch")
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
	check(main.encounter.hull, 2, "only the two opening shots land by 0:34")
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
	check_fresh_run(main, SHIPPED[1], "opening retry")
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
	drag_event(0, Vector2(110, 600), Vector2(10, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(190, 520), "a new touch steers the retried run")
	check(main.opening_mode, true, "opening practice continues on Retry")
	main.free()


func test_opening_parked_at_start_is_never_lost_and_freezes() -> void:
	var main: Node = await start_main()
	main.start_opening()
	tick_main(main, 2040)
	check(main.encounter.outcome, Encounter.Outcome.RUNNING, "parked at start: not lost by 0:34")
	check(main.encounter.hull, main.encounter.max_hull - 2, "two opening shots hit")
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
		[1370, &"scout", &"flank", 244.0, &""], [1590, &"scout", &"flank", 116.0, &""],
		[1800, &"scout", &"drop", 95.0, &""], [1800, &"scout", &"drop", 265.0, &""],
		[1800, &"sentry", &"hover", 332.0, &""],
		[1980, &"scout", &"drop", 95.0, &""], [1980, &"scout", &"drop", 265.0, &""],
		[2100, &"turret", &"rail_anchor", 292.0, &""],
		[2460, &"sentry", &"hover", 180.0, &"twin_sentry"],
		[2460, &"scout", &"flank", 116.0, &""], [2460, &"scout", &"flank", 244.0, &""],
		[2490, &"scout", &"drop", 95.0, &"weaver"], [2490, &"scout", &"drop", 265.0, &"weaver"],
		[2730, &"asteroid", &"drift", 105.0, &"large"], [2940, &"asteroid", &"drift", 265.0, &"small"],
		[3120, &"scout", &"drop", 180.0, &"bulwark"], [3190, &"battery", &"hover", 180.0, &""],
		[3450, &"asteroid", &"drift", 295.0, &"small"],
		[3570, &"scout", &"drop", 120.0, &""], [3720, &"scout", &"drop", 265.0, &"weaver"],
		[3900, &"turret", &"rail_anchor", 68.0, &""],
		[3900, &"battery", &"hover", 300.0, &"carriage_battery"],
		[3990, &"scout", &"drop", 180.0, &""],
		[4230, &"asteroid", &"drift", 180.0, &"large"],
		[4320, &"scout", &"cross_right", 340.0, &""],
		[4440, &"scout", &"drop", 200.0, &"weaver"], [4630, &"scout", &"flank", 244.0, &""],
		[4800, &"scout", &"drop", 120.0, &"bulwark"], [4860, &"skiff", &"skiff_down", 300.0, &"escort"],
		[4890, &"sentry", &"hover", 120.0, &"twin_sentry"],
		[5310, &"asteroid", &"drift", 185.0, &"small"],
		[5400, &"scout", &"drop", 30.0, &""], [5400, &"scout", &"cross_right", 340.0, &""],
		[5430, &"sentry", &"hover", 30.0, &"twin_sentry"],
		[5520, &"asteroid", &"drift", 110.0, &"small"],
		[5880, &"turret", &"rail_anchor", 136.0, &"siege_tower"],
		[5904, &"scout", &"drop", 156.0, &"bulwark"],
		[5965, &"sentry", &"hover", 260.0, &"twin_sentry"],
		[5970, &"scout", &"cross_left", 20.0, &""],
		[6090, &"asteroid", &"drift", 205.0, &"large"],
		[6360, &"scout", &"drop", 265.0, &"weaver"],
	]


func test_full_spawn_list_matches_trd_at_listed_ticks_in_both_fighters_and_ranks() -> void:
	var expected: Array = expected_full_spawn_list()
	check(expected.size(), 51, "T9 lists 51 scheduled entries")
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
				check(actual.size(), 51, label + ": 51 entries before 1:50")
				check(actual, expected, label + ": entries at listed ticks")
				var kinds := {&"scout": 0, &"sentry": 0, &"battery": 0, &"skiff": 0, &"turret": 0, &"asteroid": 0}
				for item: Array in actual:
					kinds[item[1]] += 1
				check(kinds, {&"scout": 30, &"sentry": 7, &"battery": 2, &"skiff": 2, &"turret": 3, &"asteroid": 7},
					label + ": 30/7/2/2/3/7 mix")
				check(variants, {&"": 29, &"weaver": 5, &"bulwark": 3, &"twin_sentry": 4,
					&"carriage_battery": 1, &"escort": 1, &"siege_tower": 1, &"small": 4, &"large": 3},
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
	var turret_ticks: Array[int] = []
	var stripe_ticks: Array[int] = []
	var prev_attack_end := -1000
	var wave_starts: Array = [0, 540, 1200, 1800, 3120, 3900, 4800, 5880]
	var wave_peaks: Array = [0, 0, 0, 0, 0, 0, 0, 0]
	for i in 6600:
		encounter.step(Vector2.ZERO)
		encounter.hull = 3
		for enemy in encounter.enemies:
			enemy.health = enemy.max_health
		max_enemies = maxi(max_enemies, encounter.enemies.size())
		if encounter.ticks < 6600:
			var wave: int = wave_starts.bsearch(encounter.ticks, false) - 1
			wave_peaks[wave] = maxi(wave_peaks[wave], encounter.enemies.size())
		var armed := 0
		for enemy in encounter.enemies:
			if enemy.kind == &"sentry" or enemy.kind == &"battery" or enemy.kind == &"turret":
				armed += 1
		max_armed = maxi(max_armed, armed)
		var active_warnings := 0
		for enemy in encounter.enemies:
			if (enemy.kind == &"sentry" and enemy.flashing) or (enemy.kind == &"turret" and (enemy.charging or enemy.burst_left > 0)):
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
					check(encounter.ticks - int(entered_tick[event.enemy_id]) >= (90 if bool(event.twin) else 150), true,
						"plain sentry waits 2.5 s and a twin 1.5 s after entry at tick %d" % encounter.ticks)
					check(encounter.ticks >= prev_attack_end + 15, true, "warning starts >= 0.25 s after last ended (tick %d)" % encounter.ticks)
					prev_attack_end = encounter.ticks + encounter.stage.sentry_flash_ticks
				&"turret_charge":
					turret_ticks.append(encounter.ticks)
					warnings += 1
					check(encounter.ticks - int(entered_tick[event.enemy_id]) >= 60, true,
						"tower settles 1.0 s before its first charge at tick %d" % encounter.ticks)
					check(encounter.ticks >= prev_attack_end + 15, true, "tower warning starts >= 0.25 s after last ended (tick %d)" % encounter.ticks)
					prev_attack_end = encounter.ticks + int(event.charge_ticks) + (20 if event.variant == &"" else 0)
				&"turret_fired":
					check(encounter.ticks <= prev_attack_end, true, "no round after the sweep's last due tick %d" % encounter.ticks)
				&"stripe_warning":
					if bool(event.harmful):
						stripe_ticks.append(encounter.ticks)
						warnings += 1
						check(encounter.ticks - int(entered_tick[event.owner_id]) >= 60, true,
							"battery settles 1.0 s before warning at tick %d" % encounter.ticks)
						check(encounter.ticks >= prev_attack_end + 15, true, "warning starts >= 0.25 s after last ended (tick %d)" % encounter.ticks)
						prev_attack_end = encounter.ticks + encounter.stage.stripe_warning_ticks + encounter.stage.stripe_strike_ticks
	check(max_enemies <= 6, true, "at most six scheduled enemies on screen (saw %d)" % max_enemies)
	check(max_armed <= 2, true, "at most two armed enemies on screen (saw %d)" % max_armed)
	check(max_enemies, 6, "W7 reaches six scheduled enemies on screen")
	check(wave_peaks, [4, 4, 2, 6, 5, 5, 6, 5], "peak on screen in each wave matches T16")
	check(max_armed, 2, "W4/W6/W8 reach two armed enemies")
	check(warnings, 37, "37 warnings: 17 sentry flashes, 10 tower charges, 10 emitter beams")
	check(sentry_ticks, [300, 720, 1950, 2555, 2665, 2775, 4980, 5090, 5200, 5310, 5520, 5625, 5725, 6055, 6205, 6355, 6505], "T9 sentry flash schedule")
	check(turret_ticks, [2190, 2340, 2475, 3990, 4165, 4340, 5960, 6110, 6260, 6410], "T9 tower charge schedule")
	check(stripe_ticks, [3265, 3400, 3535, 3670, 3790, 4070, 4245, 4420, 4560, 4690], "T9 battery warning schedule")


func test_lone_battery_warns_from_its_own_muzzle_and_never_snaps_to_lanes() -> void:
	for start_x: float in [100.0, 300.0]:
		var stage := bare_stage()
		stage.start = Vector2(start_x, 520)
		stage.hover_ticks = 0
		stage.battery_health = 1000
		stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
			"warnings": PackedInt32Array([100, 220, 340])}]
		var enc := Encounter.new(stage, LATCH)
		var centers: Array = []
		var tops: Array = []
		var widths: Array = []
		var strike_centers: Array = []
		for i in 360:
			enc.step(Vector2.ZERO)
			for event in events_of(enc.events, &"stripe_warning"):
				centers.append(float(event.center_x))
				tops.append(float(event.top))
				widths.append(float(event.width))
			for event in events_of(enc.events, &"stripe_strike"):
				strike_centers.append(float(event.center_x))
		check(centers, [300.0, 300.0, 300.0], "battery warnings stay at emitter x 300 for ship x %s" % start_x)
		check(tops, [150.0, 150.0, 150.0], "battery warning top is muzzle y 150")
		check(widths, [40.0, 40.0, 40.0], "battery beam width is 40")
		check(strike_centers, [300.0, 300.0], "two strikes landed from x 300 by tick 360")
		check(enc.hull, 1 if start_x == 300.0 else 3,
			"only a ship under the x300 muzzle is struck twice (hull for start %s)" % start_x)


func test_stripe_keeps_its_emitter_origin_after_the_ship_moves() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
		"warnings": PackedInt32Array([50])}]
	var encounter := Encounter.new(stage, LATCH)
	step_until(encounter, 50)
	check(encounter.stripes.size(), 1, "warning started")
	var center: float = encounter.stripes[0].center_x
	var stripe_top: float = encounter.stripes[0].top
	var width: float = encounter.stripes[0].width
	check([center, stripe_top, width], [300.0, 150.0, 40.0], "warning origin is the x300 battery muzzle")
	encounter.step(Vector2(-220, 0))
	step_until(encounter, 70)
	check([encounter.stripes[0].center_x, encounter.stripes[0].top, encounter.stripes[0].width],
		[center, stripe_top, width], "emitter origin stays put after the ship moves")
	check(encounter.hull, 3, "ship left the beam column before the strike")


func test_two_batteries_strike_from_their_own_muzzles() -> void:
	var stage := bare_stage()
	stage.start = Vector2(180, 520)
	stage.hover_ticks = 0
	stage.spawns = [
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 60.0, "y": 130.0, "warnings": PackedInt32Array([100, 260])},
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0, "warnings": PackedInt32Array([180, 340])},
	]
	var encounter := Encounter.new(stage, LATCH)
	var origins: Array = []
	for i in 360:
		encounter.step(Vector2.ZERO)
		encounter.hull = 3
		for event in events_of(encounter.events, &"stripe_warning"):
			origins.append([float(event.center_x), float(event.top), float(event.width)])
	check(origins, [[60.0, 150.0, 40.0], [300.0, 150.0, 40.0], [60.0, 150.0, 40.0], [300.0, 150.0, 40.0]],
		"each battery warns and fires from its own x 60 and x 300 muzzle")


func test_battery_destroyed_mid_warning_never_strikes() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.battery_health = 16
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 220.0,
		"warnings": PackedInt32Array([60])}]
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
	stage.battery_health = 16
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 380.0,
		"warnings": PackedInt32Array([36])}]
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
	stage.battery_health = 16
	stage.start = Vector2(300.0, 520.0)
	stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
		"warnings": PackedInt32Array([61])}]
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
			check([clamp_lethal.center_x, clamp_lethal.top, clamp_lethal.width], [90.0, 140.0, 48.0],
				"lethal clamp muzzle keeps center 90, top 140 and width 48")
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
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "warnings": PackedInt32Array([30])},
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
				preview_ticks.append([encounter.ticks, float(event.center_x), float(event.top), float(event.width), bool(event.harmful)])
			elif event.type == &"stripe_strike" and not bool(event.harmful):
				strikes.append(event)
	check(encounter.phase, Encounter.Phase.CLAMPS, "CLAMPS starts at 2:00")
	check(encounter.hull, 3, "preview stripes do no damage")
	check(encounter.rank, 1, "no upgrade in calm")
	check(preview_ticks, [
		[6900, 90.0, 140.0, 48.0, false], [7020, 270.0, 140.0, 48.0, false],
	], "harmless local previews at 1:55 and 1:57 on left (90, 140) and right (270, 140) clamp muzzles")
	check(strikes.size(), 2, "both local preview strikes stay harmless")
	for event in strikes:
		check(event.harmful, false, "preview strike is harmless")
	check(encounter.stripes.size(), 1, "2:00 starts the first real clamp warning")
	check(encounter.stripes[0].source, &"clamp", "2:00 stripe comes from Deadbolt")
	check(encounter.stripes[0].owner_id, 0, "the left clamp warns first")
	check(encounter.stripes[0].harmful, true, "clamp warning is harmful")
	check([encounter.stripes[0].center_x, encounter.stripes[0].top, encounter.stripes[0].width],
		[90.0, 140.0, 48.0], "left clamp warns from its own muzzle (90, 140) width 48")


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


func test_clamp_emitter_beams_escape_corridors_and_both_barrels() -> void:
	# Left clamp fires from (90, 140), width 48, dangerous strictly inside
	# |x - 90| < 39. Sweeper at x 90 hits with both barrels during the warning,
	# leaves on tick 60 before the strike, and returns after tick 75.
	var e := Encounter.new(PILOT.boss_stage(520.0, 0), SWEEPER)
	var saw_left := false
	var saw_right := false
	for i in 59:
		e.step(Vector2.ZERO)
		for event in events_of(e.events, &"shot_hit"):
			if event.target == &"clamp_left":
				if float(event.offset_x) < 0.0:
					saw_left = true
				else:
					saw_right = true
	check(saw_left and saw_right, true, "both Sweeper Twin barrels hit the left clamp during its warning")
	check(e.stripes.size(), 1, "warning stays active through tick 59")
	check([e.stripes[0].center_x, e.stripes[0].top, e.stripes[0].width], [90.0, 140.0, 48.0],
		"left clamp beam source is its own (90, 140) muzzle, 48 wide")
	check(e.hull, 3, "warning ticks do not hurt")
	e.step(Vector2(-39.0, 0.0))  # tick 60: move to x 51, still safe before strike
	check(e.ticks, 60, "left on tick 60")
	check(e.ship, Vector2(51, 520), "x 51 sits on the safe edge of the 48-wide clamp beam")
	for i in 15:
		e.step(Vector2.ZERO)
	check(e.ticks, 75, "strike runs ticks 61 to 75")
	check(e.hull, 3, "x 51 escapes every strike tick")
	e.step(Vector2(39.0, 0.0))  # tick 76: strike ended, return to x 90
	check(e.ship, Vector2(90, 520), "returns under the clamp after the strike")
	check(e.hull, 3, "returning after tick 75 is safe")

	# Exact safe/hit boundary positions for both clamps, no drag.
	var edge_cases: Array = [
		[0, 51.0, true], [0, 52.0, false], [0, 128.0, false], [0, 129.0, true],
		[1, 231.0, true], [1, 232.0, false], [1, 308.0, false], [1, 309.0, true],
	]
	for case: Array in edge_cases:
		var stage: LaunchRail = PILOT.boss_stage(520.0, int(case[0]))
		stage.start = Vector2(float(case[1]), 520.0)
		var enc := Encounter.new(stage, LATCH)
		step_until(enc, 61 if int(case[0]) == 0 else 256)
		var label: String = "clamp side %d x %s" % [int(case[0]), case[1]]
		check(enc.hull, 3 if bool(case[2]) else 2, label + (" escapes" if bool(case[2]) else " is struck"))
		if not bool(case[2]):
			var hits := events_of(enc.events, &"hull_hit")
			check(hits.size(), 1, label + " one hull_hit at strike tick")
			if hits.size() == 1:
				check(hits[0].cause, &"stripe", label + " beam cause")
				var center_x: float = 90.0 if int(case[0]) == 0 else 270.0
				var expected_x: float = clampf(float(case[1]), center_x - 24.0, center_x + 24.0)
				check(hits[0].at, Vector2(expected_x, 520.0), label + " contact on beam edge")

	# Legitimate one-barrel line at x 46 is already outside the beam corridor.
	var one_stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	one_stage.start = Vector2(46, 520)
	var one := Encounter.new(one_stage, SWEEPER)
	step_until(one, 80)
	check(one.hull, 3, "one-barrel x 46 sits outside the beam corridor through the strike")
	check(one.clamp_health[0] < 160, true, "one-barrel x 46 still lands its right barrel on the clamp")
	var one_hits := 0
	var one_offsets := {}
	var probe_stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	probe_stage.start = Vector2(46, 520)
	var probe := Encounter.new(probe_stage, SWEEPER)
	for i in 80:
		probe.step(Vector2.ZERO)
		for event in events_of(probe.events, &"shot_hit"):
			if event.target == &"clamp_left":
				one_hits += 1
				one_offsets[float(event.offset_x)] = true
	check(one_hits > 0 and one_offsets.has(12.0) and not one_offsets.has(-12.0), true,
		"only the right Sweeper barrel at x 58 lands from x 46")
	check(probe.hull, 3, "one-barrel probe takes no beam hit")


func test_clamp_turns_warn_strike_and_rest_in_order() -> void:
	var stage: LaunchRail = PILOT.boss_stage(520.0, 0)
	var encounter := Encounter.new(stage, LATCH)
	var warnings: Array = []
	var strikes: Array = []
	for i in 520:
		encounter.step(Vector2.ZERO)
		encounter.hull = 3
		for event in events_of(encounter.events, &"stripe_warning"):
			warnings.append([encounter.ticks, event.source, int(event.owner_id),
				float(event.center_x), float(event.top), float(event.width)])
		for event in events_of(encounter.events, &"stripe_strike"):
			strikes.append([encounter.ticks, int(event.owner_id), float(event.center_x), float(event.width)])
	check(warnings, [
		[1, &"clamp", 0, 90.0, 140.0, 48.0],
		[196, &"clamp", 1, 270.0, 140.0, 48.0],
		[391, &"clamp", 0, 90.0, 140.0, 48.0],
	], "clamps alternate every 195 ticks from their own muzzles (60 warn + 15 strike + 120 rest)")
	check(strikes, [
		[61, 0, 90.0, 48.0], [256, 1, 270.0, 48.0], [451, 0, 90.0, 48.0],
	], "each strike lands 60 ticks after its warning at that clamp's muzzle")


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
						check(r.clamp_break >= 970 and r.clamp_break <= 1075, true, label + " clamp breaks near 17 s under emitter beams (tick %d)" % r.clamp_break)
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
	check(r.clamp_break >= 1920 and r.clamp_break <= 2000, true, "one-barrel clamp breaks near 32.6 s (tick %d)" % r.clamp_break)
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
	check(main.encounter.fighter, SHIPPED[0], "boss uses the debug fighter")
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
	check(main.encounter.fighter, SHIPPED[1], "F1 restarts the boss in the debug fighter")
	check(main.encounter.rank, 3, "rank kept on F1")
	tick_main(main, 1)
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "restarted Sweeper boss reaches CLAMPS")
	main._debug_mode = 1
	main._debug_key(KEY_F3)
	check(main.encounter.gun_mode, 1, "debug --mode=alt reaches the encounter")
	check(main.encounter.sector_index(), 3, "alternate-mode boss shortcut starts in Clamp Head")
	main.free()


# ---- touch, pause and HUD (step 2 behaviour kept) --------------------------

func start_main(store: ProgressStore = null) -> Node:
	root.size = Vector2i(720, 1280)
	var main: Node = load("res://main.tscn").instantiate()
	main.progress_store = store if store != null else ProgressStore.memory()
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
	check(enc.hull, fighter.max_hull, label + ": full hull")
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
	var pilot := BOUNDED.new()
	pilot.collects = collect_cells
	while main.screen == Main.Screen.PLAYING and guard < 12000:
		var enc: Encounter = main.encounter
		var drag: Vector2
		if enc.phase == Encounter.Phase.CLAMPS or enc.phase == Encounter.Phase.TILT or enc.phase == Encounter.Phase.DRIVE:
			drag = pilot.boss_drag(enc, 0)
		elif enc.phase == Encounter.Phase.CALM:
			drag = PILOT.approach_drag(enc)
		else:
			drag = pilot.drag(enc)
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


func test_web_pack_keeps_scene_ids_across_exports() -> void:
	# Otherwise the exporter generates random IDs and invalidates the cached pack.
	for path in ["res://main.tscn", "res://hud.tscn"]:
		var scene: PackedScene = load(path)
		var ids := FileAccess.get_file_as_string(path).count(" unique_id=")
		check(ids, scene.get_state().get_node_count(), path + " saves every node ID")


func test_main_steps_once_per_physics_tick() -> void:
	check(Engine.physics_ticks_per_second, 60, "ticks a second")
	var main: Node = load("res://main.tscn").instantiate()
	main.progress_store = ProgressStore.memory()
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

	for edge: Array in [[-400.0, 28.0, 33.0], [600.0, 332.0, 327.0]]:
		touch(0, Vector2(180, 600), true)
		for i in 40:
			drag_event(0, Vector2(180, 600), Vector2(edge[0], 0))
			tick_main(main, 1)
		check(main.encounter.ship, Vector2(edge[1], 520), "at the edge")
		touch(0, Vector2(180, 600), false)
		touch(0, Vector2(300, 400), true)
		drag_event(0, Vector2(300, 400), Vector2.ZERO)
		tick_main(main, 1)
		check(main.encounter.ship, Vector2(edge[1], 520), "regripping doesn't move Latch")
		drag_event(0, Vector2(300, 400), Vector2(signf(-edge[0]) * 5, 0))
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
	drag_event(0, Vector2(105, 600), Vector2(5, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(185, 520), "the first still does")
	touch(0, Vector2(105, 600), false)
	drag_event(1, Vector2(300, 460), Vector2(0, -20))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(185, 520), "the second doesn't take over")
	touch(0, Vector2(50, 600), true)
	drag_event(0, Vector2(55, 600), Vector2(5, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(190, 520), "a new touch steers")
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
	main.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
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


func test_hud_keeps_full_hull_text_and_pause_apart() -> void:
	var main: Node = await start_flight(0)
	var hud = main.hud
	for width in [320, 340, 352, 360]:
		for scale: float in [1.0, 1.25]:
			var area := Rect2((360 - width) / 2.0, 4, width, 620)
			hud.fit(area, scale)
			await process_frame
			var last: Rect2 = hud.pips[4].get_global_rect()
			var gun: Rect2 = hud.gun_label.get_global_rect()
			var stage: Rect2 = hud.stage_label.get_global_rect()
			var pause: Rect2 = hud.pause_rect()
			check(hud.pips[4].visible and last.end.x + 6 <= gun.position.x, true, "five pips clear GUN")
			check(gun.position.x + hud.gun_label.get_minimum_size().x + 6 <= stage.position.x, true, "GUN clears STAGE")
			check(stage.position.x + hud.stage_label.get_minimum_size().x + 4 <= pause.position.x, true, "STAGE clears Pause")
			check(area.encloses(pause) and pause.size.x >= 48 * scale and pause.size.y >= 48 * scale, true, "safe Pause")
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


const HANGAR_ACTIONS: Array[StringName] = [&"prev", &"next", &"mode_0", &"mode_1", &"easy", &"normal", &"hard", &"choose"]


# ---- step 6: screens, endings and the full loop ----------------------------

func test_fresh_start_opens_in_the_hangar_with_its_defaults() -> void:
	var main: Node = await start_main()
	check(main.screen, Main.Screen.FIGHTER, "app opens on the fighter screen")
	check([main.fighter_index, main.gun_mode, main.difficulty_index], [1, 0, 1], "Rail Sweeper, Twin and Normal come first")
	check(main.chapters_cleared, 0, "Scrap Belt hidden on a fresh start")
	check(main.encounter, null, "no encounter exists before launch")
	check(main.hud.status.visible, false, "run HUD hidden on the fighter screen")
	check(main.hud.pause_button.visible, false, "Pause hidden on the fighter screen")
	for action: StringName in HANGAR_ACTIONS:
		var r: Rect2 = main.hud.menu.hit_rect(action)
		check(r.size.x >= 48 and r.size.y >= 48, true, "%s touch size >= 48 dp" % action)
		check(Rect2(0, 0, 360, 640).encloses(r), true, "%s inside 360x640" % action)
	check(main.hud.button_at(main.hud.menu.hit_rect(&"choose").get_center()), &"choose", "Choose hit test")
	check(main.hud.button_at(main.hud.menu.hit_rect(&"next").get_center()), &"next", "Next craft hit test")
	check(main.hud.menu.chapters_cleared, 0, "menu knows Scrap Belt is hidden")
	var before: int = main.preview_ticks
	tick_main(main, 5)
	check(main.preview_ticks - before, 5, "fighter preview animates on the physics clock")
	check(main.encounter, null, "fighter screen never steps a run")
	main.free()


func test_hangar_taps_pick_every_craft_and_double_continue_moves_once() -> void:
	var main: Node = await start_main()
	var next: Vector2 = main.hud.menu.hit_rect(&"next").get_center()
	var previous: Vector2 = main.hud.menu.hit_rect(&"prev").get_center()
	for want in [2, 0, 1]:
		tap(0, next)
		check([main.fighter_index, main.hud.menu.selected_fighter], [want, want], "next wraps through craft %d" % want)
	for want in [0, 2, 1]:
		tap(0, previous)
		check(main.fighter_index, want, "previous wraps through craft %d" % want)
	check(main.screen, Main.Screen.FIGHTER, "choosing a craft stays in the hangar")
	var choose: Vector2 = main.hud.menu.hit_rect(&"choose").get_center()
	touch(1, choose, true)
	check(main.screen, Main.Screen.MAP, "Continue changes screen on the first tap")
	touch(1, choose, false)
	touch(1, choose, true)
	touch(1, choose, false)
	check(main.screen, Main.Screen.MAP, "a second tap at the old Continue spot does nothing")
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
	check(main.hud.menu.chapters_cleared, 0, "Scrap Belt tag hidden before the first clear")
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
	check(enc != null and enc.fighter == SHIPPED[1], true, "launch creates the chosen Sweeper run")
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
	drag_event(5, Vector2(75, 600), Vector2(-10, 0))
	tick_main(main, 1)
	check(main.encounter.ticks, 1, "W1 starts on the first flight tick")
	check(main.encounter.ship, Vector2(170, 520), "the same thumb steers from 0:00 without lifting")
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
	drag_event(4, Vector2(105, 600), Vector2(5, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(185, 520), "a new touch steers")
	main.free()


## A browser sends only the window's focus notifications (T28).
func test_a_browser_losing_focus_pauses_until_resume() -> void:
	var main: Node = await start_flight()
	touch(0, Vector2(100, 600), true)
	drag_event(0, Vector2(105, 600), Vector2(5, 0))
	tick_main(main, 1)
	drag_event(0, Vector2(145, 600), Vector2(40, 0))
	main.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(main.paused, true, "losing the window pauses")
	var frozen := [main.encounter.ticks, main.encounter.ship]
	main.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	tick_main(main, 30)
	check([main.encounter.ticks, main.encounter.ship], frozen, "coming back doesn't resume")
	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(1, resume, true)
	touch(1, resume, false)
	tick_main(main, 1)
	check(main.paused, false, "Resume continues")
	check(main.encounter.ticks, int(frozen[0]) + 1, "from the same tick")
	check(main.encounter.ship, frozen[1], "without the unused drag")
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
	check(stripe.start_tick, 3265, "first W5 warning at 0:54.4")
	var warn_ticks: int = main.encounter.stage.stripe_warning_ticks
	for i in 20:
		main._drag = PILOT.approach_drag(main.encounter, true)
		main.advance_tick()
	check(main.encounter.ticks, 3285, "20 ticks into the warning")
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
			if bool(event.get("harmful", false)):
				strike_at = main.encounter.ticks
	check(strike_at, 3325, "strike starts 40 ticks after resume")
	check(main.encounter.hull, main.encounter.max_hull, "pilot stepped out of the lane after resume")
	for i in 15:
		main._drag = PILOT.approach_drag(main.encounter, true)
		main.advance_tick()
	check(main.encounter.stripes.size(), 0, "warning and strike finished")
	check(main.encounter.hull, main.encounter.max_hull, "still no hull lost")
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
	check(main.chapters_cleared, 0, "Scrap Belt not revealed before CLEAR")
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
	check(main.chapters_cleared, 1, "entering CLEAR reveals Scrap Belt")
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
	check(main.chapters_cleared, 1, "reveal stays on MAP")
	check(main.hud.menu.chapters_cleared, 1, "MAP knows Scrap Belt is open")
	check(main.chapter_index, 0, "MAP stays on the chapter just flown")
	# Back to FIGHTER, change fighter, Launch from the map.
	tap(2, main.hud.menu.hit_rect(&"back").get_center())
	check(main.screen, Main.Screen.FIGHTER, "Back on MAP returns to FIGHTER")
	check(main.fighter_index, 1, "Rail Sweeper still selected")
	tap(2, main.hud.menu.hit_rect(&"next").get_center())
	check(main.fighter_index, 2, "picked Viper")
	tap(2, main.hud.menu.hit_rect(&"next").get_center())
	check(main.fighter_index, 0, "picked Latch")
	tap(2, main.hud.menu.hit_rect(&"choose").get_center())
	check(main.screen, Main.Screen.MAP, "Choose goes to MAP")
	check(main.hud.menu.chapters_cleared, 1, "Scrap Belt stays revealed on MAP")
	main._debug_rank = 1
	tap(2, main.hud.menu.hit_rect(&"launch").get_center())
	check(main.screen, Main.Screen.LAUNCH, "Launch Rail launches after a clear")
	check(main.encounter != null and main.encounter.fighter == SHIPPED[0], true, "Latch run created at rank 1")
	tick_main(main, 120)
	check(main.screen, Main.Screen.PLAYING, "launch drop finishes")
	check_fresh_run(main, SHIPPED[0], "launch after clear")
	check(main.chapters_cleared, 1, "reveal carries over in memory")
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
	check(won.fighter, SHIPPED[1], "won with the Rail Sweeper")
	var replay: Vector2 = main.hud.menu.hit_rect(&"replay").get_center()
	touch(0, replay, true)  # tap Replay and keep the finger down
	check(main.screen, Main.Screen.PLAYING, "Replay starts W1 immediately")
	var first: Encounter = main.encounter
	check(first != won, true, "Replay creates a new encounter")
	check(main._finger, Main.NO_FINGER, "the Replay finger does not steer")
	check_fresh_run(main, SHIPPED[1], "replay")
	check(main.chapters_cleared, 1, "reveal stays in memory while replaying")
	# Second Replay tap (same pixel) while already flying: one run only.
	touch(1, replay, true)
	check(main.screen, Main.Screen.PLAYING, "second Replay tap changes no screen")
	check(main.encounter, first, "second Replay tap creates no second run")
	check(main.encounter.ticks, 0, "still the same fresh run")
	touch(1, replay, false)
	touch(0, replay, false)
	# Lose the replayed run by parking at x 180 (sweepers cover every lane there? use parked start).
	# Park at the starting position and ignore the touch: four sentry shots end the run.
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 4000:
		tick_main(main, 1)
		guard += 1
	check(main.screen, Main.Screen.LOST, "parked fresh run is lost")
	check(main.encounter.outcome, Encounter.Outcome.LOST, "outcome LOST")
	check(main.encounter.hull, 0, "every hull point spent")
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
	check_fresh_run(main, SHIPPED[1], "retry")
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
	main._select_fighter(2)
	main._select_difficulty(2)
	main._debug_fighter = 1
	main._debug_rank = 3
	main._debug_key(KEY_F3)
	run_scripted_stage(main)
	tick_main(main, 420)
	check(main.screen, Main.Screen.CLEAR, "first session reached CLEAR")
	check(main.chapters_cleared, 1, "Scrap Belt revealed in this session")
	main.free()
	await process_frame
	var fresh: Node = await start_main()
	check(fresh.screen, Main.Screen.FIGHTER, "fresh app opens on the fighter screen")
	check([fresh.fighter_index, fresh.difficulty_index], [1, 1], "Rail Sweeper and Normal are back on a fresh start")
	check(fresh.chapters_cleared, 0, "Scrap Belt hidden on a fresh start")
	check(fresh.encounter, null, "no encounter on a fresh start")
	await process_frame
	check(fresh.hud.menu.chapters_cleared, 0, "menu shows no reveal on a fresh start")
	fresh.free()


func test_flow_choose_sweeper_both_cells_loss_retry_win_replay() -> void:
	# One continuous sitting in the real Main scene using touch events.
	var main: Node = await start_main()
	check(main.screen, Main.Screen.FIGHTER, "opens on the fighter screen")
	check(main.fighter_index, 1, "Rail Sweeper preselected")
	check(main.chapters_cleared, 0, "Scrap Belt hidden")
	await process_frame
	# 1. Choose the Rail Sweeper with a real tap, then Choose.
	tap(0, main.hud.menu.hit_rect(&"prev").get_center())
	tap(0, main.hud.menu.hit_rect(&"next").get_center())
	check(main.fighter_index, 1, "Rail Sweeper chosen")
	tap(0, main.hud.menu.hit_rect(&"choose").get_center())
	check(main.screen, Main.Screen.MAP, "Choose goes to the map")
	# 2. Launch with a real tap and play the 2 s drop.
	var launch: Vector2 = main.hud.menu.hit_rect(&"launch").get_center()
	touch(0, launch, true)
	touch(0, launch, false)
	check(main.screen, Main.Screen.LAUNCH, "Launch goes to the drop")
	check(main.encounter != null and main.encounter.fighter == SHIPPED[1], true, "launch creates a Sweeper run")
	tick_main(main, 120)
	check(main.screen, Main.Screen.PLAYING, "drop ends in flight")
	check(main.encounter.ticks, 0, "W1 begins at 0:00")
	check(main._finger, Main.NO_FINGER, "the Launch finger never steers")
	# 3. Play the approach, collecting both cells with the scripted thumb.
	var collects: Array = []
	var hits := 0
	var guard := 0
	var pilot := BOUNDED.new()
	pilot.collects = true
	while main.screen == Main.Screen.PLAYING and main.encounter.ticks < 7200 and guard < 7500:
		main._drag = pilot.drag(main.encounter)
		main.advance_tick()
		guard += 1
		for event in main.encounter.events:
			if event.type == &"cell_collected":
				collects.append([main.encounter.ticks, int(event.rank)])
			elif event.type == &"hull_hit":
				hits += 1
	check(main.encounter.ticks, 7200, "reached 2:00")
	check(main.encounter.phase, Encounter.Phase.CLAMPS, "Deadbolt's clamp phase begins")
	# With the delayed W6 flank the pilot breaks the second skiff at 5068.
	var expected_pickups := [[1428, 2], [5178, 3]]
	check(collects, expected_pickups, "collected both cells: rank 2, then rank 3")
	check(main.encounter.rank, 3, "fought the boss at rank 3")
	check(hits, 0, "approach cleared without a hit")
	check(main.encounter.hull, 4, "full hull at the boss")
	await process_frame
	check(main.hud.gun_label.text, "GUN 3", "HUD shows GUN 3")
	# 4. Lose at the boss by parking at x 180 through the clamp stripes.
	var old_loss_enc: Encounter = main.encounter
	guard = 0
	while main.screen == Main.Screen.PLAYING and guard < 2000:
		main._drag = Vector2(90, 520) - main.encounter.ship
		main.advance_tick()
		guard += 1
	check(main.screen, Main.Screen.LOST, "parked ship under the left clamp loses to Deadbolt's clamp beams")
	check(main.encounter, old_loss_enc, "LOST keeps the final frame")
	check(main.encounter.outcome, Encounter.Outcome.LOST, "outcome LOST")
	check(main.encounter.hull, 0, "fourth hit spent the hull")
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
	check_fresh_run(main, SHIPPED[1], "retry after rank 3 loss at the boss")
	check(main.arena.effects.size(), 0, "no leftover hit effect")
	drag_event(2, retry + Vector2(-20, 0), Vector2(-20, 0))
	tick_main(main, 1)
	check(main.encounter.ship, Vector2(180, 520), "the Retry finger never steers")
	touch(2, retry, false)
	check(main.encounter.ticks, 1, "retried run ticked once")
	# 6. Win the retried run: both cells again, then Deadbolt's drive.
	var win_info: Dictionary = run_scripted_stage(main, true)
	check(win_info.collects, expected_pickups, "retried run collects both cells again")
	check(win_info.hull_hits, 0, "retried run takes no hits")
	check(main.screen, Main.Screen.VICTORY, "winning enters the convoy sequence")
	check(main.encounter.outcome, Encounter.Outcome.WON, "the retried Sweeper run wins")
	check(main.encounter.fighter, SHIPPED[1], "still the Rail Sweeper")
	check(main.encounter.rank, 3, "won with both upgrades")
	check(main._boss_volleys > 0 and main._paired_volleys >= main._boss_volleys * 0.9, true,
		"boss volleys counted, nearly all with both banks (%d of %d)" % [main._paired_volleys, main._boss_volleys])
	check(main.encounter.friendly_shots.size() + main.encounter.enemy_shots.size() + main.encounter.stripes.size(), 0, "all shots removed on the win")
	tick_main(main, 420)
	check(main.screen, Main.Screen.CLEAR, "convoy sequence ends on CLEAR")
	check(main.chapters_cleared, 1, "Scrap Belt revealed after the clear")
	await process_frame
	check(main.hud.menu.chapters_cleared, 1, "CLEAR draws the Scrap Belt reveal")
	# 7. Replay with a real tap: fresh Sweeper run, reveal stays in memory.
	var replay: Vector2 = main.hud.menu.hit_rect(&"replay").get_center()
	touch(3, replay, true)
	touch(3, replay, false)
	check(main.screen, Main.Screen.PLAYING, "Replay starts W1 immediately")
	var replayed: Encounter = main.encounter
	check(replayed != retried, true, "Replay creates a new encounter")
	check(main._boss_volleys + main._paired_volleys, 0, "Replay clears debug aim statistics")
	check(replayed.fighter, SHIPPED[1], "Replay keeps the Rail Sweeper")
	check_fresh_run(main, SHIPPED[1], "replay after clear")
	check(main.chapters_cleared, 1, "reveal stays in memory after Replay")
	main.free()


func test_menu_buttons_fit_short_and_tall_viewports() -> void:
	var sizes: Array[Vector2i] = [Vector2i(720, 1280), Vector2i(1080, 2400)]
	var main: Node = await start_main()
	for screen in sizes:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for action: StringName in HANGAR_ACTIONS:
			var r: Rect2 = main.hud.menu.hit_rect(action)
			check(r.size.x >= 48 and r.size.y >= 48, true, "fighter %s >= 48 dp on %s" % [action, screen])
			check(Rect2(Vector2.ZERO, view.size).encloses(r), true, "fighter %s on screen %s" % [action, screen])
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
	# LOST: parked under the left clamp takes four emitter clamp strikes.
	main = await start_main()
	main._debug_key(KEY_F3)
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 2000:
		main._drag.x = 90.0 - main.encounter.ship.x
		main.advance_tick()
		guard += 1
	check(main.screen, Main.Screen.LOST, "parked boss-debug ship under the left clamp loses to clamp stripes")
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
	while main.screen == Main.Screen.PLAYING and guard < 2000:
		main._drag.x = 90.0 - main.encounter.ship.x
		main.advance_tick()
		guard += 1
	check(main.screen, Main.Screen.LOST, "boss park loss under the left clamp")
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
	check(main.chapters_cleared, 1, "reveal kept after Back to MAP")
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
	check(hit_tick, 48, "both shots from the muzzle at y 482 reach the solid nose together at tick 48")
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


# ---- step 6d: Arcade pass --------------------------------------------------

## Flies the approach through step alone. "aimed" counts locks that would hit
## the ship if it stayed where it was. "released" counts those that then fired.
func _fly_approach(encounter: Encounter, pilot: RefCounted) -> Dictionary:
	var info := {"drags": PackedVector2Array(), "aimed": 0, "released": 0, "hull_hits": 0, "fastest": 0.0}
	var locked_at := {}
	while encounter.ticks < 7200 and encounter.outcome == Encounter.Outcome.RUNNING:
		var drag: Vector2 = pilot.drag(encounter)
		info.drags.append(drag)
		info.fastest = maxf(info.fastest, drag.length())
		encounter.step(drag)
		for event in encounter.events:
			if event.type == &"hull_hit":
				info.hull_hits += 1
			if encounter.ticks < 2040 or encounter.phase != Encounter.Phase.APPROACH:
				continue
			var id: int = event.get("enemy_id", event.get("owner_id", -1))
			match event.type:
				&"sentry_flash", &"turret_charge", &"stripe_warning":
					# T7 locks before the drag on this tick.
					locked_at[id] = encounter.prev_ship
					info.aimed += int(_covers_position(encounter, event, encounter.prev_ship))
				&"sentry_fired", &"turret_fired", &"stripe_strike":
					# A sweep can be cut short. Count it only when a threatening
					# barrel actually fires, and at most once for this lock.
					if locked_at.has(id) and _covers_position(encounter, event, locked_at[id]):
						info.released += 1
						locked_at.erase(id)
	return info


func _covers_position(encounter: Encounter, event: Dictionary, target: Vector2) -> bool:
	var stage: LaunchRail = encounter.stage
	if event.type in [&"stripe_warning", &"stripe_strike"]:
		return event.harmful and absf(target.x - event.center_x) < event.width / 2.0 + stage.hit_radius
	var siege: bool = event.variant == &"siege_tower"
	var speed := stage.sentry_shot_speed
	if event.type in [&"turret_charge", &"turret_fired"]:
		speed = stage.siege_shot_speed if siege else stage.rail_turret_shot_speed
	var reach := stage.hit_radius + (stage.heavy_shell_radius if siege else stage.enemy_shot_radius)
	for i in event.directions.size():
		var at: Vector2 = event.muzzles[i]
		var due: int = event.get("fires_tick", encounter.ticks)
		if event.type == &"turret_charge":
			var reversed := false
			for enemy in encounter.enemies:
				reversed = reversed or (enemy.id == event.enemy_id and enemy.sweep_reversed)
			# The tower keeps scrolling between the lock and each release.
			var order: int = event.directions.size() - 1 - i if (at.x > 180.0) != reversed else i
			due += order * stage.rail_turret_burst_gap_ticks
			at.y += (due - encounter.ticks) * stage.rail_speed / Encounter.TICKS_PER_SECOND
		var travel := maxi(0, stage.calm_tick - 1 - due) * speed / Encounter.TICKS_PER_SECOND
		var end: Vector2 = at + event.directions[i] * travel
		if Encounter._segment_segment_dist_sq(at, end, target, target - Vector2(0, stage.nose_offset)) < reach * reach:
			return true
	return false


## Every craft and gun at its real hull and speed, rank 1 throughout, with one
## 360-units-a-second thumb that reacts after 0.2 s. Both clamps, both boss
## phases, no hull resets. The tick limit fails a run that cannot finish.
func _fly_every_craft(level: int) -> void:
	for fighter in SHIPPED:
		for mode in 2:
			var label := "%s %s %s" % [DIFFICULTY_LIST[level].id, fighter.id, fighter.mode_id(mode)]
			var drags := PackedVector2Array()
			for side in 2:
				var encounter := Encounter.new(DIFFICULTY_LIST[level].build_stage(), fighter, mode)
				var pilot := BOUNDED.new()
				if side == 0:
					var info: Dictionary = _fly_approach(encounter, pilot)
					drags = info.drags
					check(info.hull_hits, 0, label + ": no hit on the approach")
					check(info.released >= [3, 8, 8][level], true, label + ": dodged released attacks that were aimed at it (%d)" % info.released)
					check(info.fastest <= 6.0, true, label + ": never faster than 360 units a second")
				else:
					# The same input gives the same approach, so only the boss differs.
					for drag in drags:
						encounter.step(drag)
				check([encounter.ticks, encounter.outcome, encounter.hull, encounter.rank], [7200, Encounter.Outcome.RUNNING, fighter.max_hull, 1],
					label + ": at 2:00 with full hull and rank 1")
				while encounter.outcome == Encounter.Outcome.RUNNING and encounter.ticks < 12000:
					encounter.step(pilot.boss_drag(encounter, side))
				check([encounter.outcome, encounter.broken_clamp, encounter.rank], [Encounter.Outcome.WON, side, 1],
					label + ": the same run beats Deadbolt through clamp %d (hull %d, tick %d)" % [side, encounter.hull, encounter.ticks])


func test_every_craft_and_gun_wins_easy_at_rank_1() -> void:
	_fly_every_craft(0)


func test_every_craft_and_gun_wins_normal_at_rank_1() -> void:
	_fly_every_craft(1)


func test_every_craft_and_gun_wins_hard_at_rank_1() -> void:
	_fly_every_craft(2)


# ---- fighters, guns and difficulty (T25) -----------------------------------

func test_a_fast_swipe_stops_at_each_crafts_top_speed() -> void:
	var limits := [8.5, 10.0, 12.0]
	for i in 3:
		var fighter: Fighter = SHIPPED[i]
		var label := String(fighter.id)
		for step in 16:
			var way := Vector2.RIGHT.rotated(TAU * step / 16.0)
			var enc := Encounter.new(bare_stage(), fighter)
			enc.ship = Vector2(180, 400)
			enc.step(way * 300.0)
			check_near(enc.ship.distance_to(Vector2(180, 400)), limits[i], 0.001, "%s swipe at %d degrees" % [label, step * 22])
			check_near((enc.ship - Vector2(180, 400)).normalized().dot(way), 1.0, 0.0001, label + " keeps its direction")
			enc.step(Vector2.ZERO)
			check_near(enc.ship.distance_to(Vector2(180, 400)), limits[i], 0.001, label + " never coasts on a saved swipe")
		var small := Encounter.new(bare_stage(), fighter)
		small.step(Vector2(-3.25, 1.5))
		small.step(Vector2(0.25, -limits[i]))
		check_near(small.ship.distance_to(Vector2(177.0, 521.5 - limits[i])), 0.0, 0.05, label + " follows a small drag exactly")
		var edge := Encounter.new(bare_stage(), fighter)
		for n in 60:
			edge.step(Vector2(-400, 0))
		check(edge.ship.x, 28.0, label + " reaches the edge")
		edge.step(Vector2(4, 0))
		check(edge.ship.x, 32.0, label + " reverses off the edge at once")


func test_hull_belongs_to_the_craft_and_fills_the_hud() -> void:
	check([SHIPPED[0].max_hull, SHIPPED[1].max_hull, SHIPPED[2].max_hull], [5, 4, 3], "hull per craft")
	check([SHIPPED[0].speed_rating(), SHIPPED[1].speed_rating(), SHIPPED[2].speed_rating()], [3, 4, 5], "speed bars")
	for i in 3:
		var main: Node = await start_flight(i)
		main.encounter.hull -= 1
		main._refresh_view()
		var shown := 0
		var full := 0
		for pip: TextureRect in main.hud.pips:
			shown += int(pip.visible)
			full += int(pip.visible and pip.texture == main.hud._pip_full)
		check([shown, full], [SHIPPED[i].max_hull, SHIPPED[i].max_hull - 1], "%s pips after one hit" % SHIPPED[i].id)
		main.free()


func _line_of(kind: StringName, count: int, extra: Dictionary = {}) -> LaunchRail:
	var stage := target_stage(kind, Vector2(180, 400), 1000, extra)
	var first: Dictionary = stage.spawns[0]
	var line: Array[Dictionary] = []
	for i in count:
		var entry := first.duplicate()
		entry.y = 420.0 - 70.0 * i
		line.append(entry)
	stage.spawns = line
	return stage


## Hits per enemy id from the first volley only.
func _first_volley_hits(enc: Encounter) -> Dictionary:
	var hits := {}
	for i in 70:
		enc.step(Vector2.ZERO)
		for event in events_of(enc.events, &"shot_hit"):
			if event.volley == 1 or event.volley == 0:
				hits[event.target_id] = int(hits.get(event.target_id, 0)) + event.damage
	return hits


func test_slug_goes_through_one_light_target_and_stops_in_the_second() -> void:
	var first_volley: int = Encounter.new(bare_stage(), SHIPPED[0], 1).next_volley
	check(first_volley <= 1, true, "volley ids start at 0 or 1")
	var slug := _first_volley_hits(Encounter.new(_line_of(&"scout", 3), SHIPPED[0], 1))
	check(slug.values(), [3, 3], "Slug hits two scouts once each and never the third")
	var spear := _first_volley_hits(Encounter.new(_line_of(&"scout", 3), SHIPPED[0], 0))
	check(spear.values(), [2], "Spear stops in the first")
	for fighter in [SHIPPED[1], SHIPPED[2]]:
		check([fighter.pierce_count(0), fighter.pierce_count(1)], [0, 0], "%s never pierces" % fighter.id)
	var plated := _line_of(&"scout", 3)
	plated.spawns[0].variant = &"bulwark"
	plated.bulwark_health = 1000
	var enc := Encounter.new(plated, SHIPPED[0], 1)
	if enc.enemies[0].variant == &"bulwark":
		check(_first_volley_hits(enc).values(), [3], "a plated hull stops the Slug")
	var tower := target_stage(&"turret", Vector2(180, 300))
	tower.rail_turret_health = 1000
	tower.rail_speed = 0.0
	var tower_run := Encounter.new(tower, SHIPPED[0], 1)
	check(tower_run._is_armored(tower_run.enemies[0]), true, "a turret is plated")
	# Deadbolt: one round never damages two parts or passes a clamp.
	var boss := bare_stage()
	boss.calm_tick = 0
	boss.clamps_tick = 0
	boss.calm_preview_offsets = PackedInt32Array()
	boss.start = Vector2(90, 520)
	var fight := Encounter.new(boss, SHIPPED[0], 1)
	var per_round := {}
	for i in 60:
		fight.step(Vector2.ZERO)
		for event in events_of(fight.events, &"shot_hit"):
			var round_key := [event.volley, event.slot]
			per_round[round_key] = int(per_round.get(round_key, 0)) + 1
	check(per_round.size() > 0 and per_round.values().max() == 1, true, "each Slug hits a clamp once")


func test_burst_fires_four_then_rests_and_leaves_nothing_pending() -> void:
	var enc := Encounter.new(bare_stage(), SHIPPED[2], 0)
	var fired: Array[int] = []
	var indexes: Array[int] = []
	for i in 72:
		enc.step(Vector2.ZERO)
		for event in events_of(enc.events, &"volley_fired"):
			fired.append(enc.ticks)
			indexes.append(event.burst_index)
			check(Array(event.forward_offsets), [0.0], "one round at a time")
	check(fired, [1, 4, 7, 10, 25, 28, 31, 34, 49, 52, 55, 58], "four rounds 3 ticks apart, every 24 ticks")
	check(indexes, [0, 1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3], "each round knows its place")
	# Paused mid-burst, the next round waits. Retry starts on round one.
	var main: Node = await start_flight(2)
	tick_main(main, 2)
	var in_air: int = main.encounter.friendly_shots.size()
	main._pause()
	for i in 30:
		main._physics_process(1.0 / 60.0)
	check([main.encounter.ticks, main.encounter.friendly_shots.size()], [2, in_air], "a pause holds the burst")
	main.paused = false
	tick_main(main, 2)
	check(events_of(main.encounter.events, &"volley_fired")[0].burst_index, 1, "round two leaves on its own tick")
	main._enter_lost()
	tick_main(main, 48)
	main._retry()
	check(main.encounter.friendly_shots.size(), 0, "Retry carries no rounds over")
	tick_main(main, 1)
	check(events_of(main.encounter.events, &"volley_fired")[0].burst_index, 0, "Retry starts a new burst")
	main.free()


func test_spread_fans_out_and_rewards_flying_close() -> void:
	var enc := Encounter.new(bare_stage(), SHIPPED[2], 1)
	enc.step(Vector2.ZERO)
	check(enc.friendly_shots.size(), 3, "three rounds leave together")
	var angles: Array[int] = []
	for shot in enc.friendly_shots:
		angles.append(roundi(rad_to_deg(shot.velocity.angle_to(Vector2.UP)) * -1.0))
		check_near(shot.velocity.length(), 600.0, 0.01, "every round flies at shot speed")
	check(angles, [0, -9, 9], "center, left and right")
	for i in 14:
		enc.step(Vector2.ZERO)
		check(events_of(enc.events, &"volley_fired").size(), 0, "no round between fans")
	enc.step(Vector2.ZERO)
	check(enc.friendly_shots.size(), 6, "the next fan leaves on tick 16")
	enc.rank = 3
	var volley := []
	while volley.is_empty():
		enc.step(Vector2.ZERO)
		for event in events_of(enc.events, &"volley_fired"):
			if event.forward:
				volley = Array(event.forward_offsets)
	check(volley, [-4.0, 4.0, -6.0, 6.0], "rank 3 doubles the center")
	var near := _first_volley_hits(Encounter.new(target_stage(&"sentry", Vector2(180, 440)), SHIPPED[2], 1))
	var far := _first_volley_hits(Encounter.new(target_stage(&"sentry", Vector2(180, 120)), SHIPPED[2], 1))
	check([near.values(), far.values()], [[4], [2]], "all three land close up; only the center lands far away")


func test_each_gun_keeps_its_damage_a_second_on_a_wide_target() -> void:
	# Damage that lands in 30 s, all rounds in line. Spread loses its sides at range.
	var want := {&"spear": 300, &"slug": 300, &"twin": 300, &"rapid": 300, &"burst": 300, &"spread": 480}
	for fighter in SHIPPED:
		for mode in 2:
			var stage := target_stage(&"battery", Vector2(180, 420), 100000, {"warnings": PackedInt32Array()})
			stage.battery_size = Vector2(120, 60)
			var enc := Encounter.new(stage, fighter, mode)
			var total := 0
			for i in 1800 + 12:
				enc.step(Vector2.ZERO)
				for event in events_of(enc.events, &"shot_hit"):
					total += event.damage
			check_near(total, want[fighter.mode_id(mode)], 5, "%s damage in 30 s" % fighter.mode_id(mode))


func _values(stage: LaunchRail) -> Dictionary:
	var out := {}
	for property in stage.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out[property.name] = str(stage.get(property.name))
	return out


func test_difficulty_never_leaks_into_another_run() -> void:
	var original := _values(LaunchRail.new())
	var normal := _values(DIFFICULTY_LIST[1].build_stage())
	check(normal, original, "Normal is the Arcade stage, value for value")
	var main: Node = await start_main()
	for step: Array in [[&"hard", 54, 47], [&"easy", 35, 20], [&"normal", 51, 37]]:
		main._fighter_action(step[0])
		main._choose()
		main._launch()
		tick_main(main, 121)
		var stage: LaunchRail = main.encounter.stage
		var attacks := 0
		for entry in stage.spawns:
			attacks += entry.get("flashes", []).size() + entry.get("warnings", []).size()
			entry.erase("kind")
		check([main.run_difficulty.id, stage.spawns.size(), attacks], step, "%s flies its own schedule" % step[0])
		# Vandalize this run's copy. No later run may see it.
		stage.scout_health = 999
		stage.sentry_flash_ticks = 1
		stage.spawns.clear()
		main._enter_lost()
		tick_main(main, 48)
		main._retry()
		check([main.encounter.stage.spawns.size(), main.encounter.stage.scout_health < 10, main.run_difficulty.id], [step[1], true, step[0]],
			"Retry on %s rebuilds a clean stage" % step[0])
		main._enter_fighter()
	check(_values(DIFFICULTY_LIST[1].build_stage()), original, "Hard, Easy, then Normal in one session: Normal is unchanged")
	check(_values(main.briefing()), original, "the Field Log quotes clean numbers")
	main.free()


func test_normal_keeps_the_arcade_totals() -> void:
	var stage := DIFFICULTY_LIST[1].build_stage()
	var enc := Encounter.new(stage, LATCH)
	var health := 0
	var seen := {}
	for i in 6599:
		for enemy in enc.enemies:
			if not seen.has(enemy.id):
				seen[enemy.id] = true
				health += enemy.max_health
		enc.step(Vector2.ZERO)
		enc.hull = 3
		enc.friendly_shots.clear()
	check([seen.size(), health], [51, 373], "51 enemies and 373 hull points")


## T16 on every difficulty with nothing destroyed: at most six on screen, two
## armed, one attack at a time, 0.25 s between attacks, and a settle time first.
func test_every_difficulty_stays_inside_t16() -> void:
	var expected := [20, 37, 47]
	for level in 3:
		var stage := DIFFICULTY_LIST[level].build_stage()
		var enc := Encounter.new(stage, SHIPPED[0])
		var label := String(DIFFICULTY_LIST[level].id)
		var entered := {}
		var ended := -100
		var attacks := 0
		var on_screen := 0
		var armed := 0
		var broken: Array[String] = []
		for i in 6599:
			enc.step(Vector2.ZERO)
			enc.hull = 5
			var guns := 0
			for enemy in enc.enemies:
				enemy.health = enemy.max_health
				guns += int(enemy.kind in [&"sentry", &"battery", &"turret"])
			on_screen = maxi(on_screen, enc.enemies.size())
			armed = maxi(armed, guns)
			for event in enc.events:
				if event.type == &"enemy_entered":
					entered[event.enemy_id] = enc.ticks
				var lasts := 0
				var settle := 60
				match event.type:
					&"sentry_flash":
						lasts = stage.sentry_flash_ticks
						settle = 90 if event.twin else 150
					&"turret_charge":
						lasts = event.charge_ticks + (0 if event.variant == &"siege_tower" else 2 * stage.rail_turret_burst_gap_ticks)
					&"stripe_warning":
						lasts = stage.stripe_warning_ticks + stage.stripe_strike_ticks
				if lasts == 0:
					continue
				attacks += 1
				if enc.ticks < ended + 15:
					broken.append("attack at %d starts too soon" % enc.ticks)
				if enc.ticks - int(entered[event.get("enemy_id", event.get("owner_id", 0))]) < settle:
					broken.append("gun at %d fires before it settles" % enc.ticks)
				for muzzle: Vector2 in event.get("muzzles", PackedVector2Array()):
					if not Rect2(Vector2.ZERO, Encounter.ARENA).has_point(muzzle):
						broken.append("off-screen lock at %d" % enc.ticks)
				ended = enc.ticks + lasts
		check(broken, [] as Array[String], label + ": T16 spacing")
		check(attacks, expected[level], label + ": every attack is announced")
		check([on_screen <= 6, armed <= 2], [true, true], label + ": %d on screen, %d armed" % [on_screen, armed])


func test_harder_difficulties_press_harder() -> void:
	# A pilot that aims but never dodges counts what would have hit.
	var hits := [0, 0, 0]
	var travel := [0.0, 0.0, 0.0]
	for level in 3:
		for fighter in SHIPPED:
			var hunter := BOUNDED.new()
			hunter.dodges = false
			var enc := Encounter.new(DIFFICULTY_LIST[level].build_stage(), fighter)
			while enc.ticks < 6600 and enc.outcome == Encounter.Outcome.RUNNING:
				enc.step(hunter.drag(enc))
				hits[level] += events_of(enc.events, &"hull_hit").size()
				enc.hull = fighter.max_hull
			check(enc.ticks, 6600, "pressure measurement covers the whole approach")
			var pilot := BOUNDED.new()
			enc = Encounter.new(DIFFICULTY_LIST[level].build_stage(), fighter)
			while enc.ticks < 6600 and enc.outcome == Encounter.Outcome.RUNNING:
				var drag := pilot.drag(enc)
				travel[level] += absf(drag.x)
				enc.step(drag)
	check(hits[0] < hits[1] and hits[1] < hits[2], true, "hits without dodging rise: %s" % [hits])
	check(travel[0] < travel[1] and travel[1] < travel[2], true, "movement needed rises: %s" % [travel])
	print("  pressure easy/normal/hard: hits %s, dodge travel %s" % [hits, travel.map(func(v: float) -> int: return int(v))])


func test_hard_turret_reverses_every_other_sweep() -> void:
	for level in [1, 2]:
		var enc := Encounter.new(DIFFICULTY_LIST[level].build_stage(), LATCH)
		var orders := {}
		for i in 6000:
			enc.step(Vector2.ZERO)
			enc.hull = 3
			for enemy in enc.enemies:
				enemy.health = enemy.max_health
			for event in events_of(enc.events, &"turret_fired"):
				if event.variant != &"siege_tower":
					var id: int = event.enemy_id
					if not orders.has(id):
						orders[id] = []
					if event.index == 0:
						orders[id].append(event.barrel)
		var varied := false
		for id: int in orders:
			for n in range(1, orders[id].size()):
				varied = varied or orders[id][n] != orders[id][n - 1]
		check([orders.size() > 0, varied], [true, level == 2], "%s sweeps start from %s" % [DIFFICULTY_LIST[level].id, orders])


func test_debug_switches_reach_every_craft_and_difficulty() -> void:
	var main: Node = await start_main()
	main._debug_key(KEY_F1)
	main._debug_key(KEY_F5)
	main._debug_key(KEY_F3)
	check([main.encounter.fighter, main.run_difficulty.id], [SHIPPED[2], &"hard"], "F1 and F5 reach Viper and Hard")
	main._debug_key(KEY_F1)
	main._debug_key(KEY_F5)
	check([main.encounter.fighter, main.run_difficulty.id], [SHIPPED[0], &"easy"], "both switches wrap")
	main.free()


func test_bounded_pilot_catches_both_cells_unhurt_in_every_mode() -> void:
	for fighter: Fighter in SHIPPED:
		for mode in [0, 1]:
			var encounter := Encounter.new(null, fighter, mode)
			var pilot := BOUNDED.new()
			pilot.collects = true
			var info: Dictionary = _fly_approach(encounter, pilot)
			var label: String = "%s mode %d" % [fighter.id, mode]
			check([encounter.ticks, encounter.hull, encounter.rank], [7200, fighter.max_hull, 3], label + ": both cells and full hull at 2:00")
			check(info.aimed >= 8, true, label + ": at least 8 locks would have hit it (%d, %d released)" % [info.aimed, info.released])


## Follows the guns and never gets out of the way. The live run ends where it
## ends. The count goes on past that loss by refilling the hull, so it measures
## what the guns get to do and says nothing about surviving.
func test_chasing_guns_without_dodging_costs_hull_and_leaves_them_time_to_fire() -> void:
	for fighter: Fighter in SHIPPED:
		for mode in [0, 1]:
			var label: String = "%s mode %d" % [fighter.id, mode]
			var live := Encounter.new(null, fighter, mode)
			var hunter := BOUNDED.new()
			hunter.dodges = false
			hunter.collects = true
			while live.ticks < 6600 and live.outcome == Encounter.Outcome.RUNNING:
				live.step(hunter.drag(live))
			check(live.max_hull - live.hull >= 3, true, label + ": loses at least three hull by 1:50 (%d left)" % live.hull)
			check(live.ticks >= 2040, true, label + ": still survives the opening")
			var counted := Encounter.new(null, fighter, mode)
			hunter = BOUNDED.new()
			hunter.dodges = false
			hunter.collects = true
			var guns := {}
			var attacks := 0
			var silenced := 0
			while counted.ticks < 6600 and counted.outcome == Encounter.Outcome.RUNNING:
				counted.step(hunter.drag(counted))
				counted.hull = counted.max_hull
				for event in counted.events:
					if event.type == &"enemy_entered" and counted.ticks >= 2040 and event.kind in [&"sentry", &"battery", &"turret"]:
						guns[event.enemy_id] = false
					elif event.type in [&"sentry_fired", &"turret_fired", &"stripe_strike"]:
						var id: int = event.get("enemy_id", event.get("owner_id", -1))
						# A sweep is one attack, however many rounds it gets out.
						if guns.has(id) and int(event.get("index", 0)) == 0:
							guns[id] = true
							attacks += 1
					elif event.type == &"enemy_destroyed" and guns.get(event.enemy_id, true) == false:
						silenced += 1
			check(counted.ticks, 6600, label + ": measured the whole approach")
			check(guns.size(), 9, label + ": nine armed enemies after 0:34")
			check(silenced <= 3, true, label + ": at most 3 of 9 guns break before firing (%d)" % silenced)
			check(attacks >= 6, true, label + ": at least 6 attacks released (%d)" % attacks)


func test_no_column_is_safe_to_park_in_after_the_opening() -> void:
	for collects in [false, true]:
		for i in 20:
			var x := 28.0 + 16.0 * i
			var encounter := Encounter.new(null, SHIPPED[0])
			var pilot := BOUNDED.new()
			pilot.collects = collects
			while encounter.ticks < 2040 and encounter.outcome == Encounter.Outcome.RUNNING:
				encounter.step(pilot.drag(encounter))
			var label := "x %d from rank %d" % [x, 2 if collects else 1]
			check([encounter.hull, encounter.rank], [encounter.max_hull, 2 if collects else 1], label + ": full hull at 0:34")
			while encounter.ticks < 6600 and encounter.outcome == Encounter.Outcome.RUNNING:
				encounter.step(Vector2(clampf(x - encounter.ship.x, -6.0, 6.0), 0))
			check(encounter.max_hull - encounter.hull >= 3, true, label + ": parking costs at least three hull by 1:50")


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
					check(r.clamp_break >= 970 and r.clamp_break <= 1075, true, label + " clamp breaks near 17 s under emitter beams (tick %d)" % r.clamp_break)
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
	high_health.twin_sentry_health = 100000
	high_health.battery_health = 100000
	high_health.skiff_health = 100000
	high_health.bulwark_health = 100000
	high_health.rail_turret_health = 100000
	high_health.siege_health = 100000
	high_health.small_asteroid_health = 100000
	high_health.large_asteroid_health = 100000
	for fighter: Fighter in [LATCH, SWEEPER]:
		for mode in [0, 1]:
			var encounter := Encounter.new(high_health, fighter, mode)
			var max_enemies := 0
			var max_armed := 0
			var warnings := 0
			var sentry_ticks: Array[int] = []
			var turret_ticks: Array[int] = []
			var stripe_ticks: Array[int] = []
			for i in 6600:
				encounter.step(Vector2.ZERO)
				encounter.hull = 3
				max_enemies = maxi(max_enemies, encounter.enemies.size())
				var armed := 0
				for enemy in encounter.enemies:
					if enemy.kind == &"sentry" or enemy.kind == &"battery" or enemy.kind == &"turret":
						armed += 1
				max_armed = maxi(max_armed, armed)
				var active_warnings := 0
				for enemy in encounter.enemies:
					if (enemy.kind == &"sentry" and enemy.flashing) or (enemy.kind == &"turret" and (enemy.charging or enemy.burst_left > 0)):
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
						&"turret_charge":
							warnings += 1
							turret_ticks.append(encounter.ticks)
						&"stripe_warning":
							if bool(event.harmful):
								warnings += 1
								stripe_ticks.append(encounter.ticks)
			var label: String = "%s mode %d" % [fighter.id, mode]
			check(max_enemies, 6, label + ": W1-W8 reaches six scheduled at most")
			check(max_armed, 2, label + ": W1-W8 reaches two armed at most")
			check(warnings, 37, label + ": 17 sentry flashes, 10 tower charges and 10 emitter beams")
			check(sentry_ticks, [300, 720, 1950, 2555, 2665, 2775, 4980, 5090, 5200, 5310, 5520, 5625, 5725, 6055, 6205, 6355, 6505], label + ": sentry flash schedule")
			check(turret_ticks, [2190, 2340, 2475, 3990, 4165, 4340, 5960, 6110, 6260, 6410], label + ": tower charge schedule")
			check(stripe_ticks, [3265, 3400, 3535, 3670, 3790, 4070, 4245, 4420, 4560, 4690], label + ": emitter beam schedule")
			check(encounter.phase, Encounter.Phase.CALM, label + ": enters CALM at 1:50")
			check([encounter.enemies.size(), encounter.stripes.size(), encounter.enemy_shots.size()], [0, 0, 0], label + ": calm clears the arena")


func test_bulwark_health_size_slow_drop_and_solid_body() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(300, 520)
	stage.spawns = [{"tick": 0, "kind": &"scout", "variant": &"bulwark", "move": &"drop", "x": 180.0, "y": 0.0}]
	var enc := Encounter.new(stage, LATCH)
	var b: Encounter.Enemy = enc.enemies[0]
	check([b.kind, b.variant, b.health, b.max_health, b.size], [&"scout", &"bulwark", 12, 12, Vector2(48, 40)], "bulwark stats")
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
	check(hit_enc.enemies[0].health, 12, "bulwark fixture health 12")
	var destroyed_tick := -1
	for i in 80:
		hit_enc.step(Vector2.ZERO)
		for event in events_of(hit_enc.events, &"enemy_destroyed"):
			if event.variant == &"bulwark":
				destroyed_tick = hit_enc.ticks
	check(destroyed_tick, 61, "six 2-damage Latch volleys break a bulwark on tick 61")
	check(hit_enc.hull, 2, "ramming a bulwark for 61 ticks costs one hull point")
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
	stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "flashes": PackedInt32Array([10, 240])}]
	var enc := Encounter.new(stage, LATCH)
	var sentry: Encounter.Enemy = enc.enemies[0]
	check([sentry.kind, sentry.variant, sentry.health, sentry.size], [&"sentry", &"twin_sentry", 14, Vector2(36, 36)], "twin sentry stats")
	# The first volley is the pinch. Its own test covers it; the second is the V.
	step_until(enc, 239)
	check(enc.hull, 2, "the pinch hit the ship that stayed put")
	check(sentry.flashing, false, "not flashing before tick 240")
	enc.step(Vector2.ZERO)
	check(sentry.flashing, true, "second flash starts at tick 240")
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
	check(int(flash_events[0].fires_tick), 276, "twin fires 36 ticks after flash")
	check(Array(flash_events[0].directions), Array(sentry.lock_directions), "flash event carries both directions")
	step_until(enc, 275)
	check(sentry.flashing, true, "guns keep glowing until release")
	check(enc.enemy_shots.size(), 0, "no shot before flash ends")
	check(Array(enc.sentry_aim_directions(sentry)), Array(sentry.lock_directions), "directions unchanged during flash")
	enc.step(Vector2.ZERO)
	check(sentry.flashing, false, "flash ends at tick 276")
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
	step_until(enc, 420)
	check(enc.hull, 2, "symmetric V misses a ship on the locked base line")
	check(enc.sentry_aim_directions(sentry), PackedVector2Array(), "helper empty after flash")


func _twin_stage(ship_at: Vector2, flash_ticks: PackedInt32Array, x: float = 180.0) -> LaunchRail:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = ship_at
	stage.twin_sentry_health = 1000
	stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover",
		"x": x, "y": 150.0, "flashes": flash_ticks}]
	return stage


func test_twin_arc_pinch_closes_on_a_still_ship_and_one_short_step_escapes() -> void:
	var still := Encounter.new(_twin_stage(Vector2(180, 520), PackedInt32Array([10, 240])), LATCH)
	step_until(still, 10)
	var twin: Encounter.Enemy = still.enemies[0]
	check(Array(still.enemy_muzzles(twin)), [Vector2(168, 171), Vector2(192, 171)], "pinch starts at both live muzzles")
	for i in 2:
		var to_ship: Vector2 = (Vector2(180, 520) - still.enemy_muzzles(twin)[i]).normalized()
		check(twin.lock_directions[i].is_equal_approx(to_ship), true, "pinch barrel %d aims at the ship from its own muzzle" % i)
	check(twin.lock_directions[0].x > 0.0 and twin.lock_directions[1].x < 0.0, true, "the pair converges")
	step_until(still, 46)
	check(still.enemy_shots.size(), 2, "the pinch fires both rounds at flash end")
	step_until(still, 200)
	check(still.hull, 2, "a still ship at y 520 is hit once")
	# The next flash locks again, and from the new position.
	still.step(Vector2(60, 0))
	step_until(still, 240)
	var base := atan2(240.0 - 180.0, 520.0 - 150.0)
	check_near(atan2(twin.lock_directions[0].x, twin.lock_directions[0].y), base - deg_to_rad(14.0), 0.0001, "second volley opens 14 degrees left of a fresh aim")
	check_near(atan2(twin.lock_directions[1].x, twin.lock_directions[1].y), base + deg_to_rad(14.0), 0.0001, "second volley opens 14 degrees right of a fresh aim")
	for side: float in [-1.0, 1.0]:
		var mover := Encounter.new(_twin_stage(Vector2(180, 520), PackedInt32Array([10, 240])), LATCH)
		step_until(mover, 22)
		while absf(mover.ship.x - 180.0) < 40.0:
			mover.step(Vector2(side * minf(6.0, 40.0 - absf(mover.ship.x - 180.0)), 0))
		step_until(mover, 200)
		check(mover.hull, 3, "one 40-unit step 12 ticks after the flash escapes the pinch, side %d" % side)


func test_twin_arc_pinch_clamps_each_barrel_to_seventy_degrees() -> void:
	for side: float in [-1.0, 1.0]:
		var enc := Encounter.new(_twin_stage(Vector2(180.0 + side * 152.0, 220), PackedInt32Array([5]), 180.0 - side * 60.0), LATCH)
		step_until(enc, 5)
		for direction in enc.enemies[0].lock_directions:
			check_near(rad_to_deg(atan2(direction.x, direction.y)), side * 70.0, 0.001, "pinch barrel stops at 70 degrees, side %d" % side)


func test_twin_arc_clamps_aim_down_at_lane_edges_and_cancels_when_destroyed() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(332, 220)
	stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 120.0, "y": 150.0, "flashes": PackedInt32Array([5, 200])}]
	var enc := Encounter.new(stage, LATCH)
	step_until(enc, 200)
	var sentry: Encounter.Enemy = enc.enemies[0]
	check(sentry.flashing, true, "corner twin flashes again at tick 200")
	check_near(rad_to_deg(atan2(sentry.lock_direction.x, sentry.lock_direction.y)), 70.0, 0.001, "base aim clamps to 70 deg from down")
	check(sentry.lock_directions.size(), 2, "clamped pair has two directions")
	check_near(rad_to_deg(atan2(sentry.lock_directions[0].x, sentry.lock_directions[0].y)), 56.0, 0.001, "low line is 14 deg left of base")
	check_near(rad_to_deg(atan2(sentry.lock_directions[1].x, sentry.lock_directions[1].y)), 84.0, 0.001, "high line is 14 deg right of base")
	check(sentry.lock_directions[0].y > 0.0 and sentry.lock_directions[1].y > 0.0, true, "both directions point down at lane edge")
	step_until(enc, 236)
	check(enc.enemy_shots.size(), 2, "clamped twin fires both shots")
	for shot in enc.enemy_shots:
		check(shot.velocity.y > 0.0, true, "clamped twin shots travel downward")
	var cancel_stage := bare_stage()
	cancel_stage.hover_ticks = 0
	cancel_stage.start = Vector2(180, 520)
	cancel_stage.twin_sentry_health = 4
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
	stage.spawns = [{"tick": 0, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 300.0, "y": 130.0, "leave_tick": 100000, "warnings": PackedInt32Array([120, 300]), "rail_xs": PackedFloat32Array([240.0, 300.0])}]
	var enc := Encounter.new(stage, LATCH)
	var battery: Encounter.Enemy = enc.enemies[0]
	check([battery.kind, battery.variant, battery.health, battery.size], [&"battery", &"carriage_battery", 22, Vector2(40, 40)], "carriage battery stats")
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
	stage.spawns = [{"tick": 0, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 180.0, "y": 130.0, "warnings": PackedInt32Array([40]), "rail_xs": PackedFloat32Array([180.0])}]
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
	var w6_carriage_muzzles: Array = []
	var w4_twin_flash_muzzles: Array = []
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
				if enc.ticks in [4070, 4144, 4145, 4245, 4420, 4560, 4690, 4764]:
					carriage_x[enc.ticks] = enemy.position.x
		if escort_seen and not escort_alive and escort_gone_tick < 0:
			escort_gone_tick = enc.ticks
		if enc.ticks == 2555:
			for event in events_of(enc.events, &"sentry_flash"):
				if bool(event.twin):
					w4_twin_flash_muzzles = Array(event.muzzles)
		if enc.ticks in [4070, 4245, 4420, 4560, 4690]:
			for event in events_of(enc.events, &"stripe_warning"):
				if bool(event.harmful):
					w6_carriage_muzzles.append([float(event.center_x), float(event.top), float(event.width)])
		if enc.ticks == 5880:
			for enemy in enc.enemies:
				if enemy.entry_tick < 5880:
					w7_start_ok = false
	check(carriage_x, {4070: 240.0, 4144: 240.0, 4145: 239.0, 4245: 180.0, 4420: 120.0, 4560: 180.0, 4690: 235.0, 4764: 235.0},
		"W6 carriage reaches each stop, holds through its strike and then glides on")
	check(w6_carriage_muzzles, [[240.0, 150.0, 40.0], [180.0, 150.0, 40.0], [120.0, 150.0, 40.0], [180.0, 150.0, 40.0], [235.0, 150.0, 40.0]],
		"W6 carriage warns and fires from its own locked muzzle at every stop")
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
	check(w4_twin_flash_muzzles, [Vector2(168, 171), Vector2(192, 171)],
		"real W4 twin-arc flash carries its two actual muzzle origins")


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
	check([main.fighter_index, main.gun_mode], [1, 0], "fresh Main: Rail Sweeper with Twin")
	main._fighter_action(&"mode_1")
	check(main.gun_mode, 1, "the second gun button equips Rapid")
	main._fighter_action(&"prev")
	check([main.fighter_index, main.gun_mode], [0, 0], "Latch loads its own default Spear")
	main._fighter_action(&"mode_1")
	main._fighter_action(&"next")
	main._fighter_action(&"prev")
	check([main.fighter_index, main.gun_mode], [0, 1], "Latch remembers Slug")
	main._fighter_action(&"next")
	check([main.fighter_index, main.gun_mode], [1, 1], "Sweeper remembers Rapid")
	main._fighter_action(&"choose")
	check(main.screen, Main.Screen.MAP, "Choose goes to MAP")
	main._map_action(&"launch")
	check(main.screen, Main.Screen.LAUNCH, "Launch goes to LAUNCH")
	check(main.encounter.fighter, SHIPPED[1], "launch uses the selected fighter")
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
	check(main.encounter.fighter, SHIPPED[1], "Retry keeps the Rail Sweeper")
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
	main._fighter_action(&"mode_1")
	main._choose()
	main._map_action(&"sector_3")
	check(main.gun_mode, 1, "state changed before restart")
	check(main.log_open, true, "log opened before restart")
	main.free()
	await process_frame
	var fresh: Node = await start_main()
	check([fresh.fighter_index, fresh.gun_mode], [1, 0], "fresh app forgets gun mode")
	check([fresh.log_open, fresh.log_tab, fresh.log_sector], [false, 0, 0], "fresh app closes the log")
	fresh.free()


func test_sfx_has_mode_and_route_cues() -> void:
	var main: Node = await start_main()
	var streams: Dictionary = main.sfx._streams
	for id: StringName in [&"shot1", &"shot2", &"shot3", &"shot_slug1", &"shot_slug2", &"shot_slug3",
			&"shot_rapid1", &"shot_rapid2", &"shot_rapid3", &"sector_chime", &"warn", &"warn_low",
			&"warn_heavy", &"fan_fire", &"heavy_fire", &"rock_break"]:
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


func test_sfx_music_follows_chapter_and_pause() -> void:
	for chapter in ChapterCatalog.count():
		var main := await start_main()
		var music: AudioStreamPlayer = main.sfx._music
		check(music.playing, false, "no hangar music")
		main._choose()
		main.chapters_cleared = chapter
		main._select_chapter(chapter)
		check(music.playing, false, "no map music")
		main._launch()
		check(music.bus, &"Music", "separate score bus")
		check(music.playing and music.stream is AudioStreamOggVorbis and music.stream.loop, true, "loop on launch")
		check(music.stream.resource_path, "res://audio/stage.ogg", "stage on launch")
		tick_main(main, main.LAUNCH_TICKS)
		main.encounter.ticks = 7198
		tick_main(main)
		check(music.stream.resource_path, "res://audio/stage.ogg", "stage through tick 7199")
		tick_main(main)
		check(music.stream.resource_path, "res://audio/boss.ogg", "boss at tick 7200 chapter %d" % chapter)
		check(music.playing and music.stream is AudioStreamOggVorbis and music.stream.loop, true, "looping boss")
		var playback := music.get_stream_playback()
		tick_main(main)
		main.sfx.play(&"warn")
		main._pause()
		check(music.stream_paused, true, "score frozen")
		for player in main.sfx._players:
			if player.playing:
				check(player.stream_paused, true, "active cue frozen")
		tap(0, main.hud.resume_rect().get_center())
		check(music.stream_paused, false, "score resumes")
		check(music.get_stream_playback(), playback, "no restart on next tick or resume")
		var ending: Array[Dictionary] = [{"type": &"lost"}]
		main.sfx.play_events(ending)
		main._enter_lost()
		check(music.playing, false, "loss stops score")
		check(main.sfx._players.any(func(p): return p.playing and p.stream == main.sfx._streams[&"loss"]), true, "loss cue survives")
		tick_main(main, main.LOST_HOLD_TICKS)
		main._retry()
		check(music.stream.resource_path, "res://audio/stage.ogg", "retry returns to stage")
		var retry := music.get_stream_playback()
		ending[0].type = &"boss_broken"
		main.sfx.play_events(ending)
		main._enter_victory()
		check(music.playing, false, "victory stops score")
		check(main.sfx._players.any(func(p): return p.playing and p.stream == main.sfx._streams[&"clear"]), true, "clear cue survives")
		tick_main(main, main.VICTORY_TICKS)
		main._replay()
		check(music.stream.resource_path, "res://audio/stage.ogg", "replay returns to stage")
		check(music.get_stream_playback() != retry, true, "replay has fresh playback")
		main.free()
		check(is_instance_valid(music), false, "scene owns its audio")


func test_sfx_warnings_survive_fire_and_impacts() -> void:
	var main := await start_main()
	var audio: Node = main.sfx
	check(AudioServer.get_bus_index(&"Effects") > 0 and AudioServer.get_bus_index(&"Music") > 0, true, "mix buses loaded")
	for player in audio._players:
		check(player.bus, &"Effects", "cue bus")
	for stream in audio._streams.values():
		check(stream is AudioStreamWAV and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, true, "one-shot WAV")
	var charges: Array[Dictionary] = [{"type": &"sentry_flash"}, {"type": &"stripe_warning"},
			{"type": &"turret_charge", "variant": &"siege_tower"}]
	audio.play_events(charges)
	for style in [&"spear", &"twin", &"slug", &"rapid", &"burst", &"spread"]:
		for rank in range(1, 4):
			var volley: Array[Dictionary] = [{"type": &"volley_fired", "style": style, "rank": rank}, {"type": &"shot_hit"}]
			audio.play_events(volley)
			var cue := "shot%d" % rank if style == &"spear" else "shot_%s%d" % [style, rank]
			var shot: AudioStreamPlayer = audio._shots.players[audio._shots.next - 1]
			check(shot.stream.resource_path, "res://audio/%s.wav" % cue, "volley %s" % cue)
			if style == &"burst":
				var burst := shot.get_stream_playback()
				for i in range(1, 4):
					volley[0].burst_index = i
					audio.play_events(volley)
				check(shot.get_stream_playback(), burst, "one cue for the whole burst")
	check(audio._shots.players.size() <= 3, true, "bounded fire")
	for id in [&"warn", &"warn_low", &"warn_heavy"]:
		check(audio._players.any(func(p): return p.playing and p.stream == audio._streams[id]), true, "preserved %s" % id)
	main.free()


func test_gun_and_difficulty_taps_drive_the_live_bay() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	tap(0, menu.hit_rect(&"mode_1").get_center())
	tap(0, menu.hit_rect(&"mode_1").get_center())
	check([main.screen, menu.gun_mode], [Main.Screen.FIGHTER, 1], "a second tap on the selected gun keeps it")
	tap(0, menu.hit_rect(&"next").get_center())
	check(menu.gun_mode, 0, "Viper shows its own gun")
	tap(0, menu.hit_rect(&"prev").get_center())
	check(menu.gun_mode, 1, "Rail Sweeper remembers Rapid")
	tap(0, menu.hit_rect(&"hard").get_center())
	check([main.difficulty_index, menu.difficulty_index], [2, 2], "Hard is shown selected")
	# The bay flies a real Encounter with the shown craft and gun, on the menu clock.
	tick_main(main, 90)
	await process_frame
	var demo: Encounter = main.arena._demo
	check([demo.fighter, demo.gun_mode, demo.ticks], [SHIPPED[1], 1, main.preview_ticks], "the bay fires the shown gun")
	check(demo.friendly_shots.size() > 0, true, "rounds are in the air")
	# A late weapon switch rebuilds a running preview partway through a pass.
	tick_main(main, 320)
	tap(0, menu.hit_rect(&"mode_0").get_center())
	await process_frame
	demo = main.arena._demo
	check([demo.ticks, demo.gun_mode, demo.enemies.size()], [410, 0, 2], "late switch shows one crossing pair without stacked targets")
	tap(0, menu.hit_rect(&"mode_1").get_center())
	var rect: Rect2 = menu.bay_rect
	tap(0, rect.get_center())
	check([main.screen, main.encounter], [Main.Screen.FIGHTER, null], "the bay is a picture, never a run")
	tap(0, menu.hit_rect(&"choose").get_center())
	tap(0, menu.hit_rect(&"launch").get_center())
	check([main.encounter.gun_mode, main.run_difficulty.id], [1, &"hard"], "Launch takes the gun and difficulty shown")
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
		check(menu.chapters_cleared, 0, "a page change cannot reveal the ending")
	tap(0, menu.hit_rect(&"close").get_center())
	check(menu.log_open, false, "Close returns to map")
	tap(0, launch)
	check(main.screen, Main.Screen.LAUNCH, "launch works in one tap after leaving the log")
	main._enter_clear()
	tap(0, menu.hit_rect(&"map").get_center())
	tap(0, menu.hit_rect(&"log").get_center())
	check([menu.log_open, menu.chapters_cleared], [true, 1], "clearing adds the recorder to the log")
	main.free()


func test_log_controls_clear_cutouts_and_neighboring_buttons() -> void:
	for h in [640, 800]:
		var main: Node = await start_main()
		root.size = Vector2i(720, h * 2)
		await process_frame
		await process_frame
		var safe_area := Rect2(4, 30, 352, h - 46)
		main.hud.fit(safe_area, 1.25)
		_check_menu_targets(main.hud.menu, safe_area, HANGAR_ACTIONS)
		check(main.hud.menu.bay_rect.size.y >= 150, true, "the bay stays usable at 1.25 scale")
		main._choose()
		_check_menu_targets(main.hud.menu, safe_area, [&"log", &"launch", &"back",
			&"sector_0", &"sector_1", &"sector_2", &"sector_3"])
		tap(0, main.hud.menu.hit_rect(&"log").get_center())
		_check_menu_targets(main.hud.menu, safe_area, [&"close", &"craft", &"route", &"threats"])
		tap(0, main.hud.menu.hit_rect(&"threats").get_center())
		var actions: Array[StringName] = [&"close", &"craft", &"route", &"threats"]
		actions.append_array(FIELD_LOG.THREATS.keys())
		_check_menu_targets(main.hud.menu, safe_area, actions)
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
	main._select_fighter(0)
	main._select_mode(1)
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
	var player: AudioStreamPlayer = main.sfx._shots.players[main.sfx._shots.next - 1]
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


func _active_stripe(center_x: float, top: float, harmful: bool, source: StringName = &"battery",
		width: float = 40.0) -> Encounter.LaneStripe:
	var stripe := Encounter.LaneStripe.new()
	stripe.center_x = center_x
	stripe.top = top
	stripe.width = width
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
	check(stage.battery_beam_width, 40.0, "battery beam width matches its 40px housing")
	check(stage.clamp_beam_width, 48.0, "clamp beam width is 48")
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
			check(beam_hits[0].at, Vector2(200, 520), "%s impact stays on the 40-wide beam when the swipe ends beyond it" % fighter.id)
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
		[&"turret", &""], [&"turret", &"siege_tower"],
		[&"asteroid", &"small"], [&"asteroid", &"large"],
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
		check(fired.position, Vector2(180, 322), "shot spawns at the sentry muzzle (0, +22)")
	check(far_enc.hull, 3, "no phantom sweep from the origin on the fire tick")
	# Same sentry firing at a ship that sweeps across the muzzle on that tick.
	var sweep_stage := bare_stage()
	sweep_stage.hover_ticks = 0
	sweep_stage.start = Vector2(100, 322)
	sweep_stage.spawns = [{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 300.0,
		"flashes": PackedInt32Array([1])}]
	var sweep_enc := Encounter.new(sweep_stage, LATCH)
	for i in 36:
		sweep_enc.step(Vector2.ZERO)
	check(sweep_enc.enemy_shots.size(), 0, "no shot before the flash ends")
	sweep_enc.step(Vector2(65, 0))  # tick 37: ship x 100 -> 165 at muzzle height 322
	check(sweep_enc.ticks, 37, "fire tick with swept drag")
	check(sweep_enc.hull, 2, "shot fired at the muzzle hits a ship sweeping across it")
	var hits := events_of(sweep_enc.events, &"hull_hit")
	check(hits.size(), 1, "one hull_hit on fire-tick muzzle sweep")
	if hits.size() == 1:
		check(hits[0].cause, &"sentry", "muzzle shot wins cause over simultaneous body contact")
		check(hits[0].at, Vector2(180, 322), "fire-tick causal point is the muzzle")


func test_field_log_roster_uses_live_stats_and_describes_each_counter() -> void:
	var stage := LaunchRail.new()
	var threats: Dictionary = FIELD_LOG.THREATS
	check(threats.size(), 15, "skiffs, rocks and both boss targets have individual entries")
	var copy := ""
	for action: StringName in threats:
		var card: Dictionary = threats[action]
		var stats: Vector2i = FIELD_LOG.threat_stats(stage, action)
		check(stats.x > 0, true, "%s has live health" % action)
		check(stats.y, 2 if action == &"foe_siege" else 1, "%s shows the single-hit cost" % action)
		check(card.source in ["RAM", "SHOT", "SHELL", "BEAM"], true, "%s labels its hit type" % action)
		for key in ["attack", "counter", "story"]:
			var line := String(card[key])
			check(line.is_empty(), false, "%s includes %s" % [action, key])
			copy += " " + line
	check(copy.contains("CONTACT"), true, "solid hull contact explained")
	check(copy.contains("GLOWS") and copy.contains("BEAM"), true, "local charge and live beam explained")
	check(copy.contains("STRIPED"), false, "no hint to look for a predicted lane")
	for row: Array in [[&"foe_sentry", 10], [&"foe_twin", 14], [&"foe_bulwark", 12], [&"foe_battery", 22],
			[&"foe_carriage", 22], [&"foe_turret", 18], [&"foe_siege", 32]]:
		check(FIELD_LOG.threat_stats(stage, row[0]).x, row[1], "%s shows its Stage 1 health" % row[0])
	stage.siege_health = 19
	stage.heavy_shell_damage = 1
	check(FIELD_LOG.threat_stats(stage, &"foe_siege"), Vector2i(19, 1), "Siege HP and shell cost follow stage tuning")
	stage.scout_health = 8
	check(FIELD_LOG.threat_stats(stage, &"foe_weaver").x, 8, "Weaver shares Scout HP")
	stage.clamp_health = 130
	check(FIELD_LOG.threat_stats(stage, &"foe_clamp").x, 130, "clamp HP is independent of drive HP")


func test_threat_portraits_select_only_inside_the_log_and_reset_on_exit() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	main._choose()
	tap(0, menu.hit_rect(&"log").get_center())
	main._map_action(&"foe_siege")
	check(main.log_threat, &"foe_scout", "no hidden selection behind Route")
	tap(0, menu.hit_rect(&"threats").get_center())
	for action: StringName in FIELD_LOG.THREATS:
		var at: Vector2 = menu.hit_rect(action).get_center()
		tap(0, at)
		check([main.log_threat, menu.log_threat], [action, action], "tapping %s shows its profile" % action)
	tap(0, menu.hit_rect(&"foe_siege").get_center())
	tap(0, menu.hit_rect(&"foe_siege").get_center())
	main._map_action(&"foe_invalid")
	main._map_action(&"launch")
	check(main.encounter, null, "a roster tap cannot launch a run")
	tap(0, menu.hit_rect(&"craft").get_center())
	check(menu.hit_rect(&"foe_siege").size, Vector2.ZERO, "Craft hides all roster targets")
	tap(0, menu.hit_rect(&"threats").get_center())
	check(main.log_threat, &"foe_siege", "retain selection while browsing tabs")
	tap(0, menu.hit_rect(&"close").get_center())
	check(main.log_threat, &"foe_scout", "Close clears selection")
	tap(0, menu.hit_rect(&"log").get_center())
	tap(0, menu.hit_rect(&"threats").get_center())
	tap(0, menu.hit_rect(&"foe_drive").get_center())
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check([main.screen, main.log_open, main.log_threat], [Main.Screen.MAP, false, &"foe_scout"], "Back clears selection")
	main.free()


func test_muzzle_sparks_match_each_projectile_on_release() -> void:
	for gun in [
		[&"sentry", &"", 1], [&"sentry", &"twin_sentry", 2],
		[&"turret", &"", 1], [&"turret", &"siege_tower", 1],
	]:
		var main: Node = await start_main()
		var stage := bare_stage()
		var entry := {"tick": 0, "kind": gun[0], "variant": gun[1], "x": 280.0, "y": 100.0}
		var delay := stage.sentry_flash_ticks
		if gun[0] == &"turret":
			entry.move = &"rail_anchor"
			entry.warnings = PackedInt32Array([150])
			delay = stage.siege_charge_ticks if gun[1] == &"siege_tower" else stage.rail_turret_charge_ticks
		else:
			entry.move = &"hover"
			entry.flashes = PackedInt32Array([150])
		stage.spawns = [entry]
		main._start_run(LATCH, stage, 1, false, false, 0)
		tick_main(main, 150 + delay)
		var flashes: Array[Vector2] = []
		for fx: Dictionary in main.arena.effects:
			if fx.kind == &"muzzle_enemy":
				flashes.append(fx.pos)
		var shots: Array[Vector2] = []
		for shot in main.encounter.enemy_shots:
			shots.append(shot.position)
		check(flashes.size(), gun[2], "one muzzle spark per firing port on %s %s" % [gun[0], gun[1]])
		check(flashes, shots, "release spark and shot share actual origins")
		main.free()


# ---- Attack origins, towers and asteroids ----------------------------------

func _add_direct_shot(enc: Encounter, kind: StringName, at: Vector2,
		radius: float = 5.0, damage: int = 1) -> Encounter.EnemyShot:
	var shot := Encounter.EnemyShot.new()
	shot.position = at
	shot.prev_position = at
	shot.velocity = Vector2.ZERO
	shot.radius = radius
	shot.kind = kind
	shot.damage = damage
	enc.enemy_shots.append(shot)
	return shot


func _origin_clear_of_hud(p: Vector2) -> bool:
	if p.x < 0.0 or p.x > 360.0 or p.y <= 28.0 or p.y >= 640.0:
		return false
	if p.x >= 312.0 and p.y < 48.0:
		return false
	return true


func test_stage_health_budget_matches_trd_table() -> void:
	var stage := LaunchRail.new()
	var bounds: Array = [0, 540, 1200, 1800, 3120, 3900, 4800, 5880, 6600]
	var wave_hp: Array = [0, 0, 0, 0, 0, 0, 0, 0]
	var total := 0
	for entry: Dictionary in stage.spawns:
		var h := 0
		var variant: StringName = entry.get("variant", &"")
		match entry.kind:
			&"scout": h = 12 if variant == &"bulwark" else 3
			&"sentry": h = 14 if variant == &"twin_sentry" else 10
			&"battery": h = 22
			&"skiff": h = 8
			&"turret": h = 32 if variant == &"siege_tower" else 18
			&"asteroid": h = 10 if variant == &"large" else 3
			_:
				h = 0
		total += h
		var tick: int = int(entry.get("tick", 0))
		var wave := 7
		for k in range(1, 8):
			if tick < int(bounds[k]):
				wave = k - 1
				break
		wave_hp[wave] += h
	check(wave_hp, [22, 19, 14, 79, 43, 62, 60, 74], "wave HP matches the TRD T16 budget table")
	check(total, 373, "W1-W8 total health is 373")


func test_real_w5_battery_and_an_x300_battery_strike_their_own_muzzles() -> void:
	var stage := LaunchRail.new()
	stage.battery_health = 100000  # keep it alive for all five warnings after the parked ship collects rank 2
	var enc := Encounter.new(stage, LATCH)
	var warnings: Array = []
	var strikes: Array = []
	var battery_id := -1
	var beam_hits: Array = []
	for i in 3900:
		enc.step(Vector2.ZERO)
		enc.hull = 3
		for enemy in enc.enemies:
			if enemy.kind == &"battery" and enemy.entry_tick == 3190:
				battery_id = enemy.id
		for event in enc.events:
			if event.type == &"stripe_warning" and event.source == &"battery" and int(event.owner_id) == battery_id:
				warnings.append([enc.ticks, float(event.center_x), float(event.top), float(event.width)])
			elif event.type == &"stripe_strike" and event.source == &"battery" and int(event.owner_id) == battery_id:
				strikes.append([enc.ticks, float(event.center_x), float(event.top), float(event.width)])
			elif event.type == &"hull_hit" and event.cause == &"stripe":
				beam_hits.append(enc.ticks)
	check(battery_id > 0, true, "W5 fixed battery spawned")
	check(warnings, [
		[3265, 180.0, 150.0, 40.0], [3400, 180.0, 150.0, 40.0], [3535, 180.0, 150.0, 40.0],
		[3670, 180.0, 150.0, 40.0], [3790, 180.0, 150.0, 40.0],
	], "W5 battery warns from its own center muzzle with a 40-wide beam")
	check(strikes, [
		[3325, 180.0, 150.0, 40.0], [3460, 180.0, 150.0, 40.0], [3595, 180.0, 150.0, 40.0],
		[3730, 180.0, 150.0, 40.0], [3850, 180.0, 150.0, 40.0],
	], "W5 battery strikes the column it warned")
	check(beam_hits, [3325, 3460, 3595, 3730, 3850], "a ship left at x180 is hit by every W5 beam")
	# A ship under x300 is hit by that exact column at its strike tick.
	var stage2 := bare_stage()
	stage2.start = Vector2(300, 520)
	stage2.battery_health = 100000
	stage2.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 300.0, "y": 130.0,
		"warnings": PackedInt32Array([3240])}]
	var enc2 := Encounter.new(stage2, LATCH)
	step_until(enc2, 3300)
	var hits := events_of(enc2.events, &"hull_hit")
	check(hits.size(), 1, "one hull_hit when the x300 strike lands")
	if hits.size() == 1:
		check(hits[0].cause, &"stripe", "x300 beam cause")
		check(hits[0].at, Vector2(300, 520), "x300 beam contact sits on its own center")
	check(enc2.hull, 2, "x300 beam costs one hull point")


func test_sentry_single_and_twin_shots_spawn_at_actual_muzzles() -> void:
	# Single sentry: lock from muzzle (230, 172) to the ship and fire from there.
	var single_stage := bare_stage()
	single_stage.hover_ticks = 0
	single_stage.start = Vector2(180, 520)
	single_stage.spawns = [{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 230.0, "y": 150.0,
		"flashes": PackedInt32Array([10])}]
	var single := Encounter.new(single_stage, LATCH)
	step_until(single, 10)
	var flash := events_of(single.events, &"sentry_flash")
	check(flash.size(), 1, "single sentry flashes once")
	if flash.size() == 1:
		check(Array(flash[0].muzzles), [Vector2(230, 172)], "single sentry muzzle is (0, +22)")
		check(flash[0].at, Vector2(230, 172), "flash at equals muzzle")
		var dir: Vector2 = flash[0].directions[0]
		var expected_dir: Vector2 = (Vector2(180, 520) - Vector2(230, 172)).normalized()
		check_near(dir.x, expected_dir.x, 0.0001, "single lock direction x from muzzle")
		check_near(dir.y, expected_dir.y, 0.0001, "single lock direction y from muzzle")
	step_until(single, 46)
	var fired := events_of(single.events, &"sentry_fired")
	check(fired.size(), 1, "single sentry fires on flash + 36")
	check(single.enemy_shots.size(), 1, "one single shot")
	if single.enemy_shots.size() == 1 and fired.size() == 1:
		var shot: Encounter.EnemyShot = single.enemy_shots[0]
		var expected_dir: Vector2 = (Vector2(180, 520) - Vector2(230, 172)).normalized()
		check(shot.position, Vector2(230, 172), "single shot spawns at muzzle (230, 172)")
		check(shot.prev_position, shot.position, "single shot starts with zero origin sweep")
		check_near(shot.velocity.x, expected_dir.x * 240.0, 0.01, "single shot velocity x")
		check_near(shot.velocity.y, expected_dir.y * 240.0, 0.01, "single shot velocity y")
		check(Array(fired[0].muzzles), [Vector2(230, 172)], "fired event lists single muzzle")
		check(fired[0].at, Vector2(230, 172), "fired event at is the muzzle")

	# Twin sentry: two shots from two muzzles with two locked directions.
	var twin_stage := bare_stage()
	twin_stage.hover_ticks = 0
	twin_stage.start = Vector2(230, 520)
	twin_stage.spawns = [{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover",
		"x": 180.0, "y": 150.0, "flashes": PackedInt32Array([10])}]
	var twin := Encounter.new(twin_stage, LATCH)
	step_until(twin, 10)
	var tflash := events_of(twin.events, &"sentry_flash")
	check(tflash.size(), 1, "twin flashes once")
	var expected_muzzles: Array = [Vector2(168, 171), Vector2(192, 171)]
	if tflash.size() == 1:
		check(Array(tflash[0].muzzles), expected_muzzles, "twin muzzles are (-12,+21) and (+12,+21)")
		check(tflash[0].at, Vector2(168, 171), "twin flash at is first muzzle")
		check(Array(tflash[0].directions).size(), 2, "twin flash carries two directions")
	step_until(twin, 46)
	var tfired := events_of(twin.events, &"sentry_fired")
	check(tfired.size(), 1, "twin fires once")
	check(twin.enemy_shots.size(), 2, "twin fires two shots")
	if twin.enemy_shots.size() == 2 and tfired.size() == 1:
		for i in 2:
			var shot: Encounter.EnemyShot = twin.enemy_shots[i]
			var dir: Vector2 = tfired[0].directions[i]
			check(shot.position, expected_muzzles[i], "twin shot %d spawns at its own muzzle" % i)
			check(shot.prev_position, shot.position, "twin shot %d zero origin sweep" % i)
			check_near(shot.velocity.x, dir.x * 240.0, 0.01, "twin shot %d velocity x" % i)
			check_near(shot.velocity.y, dir.y * 240.0, 0.01, "twin shot %d velocity y" % i)
		check(Array(tfired[0].muzzles), expected_muzzles, "twin fired event carries both muzzles")
		check(Array(tfired[0].directions), Array(tflash[0].directions), "twin fired directions match flash")


func test_rail_turret_motion_aim_snap_charge_sweep_and_live_muzzles() -> void:
	var stage := bare_stage()
	stage.start = Vector2(268, 520)
	stage.spawns = [{"tick": 0, "kind": &"turret", "move": &"rail_anchor", "x": 180.0, "y": 100.0,
		"warnings": PackedInt32Array([10])}]
	var enc := Encounter.new(stage, LATCH)
	var turret: Encounter.Enemy = enc.enemies[0]
	check([turret.kind, turret.variant, turret.health, turret.max_health, turret.size],
		[&"turret", &"", 18, 18, Vector2(38, 38)], "Rail Turret stats")
	step_until(enc, 9)
	check_near(turret.position.x, 180.0, 0.001, "rail turret keeps its x")
	check_near(turret.position.y, 100.0 + 9.0 * 40.0 / 60.0, 0.001, "rail turret scrolls 40 u/s")
	check(turret.charging, false, "not charging before its warning")
	check(turret.aim_angle > 0, true, "the idle head has already turned towards the fighter")
	enc.step(Vector2.ZERO)  # tick 10
	var charges := events_of(enc.events, &"turret_charge")
	check(charges.size(), 1, "turret_charge fires on warning tick 10")
	var charge: Dictionary = charges[0] if charges.size() == 1 else {}
	if not charge.is_empty():
		check(charge.kind, &"turret", "charge event kind")
		check(charge.variant, &"", "rail turret charge variant empty")
		check(int(charge.fires_tick), 52, "42-tick charge fires on tick 52")
		check(int(charge.charge_ticks), 42, "charge event carries 42")
		check(charge.at, charge.muzzles[0], "charge event at is first muzzle")
	check(turret.charging, true, "turret is charging after tick 10")
	check(turret.charge_start_tick, 10, "charge start tick recorded")
	check(turret.charge_total, 42, "charge total recorded")
	var expected_angle: float = deg_to_rad(10.0)  # desired ~12.0 snaps to 10
	check_near(turret.aim_angle, expected_angle, 0.0001, "aim snaps to 10 degrees within +/-60")
	var live_muzzles: PackedVector2Array = enc.enemy_muzzles(turret)
	check(live_muzzles.size(), 3, "rail turret has three actual muzzles")
	var offsets: PackedVector2Array = stage.rail_turret_barrel_offsets
	for i in 3:
		var expected_muzzle: Vector2 = turret.position + offsets[i].rotated(-turret.aim_angle).round()
		check(live_muzzles[i], expected_muzzle, "muzzle %d rotates offset by -aim_angle and rounds" % i)
	if not charge.is_empty():
		check(Array(charge.muzzles), Array(live_muzzles), "charge event muzzles match live rotated points")
		var dirs: PackedVector2Array = charge.directions
		check(dirs.size(), 3, "rail turret locks three directions")
		for i in 3:
			var expected_dir_deg: float = rad_to_deg(atan2(dirs[i].x, dirs[i].y))
			check_near(expected_dir_deg, 10.0 + (float(i) - 1.0) * 15.0, 0.001, "locked direction %d" % i)
	step_until(enc, 51)
	check(turret.charging, true, "still charging at tick 51")
	check_near(turret.aim_angle, expected_angle, 0.0001, "aim stays locked while charging")
	check_near(turret.position.y, 100.0 + 51.0 * 40.0 / 60.0, 0.001, "turret keeps scrolling while charging")
	var mid_muzzles: PackedVector2Array = enc.enemy_muzzles(turret)
	check_near(mid_muzzles[0].y - live_muzzles[0].y, 41.0 * 40.0 / 60.0, 0.01, "charge glow follows the moving muzzle")
	var locked: Array = Array(turret.lock_directions)
	# Left of center or on it, the sweep runs from the left barrel to the right.
	for i in 3:
		var due: int = 52 + 10 * i
		step_until(enc, due - 1)
		check(enc.enemy_shots.size(), i, "round %d waits for tick %d" % [i + 1, due])
		check(Array(enc.unfired_barrels(turret)), range(i, 3), "barrels still to fire stay lit before round %d" % (i + 1))
		enc.step(Vector2.ZERO)
		check(turret.charging, false, "charging ended at the first round")
		check_near(turret.position.y, 100.0 + due * 40.0 / 60.0, 0.001, "turret scrolls through round %d" % (i + 1))
		check_near(turret.aim_angle, expected_angle, 0.0001, "the lock holds through round %d" % (i + 1))
		var fired := events_of(enc.events, &"turret_fired")
		check(fired.size(), 1, "one turret_fired on tick %d" % due)
		check(enc.enemy_shots.size(), i + 1, "one more round in the air on tick %d" % due)
		if fired.size() != 1 or enc.enemy_shots.size() != i + 1:
			continue
		var event: Dictionary = fired[0]
		var muzzle: Vector2 = enc.enemy_muzzles(turret)[i]
		var shot: Encounter.EnemyShot = enc.enemy_shots[i]
		check([event.kind, event.variant, event.count, event.damage, event.index, event.barrel],
			[&"turret", &"", 1, 1, i, i], "round %d event" % (i + 1))
		check([event.at, Array(event.muzzles), Array(event.directions)], [muzzle, [muzzle], [locked[i]]], "round %d uses its live muzzle and locked line" % (i + 1))
		check([shot.kind, shot.radius, shot.damage, shot.position, shot.prev_position], [&"turret", 5.0, 1, muzzle, muzzle], "round %d leaves its own barrel" % (i + 1))
		check(shot.velocity.is_equal_approx(locked[i] * 210.0), true, "round %d flies at 210 along its locked line" % (i + 1))
	check(enc.unfired_barrels(turret).size(), 0, "every lamp is out after the last round")
	step_until(enc, 200)
	check(enc.enemy_shots.size() <= 3, true, "no fourth round")
	# Right of center the order turns around, so both sides sweep inward.
	var right_stage := bare_stage()
	right_stage.spawns = [{"tick": 0, "kind": &"turret", "move": &"rail_anchor", "x": 292.0, "y": 60.0,
		"warnings": PackedInt32Array([10])}]
	var right := Encounter.new(right_stage, LATCH)
	var rounds: Array = []
	for i in 90:
		right.step(Vector2.ZERO)
		for event in events_of(right.events, &"turret_fired"):
			rounds.append([right.ticks, event.barrel])
	check(rounds, [[52, 2], [62, 1], [72, 0]], "a right-side turret fires its right barrel first")


func test_tower_aim_clamps_and_snaps_to_five_degrees() -> void:
	var cases: Array = [
		[Vector2(332, 220), 60.0, 25.0],   # far right: clamps to limit
		[Vector2(28, 220), -60.0, -25.0],  # far left: clamps to limit
		[Vector2(180, 520), 0.0, 0.0],     # straight down
		[Vector2(248, 520), 10.0, 10.0],   # 12 deg desired snaps to 10
		[Vector2(112, 520), -10.0, -10.0], # -12 deg desired snaps to -10
	]
	for variant: StringName in [&"", &"siege_tower"]:
		for case: Array in cases:
			var stage := bare_stage()
			stage.rail_speed = 0.0
			stage.start = case[0]
			stage.spawns = [{"tick": 0, "kind": &"turret", "variant": variant, "move": &"rail_anchor",
				"x": 180.0, "y": 200.0, "warnings": PackedInt32Array([2])}]
			var enc := Encounter.new(stage, LATCH)
			step_until(enc, 2)
			var turret: Encounter.Enemy = enc.enemies[0]
			var expected_deg: float = float(case[1]) if variant == &"" else float(case[2])
			var label: String = "%s at ship %s" % [str(variant), str(case[0])]
			check_near(rad_to_deg(turret.aim_angle), expected_deg, 0.001, label + " snapped aim")
			check(turret.charging, true, label + " charging")
			var muzzles: PackedVector2Array = enc.enemy_muzzles(turret)
			check(muzzles.size(), 3 if variant == &"" else 1, label + " muzzle count")
			check(events_of(enc.events, &"turret_charge").size(), 1, label + " charge event")
			check_near(rad_to_deg(atan2(turret.lock_direction.x, turret.lock_direction.y)),
				expected_deg, 0.001, label + " base direction")
			if variant == &"siege_tower" and case[0] == Vector2(332, 220):
				check(muzzles[0], Vector2(189, 220),
					"siege bore at 25 degrees rotates (0,22) to rounded offset (9,20) from (180,200)")


func test_siege_tower_heavy_shell_stats_charge_and_fire() -> void:
	var stage := bare_stage()
	stage.rail_speed = 0.0
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"turret", "variant": &"siege_tower", "move": &"rail_anchor",
		"x": 180.0, "y": 300.0, "warnings": PackedInt32Array([10])}]
	var enc := Encounter.new(stage, LATCH)
	var siege: Encounter.Enemy = enc.enemies[0]
	check([siege.kind, siege.variant, siege.health, siege.max_health, siege.size],
		[&"turret", &"siege_tower", 32, 32, Vector2(48, 48)], "Siege Tower stats")
	step_until(enc, 10)
	var charges := events_of(enc.events, &"turret_charge")
	check(charges.size(), 1, "siege charge event on tick 10")
	if charges.size() == 1:
		check(charges[0].kind, &"turret", "siege charge kind turret")
		check(charges[0].variant, &"siege_tower", "siege charge variant")
		check(int(charges[0].fires_tick), 88, "78-tick siege charge fires tick 88")
		check(int(charges[0].charge_ticks), 78, "charge ticks 78")
		check(Array(charges[0].muzzles), [Vector2(180, 322)], "siege bore muzzle (0, +22)")
		check(Array(charges[0].directions), [Vector2(0, 1)], "siege aims straight down at ship x180")
	step_until(enc, 87)
	check(siege.charging, true, "still charging at tick 87")
	check(enc.enemy_shots.size(), 0, "no shell before charge ends")
	enc.step(Vector2.ZERO)  # tick 88
	var fired := events_of(enc.events, &"turret_fired")
	check(fired.size(), 1, "siege fires tick 88")
	check(enc.enemy_shots.size(), 1, "one heavy shell")
	check(siege.charging, false, "siege charging false after fire")
	if fired.size() == 1 and enc.enemy_shots.size() == 1:
		var event: Dictionary = fired[0]
		check(event.kind, &"turret", "siege fired kind")
		check(event.variant, &"siege_tower", "siege fired variant")
		check(int(event.count), 1, "siege fired count 1")
		check(int(event.damage), 2, "siege fired event damage 2")
		check(Array(event.muzzles), [Vector2(180, 322)], "siege fired muzzle")
		var shot: Encounter.EnemyShot = enc.enemy_shots[0]
		check(shot.kind, &"heavy_shell", "heavy shell kind")
		check(shot.damage, 2, "heavy shell damage 2")
		check(shot.radius, 9.0, "heavy shell radius 9")
		check(shot.position, Vector2(180, 322), "heavy shell spawns at siege bore muzzle")
		check(shot.prev_position, shot.position, "heavy shell zero origin sweep")
		check_near(shot.velocity.length(), 180.0, 0.01, "heavy shell speed 180")
		check_near(shot.velocity.y, 180.0, 0.01, "heavy shell travels down")

	# End-to-end: a real Siege Tower shot leaves 3 hull at 1 with 60-tick immunity.
	var live_stage := bare_stage()
	live_stage.start = Vector2(180, 520)
	live_stage.siege_health = 100000
	live_stage.rail_speed = 0.0
	live_stage.spawns = [{"tick": 0, "kind": &"turret", "variant": &"siege_tower", "move": &"rail_anchor",
		"x": 180.0, "y": 300.0, "warnings": PackedInt32Array([1])}]
	var live := Encounter.new(live_stage, LATCH)
	var hit_tick := -1
	var hit_event: Dictionary = {}
	for i in 250:
		live.step(Vector2.ZERO)
		for event in events_of(live.events, &"hull_hit"):
			if event.cause == &"heavy_shell":
				hit_tick = live.ticks
				hit_event = event
		if hit_tick >= 0:
			break
	check(hit_tick, 133, "siege shell from y322 reaches the nose on tick 133")
	check(live.outcome, Encounter.Outcome.RUNNING, "3 hull survives one heavy shell")
	check(live.hull, 1, "heavy shell leaves 3 hull at 1 hull")
	check(live.immune_ticks, 60, "heavy hit grants 60 ticks of immunity")
	if not hit_event.is_empty():
		check(hit_event.damage, 2, "heavy hull_hit damage 2")
		check(hit_event.cause, &"heavy_shell", "heavy hull_hit cause")


func test_tower_charge_canceled_when_destroyed() -> void:
	for variant: StringName in [&"", &"siege_tower"]:
		var stage := bare_stage()
		stage.start = Vector2(180, 520)
		stage.rail_turret_health = 4
		stage.siege_health = 4
		stage.spawns = [{"tick": 0, "kind": &"turret", "variant": variant, "move": &"rail_anchor",
			"x": 180.0, "y": 250.0, "warnings": PackedInt32Array([1])}]
		var enc := Encounter.new(stage, LATCH)
		var charge_seen := false
		var fired := 0
		var destroyed_tick := -1
		var charge_end := 1 + (78 if variant == &"siege_tower" else 42)
		for i in 140:
			enc.step(Vector2.ZERO)
			for event in enc.events:
				match event.type:
					&"turret_charge": charge_seen = true
					&"turret_fired": fired += 1
					&"enemy_destroyed": destroyed_tick = enc.ticks
		check(charge_seen, true, "%s charges before dying" % str(variant))
		check(destroyed_tick > 1 and destroyed_tick < charge_end, true,
			"%s destroyed mid-charge at tick %d before %d" % [str(variant), destroyed_tick, charge_end])
		check(fired, 0, "%s never fires after mid-charge destruction" % str(variant))
		check(enc.enemy_shots.size(), 0, "%s leaves no shots" % str(variant))
		check(enc.enemies.size(), 0, "%s removed" % str(variant))


func test_turret_destroyed_mid_sweep_cancels_its_remaining_rounds() -> void:
	# The first volleys land on ticks 6, 18, 30 and so on. Health decides which
	# one breaks the turret, without touching it.
	for case: Array in [[54, 1], [66, 2]]:
		var stage := bare_stage()
		stage.rail_speed = 0.0
		stage.start = Vector2(180, 520)
		stage.rail_turret_health = 1000
		stage.spawns = [{"tick": 0, "kind": &"turret", "move": &"rail_anchor", "x": 180.0, "y": 450.0,
			"warnings": PackedInt32Array([10])}]
		var trial := Encounter.new(stage, LATCH)
		var damage := 0
		while trial.ticks < case[0]:
			trial.step(Vector2.ZERO)
			for hit in events_of(trial.events, &"shot_hit"):
				damage += int(hit.damage)
		stage.rail_turret_health = damage
		var enc := Encounter.new(stage, LATCH)
		var fired := 0
		var destroyed_tick := -1
		var turret: Encounter.Enemy = enc.enemies[0]
		for i in 120:
			enc.step(Vector2.ZERO)
			fired += events_of(enc.events, &"turret_fired").size()
			if not events_of(enc.events, &"enemy_destroyed").is_empty():
				destroyed_tick = enc.ticks
		check(destroyed_tick > 42 + 10 * int(case[1]) and destroyed_tick < 52 + 10 * int(case[1]), true, "turret breaks between rounds (tick %d)" % destroyed_tick)
		check(fired, case[1], "a turret broken after round %d fires no more" % case[1])
		check(enc.unfired_barrels(turret).size(), 0, "its lamps go out")


func test_a_round_released_on_the_tick_its_turret_breaks_still_flies() -> void:
	var stage := bare_stage()
	stage.rail_speed = 0.0
	stage.start = Vector2(180, 520)
	stage.rail_turret_health = 2
	stage.spawns = [{"tick": 0, "kind": &"turret", "move": &"rail_anchor", "x": 180.0, "y": 200.0,
		"warnings": PackedInt32Array([1])}]
	# Find the tick the first shot lands, then make the charge end on it.
	var trial := Encounter.new(stage, LATCH)
	while events_of(trial.events, &"enemy_destroyed").is_empty() and trial.ticks < 200:
		trial.step(Vector2.ZERO)
	stage.rail_turret_charge_ticks = trial.ticks - 1
	var enc := Encounter.new(stage, LATCH)
	step_until(enc, trial.ticks)
	check(events_of(enc.events, &"turret_fired").size(), 1, "the first round leaves before hits resolve")
	check(events_of(enc.events, &"enemy_destroyed").size(), 1, "the turret breaks on that same tick")
	check(enc.enemy_shots.size(), 1, "the released round keeps flying")
	var later := 0
	for i in 40:
		enc.step(Vector2.ZERO)
		later += events_of(enc.events, &"turret_fired").size()
	check(later, 0, "no later round from a broken turret")


func test_pause_and_retry_mid_sweep_and_mid_pinch() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.twin_sentry_health = 1000
	stage.spawns = [
		{"tick": 0, "kind": &"turret", "move": &"rail_anchor", "x": 292.0, "y": 60.0, "warnings": PackedInt32Array([10])},
		{"tick": 0, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 120.0, "y": 150.0, "flashes": PackedInt32Array([100])},
	]
	var main: Node = await start_main()
	main._start_run(LATCH, stage, 1, false, false, 0)
	# [pause tick, ticks to run after, rounds expected on these ticks]
	var fired: Array = []
	for pause_at: int in [56, 112]:
		while main.encounter.ticks < pause_at:
			main._physics_process(1.0 / 60.0)
			for event in main.encounter.events:
				if event.type in [&"turret_fired", &"sentry_fired"]:
					fired.append([main.encounter.ticks, event.count])
		var turret: Encounter.Enemy = main.encounter.enemies[0]
		var twin: Encounter.Enemy = main.encounter.enemies[1]
		var held: Array = [turret.burst_left, turret.burst_tick, twin.flashing, Array(twin.lock_directions), main.encounter.enemy_shots.size()]
		main._pause()
		tick_main(main, 90)
		check(main.encounter.ticks, pause_at, "the attack clock stops at tick %d" % pause_at)
		check([turret.burst_left, turret.burst_tick, twin.flashing, Array(twin.lock_directions), main.encounter.enemy_shots.size()], held, "nothing about the attack changes while paused")
		main.paused = false
	while main.encounter.ticks < 140:
		main._physics_process(1.0 / 60.0)
		for event in main.encounter.events:
			if event.type in [&"turret_fired", &"sentry_fired"]:
				fired.append([main.encounter.ticks, event.count])
	check(fired, [[52, 1], [62, 1], [72, 1], [136, 2]], "every round keeps its own due tick across both pauses")
	# A heavy hit elsewhere ends the run while two barrels are still lit.
	main._start_run(LATCH, stage, 1, false, false, 0)
	main.encounter.hull = 1
	tick_main(main, 55)
	_add_direct_shot(main.encounter, &"turret", main.encounter.ship)
	tick_main(main, 1)
	var lost: Encounter = main.encounter
	check([main.screen, lost.unfired_barrels(lost.enemies[0]).size()], [Main.Screen.LOST, 2], "lost with two rounds still to fire")
	tick_main(main, 48)
	check([lost.ticks, lost.enemies[0].burst_left], [56, 2], "the loss frame holds the sweep still")
	tap(0, main.hud.menu.hit_rect(&"retry").get_center())
	check(main.encounter != lost, true, "Retry drops the interrupted sweep")
	check_fresh_run(main, LATCH, "retry after a loss mid-sweep")
	check(main.arena.effects.size(), 0, "no muzzle spark carries over")
	main.free()


func test_asteroid_drift_crack_split_and_no_inherited_motion() -> void:
	var stage := bare_stage()
	stage.start = Vector2(180, 520)
	stage.spawns = [{"tick": 0, "kind": &"asteroid", "variant": &"large", "move": &"drift",
		"x": 180.0, "y": 300.0, "vx": 0.0, "vy": 60.0}]
	var enc := Encounter.new(stage, LATCH)
	var large: Encounter.Enemy = enc.enemies[0]
	check([large.kind, large.variant, large.health, large.max_health, large.size],
		[&"asteroid", &"large", 10, 10, Vector2(48, 44)], "Large Asteroid stats")
	check(enc.enemy_muzzles(large).is_empty(), true, "asteroid has no attack muzzles")
	check(large.drift, Vector2(0, 60), "asteroid stores its drift")
	enc.step(Vector2.ZERO)
	check(large.position, Vector2(180, 301), "asteroid drifts at (vx, vy) per second")
	check(enc.enemy_shots.is_empty(), true, "asteroid never shoots")
	var health_seen: Array = []
	var split_event: Dictionary = {}
	var split_tick := -1
	for i in 200:
		enc.step(Vector2.ZERO)
		enc.hull = 3
		if enc.enemy_shots.size() > 0:
			check(enc.enemy_shots.size(), 0, "asteroid creates no enemy shots")
		for e in enc.enemies:
			if e.kind == &"asteroid" and e.variant == &"large":
				health_seen.append(e.health)
		for event in enc.events:
			if event.type == &"asteroid_split":
				split_event = event
				split_tick = enc.ticks
		if split_tick >= 0:
			break
	check(health_seen.has(4), true, "Large Asteroid shows cracked health at 4 (<=50% of 10)")
	check(split_tick > 0, true, "Large Asteroid eventually splits when destroyed by Latch")
	check(enc.enemies.size(), 2, "split replaces Large with two Small Asteroids")
	if split_tick > 0:
		check(int(split_event.enemy_id), large.id, "split event names parent")
		check(Array(split_event.positions), [Vector2(166, split_event.at.y), Vector2(194, split_event.at.y)],
			"split positions sit at parent x +-14")
		check(Array(split_event.velocities), [Vector2(-38, 110), Vector2(38, 110)],
			"split drift is (vx +-38, max(vy+45, 110))")
		var ids := PackedInt32Array()
		var before: Array = []
		for frag in enc.enemies:
			check([frag.kind, frag.variant, frag.health, frag.max_health, frag.size, frag.move_ticks],
				[&"asteroid", &"small", 3, 3, Vector2(24, 24), 0], "Small Asteroid fragment stats")
			check(frag.prev_position, frag.position, "fragment spawns with prev_position = position")
			check(frag.drift, Vector2(-38, 110) if frag.position.x < 180.0 else Vector2(38, 110),
				"fragment drift diverges from parent")
			ids.append(frag.id)
			before.append(frag.position)
		check(Array(split_event.spawned), Array(ids), "split event lists spawned fragment ids")
		enc.step(Vector2.ZERO)
		for i in enc.enemies.size():
			var frag: Encounter.Enemy = enc.enemies[i]
			check(frag.prev_position, before[i], "fragment swept from its own spawn point")
			check_near(frag.position.x - frag.prev_position.x, frag.drift.x / 60.0, 0.001, "fragment moves by its own drift x")
			check_near(frag.position.y - frag.prev_position.y, frag.drift.y / 60.0, 0.001, "fragment moves by its own drift y")


func test_large_asteroid_split_edges_and_calm_clear() -> void:
	for case: Array in [[25.0, [20.0, 39.0]], [335.0, [321.0, 340.0]]]:
		var stage := bare_stage()
		stage.start = Vector2(float(case[0]), 520)
		stage.large_asteroid_health = 1
		stage.spawns = [{"tick": 0, "kind": &"asteroid", "variant": &"large", "move": &"drift",
			"x": float(case[0]), "y": 300.0, "vx": 0.0, "vy": 0.0}]
		var enc := Encounter.new(stage, LATCH)
		var split_event: Dictionary = {}
		for i in 80:
			enc.step(Vector2.ZERO)
			enc.hull = 3
			for event in events_of(enc.events, &"asteroid_split"):
				split_event = event
			if not split_event.is_empty():
				break
		check(not split_event.is_empty(), true, "Large Asteroid at x %s splits" % case[0])
		if not split_event.is_empty():
			var xs: Array = []
			for p: Vector2 in split_event.positions:
				xs.append(p.x)
			check(xs, case[1], "split x positions clamp inside 20..340 for edge x %s" % case[0])
			check(enc.enemies.size(), 2, "two clamped Small fragments spawned")
			for frag in enc.enemies:
				check(frag.prev_position, frag.position, "edge fragment zero origin sweep")

	# CALM at tick 5 clears before the waiting shot can destroy the asteroid.
	var calm_stage := bare_stage()
	calm_stage.start = Vector2(180, 520)
	calm_stage.large_asteroid_health = 1
	calm_stage.calm_tick = 5
	calm_stage.clamps_tick = 100000
	calm_stage.calm_preview_offsets = PackedInt32Array()
	calm_stage.spawns = [{"tick": 4, "kind": &"asteroid", "variant": &"large", "move": &"drift",
		"x": 180.0, "y": 450.0, "vx": 0.0, "vy": 0.0}]
	var calm_enc := Encounter.new(calm_stage, LATCH)
	var calm_split := 0
	var calm_destroyed := 0
	for i in 5:
		calm_enc.step(Vector2.ZERO)
		calm_split += events_of(calm_enc.events, &"asteroid_split").size()
		calm_destroyed += events_of(calm_enc.events, &"enemy_destroyed").size()
	check(calm_enc.phase, Encounter.Phase.CALM, "tick 5 enters CALM")
	check(calm_enc.enemies.size(), 0, "CALM removes the Large Asteroid before any hit")
	check(calm_split, 0, "no split fragments on CALM transition")
	check(calm_destroyed, 0, "no phantom asteroid destruction at CALM")

	# A Large Asteroid split on tick 4 is cleared cleanly by CALM on tick 5.
	var clear_stage := bare_stage()
	clear_stage.start = Vector2(180, 520)
	clear_stage.large_asteroid_health = 1
	clear_stage.calm_tick = 6
	clear_stage.clamps_tick = 100000
	clear_stage.calm_preview_offsets = PackedInt32Array()
	clear_stage.spawns = [{"tick": 4, "kind": &"asteroid", "variant": &"large", "move": &"drift",
		"x": 180.0, "y": 480.0, "vx": 0.0, "vy": 0.0}]
	var clear_enc := Encounter.new(clear_stage, LATCH)
	step_until(clear_enc, 4)
	check(events_of(clear_enc.events, &"asteroid_split").size(), 1, "Large Asteroid splits on tick 4 before CALM")
	check(clear_enc.enemies.size(), 2, "two fragments live at tick 4")
	step_until(clear_enc, 5)
	check(clear_enc.enemies.size(), 2, "fragments still live at tick 5")
	step_until(clear_enc, 6)
	check(clear_enc.phase, Encounter.Phase.CALM, "CALM starts on tick 6")
	check(clear_enc.enemies.size(), 0, "CALM clears split fragments")
	check(events_of(clear_enc.events, &"asteroid_split").size(), 0, "no new split during CALM tick")


func test_asteroid_collision_priority_and_same_tick_kill_is_clean() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.spawns = [
		{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 300.0},
		{"tick": 0, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 180.0, "y": 360.0,
			"vx": 0.0, "vy": 0.0},
	]
	var enc := Encounter.new(stage, LATCH)
	var asteroid: Encounter.Enemy = enc.enemies[1]
	var first_hit: Dictionary = {}
	for i in 50:
		enc.step(Vector2.ZERO)
		enc.hull = 3
		var hits := events_of(enc.events, &"shot_hit")
		if not hits.is_empty():
			first_hit = hits[0]
			break
	check(not first_hit.is_empty(), true, "friendly shot reaches a target")
	if not first_hit.is_empty():
		check(int(first_hit.target_id), asteroid.id, "front-most target by y (asteroid at 360) takes the hit before scout at 300")
		check(first_hit.target, &"enemy", "asteroid hit uses enemy target")

	var kill_stage := bare_stage()
	kill_stage.start = Vector2(180, 520)
	kill_stage.large_asteroid_health = 2
	kill_stage.spawns = [{"tick": 0, "kind": &"asteroid", "variant": &"large", "move": &"drift",
		"x": 180.0, "y": 520.0, "vx": 0.0, "vy": 0.0}]
	var kill_enc := Encounter.new(kill_stage, LATCH)
	kill_enc.step(Vector2.ZERO)
	check(events_of(kill_enc.events, &"enemy_destroyed").size(), 1, "friendly fire destroys the overlapping Large Asteroid")
	check(events_of(kill_enc.events, &"hull_hit").size(), 0, "destroyed asteroid cannot ram on the kill tick")
	check(kill_enc.hull, 3, "hull intact after same-tick asteroid kill")
	check(events_of(kill_enc.events, &"asteroid_split").size(), 1, "same-tick kill still splits cleanly")
	check(kill_enc.enemies.size(), 2, "two fragments remain after same-tick kill")


func test_heavy_shell_damage_from_three_two_one_hull_and_immunity() -> void:
	for start_hull: int in [3, 2, 1]:
		var stage := bare_stage()
		stage.start = Vector2(180, 520)
		var enc := Encounter.new(stage, LATCH)
		enc.hull = start_hull
		var shot := _add_direct_shot(enc, &"heavy_shell", Vector2(180, 520), 9.0, 2)
		enc.step(Vector2.ZERO)
		var expected: int = maxi(start_hull - 2, 0)
		var label: String = "heavy shell from %d hull" % start_hull
		check(enc.hull, expected, label + " hull")
		check(enc.outcome, Encounter.Outcome.LOST if expected == 0 else Encounter.Outcome.RUNNING, label + " outcome")
		var hits := events_of(enc.events, &"hull_hit")
		check(hits.size(), 1, label + " one hull_hit")
		if hits.size() == 1:
			check(hits[0].damage, 2, label + " damage 2")
			check(hits[0].cause, &"heavy_shell", label + " cause")
			check(hits[0].at, Vector2(180, 520), label + " causal point")
			if expected == 0:
				check(hits[0].has("lethal_shot"), true, label + " lethal frame keeps lethal_shot")
				if hits[0].has("lethal_shot"):
					var lethal: Encounter.EnemyShot = hits[0].lethal_shot
					check(lethal, shot, label + " lethal_shot references the shell")
					check(lethal.kind, &"heavy_shell", label + " lethal shot kind")
					check(lethal.radius, 9.0, label + " lethal shot radius")
			else:
				check(enc.immune_ticks, 60, label + " grants 60 ticks immunity")
		if expected == 0:
			check(enc.enemy_shots.size(), 0, label + " hitting shell removed from live shots")

	# Immune ship passes the heavy shell with one local block and no hull loss.
	var stage_immune := bare_stage()
	stage_immune.start = Vector2(180, 520)
	var immune := Encounter.new(stage_immune, LATCH)
	_add_direct_shot(immune, &"sentry", Vector2(180, 520), 5.0, 1)
	immune.step(Vector2.ZERO)
	check(immune.hull, 2, "standard hit sets up the immune window")
	check(immune.immune_ticks, 60, "60 ticks immunity after standard hit")
	var heavy := _add_direct_shot(immune, &"heavy_shell", Vector2(180, 520), 9.0, 2)
	immune.step(Vector2.ZERO)
	check(immune.hull, 2, "heavy shell during immunity costs no hull")
	check(immune.immune_ticks, 59, "immunity counts down")
	check(heavy.passing, true, "blocked heavy shell is marked passing")
	check(immune.enemy_shots.has(heavy), true, "passing heavy shell stays in flight")
	var blocks := events_of(immune.events, &"immune_block")
	check(blocks.size(), 1, "one local immune block")
	if blocks.size() == 1:
		check(blocks[0].cause, &"heavy_shell", "immune block names heavy shell")


func test_same_tick_heavy_and_standard_hits_cap_at_highest_damage() -> void:
	var stage := bare_stage()
	stage.hover_ticks = 0
	stage.start = Vector2(180, 520)
	stage.scout_health = 100000
	stage.spawns = [{"tick": 0, "kind": &"scout", "move": &"hover", "x": 180.0, "y": 520.0}]
	var enc := Encounter.new(stage, LATCH)
	var light := _add_direct_shot(enc, &"sentry", Vector2(180, 520), 5.0, 1)
	var heavy := _add_direct_shot(enc, &"heavy_shell", Vector2(180, 520), 9.0, 2)
	enc.stripes.append(_active_stripe(180.0, 150.0, true, &"battery", 40.0))
	enc.step(Vector2.ZERO)
	check(enc.last_damage_source, &"heavy_shell", "feedback follows the highest damage")
	check(enc.hull, 1, "heavy + standard + body + beam costs only 2 hull, never 3 or 4")
	check(enc.immune_ticks, 60, "one 60-tick immunity window")
	var hits := events_of(enc.events, &"hull_hit")
	check(hits.size(), 1, "one hull_hit for all same-tick hazards")
	if hits.size() == 1:
		check(hits[0].damage, 2, "highest single damage 2 applied")
		check(hits[0].cause, &"heavy_shell", "heavy shell wins the cause on higher damage")
		check(hits[0].has("lethal_shot"), false, "non-lethal hit has no lethal_shot")
	check(enc.enemy_shots.size(), 0, "both overlapping shots are consumed")
	check(enc.stripes[0].immune_marked, true, "overlapping beam is marked so no block appears next tick")
	enc.step(Vector2.ZERO)
	check(enc.hull, 1, "next immune tick loses no hull")
	check(events_of(enc.events, &"immune_block").size(), 0, "same strike shows no beam block during immunity")
	# Equal 1-damage ties keep the earlier shot cause.
	var tie_stage := bare_stage()
	tie_stage.start = Vector2(180, 520)
	var tie := Encounter.new(tie_stage, LATCH)
	_add_direct_shot(tie, &"sentry", Vector2(180, 520), 5.0, 1)
	_add_direct_shot(tie, &"turret", Vector2(180, 520), 5.0, 1)
	tie.step(Vector2.ZERO)
	check(tie.hull, 2, "two 1-damage hits cost one hull")
	var tie_hits := events_of(tie.events, &"hull_hit")
	check(tie_hits.size(), 1, "two equal hits one hull_hit")
	if tie_hits.size() == 1:
		check(tie_hits[0].damage, 1, "tie damage 1")
		check(tie_hits[0].cause, &"sentry", "tie keeps earlier shot cause")


func test_real_stage_threat_origins_clear_of_hud_and_arena_edges() -> void:
	var stage := LaunchRail.new()
	stage.scout_health = 100000
	stage.sentry_health = 100000
	stage.twin_sentry_health = 100000
	stage.battery_health = 100000
	stage.skiff_health = 100000
	stage.bulwark_health = 100000
	stage.rail_turret_health = 100000
	stage.siege_health = 100000
	stage.small_asteroid_health = 100000
	stage.large_asteroid_health = 100000
	var enc := Encounter.new(stage, LATCH)
	var flashes := 0
	var sentry_fires := 0
	var tower_charges := 0
	var tower_fires := 0
	var beam_warnings := 0
	var beam_strikes := 0
	for i in 6600:
		enc.step(Vector2.ZERO)
		enc.hull = 3
		enc.immune_ticks = 0
		for event in enc.events:
			match event.type:
				&"sentry_flash":
					flashes += 1
					var muzzles: PackedVector2Array = event.muzzles
					check(muzzles.size(), 2 if bool(event.twin) else 1, "sentry flash muzzle count")
					check(event.at, muzzles[0], "sentry flash at first muzzle")
					for p: Vector2 in muzzles:
						check(_origin_clear_of_hud(p), true, "sentry flash origin %s clear of HUD and arena edges" % p)
				&"sentry_fired":
					sentry_fires += 1
					var muzzles: PackedVector2Array = event.muzzles
					check(muzzles.size(), 2 if int(event.count) == 2 else 1, "sentry fired muzzle count")
					for p: Vector2 in muzzles:
						check(_origin_clear_of_hud(p), true, "sentry fired origin %s clear of HUD" % p)
					for shot in enc.enemy_shots:
						if shot.prev_position == shot.position and shot.kind == &"sentry":
							check(muzzles.has(shot.position), true, "new sentry shot %s matches an event muzzle" % shot.position)
				&"turret_charge":
					tower_charges += 1
					var muzzles: PackedVector2Array = event.muzzles
					check(muzzles.size(), 1 if event.variant == &"siege_tower" else 3, "turret charge muzzle count")
					check(Array(event.directions).size(), muzzles.size(), "turret charge directions match muzzles")
					check(event.at, muzzles[0], "turret charge at first muzzle")
					for p: Vector2 in muzzles:
						check(_origin_clear_of_hud(p), true, "turret charge origin %s clear of HUD" % p)
					for enemy in enc.enemies:
						if enemy.id == int(event.enemy_id):
							check(enemy.position.y > 28.0, true, "tower body origin below HUD status band")
				&"turret_fired":
					tower_fires += 1
					var muzzles: PackedVector2Array = event.muzzles
					check(muzzles.size(), 1, "each round names its one muzzle")
					check(Array(event.directions).size(), muzzles.size(), "turret fired directions match muzzles")
					check(event.at, muzzles[0], "turret fired at first muzzle")
					for p: Vector2 in muzzles:
						check(_origin_clear_of_hud(p), true, "turret fired origin %s clear of HUD" % p)
					for shot in enc.enemy_shots:
						if shot.prev_position == shot.position:
							check(muzzles.has(shot.position), true, "new tower shot %s matches an event muzzle" % shot.position)
				&"stripe_warning":
					if bool(event.harmful):
						beam_warnings += 1
						var origin := Vector2(float(event.center_x), float(event.top))
						check(_origin_clear_of_hud(origin), true, "beam warning origin %s clear of HUD" % origin)
						check(float(event.width) in [40.0, 48.0], true, "beam width fitted 40 or 48")
				&"stripe_strike":
					if bool(event.harmful):
						beam_strikes += 1
						var origin := Vector2(float(event.center_x), float(event.top))
						check(_origin_clear_of_hud(origin), true, "beam strike origin %s clear of HUD" % origin)
	check(flashes, 17, "17 sentry flashes in W1-W8")
	check(sentry_fires, 17, "17 sentry fired events")
	check(tower_charges, 10, "10 tower charges in W4/W6/W8")
	check(tower_fires, 22, "6 sweeps of three rounds and 4 heavy shells")
	check(beam_warnings, 10, "10 harmful beam warnings in W5/W6")
	check(beam_strikes, 10, "10 harmful beam strikes in W5/W6")


func test_real_pilot_play_with_splits_stays_inside_t16() -> void:
	for fighter: Fighter in [LATCH, SWEEPER]:
		for mode in [0, 1]:
			var enc := Encounter.new(null, fighter, mode)
			var max_enemies := 0
			var max_armed := 0
			var splits := 0
			var guard := 0
			while enc.ticks < 7200 and enc.outcome == Encounter.Outcome.RUNNING and guard < 8000:
				enc.step(PILOT.approach_drag(enc, true))
				max_enemies = maxi(max_enemies, enc.enemies.size())
				var armed := 0
				for enemy in enc.enemies:
					if enemy.kind == &"sentry" or enemy.kind == &"battery" or enemy.kind == &"turret":
						armed += 1
				max_armed = maxi(max_armed, armed)
				splits += events_of(enc.events, &"asteroid_split").size()
				guard += 1
			var label: String = "%s mode %d" % [fighter.id, mode]
			check(enc.ticks, 7200, label + ": pilot reaches 2:00")
			check(enc.outcome, Encounter.Outcome.RUNNING, label + ": alive")
			check(enc.hull, 3, label + ": full hull")
			check(max_enemies <= 6, true, label + ": real play with splits stays <=6 active (saw %d, splits %d)" % [max_enemies, splits])
			check(max_armed <= 2, true, label + ": <=2 armed")


# ---- motion (T26) ----------------------------------------------------------

## A live flight with nothing to hit, so only the craft moves.
func start_empty_flight(craft: int) -> Node:
	var main: Node = await start_flight(craft)
	main.encounter.enemies.clear()
	main.encounter.next_spawn = 100000
	main.arena.reset_effects()
	return main


func drag_main(main: Node, by: Vector2, count: int = 1) -> void:
	for i in count:
		main._drag = by
		tick_main(main)


func test_motion_lean_answers_the_first_tick_and_never_skips_a_frame() -> void:
	for craft in 3:
		var main: Node = await start_empty_flight(craft)
		var flight = main.arena._flight
		var label: String = SHIPPED[craft].id
		drag_main(main, Vector2.ZERO, 40)
		check([flight.frame, flight.resting()], [0, true], label + ": level at rest")
		drag_main(main, Vector2(12, 0))
		check(flight.frame, 1, label + ": leans on the drag tick")
		var last: int = flight.frame
		var skipped := 0
		var adrift := 0
		var ends: Array[int] = []
		for leg: Array in [[12, 8], [-12, 10], [12, 10], [0, 40]]:
			for i in int(leg[1]):
				drag_main(main, Vector2(leg[0], 0))
				skipped += int(absi(flight.frame - last) > 1)
				adrift += int(main.arena._ship_at() != main.encounter.ship)
				last = flight.frame
			ends.append(last)
		check(ends, [2, -2, 2, 0] as Array[int], label + ": right, left, right, level")
		check([skipped, adrift], [0, 0], label + ": every frame is a neighbor and the drawn craft is the hull")
		check(flight.resting(), true, label + ": settles after the dodge")
		main.free()


func test_motion_engines_answer_every_direction() -> void:
	var burns := {}
	for way: Vector2 in [Vector2(0, -9), Vector2(0, 9), Vector2(9, 0), Vector2(-9, 0), Vector2(7, -7), Vector2.ZERO]:
		var main: Node = await start_empty_flight(1)
		if way.y > 0:
			drag_main(main, Vector2(0, -9), 15)
			drag_main(main, Vector2.ZERO, 40)
		drag_main(main, way, 10)
		var flight = main.arena._flight
		burns[way] = [main.arena._burn(flight.surge, flight.frame, -1), main.arena._burn(flight.surge, flight.frame, 1)]
		main.free()
	check(burns[Vector2.ZERO], [0, 0], "a still craft burns its plain flames")
	check(burns[Vector2(0, -9)][0] >= 6 and burns[Vector2(0, -9)][1] >= 6, true, "climbing lengthens both flames")
	check(burns[Vector2(0, 9)][0] <= -6 and burns[Vector2(0, 9)][1] <= -6, true, "falling back shortens both flames")
	check(burns[Vector2(9, 0)], [4, 0], "moving right burns the left engine")
	check(burns[Vector2(-9, 0)], [0, 4], "moving left burns the right engine")
	check(burns[Vector2(7, -7)][0] - burns[Vector2(7, -7)][1], 4, "a diagonal does both")
	check(burns[Vector2(7, -7)][1] >= 3, true, "a diagonal still climbs")


func test_motion_hangar_turns_the_tapped_way_and_reverses_without_a_jump() -> void:
	for side in [1, -1]:
		for reverse_at in 16:
			var main: Node = await start_main()
			var arena: Node2D = main.arena
			tick_main(main, 30)
			var home: float = arena._table.value
			tap(0, main.hud.menu.hit_rect(&"next" if side == 1 else &"prev").get_center())
			var label := "side %d reversed at %d" % [side, reverse_at]
			check(main.hud.menu.selected_fighter, posmod(1 + side, 3), label + ": the name changes on the tap")
			check(arena._table.value, home, label + ": the craft has not jumped")
			var biggest := 0.0
			var last := home
			var settled := 0
			for i in 60:
				if reverse_at > 0 and i == reverse_at:
					tap(0, main.hud.menu.hit_rect(&"prev" if side == 1 else &"next").get_center())
				tick_main(main)
				if i == 0:
					check(signf(arena._table.value - home), float(side), label + ": moves the tapped way at once")
				biggest = maxf(biggest, absf(arena._table.value - last))
				if arena._table.value != last:
					settled = i + 1
				last = arena._table.value
			check(biggest <= 0.2, true, label + ": no jump (largest %.3f of a berth)" % biggest)
			check(posmod(roundi(last), 3), main.fighter_index, label + ": the chosen craft is on the pad")
			check([arena._table.resting(), arena._bay_flight.frame], [true, 0], label + ": at rest")
			check(settled <= reverse_at + 15, true, label + ": settled within 15 ticks of the last tap (tick %d)" % settled)
			main.free()


func test_motion_twenty_fast_taps_end_on_the_right_craft() -> void:
	var main: Node = await start_main()
	var next: Vector2 = main.hud.menu.hit_rect(&"next").get_center()
	for i in 20:
		tap(0, next)
		tick_main(main)
		check(absf(main.arena._table.target - main.arena._table.value) <= 3.0, true, "tap %d leaves no queue" % i)
	check(main.fighter_index, 0, "20 taps from Rail Sweeper end on Latch")
	tick_main(main, 24)
	check(posmod(roundi(main.arena._table.value), 3), 0, "Latch is on the pad 24 ticks later")
	check_near(main.arena._table.value, main.arena._table.target, 0.02, "and has all but stopped")
	main.free()


func test_motion_controls_hold_still_and_take_the_first_touch() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	var pages := [[&"choose", &"back"], [&"log", &"close"]]
	for page: Array in pages:
		for tick in [0, 1, 4, 9]:
			tap(0, menu.hit_rect(page[0]).get_center())
			var before := {}
			for action: StringName in menu._hit:
				before[action] = menu.hit_rect(action)
			tick_main(main, tick)
			for action: StringName in before:
				check(menu.hit_rect(action), before[action], "%s holds still at tick %d" % [action, tick])
			tap(0, menu.hit_rect(page[1]).get_center())
			check([main.screen, main.log_open], [Main.Screen.FIGHTER if page[1] == &"back" else Main.Screen.MAP, false],
				"%s works at tick %d of the change" % [page[1], tick])
			tick_main(main, tick)
		tap(0, menu.hit_rect(&"choose").get_center())
	tick_main(main, 40)
	check([menu.position, menu.modulate.a], [Vector2.ZERO, 1.0], "a settled page is exactly in place and opaque")
	main.free()


## Walks every page change by touch. After each tap it steps through the entrance.
func test_motion_faces_stay_inside_their_touch_areas() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	for action: StringName in [&"next", &"mode_1", &"hard", &"choose", &"back", &"choose", &"sector_3", &"craft",
			&"threats", &"foe_siege", &"close", &"log", &"close", &"launch", &"retry", &"map", &"launch", &"replay", &"map"]:
		if action == &"retry":
			main._enter_lost()
			tick_main(main, 48)
		elif action == &"replay":
			main._enter_victory()
			main._enter_clear()
			_check_faces(main, "clear page")
		if action == &"map" and main.screen == Main.Screen.PLAYING:
			main._enter_lost()
			for tick in 60:
				if tick >= 48:
					_check_faces(main, "loss page at tick %d" % tick)
				tick_main(main)
		check(menu.hit_rect(action).has_area(), true, "%s is on the page" % action)
		tap(0, menu.hit_rect(action).get_center())
		for tick in 14:
			_check_faces(main, "%d ticks after %s" % [tick, action])
			tick_main(main)
	main.free()


func _check_faces(main: Node, label: String) -> void:
	var menu: Control = main.hud.menu
	var loose: Array[StringName] = []
	for action: StringName in menu._visual:
		var face: Rect2 = menu.get_global_transform() * menu.face_rect(action)
		if not menu.hit_rect(action).encloses(face) or face.end != menu.visual_rect(action).end:
			loose.append(action)
	check(loose, [] as Array[StringName], label + ": every face lies in its touch area")


## The last picture drawn has to be the settled one, with no later redraw to fix it.
func test_motion_last_draw_of_a_page_is_the_settled_one() -> void:
	var main: Node = await start_main()
	var menu: Control = main.hud.menu
	tick_main(main, 40)
	var drawn := [Vector2.INF, 0]
	menu.draw.connect(func() -> void:
		drawn[0] = menu._drift + menu.position
		drawn[1] += 1)
	for action: StringName in [&"choose", &"back", &"choose", &"log", &"close", &"back"]:
		drawn[1] = 0
		tap(0, menu.hit_rect(action).get_center())
		await process_frame
		check(drawn[0] != Vector2.ZERO, true, "%s: the copy starts out of place" % action)
		for tick in 20:
			tick_main(main)
			await process_frame
		check(drawn[0], Vector2.ZERO, "%s: the last picture is the settled one" % action)
		check(drawn[1] <= 18, true, "%s: a settled page stops redrawing (%d)" % [action, drawn[1]])
	main.free()


## Everything that moves only for the eye.
func _motion_state(main: Node) -> Array:
	var a: Node2D = main.arena
	var f = a._flight
	return [f.frame, f.surge, f._lean, f.jet_ticks, f.wake.duplicate(), a._veil_ticks, a._chips.duplicate(true),
		a._departures.map(func(gone: Dictionary) -> int: return gone.ttl), a._catch.duplicate(), a._ship_at(),
		a._course_scroll(), main.hud.menu._drift, main.state_ticks]


func test_motion_freezes_while_paused_and_goes_on_from_there() -> void:
	for state in [Main.Screen.LAUNCH, Main.Screen.PLAYING, Main.Screen.VICTORY]:
		var main: Node = await start_flight(2)
		if state == Main.Screen.LAUNCH:
			main._enter_map()
			main._launch()
			tick_main(main, 60)
		else:
			drag_main(main, Vector2(9, -4), 4)
		if state == Main.Screen.VICTORY:
			main.encounter.outcome = Encounter.Outcome.WON
			main._enter_victory()
			tick_main(main, 380)
		check(main.screen, state, "in state %d" % state)
		var held := _motion_state(main)
		main._pause()
		tick_main(main, 30)
		check(_motion_state(main), held, "state %d holds every curve while paused" % state)
		tap(0, main.hud.resume_rect().get_center())
		check(main.paused, false, "resumed")
		check(_motion_state(main), held, "state %d resumes from the same picture" % state)
		tick_main(main)
		check(_motion_state(main) != held, true, "state %d moves again" % state)
		main.free()


func test_motion_leaves_nothing_behind_on_a_new_run_or_page() -> void:
	for way: StringName in [&"retry", &"map", &"replay"]:
		var main: Node = await start_flight(1)
		drag_main(main, Vector2(12, -3), 6)
		main.arena._throw_chips(Vector2(90, 90), 3)
		check([main.arena._flight.frame, main.arena._flight.wake.size() > 2], [2, true], "banked with a wake")
		if way == &"replay":
			main.encounter.outcome = Encounter.Outcome.WON
			main._enter_victory()
			check(main.arena._flight.frame, 2, "victory keeps the lean, so the craft can settle")
			main._enter_clear()
		else:
			main.encounter.hull = 0
			main.encounter.outcome = Encounter.Outcome.LOST
			tick_main(main)
			check(main.screen, Main.Screen.LOST, "lost")
			check(main.arena._flight.frame, 2, "a loss holds the last picture")
			tick_main(main, 47 - main.state_ticks)
			tap(0, main.hud.menu.hit_rect(way).get_center())
			check([main.screen, main.state_ticks], [Main.Screen.LOST, 47], "%s waits for tick 48" % way)
			tick_main(main)
		tap(0, main.hud.menu.hit_rect(way).get_center())
		check(main.screen, Main.Screen.MAP if way == &"map" else Main.Screen.PLAYING, "%s acts at once" % way)
		var arena: Node2D = main.arena
		check([arena._flight.frame, arena._flight.wake.size(), arena._chips.size(), arena._departures.size(),
			arena._catch.is_empty(), arena.effects.size()], [0, 0, 0, 0, true, 0], "%s starts clean" % way)
		main.free()


func test_motion_launch_ends_on_the_exact_start() -> void:
	for craft in 3:
		var main: Node = await start_main()
		main._select_fighter(craft)
		main._choose()
		main._launch()
		var at: Vector2 = main.arena._ship_at()
		var biggest := 0.0
		for i in 119:
			tick_main(main)
			check(main.screen, Main.Screen.LAUNCH, "still launching")
			biggest = maxf(biggest, main.arena._ship_at().distance_to(at))
			at = main.arena._ship_at()
		check(at.distance_to(Vector2(180, 520)) < 0.5, true, "rests at the start one tick early")
		check(biggest < 8.0, true, "never jumps on the way down (%.2f)" % biggest)
		check(main.arena._flight.frame, 0, "level")
		tick_main(main)
		check([main.screen, main.encounter.ticks, main.arena._ship_at()], [Main.Screen.PLAYING, 0, Vector2(180, 520)],
			"flight starts on tick 120 from the same spot")
		main.free()


func test_motion_departed_enemies_are_pictures_only() -> void:
	var main: Node = await start_flight(1)
	var enc: Encounter = main.encounter
	enc.enemies.clear()
	enc.next_spawn = 100000
	enc.immune_ticks = 100000
	main.arena.reset_effects()
	enc._spawn({"tick": 0, "kind": &"sentry", "move": &"hover", "x": 60.0, "y": 150.0, "leave_tick": enc.ticks + 40})
	while not enc.enemies.is_empty():
		tick_main(main)
	check(main.arena._departures.size(), 1, "a hovering gun that leaves lifts away")
	check([enc.enemies.size(), main.arena._departures[0].lifts], [0, true], "the rules have already let it go")
	tick_main(main, 24)
	check(main.arena._departures.size(), 0, "gone after 24 ticks")
	# A kill explodes. It never also drifts off.
	enc._spawn({"tick": 0, "kind": &"scout", "move": &"drift", "x": 180.0, "y": 300.0, "vx": 0.0, "vy": 0.0})
	while not enc.enemies.is_empty():
		tick_main(main)
	check([main.arena._departures.size(), main.arena._chips.size()], [0, 6], "a kill throws six splinters and nothing leaves")
	main.free()


func test_motion_deadbolt_is_seated_before_it_matters() -> void:
	var main: Node = await start_main()
	main._select_fighter(1)
	main._choose()
	main._launch()
	tick_main(main, 120)
	var enc: Encounter = main.encounter
	enc.enemies.clear()
	enc.next_spawn = 100000
	enc.immune_ticks = 100000
	enc.ticks = 6590
	var last := 0.0
	var biggest := 0.0
	while enc.ticks < 6780:
		tick_main(main)
		var d: Dictionary = main.arena._deadbolt_state()
		if enc.ticks > 6602:
			biggest = maxf(biggest, absf(d.clamps[0].pos.y - last))
		last = d.clamps[0].pos.y
	check(biggest < 12.0, true, "it slides in and never appears in one tick (%.2f)" % biggest)
	var seated: Dictionary = main.arena._deadbolt_state()
	check([seated.clamps[0].pos, seated.clamps[1].pos], [Vector2(90, 100), Vector2(270, 100)], "both clamps are on their marks at 1:53")
	main.free()
