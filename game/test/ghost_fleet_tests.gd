extends RefCounted

const Stage = preload("res://chapters/ghost_fleet/stage.gd")
const Pilot = preload("res://test/ghost_fleet_pilot.gd")
const Rules = preload("res://chapters/ghost_fleet/rules.gd")
const Admiral = preload("res://chapters/ghost_fleet/boss.gd")

var t: SceneTree


func test_fleet_easy() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 0)


func test_fleet_normal() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 1)


func test_fleet_hard() -> void:
	t.fly_rank_one(Stage.new, Pilot.new, 2)


func test_fleet_reveal_and_commit() -> void:
	var stage := Stage.new()
	stage.spawns = [{"tick": 0, "kind": &"corsair", "move": &"chapter", "x": 58, "y": 0}]
	var e := Encounter.new(stage)
	var body := e.enemies[0]
	var hidden := true
	for i in Rules.REVEAL - 1:
		e.step(Vector2.ZERO)
		hidden = hidden and not e.rules.can_hit_enemy(e, body) and not e.rules.can_contact(e, body) \
			and not body.flashing and e.enemy_shots.is_empty()
	t.check(hidden, true, "distortion is intangible and silent")
	e.step(Vector2.ZERO)
	var target := e.ship
	t.check([e.rules.can_hit_enemy(e, body), body.flashing, body.lock_target], [true, true, target], "reveal locks")
	for i in stage.reveal_ticks - 1:
		e.step(Vector2(5, 0))
	t.check([e.enemy_shots.size(), e.rules.can_contact(e, body)], [0, false], "full warning before ambush")
	var origin := body.position
	e.step(Vector2.ZERO)
	t.check([e.enemy_shots.size(), e.rules.can_contact(e, body)], [1, true], "launch after reveal")
	t.check(e.enemy_shots[0].prev_position, Rules.nose(body), "dart starts at the charging nose")
	var direction := origin.direction_to(target)
	t.check(e.enemy_shots[0].velocity.normalized().is_equal_approx(direction), true, "dart ignores later steering")
	e.step(Vector2.ZERO)
	t.check(origin.direction_to(body.position).is_equal_approx(direction), true, "dive follows same line")


func test_fleet_openings() -> void:
	var stage := Stage.new()
	stage.spawns = []
	var e := Encounter.new(stage)
	e.ticks = stage.calm_tick - 1
	var harmless := true
	while e.ticks < stage.clamps_tick - 1:
		e.step(Vector2.ZERO)
		harmless = harmless and e.enemy_shots.is_empty() and e.boss.targets(e).is_empty()
	t.check(harmless, true, "calm has no targets or fire")
	e.step(Vector2.ZERO)
	var boss: Admiral = e.boss
	var slots := {}
	for cycle in 4:
		t.check(boss.targets(e).size(), 0, "closed hull")
		# Move off the locked line and leave the opening unused.
		var x := 55.0 if e.ship.x >= 180 else 305.0
		for age in boss.period:
			if age == boss.fire_at:
				var targets := boss.targets(e)
				t.check(targets.size(), 1, "only command hull takes damage")
				t.check(targets[0].pos, Admiral.BERTHS[boss.slot], "real target matches insignia")
				t.check(e.enemy_shots.size(), 3, "one dart per port")
				for i in e.enemy_shots.size():
					t.check(e.enemy_shots[i].prev_position, boss.muzzle(i - 1), "each dart leaves its lit port")
				slots[boss.slot] = true
			e.step(Vector2(clampf(x - e.ship.x, -6, 6), 0) if age >= Admiral.SCAN + 12 else Vector2.ZERO)
	t.check(slots.size(), 3, "all three berths host a real opening")


func test_fleet_pressure_and_cells() -> void:
	var previous := 0
	for level in 3:
		var stage: LaunchRail = t.DIFFICULTY_LIST[level].tune_stage(Stage.new())
		var e := Encounter.new(stage)
		var pilot := Pilot.new()
		var peak := 0
		var shots := 0
		var attacks := 0
		var gap := 10000
		var last := -10000
		var active := 0
		while e.ticks < stage.clamps_tick and e.outcome == Encounter.Outcome.RUNNING:
			var drag := pilot.drag(e)
			for body in e.enemies:
				if body.kind == &"skiff" and body.move_ticks >= 12:
					drag.x = clampf(body.position.x - e.ship.x, -6, 6)
			for cell in e.cells:
				drag.x = clampf(cell.position.x - e.ship.x, -6, 6)
			e.step(drag)
			var raiders := 0
			for body in e.enemies:
				if body.motion == &"chapter":
					raiders += 1
					if body.move_ticks == Rules.REVEAL:
						attacks += 1
						gap = mini(gap, e.ticks - last)
						last = e.ticks + stage.reveal_ticks
			active = maxi(active, raiders)
			peak = maxi(peak, e.enemies.size())
			shots = maxi(shots, e.enemy_shots.size())
		t.check([e.rank, e.phase], [3, Encounter.Phase.BOSS], "both courier cells reachable")
		t.check(attacks > previous, true, "more locks at higher difficulty")
		t.check(peak <= 6 and active <= 2 and shots <= 2 and gap >= 15, true, "T16 caps and warning spacing")
		previous = attacks


func test_fleet_parking() -> void:
	for level in 3:
		var stage: LaunchRail = t.DIFFICULTY_LIST[level].tune_stage(Stage.new())
		for x in [28, 72, 180, 288, 332]:
			var e := Encounter.new(stage, t.SHIPPED[0])
			while e.outcome == Encounter.Outcome.RUNNING and e.ticks < stage.calm_tick:
				e.step(Vector2(clampf(x - e.ship.x, -6, 6), 0) if e.ticks < 30 else Vector2.ZERO)
			t.check(e.outcome, Encounter.Outcome.LOST, "parking at %d level %d" % [x, level])


func test_fleet_view() -> void:
	var view := preload("res://chapters/ghost_fleet/view.gd").new()
	view.warm()
	var stage := Stage.new()
	t.check(view.routes.size(), 5, "four sectors and a dispatch")
	for action in view.roster:
		t.check(view.threat_stats(stage, action).x > 0, true, "tuned profile %s" % action)
	t.check(view.art.skies.size(), 4, "four sector skies")
	t.check(view.art.ships.size(), 7, "warmed ships and chart")
