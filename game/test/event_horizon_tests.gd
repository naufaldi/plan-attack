extends RefCounted

const Stage = preload("res://chapters/event_horizon/stage.gd")
const Pilot = preload("res://test/event_horizon_pilot.gd")

var t: SceneTree


func test_easy() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 0)


func test_normal() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 1)


func test_hard() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 2)


func test_approach_pressure() -> void:
	for difficulty: Difficulty in t.DIFFICULTY_LIST:
		_check_approach(difficulty)


func _check_approach(difficulty: Difficulty) -> void:
	var e := Encounter.new(difficulty.tune_stage(Stage.new()), Main.SWEEPER, 0)
	var pilot := Pilot.new()
	var launches := [0, 0, 0]
	var gap := 0
	var longest := 0
	var empty := 0
	while e.ticks < e.stage.calm_tick and e.outcome == Encounter.Outcome.RUNNING:
		e.step(pilot.drag(e))
		for event in e.events:
			if event.type == &"sentry_fired":
				launches[e.sector_index()] += 1
		var visible := not e.enemy_shots.is_empty() or not e.cells.is_empty()
		for body in e.enemies:
			visible = visible or (body.position.y > 42 and body.position.y < 630)
		gap = 0 if visible else gap + 1
		longest = maxi(longest, gap)
		empty += int(not visible)
	print("  %s Sweeper Twin: %s launches, %d empty ticks, longest %d" % [
		difficulty.id, launches, empty, longest])
	t.check(launches.min() > 0, true, "live fire through each sector's wells")
	# Easy leaves longer rests before each skiff.
	var easy := difficulty.level == 0
	t.check(longest <= (150 if easy else 120), true, "brief breaks between flights")
	t.check(empty <= e.stage.calm_tick * (0.25 if easy else 0.15), true, "sustained pressure")
	while e.ticks < 14400 and e.outcome == Encounter.Outcome.RUNNING:
		e.step(pilot.drag(e))
	t.check([e.outcome, e.rank, e.hull], [Encounter.Outcome.WON, 1, e.max_hull],
		"Untouched and Stock Guns can be earned together")


func test_wells() -> void:
	var stage := Stage.new()
	var e := Encounter.new(stage, t.SHIPPED[0])
	e.step(Vector2.ZERO)
	var eye: Vector2 = e.rules.wells[0]
	t.check(e.rules.field(eye), Vector2.ZERO, "at the eye")
	t.check(e.rules.field(eye + Vector2(128, 0)), Vector2.ZERO, "field ends at the ring")
	e.ship = eye
	e.step(Vector2(0, 2))
	t.check(e.ship, eye + Vector2(0, 2), "no singularity in a drag")
	e.ship = eye + Vector2(30, 0)
	var start := e.ship
	e.step(Vector2(0, -4))
	t.check(e.ship.x < start.x, true, "steering bends toward the eye")
	var stopped := e.ship
	for i in 30:
		e.step(Vector2.ZERO)
	t.check(e.ship, stopped, "lifting stops all drift")
	e.step(Vector2(100, 100))
	t.check_near(e.ship.distance_to(stopped), e.speed_limit(), 0.001, "speed cap applies last")
	e.ship = Vector2(30, 438)
	e.step(Vector2(-100, 0))
	t.check(e.ship.x, stage.flight_area.position.x, "well drag clamps to flight area")
	e.rules.wells.append(eye)
	for friendly in [true, false]:
		var shot := Encounter.Projectile.new()
		shot.velocity = Vector2.UP * 600 if friendly else Vector2.DOWN * 200
		var original := shot.velocity
		shot.position = eye
		e.rules.move_shot(e, shot, friendly)
		t.check(shot.velocity, original, "no kick at zero distance")
		shot.position.x += 20
		e.rules.move_shot(e, shot, friendly)
		t.check(shot.velocity.x < 0, true, "both teams bend inward")
		t.check(shot.velocity.distance_to(original) <= Stage.Rules.ACCELERATION / 60.0 + 0.001,
			true, "overlap acceleration is bounded")
		t.check_near(shot.velocity.length(), original.length(), 0.001, "constant projectile speed")
		e.rules.polarity = -1
		shot.velocity = original
		e.rules.move_shot(e, shot, friendly)
		t.check(shot.velocity.x > 0, true, "both teams bend outward")
		e.rules.polarity = 1
	e.rules.polarity = -1
	var retry := Encounter.new(stage)
	retry.step(Vector2.ZERO)
	t.check([retry.ship, retry.rules.polarity, retry.rules.wells.size(), retry.enemy_shots.size()],
		[stage.start, 1, 1, 0], "retry shares no velocity, polarity or extra wells")


func test_curved_sweeps() -> void:
	# Cross a complete target between samples. Neither endpoint overlaps.
	var stage := Stage.new()
	stage.spawns = [{"kind": &"sentry", "move": &"hover", "tick": 0, "x": 180, "y": 398}]
	stage.hover_ticks = 0
	var e := Encounter.new(stage)
	e.ship = Vector2(180, 510)
	var round_in := Encounter.EnemyShot.new()
	round_in.position = Vector2(180, 452)
	round_in.velocity = Vector2(0, 6000)
	round_in.kind = &"anchor_pulse"
	e.enemy_shots.append(round_in)
	var round_out := Encounter.FriendlyShot.new()
	round_out.position = Vector2(180, 452)
	round_out.velocity = Vector2(0, -6000)
	round_out.damage = 1
	e.friendly_shots.append(round_out)
	e.step(Vector2.ZERO)
	t.check(round_in.position.x < 180 and round_out.position.x < 180, true, "curved chords")
	t.check(e.enemies.front().health, stage.sentry_health - 1, "friendly crosses the sentry")
	t.check([e.hull, e.last_damage_source], [e.max_hull - 1, &"anchor_pulse"], "hostile crosses ship")


func test_anchor_sequence() -> void:
	var stage := Stage.new()
	stage.spawns.clear()
	var e := Encounter.new(stage)
	e.ticks = stage.calm_tick - 1
	var safe := true
	var warned := false
	while e.ticks < stage.clamps_tick - 1:
		e.step(Vector2.ZERO)
		warned = warned or e.boss.charging
		for event in e.events:
			safe = safe and event.type not in [&"boss_warning", &"arm_broken", &"drive_open"]
		safe = safe and e.enemy_shots.is_empty() and e.rules.wells.is_empty() and e.boss.targets(e).is_empty()
	t.check(safe and warned, true, "calm rehearses without attacks")
	e.step(Vector2.ZERO)
	t.check(e.boss.targets(e).size(), 2, "two live stabilizers")
	e.boss.hurt(&"port", stage.stabilizer_health, e)
	e.boss.hurt(&"heart", 9, e)
	t.check(e.boss.core_health, stage.anchor_health, "one arm still locks the eye")
	for i in stage.cycle_ticks:
		e.step(Vector2.ZERO)
	t.check([e.rules.polarity, e.enemy_shots.size()], [-1, 3], "reverse after a three-shot fan")
	e.boss.hurt(&"starboard", stage.stabilizer_health, e)
	t.check(e.boss.targets(e).front().target, &"heart", "last arm opens the core")
	for i in stage.cycle_ticks:
		e.step(Vector2.ZERO)
	t.check([e.rules.polarity, e.boss.targets(e).front().target], [1, &"heart"], "core stays open")


func test_anchor_locks() -> void:
	for first in 2:
		var stage := Stage.new()
		stage.spawns.clear()
		var e := Encounter.new(stage)
		e.ticks = stage.clamps_tick - 1
		e.step(Vector2.ZERO)
		var anchor: Stage.Anchor = e.boss
		for cycle in 5:
			# Isolate each warning. Break the first and second arm halfway
			# through their respective locks, then let three core fans fire.
			var fire := stage.clamps_tick + (cycle + 1) * stage.cycle_ticks - 1
			e.ticks = fire - stage.lock_ticks - 1
			e.ship = Vector2(180, 494)
			e.enemy_shots.clear()
			var warnings := 0
			var transitions := []
			var locked := PackedVector2Array()
			var stable := true
			for age in stage.lock_ticks + 1:
				e.friendly_shots.clear()
				e.step(Vector2(3, 0) if age > 0 else Vector2.ZERO)
				if age == 0:
					locked = anchor.directions.duplicate()
				if cycle < 2 and age == stage.lock_ticks / 2:
					var key: StringName = anchor.KEYS[first ^ cycle]
					anchor.hurt(key, stage.stabilizer_health, e)
					anchor.hurt(key, 1, e)
				for event in e.events:
					if event.type == &"boss_warning":
						warnings += 1
						t.check([event.tick, event.at], [fire - stage.lock_ticks, anchor.MUZZLE], "lock cue")
					elif event.type in [&"arm_broken", &"drive_open"]:
						transitions.append([event.type, event.at])
				stable = stable and anchor.directions == locked and anchor.charging == (e.ticks < fire)
			var expected := []
			if cycle < 2:
				expected.append([&"arm_broken", anchor.ARMS[first ^ cycle]])
			if cycle == 1:
				expected.append([&"drive_open", anchor.CORE])
			t.check(transitions, expected, "one cue per actual transition")
			t.check([stable, warnings, locked.size(), e.enemy_shots.size()], [true, 1, 3, 3],
				"one full warning survives movement and part destruction")
			var bias := (-0.16 if first == 0 else 0.16) if cycle == 1 else 0.0
			var spread: float = [0.46, 0.40, 0.30, 0.59, 0.30][cycle]
			for i in 3:
				var shot := e.enemy_shots[i]
				t.check_near(Vector2.DOWN.angle_to(locked[i]), bias + (i - 1) * spread,
					0.001, "phase and surviving arm set the fan")
				t.check([shot.prev_position, shot.velocity, shot.kind],
					[anchor.MUZZLE, locked[i] * stage.pulse_speed, &"anchor_pulse"], "fire as warned")


func test_latch_starboard_route() -> void:
	var e := Encounter.new(t.DIFFICULTY_LIST[2].tune_stage(Stage.new()), t.SHIPPED[0], 0)
	var pilot := Pilot.new()
	pilot.starboard_first = true
	var order := []
	var peak := 0.0
	while e.outcome == Encounter.Outcome.RUNNING and e.ticks < 14400:
		var drag := pilot.drag(e)
		peak = maxf(peak, drag.length())
		e.step(drag)
		for event in e.events:
			if event.type == &"arm_broken":
				order.append(event.arm)
	t.check([order, e.outcome, e.rank, peak <= 6.001], [[1, 0], Encounter.Outcome.WON, 1, true],
		"delayed Hard Latch can reach the core via the opposite arm")


func test_pressure_and_caps() -> void:
	var last_loss := 14400
	var last_warnings := 0
	for difficulty: Difficulty in t.DIFFICULTY_LIST:
		var stage := difficulty.tune_stage(Stage.new())
		var warnings := 0
		var last_end := -100
		var valid := true
		var drops := []
		# Peak occupancy can only rise at a spawn. Count every body as
		# surviving to its natural exit, including coincident entries.
		var worst := Vector2i.ZERO
		for row in stage.spawns:
			var on_screen := Vector2i.ZERO
			for item in stage.spawns:
				if item.tick > row.tick:
					continue
				var leave: int = item.get("leave_tick", item.tick + ceili(
					(Encounter.ARENA.y + stage.skiff_size.y) * 60.0 / stage.skiff_down_speed))
				if leave >= row.tick:
					on_screen += Vector2i(1, int(item.kind == &"sentry"))
			worst = worst.max(on_screen)
			if row.kind == &"skiff":
				drops.append(row.tick)
			if row.kind == &"sentry":
				for tick in row.flashes:
					valid = valid and tick - row.tick >= 150 and tick - last_end >= 15
					last_end = tick + stage.sentry_flash_ticks
					warnings += 1
		t.check(worst.x <= 6 and worst.y <= 2, true, "T16 even when all enemies survive")
		t.check(drops, [1200, 4860], "only two supply passes")
		t.check(valid and warnings > last_warnings, true, "increasing, spaced locks")
		last_warnings = warnings
		var parked := Encounter.new(stage, t.SHIPPED[0])
		while parked.outcome == Encounter.Outcome.RUNNING and parked.ticks < 14400:
			parked.step(Vector2.ZERO)
		t.check(parked.outcome == Encounter.Outcome.LOST and parked.ticks < last_loss,
			true, "parked Latch loses earlier as pressure rises")
		last_loss = parked.ticks
		var pilot := Pilot.new()
		pilot.collects = true
		var e := Encounter.new(stage, t.SHIPPED[0])
		var peak := Vector4i.ZERO
		while e.outcome == Encounter.Outcome.RUNNING and e.ticks < 14400:
			e.step(pilot.drag(e))
			peak = peak.max(Vector4i(e.enemies.size(), e.rules.wells.size(),
				e.friendly_shots.size(), e.enemy_shots.size()))
		t.check([e.rank, e.outcome], [3, Encounter.Outcome.WON], "two real pickups and the clear")
		t.check(peak.x <= 6 and peak.y <= 2 and peak.z <= 48 and peak.w <= 6, true, "entity caps")
		print("  %s: %d locks, parked loss %d, peak bodies/wells/friendly/hostile %s" % [
			difficulty.id, warnings, parked.ticks, peak])


func test_view() -> void:
	var view := preload("res://chapters/event_horizon/view.gd").new()
	var stage := Stage.new()
	view.warm()
	t.check([view.story.title, view.routes.size(), view.roster.size()], [stage.title, 5, 6], "log")
	for key in view.roster:
		var stats := view.threat_stats(stage, key)
		t.check(stats.x > 0 or key == &"foe_well", true, "profile reads tuned health")
	for source in [&"auger", &"anchor_pulse", &"sentry"]:
		t.check(view.tips.has(source), true, "counter for %s" % source)
