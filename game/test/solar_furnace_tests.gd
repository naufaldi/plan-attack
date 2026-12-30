extends RefCounted

const Stage = preload("res://chapters/solar_furnace/stage.gd")
const Pilot = preload("res://test/solar_furnace_pilot.gd")
const Sweep = Stage.Rules.Sweep

var t: SceneTree


func test_easy() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 0)


func test_normal() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 1)


func test_hard() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 2)


func test_cells_and_pressure() -> void:
	for level in 3:
		var stage: LaunchRail = t.DIFFICULTY_LIST[level].tune_stage(Stage.new())
		var e := Encounter.new(stage, t.SHIPPED[0], 0)
		var pilot := Pilot.new()
		pilot.collect = true
		var peak := 0
		var pulses := 0
		var last := -100
		var interval := 9999
		while e.ticks < stage.calm_tick and e.outcome == Encounter.Outcome.RUNNING:
			var was_live: bool = e.rules.live
			var charging: bool = e.rules.charging
			e.step(pilot.drag(e))
			peak = maxi(peak, e.enemies.size())
			if was_live:
				last = e.ticks
			if e.rules.charging and not charging:
				interval = mini(interval, e.ticks - last)
				pulses += 1
		t.check(e.rank, 3, "both couriers reachable")
		t.check(pulses, [11, 14, 18][level], "difficulty adds flare cycles")
		t.check(interval >= 15, true, "rest between warnings")
		t.check(peak <= 6, true, "scheduled body cap")
		print("Solar level %d, %d pulses, peak %d bodies, hull %d" % [level, pulses, peak, e.hull])
		var parked := Encounter.new(stage, t.SHIPPED[0], 0)
		while parked.ticks < stage.calm_tick and parked.outcome == Encounter.Outcome.RUNNING:
			parked.step(Vector2.ZERO)
		t.check(parked.outcome, Encounter.Outcome.LOST, "even parked Latch fails")


func test_unopposed_formations() -> void:
	# Count the worst case before any gun or collision removes a body.
	var previous := 0
	for level in 3:
		var stage: LaunchRail = t.DIFFICULTY_LIST[level].tune_stage(Stage.new())
		var e := Encounter.new(stage, t.SHIPPED[0], 0)
		var peak := 0
		var turns := {}
		while e.ticks < stage.calm_tick - 1:
			e.ticks += 1
			e._advance_phase_and_spawns()
			peak = maxi(peak, e.enemies.size())
			e._move_enemies()
			for body in e.enemies:
				if body.kind == &"cinder" and body.move_ticks == 60:
					turns[body.motion] = body.position.x - body.move_start.x
			e._remove_departed()
		t.check(peak <= 6, true, "T16 even with no kills, peak %d" % peak)
		t.check(turns.get(&"drop") == 0.0 and absf(turns.get(&"flank", 0.0)) > 40.0
			and turns.get(&"cross_left", 0.0) > 0 and turns.get(&"cross_right", 0.0) < 0,
			true, "straight, banking and opposing diagonal dives")
		t.check(stage.spawns.size() > previous, true, "higher difficulty adds pairs")
		previous = stage.spawns.size()
		print("Solar level %d, unopposed peak %d" % [level, peak])


func test_normal_rests() -> void:
	var stage := Stage.new()
	var e := Encounter.new(stage, Main.SWEEPER, 0)
	var pilot := Pilot.new()
	var gap := 0
	var longest := 0
	while e.ticks < stage.calm_tick and e.outcome == Encounter.Outcome.RUNNING:
		e.step(pilot.drag(e))
		# A dormant lamp alone gives the player nothing to react to.
		var active: bool = e.rules.charging or e.rules.live or not e.cells.is_empty()
		for body in e.enemies:
			if body.kind != &"sun_lamp" and body.position.y > 42 and body.position.y < 630:
				active = true
		gap = 0 if active else gap + 1
		longest = maxi(longest, gap)
	t.check(e.ticks, stage.calm_tick, "Sweeper reaches the calm")
	t.check(longest <= 120, true, "no more than two seconds between visible threats or pickups")


func test_shadow_edges_and_charge() -> void:
	var stage := Stage.new()
	var e := Encounter.new(stage, t.SHIPPED[0], 0)
	for i in 279:
		e.step(Vector2.ZERO)
	t.check([e.rules.charging, e.rules.live, e.hull], [true, false, e.max_hull],
		"uncovered ship takes no damage throughout charge")
	e.step(Vector2.ZERO)
	t.check([e.rules.live, e.hull, e.last_damage_source], [true, e.max_hull - 1, &"solar_flare"],
		"first discharge hits uncovered ship once and identifies the source")
	var center: float = e.rules.shade_x
	for i in 31:
		e.step(Vector2.ZERO)
	t.check(absf(e.rules.shade_x - center) > 12.0, true, "shade rotates during discharge")
	t.check(e.hull, e.max_hull - 1, "one hit during a sustained flare")
	# Probe both edges of the moving strip. These are pure collision queries,
	# independent of the hull immunity granted by the preceding real hit.
	_check_edges(e)


func _check_edges(e: Encounter) -> void:
	var stage := e.stage
	var ship := e.ship
	var prev := e.prev_ship
	for side in [-1, 1]:
		var edge: float = side * (stage.shade_width * 0.5 - stage.hit_radius)
		e.prev_ship.x = e.rules.previous_x + edge
		e.ship.x = e.rules.shade_x + edge
		t.check(e.rules.hazard_hit(e), &"", "whole hull fits exactly")
		e.ship.x += side * 0.25
		t.check(e.rules.hazard_hit(e), &"solar_flare", "quarter pixel beyond the rim")
		e.ship.x -= side * 0.25
		e.prev_ship.x += side * 0.25
		t.check(e.rules.hazard_hit(e), &"solar_flare", "crossing inward still touches light")
	e.ship = ship
	e.prev_ship = prev


func test_committed_sweeps() -> void:
	var stage := Stage.new()
	stage.spawns.clear()
	var e := Encounter.new(stage, t.SHIPPED[0], 0)
	e.ticks = 7199
	var pilot := Pilot.new()
	var warnings := 0
	var discharges := 0
	var openings := 0
	var patterns := [Sweep.STANDARD, Sweep.STANDARD, Sweep.SHALLOW, Sweep.DEEP, Sweep.SHALLOW]
	while e.ticks < 8630 and e.outcome == Encounter.Outcome.RUNNING:
		var prior: float = e.rules.shade_x
		e.step(pilot.drag(e))
		if e.ticks < 7236:
			continue
		var cycle := (e.ticks - 7236) / 310
		var age := (e.ticks - 7236) % 310
		for event in e.events:
			match event.type:
				&"gate_warning":
					warnings += 1
					# Stay on the same side after discharge so shots miss the core.
					pilot.firing_x = 300.0 if cycle % 2 == 0 else 60.0
					t.check(e.boss.core_health, stage.core_health, "missed core stays undamaged")
					t.check([age, event.live_tick], [0, e.ticks + 100], "one committed warning")
				&"gate_live":
					discharges += 1
					t.check(age, 100, "discharge on promised tick")
				&"drive_open":
					openings += 1
					t.check([age, event.at, e.boss.exposed], [154, Vector2(180, 116), true],
						"core opens once at the actual target")
		t.check([e.rules.charging, e.rules.live, e.boss.exposed],
			[age < 100, age >= 100 and age < 154, age >= 154], "charge, live and open cadence")
		t.check(e.rules.sweep, patterns[cycle], "pattern stays committed until next warning")
		if cycle >= 2:
			var direction := -1 if cycle % 2 == 0 else 1
			t.check(e.rules.return_direction, direction, "hinges announce live direction")
			t.check(absf(prior - e.rules.shade_x) <= (0 if age == 0 else 3), true, "continuous sweep")
			if age == 100:
				t.check(e.rules.shade_x, 252.0 if cycle % 2 == 0 else 72.0, "turn at announced depth")
				_check_edges(e)
			if e.rules.live:
				t.check((e.rules.shade_x - prior) * direction >= 0, true, "live motion matches hinges")
			if age == 154:
				t.check(e.rules.shade_x, 215.0 if cycle % 2 == 0 else 156.0, "return depth")
	t.check([warnings, discharges, openings], [5, 5, 5], "missed openings keep recurring")


func test_delayed_pilot_both_returns() -> void:
	# Aim away between pulses so even fast loadouts see both variants.
	for difficulty in t.DIFFICULTY_LIST:
		for fighter in t.SHIPPED:
			for gun in 2:
				var stage: LaunchRail = difficulty.tune_stage(Stage.new())
				stage.spawns.clear()
				var e := Encounter.new(stage, fighter, gun)
				e.ticks = 7199
				var pilot := Pilot.new()
				pilot.firing_x = 60.0
				var peak := 0.0
				while e.ticks < 9000 and e.outcome == Encounter.Outcome.RUNNING:
					var drag := pilot.drag(e)
					peak = maxf(peak, drag.length())
					e.step(drag)
					if e.boss.openings == 4:
						break
				var label := "%s %s gun %d" % [difficulty.id, fighter.id, gun]
				t.check([e.boss.openings, e.hull, e.rank, peak <= 6.001],
					[4, e.max_hull, 1, true], label + " delayed pilot follows both returns")


func test_calm_and_missed_opening() -> void:
	var stage := Stage.new()
	stage.spawns.clear()
	var e := Encounter.new(stage, t.SHIPPED[0], 0)
	e.ticks = stage.calm_tick - 1
	var previews := 0
	for i in 600:
		e.step(Vector2(-6, 0))
		if e.rules.live and e.rules.preview:
			previews += 1
	t.check([e.hull, previews, e.boss.core_health], [e.max_hull, 108, stage.core_health],
		"two harmless full discharges during the calm")
	e.step(Vector2.ZERO)
	t.check([e.ticks, e.phase, e.rules.live], [7200, Encounter.Phase.BOSS, false],
		"clean boss entry")
	var first := 0
	var closed_again := false
	var low := stage.flight_area.position.x
	var high := stage.flight_area.end.x
	while e.ticks < 7900 and e.outcome == Encounter.Outcome.RUNNING:
		e.step(Vector2.ZERO)
		if e.rules.live:
			low = maxf(low, e.rules.shade_x - stage.shade_width / 2)
			high = minf(high, e.rules.shade_x + stage.shade_width / 2)
		if e.boss.exposed:
			if first == 0:
				first = e.ticks
			elif closed_again:
				break
		elif first > 0 and e.boss.targets(e).is_empty():
			closed_again = true
	t.check(low > high, true, "no fixed X survives both rotations, at any altitude")
	t.check([e.boss.openings, e.boss.core_health, e.boss.targets(e).size()],
		[2, stage.core_health, 1], "missed core closes and returns undamaged")
	for i in 110:
		e.step(Vector2(minf(6, 180 - e.ship.x), 0))
	t.check(e.boss.core_health < stage.core_health, true, "second opening takes real gun damage")


func test_profiles() -> void:
	var view := preload("res://chapters/solar_furnace/view.gd").new()
	var stage: LaunchRail = t.DIFFICULTY_LIST[2].tune_stage(Stage.new())
	t.check(view.routes.size(), 5, "four sectors and dispatch")
	t.check(view.threat_stats(stage, &"foe_heliostat").x, stage.core_health, "tuned boss profile")
	t.check(view.threat_stats(stage, &"foe_cinder").x, stage.scout_health, "tuned Cinder profile")
	t.check(view.tips.has(&"solar_flare") and view.tips.has(&"cinder"), true, "custom loss tips")
