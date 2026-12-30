extends RefCounted

const Bounded := preload("res://test/bounded_pilot.gd")

var t: SceneTree


func test_daily_utc_rotation_and_reentry() -> void:
	t.check(RunSpec.utc_day(86399.99), 0, "last instant before UTC midnight")
	t.check(RunSpec.utc_day(86400), 1, "new day at midnight")
	t.check(RunSpec.date_label(0), "1970-01-01", "epoch label")
	t.check(RunSpec.date_label(19782), "2024-02-29", "UTC leap day")
	var recipes := {}
	for day in range(-1, 11):
		var spec := RunSpec.daily(day)
		var repeat := RunSpec.daily(day + 12)
		t.check([spec.mode, spec.chapter, spec.level, spec.day], [&"daily", 0, 1, day], "pinned Normal")
		var key := Vector3i(spec.fighter_index, spec.gun, spec.pattern)
		recipes[key] = true
		t.check(Vector3i(repeat.fighter_index, repeat.gun, repeat.pattern), key, "recipe repeats")
		t.check(RunSpec.daily(day + 1).fighter_index != spec.fighter_index, true, "rotate tomorrow")
	for fighter in 3:
		for gun in 2:
			for pattern in 2:
				t.check(recipes.has(Vector3i(fighter, gun, pattern)), true, "all twelve recipes")


func test_fresh_stages_and_endless_cap() -> void:
	var daily := RunSpec.daily(0)
	var endless := RunSpec.endless(2, 1)
	var normal := Main.DIFFICULTIES[1].build_stage()
	var first := daily.build_stage()
	var spread := first.twin_spread_deg
	var gaps := first.drive_gap_centers.duplicate()
	first.drive_gap_centers[0] = 0
	first.spawns[0].tick = -1
	first.twin_spread_deg = 0
	var retry := RunSpec.daily(0).build_stage()
	t.check(retry.spawns == normal.spawns, true, "fresh schedule on retry")
	t.check([retry.twin_spread_deg, retry.drive_gap_centers],
		[spread, gaps], "mutating a flight cannot change the same day")
	var campaign := RunSpec.campaign(0, 2, 1, 1).build_stage()
	t.check(campaign.spawns == normal.spawns, true, "campaign schedule isolated")
	t.check([campaign.twin_spread_deg, campaign.drive_gap_centers],
		[normal.twin_spread_deg, normal.drive_gap_centers], "campaign isolated")
	t.check([endless.mode, endless.fighter_index, endless.gun], [&"endless", 2, 1], "chosen loadout")
	for lap in [1, 2, 3, 1000000]:
		var level := 1 if lap == 1 else 2
		var baseline := Main.DIFFICULTIES[level].build_stage()
		var stage := endless.build_stage(lap)
		t.check(stage.spawns == baseline.spawns, true, "unchanged schedule on lap %d" % lap)
		t.check([endless.level_for(lap), stage.drive_health, stage.drive_warning_ticks],
			[level, baseline.drive_health, baseline.drive_warning_ticks], "capped lap %d" % lap)
		t.check(endless.pattern_name(lap), "TIGHT ARC" if lap % 2 else "WIDE SWEEP", "lap pattern")
		t.check(stage.twin_spread_deg, 9.0 if lap % 2 else 19.0, "fan half-angle")
		t.check(stage.drive_gap_width >= 80, true, "minimum opening")
		t.check(stage.drive_gap_centers[0], 180.0, "centered first wall")
		for i in stage.drive_gap_centers.size():
			var x := stage.drive_gap_centers[i]
			t.check(absf(x - stage.drive_gap_centers[i - 1]) <= 110, true, "reachable gap")


func test_distance_includes_calm_and_boss() -> void:
	var e := Encounter.new(RunSpec.endless(0, 0).build_stage())
	for i in e.stage.sector_ticks.size():
		e.ticks = e.stage.sector_ticks[i]
		e.phase = Encounter.Phase.CALM if i == 3 else Encounter.Phase.APPROACH
		t.check(RunSpec.distance_step(e), i + 1, "sector distance")
	for phase in [Encounter.Phase.CLAMPS, Encounter.Phase.TILT, Encounter.Phase.DRIVE]:
		e.phase = phase
		t.check(RunSpec.distance_step(e), 5, "all Deadbolt phases count as boss")


func test_daily_rank_one() -> void:
	for day in 12:
		_fly(RunSpec.daily(day), 1)


func test_endless_hard_rank_one() -> void:
	for fighter in 3:
		for gun in 2:
			for lap in [2, 3]:
				_fly(RunSpec.endless(fighter, gun), lap)


func _fly(spec: RunSpec, lap: int) -> void:
	var fighter := Main.FIGHTERS[spec.fighter_index]
	var label := "%s gun %d %s level %d" % [fighter.id, spec.gun, spec.pattern_name(lap), spec.level_for(lap)]
	var e := Encounter.new(spec.build_stage(lap), fighter, spec.gun)
	var pilot := Bounded.new()
	var peak := 0.0
	var walls := 0
	var fans := 0
	var locks := {}
	while e.outcome == Encounter.Outcome.RUNNING and e.ticks < 12000:
		var drag: Vector2
		if e.phase in [Encounter.Phase.APPROACH, Encounter.Phase.CALM]:
			drag = pilot.drag(e)
		elif e.drive_step == Encounter.DriveStep.WALL and e.ticks - e.drive_step_start_tick < Bounded.REACTION:
			# The housing flashes before release, but only the pellets reveal the gap.
			drag = Vector2.ZERO
		else:
			drag = pilot.boss_drag(e, 0)
		peak = maxf(peak, drag.length())
		e.step(drag)
		for event in e.events:
			if event.type == &"drive_wall":
				var gaps := e.stage.drive_gap_centers
				t.check(event.gap_center, gaps[walls % gaps.size()], label + " wall release")
				var left := -INF
				var right := INF
				for shot in e.enemy_shots:
					if shot.kind != &"wall":
						continue
					var dx: float = shot.position.x - event.gap_center
					if dx < 0:
						left = maxf(left, dx + shot.radius + e.stage.hit_radius)
					else:
						right = minf(right, dx - shot.radius - e.stage.hit_radius)
				t.check(is_finite(left) and is_finite(right) and left <= -40 and right >= 40,
					true, label + " live pellets leave a full gap")
				walls += 1
			elif event.type == &"sentry_flash" and event.twin:
				locks[event.enemy_id] = event
			elif event.type == &"sentry_fired" and event.variant == &"twin_sentry":
				var lock: Dictionary = locks[event.enemy_id]
				t.check([e.ticks, event.muzzles, event.directions],
					[lock.fires_tick, lock.muzzles, lock.directions], label + " twin lock holds")
				var first: Vector2 = lock.directions[0]
				var angle := absf(rad_to_deg(first.angle_to(lock.directions[1])))
				if is_equal_approx(angle, 2.0 * e.stage.twin_spread_deg):
					fans += 1
					for i in 2:
						var velocity: Vector2 = lock.directions[i] * e.stage.sentry_shot_speed
						var found := false
						for shot in e.enemy_shots:
							if shot.prev_position == lock.muzzles[i] and shot.velocity == velocity:
								found = true
						t.check(found, true, label + " live fan follows warning")
	t.check(fans > 0, true, label + " faces a released fan")
	t.check(peak <= 6.0 and Bounded.REACTION >= 12, true, label + " bounded thumb")
	t.check(walls >= 2, true, label + " sees moving gaps")
	t.check([e.outcome, e.rank, e.hull], [Encounter.Outcome.WON, 1, fighter.max_hull],
		label + " wins without hits or pickups")
