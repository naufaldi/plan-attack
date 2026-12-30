extends RefCounted
## Tests for the six-chapter campaign. run_tests.gd runs these with its own and
## lends its fixtures through `t`.

const BOUNDED = preload("res://test/bounded_pilot.gd")

var t: SceneTree


# ---- Stage 1 replay fixtures -----------------------------------------------

## What one full run did: every event, its tick and its place to 0.01 units, and
## where the craft was. These 18 traces include the T37 Normal wave changes.
## Update only for intentional changes to gameplay or pilot inputs.
func _stage_one_digest(level: int, fighter: Fighter, mode: int) -> String:
	var encounter := Encounter.new(t.DIFFICULTY_LIST[level].build_stage(), fighter, mode)
	var pilot := BOUNDED.new()
	var lines := PackedStringArray()
	while encounter.outcome == Encounter.Outcome.RUNNING and encounter.ticks < 12000:
		encounter.step(pilot.drag(encounter) if encounter.ticks < 7200 else pilot.boss_drag(encounter, 0))
		for event in encounter.events:
			var at: Vector2 = event.get("at", event.get("position", Vector2(event.get("x", 0.0), event.get("y", 0.0))))
			lines.append("%d %s %.2f %.2f %.2f %.2f" % [encounter.ticks, event.type, at.x, at.y, encounter.ship.x, encounter.ship.y])
	lines.append("%d %d %d" % [encounter.ticks, encounter.outcome, encounter.hull])
	return "\n".join(lines).md5_text().left(12)


func test_stage_one_runs_match_the_authored_replays() -> void:
	var expected := [
		"d457a7fcecfa", "7e85a024ada2", "fda723b27789", "ba157aaeebef", "783aad79d9fb", "3e09f1cae043",
		"339f9b6d722d", "dc744e41819c", "207b18c49523", "c97c81aa94c9", "c09f92baf09e", "b0cb0c084422",
		"f2e52e49abcf", "9c56c84fbfc7", "185aaf86382f", "8bf69e4ad4e6", "c1a4f267b035", "fb3a0d4b64fa",
	]
	var digests := []
	for level in 3:
		for fighter: Fighter in t.SHIPPED:
			for mode in 2:
				digests.append(_stage_one_digest(level, fighter, mode))
	t.check(digests, expected, "all 18 Stage 1 runs")


# ---- schedules -------------------------------------------------------------

const PILOT = preload("res://test/campaign_pilot.gd")
const LATCH: Fighter = preload("res://fighters/latch.tres")

func test_relay_crown_normal_staggers_the_chorus_line_weavers() -> void:
	var stage: LaunchRail = t.DIFFICULTY_LIST[1].build_stage(2)
	var weavers := []
	for entry in stage.spawns:
		if entry.tick >= 1200 and entry.tick < 2460 and entry.get("variant") == &"weaver":
			weavers.append([entry.tick, entry.x, entry.move])
	t.check(weavers, [[1630, 270.0, &"drop"], [2270, 75.0, &"drop"]], "opposite lanes before the full gate")


## Settling time after entry before each kind of gun may warn.
const SETTLE := {&"sentry_flash": 150, &"echo_flash": 60, &"winch_charge": 60, &"turret_charge": 60, &"stripe_warning": 60}


## How long an announced attack goes on, or 0 for an event that announces none.
func _attack_ticks(event: Dictionary, stage: LaunchRail) -> int:
	match event.type:
		&"sentry_flash":
			return stage.sentry_flash_ticks
		&"echo_flash":
			return stage.echo_flash_ticks
		&"winch_charge", &"gate_warning":
			return event.charge_ticks
		&"turret_charge":
			return event.charge_ticks + (0 if event.variant == &"siege_tower" else 2 * stage.rail_turret_burst_gap_ticks)
		&"stripe_warning":
			return stage.stripe_warning_ticks + stage.stripe_strike_ticks
	return 0


## Every approach with nothing destroyed: the most a player can ever face.
func test_both_chapters_stay_inside_t16_at_every_difficulty() -> void:
	for chapter in [1, 2]:
		for level in 3:
			var stage: LaunchRail = t.DIFFICULTY_LIST[level].build_stage(chapter)
			var label := "%s %s" % [stage.title, t.DIFFICULTY_LIST[level].id]
			var enc := Encounter.new(stage, LATCH)
			var entered := {}
			var broken: Array[String] = []
			var ended := -100
			var attacks := 0
			var most := Vector2i.ZERO
			for i in stage.calm_tick - 1:
				enc.step(Vector2.ZERO)
				enc.hull = 5
				enc.friendly_shots.clear()
				var guns := 0
				var live := 0
				for enemy in enc.enemies:
					guns += int(Encounter.is_armed(enemy))
					live += int(enemy.kind == &"gate" and enc.gate_is_live(enemy))
				most = most.max(Vector2i(enc.enemies.size(), guns))
				if live > 1:
					broken.append("%d gates live at %d" % [live, enc.ticks])
				broken.append_array(_blocked_rows(enc))
				for event in enc.events:
					if event.type == &"enemy_entered":
						entered[event.enemy_id] = enc.ticks
					var lasts := _attack_ticks(event, stage)
					if lasts == 0:
						continue
					attacks += 1
					var settle: int = SETTLE.get(event.type, 0)
					if event.type == &"sentry_flash" and event.twin:
						settle = 90
					if enc.ticks < ended + 15:
						broken.append("%s at %d starts %d too soon" % [event.type, enc.ticks, ended + 15 - enc.ticks])
					if enc.ticks - int(entered.get(event.get("enemy_id", event.get("owner_id", 0)), 0)) < settle:
						broken.append("%s at %d before it settles" % [event.type, enc.ticks])
					for muzzle: Vector2 in event.get("muzzles", PackedVector2Array()):
						var hidden: bool = event.type != &"gate_warning" and (muzzle.y < 28.0 or (muzzle.x >= 312.0 and muzzle.y < 48.0))
						if not Rect2(Vector2.ZERO, Encounter.ARENA + Vector2.ONE).has_point(muzzle) or hidden:
							broken.append("%s at %d warns out of sight" % [event.type, enc.ticks])
					ended = enc.ticks + lasts
			t.check(broken, [] as Array[String], label + ": T16 spacing")
			t.check([most.x <= 6, most.y <= 2], [true, true], label + ": %d on screen, %d armed" % [most.x, most.y])
			t.check(attacks >= 18, true, label + ": %d attacks" % attacks)
			var cells := stage.spawns.filter(func(entry: Dictionary) -> bool: return entry.kind == &"skiff")
			t.check(cells.map(func(entry: Dictionary) -> int: return entry.tick), [1200, 4860], label + ": two cells on the same clock as Stage 1")


## Wrecks side by side must leave room to pass.
func _blocked_rows(enc: Encounter) -> Array[String]:
	var out: Array[String] = []
	var wrecks := enc.enemies.filter(func(enemy: Encounter.Enemy) -> bool: return enemy.kind == &"wreck")
	for row: Encounter.Enemy in wrecks:
		var edges: Array[Vector2] = []
		for other: Encounter.Enemy in wrecks:
			if absf(other.position.y - row.position.y) < (other.size.y + row.size.y) / 2.0 + 44.0:
				edges.append(Vector2(other.position.x - other.size.x / 2.0, other.position.x + other.size.x / 2.0))
		edges.sort()
		var widest := 0.0
		var x := 0.0
		for edge in edges:
			widest = maxf(widest, edge.x - x)
			x = maxf(x, edge.y)
		if maxf(widest, Encounter.ARENA.x - x) < enc.stage.wreck_gap:
			out.append("no way past the row at %d" % enc.ticks)
	return out


# ---- new mechanics ---------------------------------------------------------

func _bare(chapter: int) -> LaunchRail:
	var stage := Difficulty.new_stage(chapter)
	stage.spawns = []
	return stage


## Steps without letting the fighter's own shots change the scene.
func _idle(enc: Encounter, ticks: int) -> Array[Dictionary]:
	var seen: Array[Dictionary] = []
	for i in ticks:
		enc.step(Vector2.ZERO)
		enc.friendly_shots.clear()
		seen.append_array(enc.events)
	return seen


func _count(events: Array[Dictionary], type: StringName) -> int:
	return events.filter(func(event: Dictionary) -> bool: return event.type == type).size()


func test_a_wreck_takes_the_shot_that_open_space_does_not() -> void:
	for covered in [true, false]:
		var stage := _bare(1)
		stage.spawns = [{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 900, "flashes": PackedInt32Array([160])}]
		if covered:
			stage.spawns.append({"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 66.0})
		var enc := Encounter.new(stage, LATCH)
		var seen := _idle(enc, 330)
		t.check(_count(seen, &"sentry_fired"), 1, "the sentry fires either way")
		t.check(enc.hull, LATCH.max_hull - (0 if covered else 1), "hull with cover %s" % covered)
		t.check(_count(seen, &"shot_blocked") > 0, covered, "the wreck stops the round: %s" % covered)


func test_a_wreck_cuts_a_beam_and_its_shadow_is_what_is_drawn() -> void:
	for covered in [true, false]:
		var stage := _bare(1)
		stage.spawns = [{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "leave_tick": 900, "warnings": PackedInt32Array([100])}]
		if covered:
			stage.spawns.append({"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 100.0})
		var enc := Encounter.new(stage, LATCH)
		_idle(enc, 168)
		t.check(enc.stripes.size(), 1, "the beam is live")
		var lit := enc.stripe_rects(enc.stripes[0])
		var reaches := lit.any(func(part: Rect2) -> bool: return part.end.y > enc.ship.y)
		t.check(reaches, not covered, "light reaches the ship: %s" % reaches)
		t.check(enc.hull, LATCH.max_hull - (0 if covered else 1), "hull under the beam, cover %s" % covered)


func test_a_beam_is_cut_only_across_the_width_of_the_wreck() -> void:
	var stage := _bare(1)
	stage.spawns = [
		{"tick": 0, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "leave_tick": 900, "warnings": PackedInt32Array([100])},
		{"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 228.0, "vy": 100.0},
	]
	var enc := Encounter.new(stage, LATCH)
	_idle(enc, 168)
	var lit := enc.stripe_rects(enc.stripes[0])
	t.check(lit.size(), 2, "one lit half and one cut half")
	t.check([lit[0].end.x, lit[0].end.y, lit[1].end.y < 320.0], [180.0, 640.0, true], "the shadow starts at the wreck's edge")


func test_friendly_shots_stop_at_a_wreck_and_never_break_it() -> void:
	var stage := _bare(1)
	stage.spawns = [
		{"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 60.0},
		{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 40.0, "leave_tick": 900, "flashes": PackedInt32Array()},
	]
	var enc := Encounter.new(stage, LATCH)
	var blocked := 0
	for i in 420:
		enc.step(Vector2.ZERO)
		if i > 120:
			blocked += _count(enc.events, &"shot_blocked")
		t.check(enc.enemies.size(), 2, "both still there") if enc.enemies.size() != 2 else null
	t.check(blocked > 10, true, "%d shots spent on the wreck" % blocked)


func test_breaking_a_winch_while_its_spool_glows_leaves_the_wreck_alone() -> void:
	for broken in [false, true]:
		var stage := _bare(1)
		stage.spawns = [
			{"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 90.0, "vy": 40.0},
			{"tick": 0, "kind": &"winch", "move": &"hover", "x": 290.0, "y": 120.0, "leave_tick": 900, "warnings": PackedInt32Array([90])},
		]
		var enc := Encounter.new(stage, LATCH)
		var seen := _idle(enc, 110)
		t.check(_count(seen, &"winch_charge"), 1, "the spool warns first")
		t.check(enc.enemies[0].position.x, 90.0, "nothing moves during the warning")
		if broken:
			enc.enemies[1].health = 1
			var shot := Encounter.FriendlyShot.new()
			shot.position = enc.enemies[1].position + Vector2(0, 30)
			shot.velocity = Vector2(0, -600)
			shot.damage = 2
			enc.friendly_shots.append(shot)
			enc.step(Vector2.ZERO)
			t.check(_count(enc.events, &"enemy_destroyed"), 1, "the Winch breaks")
		_idle(enc, 150)
		var moved: float = enc.enemies[0].position.x - 90.0
		t.check(moved > 60.0, not broken, "wreck dragged %.0f units, Winch broken %s" % [moved, broken])


func test_a_magpie_steals_a_loose_cell_and_drops_it_when_it_breaks() -> void:
	var stage := _bare(1)
	stage.spawns = [{"tick": 0, "kind": &"magpie", "move": &"magpie", "x": 180.0, "y": 100.0, "leave_tick": 900}]
	var enc := Encounter.new(stage, LATCH)
	_idle(enc, 80)
	var cell := Encounter.Cell.new()
	cell.position = Vector2(200, 130)
	cell.born_tick = enc.ticks - 60
	enc.cells.append(cell)
	var seen := _idle(enc, 40)
	t.check([_count(seen, &"cell_stolen"), enc.cells.size(), enc.enemies[0].carrying], [1, 0, true], "the Magpie has the cell")
	var y := enc.enemies[0].position.y
	_idle(enc, 10)
	t.check(enc.enemies[0].position.y < y, true, "and climbs away")
	enc.enemies[0].health = 1
	var shot := Encounter.FriendlyShot.new()
	shot.position = enc.enemies[0].position + Vector2(0, 20)
	shot.velocity = Vector2(0, -600)
	shot.damage = 2
	enc.friendly_shots.append(shot)
	enc.step(Vector2.ZERO)
	t.check([_count(enc.events, &"enemy_destroyed"), enc.cells.size()], [1, 1], "breaking it gives the cell back")


func test_an_echo_repeats_the_last_gun_and_is_silent_without_it() -> void:
	for alive in [true, false]:
		var stage := _bare(2)
		stage.spawns = [
			{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 90.0, "y": 150.0, "leave_tick": 900, "flashes": PackedInt32Array([160])},
			{"tick": 0, "kind": &"echo", "move": &"hover", "x": 270.0, "y": 136.0, "leave_tick": 900, "flashes": PackedInt32Array([230])},
		]
		var enc := Encounter.new(stage, LATCH)
		_idle(enc, 200)
		var aimed: Vector2 = enc.last_volley.target
		t.check(aimed, Vector2(180, 520), "the sentry aimed at the fighter")
		if not alive:
			enc.enemies.remove_at(0)
		enc.ship = Vector2(60, 520)
		enc.prev_ship = enc.ship
		var seen := _idle(enc, 80)
		t.check(_count(seen, &"echo_silent"), 0 if alive else 1, "silent without its gun")
		t.check(_count(seen, &"echo_fired"), 1 if alive else 0, "one answer while the gun stands")
		if alive:
			var flash: Dictionary = seen.filter(func(event: Dictionary) -> bool: return event.type == &"echo_flash")[0]
			t.check(flash.target, aimed, "it aims at the old spot, not at the fighter")
			_idle(enc, 90)
			t.check(enc.hull, LATCH.max_hull, "so having moved on is safe")


func test_a_warden_shields_one_gun_until_it_breaks() -> void:
	var stage := _bare(2)
	stage.spawns = [
		{"tick": 0, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 900, "flashes": PackedInt32Array()},
		{"tick": 0, "kind": &"warden", "move": &"hover", "x": 270.0, "y": 104.0, "leave_tick": 900},
	]
	var enc := Encounter.new(stage, LATCH)
	var blocks := 0
	for i in 200:
		enc.step(Vector2.ZERO)
		blocks += _count(enc.events, &"shield_block")
	t.check([blocks > 5, enc.enemies[0].health], [true, enc.enemies[0].max_health], "%d shots stopped, no damage" % blocks)
	enc.enemies.remove_at(1)
	for i in 160:
		enc.step(Vector2.ZERO)
	t.check(enc.enemies.is_empty(), true, "without the Warden the gun breaks")


func test_a_dark_gate_is_safe_and_a_live_one_is_not() -> void:
	for lit in [false, true]:
		var stage := _bare(2)
		# The gate reaches y 520 at tick 650. A live arc spans ticks 645 to 690.
		stage.spawns = [{"tick": 0, "kind": &"gate", "move": &"gate", "x": 0.0, "y": 0.0, "span": Vector2(0, 360),
			"warnings": PackedInt32Array([600] if lit else [400])}]
		var enc := Encounter.new(stage, LATCH)
		var seen := _idle(enc, 720)
		t.check([_count(seen, &"gate_warning"), _count(seen, &"gate_live")], [1, 1], "every arc is announced")
		t.check(enc.hull, LATCH.max_hull - int(lit), "hull after the gate, lit %s" % lit)
	# The other half of a half-gate is always open.
	var half := _bare(2)
	half.spawns = [{"tick": 0, "kind": &"gate", "move": &"gate", "x": 196.0, "y": 0.0, "span": Vector2(0, 196), "warnings": PackedInt32Array([600])}]
	var enc := Encounter.new(half, LATCH)
	enc.ship = Vector2(290, 520)
	_idle(enc, 720)
	t.check(enc.hull, LATCH.max_hull, "the open side stays open")


func test_a_live_gate_cannot_be_skipped_by_a_fast_drag() -> void:
	var stage := _bare(2)
	stage.spawns = [{"tick": 0, "kind": &"gate", "move": &"gate", "x": 0.0, "y": 0.0, "span": Vector2(0, 360), "warnings": PackedInt32Array([400])}]
	var viper: Fighter = t.SHIPPED[2]
	var enc := Encounter.new(stage, viper)
	_idle(enc, 450)
	enc.step(Vector2(0, -400))
	for i in 30:
		if enc.ship.y > 300.0:
			enc.step(Vector2(0, -400))
	t.check([enc.ship.y < 340.0, enc.hull], [true, viper.max_hull - 1], "crossing a live arc at top speed costs hull")


# ---- bosses ----------------------------------------------------------------

func _at_boss(chapter: int, level := 1, fighter: Fighter = LATCH, mode := 0) -> Encounter:
	var stage: LaunchRail = t.DIFFICULTY_LIST[level].build_stage(chapter)
	stage.spawns = []
	stage.calm_tick = 0
	stage.clamps_tick = 0
	return Encounter.new(stage, fighter, mode)


func test_shears_slab_is_the_only_shade_from_its_sweep() -> void:
	for sheltered in [true, false]:
		var enc := _at_boss(1)
		var shear: BossShear = enc.boss if enc.boss != null else null
		for i in 700:
			shear = enc.boss
			var goal := Vector2(180, 520)
			if shear != null and shear.slab != null and sheltered:
				goal = Vector2(shear.slab.position.x, 430)
			elif shear != null:
				goal = Vector2(330, 430)
			enc.step((goal - enc.ship).limit_length(6.0))
			enc.friendly_shots.clear()
			if shear != null and shear.sweeps == 1:
				break
		t.check(shear.sweeps, 1, "one whole sweep went by")
		t.check(enc.hull, LATCH.max_hull - int(not sheltered), "hull after a sweep, sheltered %s" % sheltered)


func test_an_unjammed_hopper_takes_no_damage_and_a_pushed_block_opens_it() -> void:
	var enc := _at_boss(1)
	enc.step(Vector2.ZERO)
	var shear: BossShear = enc.boss
	shear.hurt(&"shear_left", 999, enc)
	shear.hurt(&"shear_right", 999, enc)
	t.check([shear.arms_left(), shear.step], [0, BossShear.Step.BREAK], "both cutters gone")
	var full := shear.core_health
	enc.ship = Vector2(180, 520)
	for i in 200:
		enc.step(Vector2.ZERO)
		enc.enemy_shots.clear()
	t.check([shear.step, shear.core_health], [BossShear.Step.FEED, full], "straight fire on shut jaws does nothing")
	t.check(shear.targets(enc).is_empty(), true, "there is nothing to hit yet")
	var missed := 0
	for i in 1500:
		# Leaves every block alone.
		enc.step(Vector2(300, 0))
		enc.enemy_shots.clear()
		missed += _count(enc.events, &"block_missed")
	t.check([missed > 2, shear.blocks.size() > 0 or shear.chute_tick >= 0], [true, true], "%d missed blocks are replaced" % missed)
	var guard := 0
	while shear.step == BossShear.Step.FEED and guard < 900:
		guard += 1
		var top: Encounter.Enemy = null
		for block in shear.blocks:
			if block.loose and (top == null or block.body.position.y < top.position.y - 40.0):
				top = block.body
		enc.step(Vector2((top.position.x if top != null else 180.0) - enc.ship.x, 0).limit_length(6.0))
		enc.enemy_shots.clear()
	t.check([shear.step, shear.jams], [BossShear.Step.JAMMED, 1], "a block pushed home jams the jaws")
	for i in 120:
		enc.step(Vector2(180.0 - enc.ship.x, 0).limit_length(6.0))
		enc.enemy_shots.clear()
	t.check(shear.core_health < full, true, "and the core can be hurt")


func test_only_the_singing_transmitter_can_be_hurt() -> void:
	var enc := _at_boss(2)
	enc.step(Vector2.ZERO)
	var choir: BossChoirmaster = enc.boss
	var sung := {}
	for i in 700:
		enc.step(Vector2.ZERO)
		enc.friendly_shots.clear()
		enc.enemy_shots.clear()
		var targets := choir.targets(enc)
		var singing := choir.step in [BossChoirmaster.Step.CHARGE, BossChoirmaster.Step.COOL]
		if targets.size() != int(singing) or (singing and targets[0].id != -21 - choir.singer):
			t.check(targets, [], "wrong target at %d" % enc.ticks)
		if singing:
			sung[choir.singer] = true
	t.check(sung.size(), 3, "all three take a turn")


## One blink: a ring with one gap wide enough to fly through. Two: the core opens.
func test_one_blink_is_a_ring_and_two_blinks_open_the_core() -> void:
	for level in 3:
		var enc := _at_boss(2, level)
		enc.step(Vector2.ZERO)
		var choir: BossChoirmaster = enc.boss
		for i in 3:
			choir.singer = i
			choir.hurt(&"transmitter", 999, enc)
		t.check(choir.step, BossChoirmaster.Step.BREAK, "the crown itself is next")
		var blinks: Array[int] = []
		var most := 0
		for i in 4000:
			enc.step(Vector2.ZERO)
			enc.friendly_shots.clear()
			enc.hull = 5
			most = maxi(most, enc.enemy_shots.size())
			for event in enc.events:
				match event.type:
					&"choir_blink":
						blinks.append(event.count)
					&"ring_released":
						t.check(blinks.back(), 1, "a ring only follows one blink")
						t.check(event.count, _ring_count(enc.stage, event.gap), "one gap in the ring")
						var room := 2.0 * 380.0 * sin(deg_to_rad(enc.stage.choir_gap_half_deg - 0.5 * enc.stage.choir_ring_step_deg)) - 2.0 * (enc.stage.enemy_shot_radius + enc.stage.hit_radius)
						t.check(room > 30.0, true, "%.0f units of room at the starting height" % room)
						var x := 180.0 + 412.0 * tan(deg_to_rad(event.gap))
						t.check(x > 28.0 and x < 332.0, true, "the gap can be reached at %.0f" % x)
					&"choir_open":
						t.check(blinks.back(), 2, "the core only opens after two blinks")
			if choir.openings == 4 and choir.step == BossChoirmaster.Step.CLOSE:
				break
		t.check(choir.openings, 4, "all four verses played")
		t.check(most <= 75, true, "%d live ring shots at most" % most)


func _ring_count(stage: LaunchRail, gap: float) -> int:
	var count := 0
	var angle := -stage.choir_ring_half_deg
	while angle <= stage.choir_ring_half_deg + 0.01:
		count += int(absf(angle - gap) >= stage.choir_gap_half_deg)
		angle += stage.choir_ring_step_deg
	return count


func test_both_bosses_show_their_signal_unarmed_before_the_fight() -> void:
	for chapter in [1, 2]:
		var stage := _bare(chapter)
		stage.calm_tick = 60
		stage.clamps_tick = 660
		var enc := Encounter.new(stage, LATCH)
		var seen := _idle(enc, 659)
		t.check(enc.hull, LATCH.max_hull, "nothing in the calm hurts")
		if chapter == 1:
			t.check([_count(seen, &"slab_lowered"), _count(seen, &"sweep_started")], [1, 1], "Shear makes one practice pass")
		else:
			var counts := seen.filter(func(event: Dictionary) -> bool: return event.type == &"choir_blink")
			t.check(counts.map(func(event: Dictionary) -> int: return event.count), [1, 2, 1, 2], "Choirmaster shows its code twice")
		enc.step(Vector2.ZERO)
		t.check(enc.phase, Encounter.Phase.BOSS, "and then the fight starts")
		t.check(enc.enemies.size() + enc.stripes.size() + enc.enemy_shots.size(), 0, "from a clean arena")


# ---- whole chapters at rank 1 ----------------------------------------------

func _fly(chapter: int, level: int) -> void:
	for fighter: Fighter in t.SHIPPED:
		for mode in 2:
			var enc := Encounter.new(t.DIFFICULTY_LIST[level].build_stage(chapter), fighter, mode)
			var pilot := PILOT.new()
			while enc.outcome == Encounter.Outcome.RUNNING and enc.ticks < 14400:
				enc.step(pilot.drag(enc))
			var label := "%s %s, gun %d, %s" % [enc.stage.title, fighter.id, mode, t.DIFFICULTY_LIST[level].id]
			t.check([enc.outcome, enc.rank], [Encounter.Outcome.WON, 1], label + " wins at rank 1")
			t.check(enc.hull * 2 > enc.max_hull, true, label + " with %d of %d hull" % [enc.hull, enc.max_hull])
			var seconds := (enc.ticks - enc.stage.clamps_tick) / 60.0
			t.check(seconds > 30.0 and seconds < 100.0, true, label + " after a %.0f s boss fight" % seconds)


func test_scrap_belt_easy_is_won_by_every_craft_and_gun() -> void:
	_fly(1, 0)


func test_scrap_belt_normal_is_won_by_every_craft_and_gun() -> void:
	_fly(1, 1)


func test_scrap_belt_hard_is_won_by_every_craft_and_gun() -> void:
	_fly(1, 2)


func test_relay_crown_easy_is_won_by_every_craft_and_gun() -> void:
	_fly(2, 0)


func test_relay_crown_normal_is_won_by_every_craft_and_gun() -> void:
	_fly(2, 1)


func test_relay_crown_hard_is_won_by_every_craft_and_gun() -> void:
	_fly(2, 2)


## A pilot that hunts and never dodges, and one that never leaves the start.
func test_neither_chapter_forgives_chasing_or_parking() -> void:
	for chapter in [1, 2]:
		var chased := [0, 0, 0]
		for level in 3:
			for hunts in [true, false]:
				var enc := Encounter.new(t.DIFFICULTY_LIST[level].build_stage(chapter), LATCH)
				var pilot := PILOT.new()
				pilot.dodges = false
				pilot.hunts = hunts
				var hits := 0
				while enc.ticks < enc.stage.calm_tick:
					enc.step(pilot.drag(enc) if hunts else Vector2.ZERO)
					hits += _count(enc.events, &"hull_hit")
					enc.hull = enc.max_hull
				t.check(hits >= (3 if level == 0 else 5) - int(not hunts), true, "%s %s: %d hits, hunting %s" % [
					enc.stage.title, t.DIFFICULTY_LIST[level].id, hits, hunts])
				if hunts:
					chased[level] = hits
		t.check(chased[0] < chased[1] and chased[1] < chased[2], true, "chapter %d presses harder: %s" % [chapter + 1, chased])


## Both cells are within reach at every difficulty. On Hard not every craft gets both.
func test_a_careful_pilot_can_catch_both_cells_in_scrap_belt() -> void:
	_catch_both_cells(1)


func test_a_careful_pilot_can_catch_both_cells_in_relay_crown() -> void:
	_catch_both_cells(2)


func _catch_both_cells(chapter: int) -> void:
	for level in 3:
		var ranks: Array[int] = []
		var stage: LaunchRail = t.DIFFICULTY_LIST[level].build_stage(chapter)
		for fighter: Fighter in t.SHIPPED:
			var enc := Encounter.new(stage, fighter)
			var pilot := PILOT.new()
			pilot.collects = true
			while enc.ticks < stage.calm_tick and enc.outcome == Encounter.Outcome.RUNNING:
				enc.step(pilot.drag(enc))
			ranks.append(enc.rank if enc.outcome == Encounter.Outcome.RUNNING else 0)
		var label := "%s %s: ranks at the boss %s" % [stage.title, t.DIFFICULTY_LIST[level].id, ranks]
		t.check([ranks.max(), ranks.min() >= 2], [3, true], label)
		print("  ", label)


# ---- campaign flow ---------------------------------------------------------

const ROUTE_PILOTS: Array[GDScript] = [
	BOUNDED, PILOT, PILOT,
	preload("res://test/solar_furnace_pilot.gd"),
	preload("res://test/ghost_fleet_pilot.gd"),
	preload("res://test/event_horizon_pilot.gd"),
]


func test_catalog_preserves_save_ids() -> void:
	var bosses := [&"deadbolt", &"shear", &"choirmaster", &"heliostat", &"pale_admiral", &"anchor"]
	t.check(ChapterCatalog.count(), Progress.CHAPTERS, "all saved chapter IDs are playable")
	t.check(ChapterCatalog.count(), bosses.size(), "six chapters in story order")
	for chapter in ChapterCatalog.count():
		var stage := ChapterCatalog.stage(chapter)
		t.check([stage.chapter, stage.boss], [chapter, bosses[chapter]], "stable chapter and boss IDs")
		t.check(ChapterCatalog.presentation(chapter) != null, chapter >= 3, "extension art is registered")
		t.check(Main.LogBook.story(chapter).title, stage.title, "map names the registered stage")
		if chapter + 1 < ChapterCatalog.count():
			t.check(Main.LogBook.story(chapter).card, ChapterCatalog.stage(chapter + 1).title, "dispatch names the next route")
		var view := ChapterCatalog.presentation(chapter)
		if view != null:
			t.check(view.route_icons.size(), view.routes.size(), "each log entry has a thumbnail")
			t.check(view.roster[view.route_icons[3]].name, stage.boss_title, "the last sector shows its boss")


## Flies the current run in the real Main scene with drags a thumb could make.
func _play(main: Node, stop_tick := 100000) -> void:
	var pilot: RefCounted = ROUTE_PILOTS[main.encounter.stage.chapter].new()
	var guard := 0
	while main.screen == Main.Screen.PLAYING and main.encounter.ticks < stop_tick and guard < 16000:
		guard += 1
		if main.encounter.stage.chapter == 0 and main.encounter.ticks >= 7200:
			main._drag = pilot.boss_drag(main.encounter, 0)
		else:
			main._drag = pilot.drag(main.encounter)
		main.advance_tick()


func _lose(main: Node) -> void:
	var guard := 0
	while main.screen == Main.Screen.PLAYING and guard < 14000:
		guard += 1
		main.advance_tick()


func _tap(main: Node, action: StringName) -> void:
	t.tap(0, main.hud.menu.hit_rect(action).get_center())


func test_locked_map_has_art_before_first_launch() -> void:
	var main: Node = await t.start_main()
	_tap(main, &"choose")
	for step in 4:
		_tap(main, &"chapter_next")
	var fleet: Variant = ChapterCatalog.presentation(main.chapter_index)
	t.check(fleet.art.ships.has(&"chart") and fleet.art.ships.has(&"bridge"), true, "Ghost Fleet map textures ready")
	t.check([main.screen, main.is_open(4), main.encounter], [Main.Screen.MAP, false, null], "preview stays locked")
	main.sfx.stop_all()
	await t.process_frame
	main.free()


func test_loss_identifies_the_firing_variant_without_changing_the_attack() -> void:
	var twins: LaunchRail = t.target_stage(&"sentry", Vector2(180, 160), 1000, {
		"variant": &"twin_sentry", "flashes": PackedInt32Array([1]), "leave_tick": 40,
	})
	var pair := Encounter.new(twins)
	pair.hull = 1
	t.step_until(pair, 200)
	t.check(pair.enemies.is_empty(), true, "the twin left before the round landed")
	t.check([pair.outcome, pair.last_damage_source], [Encounter.Outcome.LOST, &"twin_sentry"], "twin shot names the right gun")
	var hits: Array = t.events_of(pair.events, &"hull_hit")
	t.check(hits.size() == 1 and hits[0].cause == &"sentry", true, "shot keeps its combat kind")
	var rail: LaunchRail = t.target_stage(&"battery", Vector2(180, 160), 1000, {
		"variant": &"carriage_battery", "warnings": PackedInt32Array([1]), "rail_xs": PackedFloat32Array([180]),
	})
	var beam := Encounter.new(rail)
	beam.hull = 1
	t.step_until(beam, 90)
	t.check([beam.outcome, beam.last_damage_source], [Encounter.Outcome.LOST, &"carriage_battery"], "carriage beam names its moving gun")
	hits = t.events_of(beam.events, &"hull_hit")
	t.check(hits.size() == 1 and hits[0].has("lethal_stripe") and hits[0].lethal_stripe.source == &"battery",
			true, "beam keeps its combat kind")


func test_loss_matches_the_field_log() -> void:
	var book := Main.LogBook
	for chapter in ChapterCatalog.count():
		var sources := {}
		for difficulty in t.DIFFICULTY_LIST:
			var stage: LaunchRail = difficulty.build_stage(chapter)
			for entry: Dictionary in stage.spawns:
				var source: StringName = entry.get("variant", entry.kind)
				# Only the flare can hit the fighter, never the lamp itself.
				sources[&"solar_flare" if source == &"sun_lamp" else source] = true
		for source: StringName in sources:
			var label := "chapter %d loss to %s" % [chapter + 1, source]
			t.check(book.loss_threat(chapter, source, false) != &"", true, label + " has a picture")
			t.check(book.loss_tip(chapter, source)[0] != "IMPACT", true, label + " has a tip")
	for row in [[0, &"clamp", &"foe_clamp"], [0, &"wall", &"foe_drive"], [0, &"twin_sentry", &"foe_twin"],
			[0, &"carriage_battery", &"foe_carriage"], [0, &"heavy_shell", &"foe_siege"], [1, &"sweep", &"foe_cutter"],
			[2, &"song", &"foe_transmitter"], [2, &"ring", &"foe_crown"], [3, &"solar_flare", &"foe_heliostat"],
			[4, &"pale_admiral", &"foe_admiral"], [5, &"anchor_pulse", &"foe_anchor"]]:
		t.check(book.loss_threat(row[0], row[1], true), row[2], "loss portrait for " + String(row[1]))
	t.check(book.loss_threat(3, &"solar_flare", false), &"foe_sun_lamp", "the lamp fires during the approach")
	t.check(book.loss_threat(0, &"unknown", false), &"", "unknown hazards keep the broken core")


## Touch through every dispatch, replay the finale, restart and improve an earlier record.
func test_one_session_goes_through_all_six_chapters() -> void:
	var store := ProgressStore.memory()
	var main: Node = await t.start_main(store)
	_tap(main, &"choose")
	main._select_chapter(999)
	t.check(main.chapter_index, ChapterCatalog.count() - 1, "right arrow stops at the last registered chapter")
	main._select_chapter(-1)
	t.check([main.is_open(-1), main.is_open(ChapterCatalog.count())], [false, false], "invalid chapters stay locked")
	for chapter in ChapterCatalog.count():
		var label := "chapter %d" % (chapter + 1)
		t.check([main.screen, main.chapter_index, main.is_open(chapter)], [Main.Screen.MAP, chapter, true], label + " is on the map and open")
		if chapter + 1 < ChapterCatalog.count():
			_tap(main, &"chapter_next")
			t.check([main.chapter_index, main.is_open(chapter + 1)], [chapter + 1, false], "the next one shows but is locked")
			_tap(main, &"launch")
			t.check([main.screen, main.encounter], [Main.Screen.MAP, null], "a locked chapter does not launch")
			_tap(main, &"chapter_prev")
		_tap(main, &"launch")
		t.check([main.screen, main.encounter.stage.chapter], [Main.Screen.LAUNCH, chapter], label + " launches")
		t.tick_main(main, Main.LAUNCH_TICKS)
		await t.process_frame
		t.check(main.hud.stage_label.text, "STAGE %d" % (chapter + 1), "HUD names the stage")
		_lose(main)
		t.check(main.screen, Main.Screen.LOST, label + ": a parked fighter is lost")
		t.tick_main(main, Main.LOST_HOLD_TICKS)
		t.check(main.hud.menu.damage_source, main.encounter.last_damage_source, "loss names the lethal collision")
		t.check(main.hud.menu.loss_sector, main.encounter.stage.sector_names[main.encounter.sector_index()], "loss names the last sector")
		t.check(main.hud.menu._run_ticks, main.encounter.ticks, "loss shows elapsed flight time without the hold")
		t.check(main.hud.menu.damage_source != &"", true, "loss has a source")
		var tip: Array = main.LogBook.loss_tip(chapter, main.encounter.last_damage_source)
		t.check(tip[0] != "IMPACT", true, label + " has a specific tip for " + String(main.encounter.last_damage_source))
		t.check(store.load_progress().progress.chapters_cleared, chapter, "loss earns nothing")
		_tap(main, &"retry")
		t.check(main.hud.menu.damage_source, &"", "retry clears feedback")
		t.check([main.hud.menu.loss_sector, main.hud.menu._run_ticks], ["", 0], "no previous flight on retry")
		t.check([main.screen, main.encounter.stage.chapter, main.encounter.ticks], [Main.Screen.PLAYING, chapter, 0], label + ": Retry restarts it")
		if chapter == 0:
			t.check_fresh_run(main, t.SHIPPED[1], label + " retry")
		t.check([main.encounter.rank, main.encounter.hull, main.encounter.fighter], [1, t.SHIPPED[1].max_hull, t.SHIPPED[1]], label + ": with a fresh craft")
		_play(main)
		t.check([main.screen, main.encounter.rank], [Main.Screen.VICTORY, 1], label + ": won at rank 1")
		t.check(main.chapters_cleared, chapter, "nothing opens before the ending is over")
		t.check(store.load_progress().progress.chapters_cleared, chapter, "interrupted victory has no save")
		t.tick_main(main, Main.VICTORY_TICKS)
		var saved: Progress = store.load_progress().progress
		t.check(saved.record_for(chapter, Main.NORMAL).best_ticks, main.encounter.ticks, "dispatch saves simulation ticks")
		t.check(main.clear_result.new_best, true, "first time sets a best")
		t.check(main.clear_result.first_clear, true, "first dispatch opens the route")
		t.check(main.clear_result.new_medals & Progress.STOCK_GUNS, Progress.STOCK_GUNS, "rank one medal")
		t.check(bool(main.clear_result.new_medals & Progress.UNTOUCHED), main.encounter.hull == main.encounter.max_hull, "medal reflects actual hull damage")
		t.check([main.screen, main.chapters_cleared], [Main.Screen.CLEAR, chapter + 1], label + " is clear")
		t.check(main.hud.menu.hit_rect(&"next").has_area(), chapter + 1 < ChapterCatalog.count(), "NEXT CHAPTER shows unless it is the last")
		if chapter + 1 < ChapterCatalog.count():
			var next: Vector2 = main.hud.menu.hit_rect(&"next").get_center()
			t.tap(0, next)
			t.tap(0, next)
			t.check([main.screen, main.chapter_index, main.encounter], [Main.Screen.MAP, chapter + 1, null], "a double tap on NEXT CHAPTER only opens its map")
			t.check(main.log_open, false, "second tap leaves the log closed")
			if chapter == 2:
				t.check(main.LogBook.story(chapter).card, "SOLAR FURNACE", "evacuation opens the rescue arc")
		else:
			_tap(main, &"replay")
			t.check([main.screen, main.encounter.stage.chapter, main.encounter.rank, main.encounter.ticks],
				[Main.Screen.PLAYING, 5, 1, 0], "Replay starts the finale from scratch")
			_play(main)
			t.tick_main(main, Main.VICTORY_TICKS)
			t.check([main.screen, main.clear_result.accepted, main.clear_result.new_medals, main.clear_result.new_best],
				[Main.Screen.CLEAR, true, 0, false], "identical finale earns nothing twice")
			t.check(main.hud.menu.hit_rect(&"next").has_area(), false, "no Next after replaying the finale")
			_tap(main, &"map")
			t.check([main.screen, main.chapter_index], [Main.Screen.MAP, 5], "MAP stays on the last chapter")
	var completed: Dictionary = main.progress.to_data()
	main.free()

	var returning: Node = await t.start_main(store)
	_tap(returning, &"choose")
	t.check([returning.chapter_index, returning.chapters_cleared], [5, 6], "returning map opens at the finale")
	t.check(returning.progress.to_data(), completed, "all six records survive a cold restart")
	t.check(returning.progress.record_for(0, 0).best_ticks, 0, "difficulty has its own records")
	for chapter in range(4, -1, -1):
		_tap(returning, &"chapter_prev")
		t.check([returning.chapter_index, returning.is_open(chapter)], [chapter, true], "every chapter can be flown again")
	_tap(returning, &"chapter_prev")
	t.check(returning.chapter_index, 0, "the first arrow stops at chapter 1")
	var previous: Dictionary = returning.progress.record_for(0, Main.NORMAL)
	_tap(returning, &"launch")
	t.tick_main(returning, Main.LAUNCH_TICKS)
	t.run_scripted_stage(returning)
	t.tick_main(returning, Main.VICTORY_TICKS)
	t.check(returning.clear_result.new_medals, Progress.FULLY_CHARGED, "earlier replay earns the other cell medal")
	var saved_again: Progress = store.load_progress().progress
	var replay: Dictionary = saved_again.record_for(0, Main.NORMAL)
	t.check(replay.medals & Progress.STOCK_GUNS, Progress.STOCK_GUNS, "replay preserves rank one medal")
	t.check(replay.best_ticks, mini(previous.best_ticks, returning.encounter.ticks), "replay keeps faster time")
	t.check(saved_again.chapters_cleared, 6, "earlier replay preserves completion")
	t.check(saved_again.to_data().records.slice(1), completed.records.slice(1), "later records stay intact")
	returning.free()

	var fresh: Node = await t.start_main()
	t.check(fresh.chapter_index, 0, "a new profile starts at Launch Rail")
	for chapter in ChapterCatalog.count():
		t.check(fresh.is_open(chapter), chapter == 0, "only Launch Rail is open")
	fresh.free()


## Map and Next hand over to the map screen at once, so the second tap of a double tap
## lands there. It must not start a flight, wherever on the button it falls.
func test_a_double_tap_on_the_clear_screen_never_launches() -> void:
	for height in [640, 800]:
		for large in [false, true]:
			for chapter in ChapterCatalog.count():
				for action: StringName in ([&"map", &"next"] if chapter + 1 < ChapterCatalog.count() else [&"map"]):
					var main: Node = await t.start_main()
					t.root.size = Vector2i(720, height * 2)
					await t.process_frame
					main.hud.fit(Rect2(4, 30, 352, height - 46) if large else Rect2(0, 0, 360, height), 1.25 if large else 1.0)
					main.chapters_cleared = chapter
					main.chapter_index = chapter
					main._choose()
					main._launch()
					main._enter_victory()
					t.tick_main(main, Main.VICTORY_TICKS)
					var button: Rect2 = main.hud.menu.hit_rect(action)
					var label := "%s after chapter %d, %d high, large %s" % [action, chapter + 1, height, large]
					t.check([main.screen, button.has_area()], [Main.Screen.CLEAR, true], label + " shows")
					t.tap(0, button.get_center())
					t.check([main.screen, main.chapter_index], [Main.Screen.MAP, chapter + (1 if action == &"next" else 0)], label + " acts at once")
					t.check(button.intersects(main.hud.menu.hit_rect(&"launch")), false, label + " is clear of Launch")
					for target in [&"log", &"sector_0", &"sector_1", &"sector_2", &"sector_3"]:
						t.check(button.intersects(main.hud.menu.hit_rect(target)), false, label + " is clear of " + String(target))
					t.tap(0, button.get_center())
					t.check([main.screen, main.log_open, main.encounter], [Main.Screen.MAP, false, null], label + ": the second tap does nothing")
					main.free()


func test_a_pause_mid_attack_freezes_the_new_mechanics() -> void:
	for chapter in [1, 2]:
		var main: Node = await t.start_main()
		main._debug_chapter = chapter
		main.start_boss_debug()
		var guard := 0
		while guard < 600 and not (main.encounter.boss != null and main.encounter.boss.step == (BossShear.Step.SWEEP if chapter == 1 else BossChoirmaster.Step.CHARGE)):
			guard += 1
			main.advance_tick()
		var enc: Encounter = main.encounter
		var before := [enc.ticks, enc.boss.step, enc.boss.step_end, enc.ship, enc.stripes.size()]
		main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		for i in 90:
			main._physics_process(1.0 / 60.0)
		t.check([main.paused, [enc.ticks, enc.boss.step, enc.boss.step_end, enc.ship, enc.stripes.size()]], [true, before], "chapter %d holds still" % (chapter + 1))
		t.tap(0, main.hud.resume_rect().get_center())
		main.advance_tick()
		t.check(enc.ticks, before[0] + 1, "and goes on by one tick")
		main.free()


func test_a_retry_at_a_boss_leaves_nothing_of_it_behind() -> void:
	for chapter in [1, 2]:
		var main: Node = await t.start_main()
		main._debug_chapter = chapter
		main.start_boss_debug()
		_lose(main)
		t.check(main.screen, Main.Screen.LOST, "parked under the boss is lost")
		t.tick_main(main, 48)
		_tap(main, &"retry")
		var enc: Encounter = main.encounter
		t.check([enc.stage.chapter, enc.boss, enc.last_volley, enc.phase, enc.ticks], [chapter, null, {}, Encounter.Phase.APPROACH, 0], "a clean start of the same chapter")
		t.check(enc.stage.spawns.size() > 20, true, "with its whole schedule")
		main.free()


func test_the_chapter_switch_starts_any_chapter_for_a_check() -> void:
	var main: Node = await t.start_main()
	main._debug_key(KEY_F3)
	for step in ChapterCatalog.count():
		var chapter := (step + 1) % ChapterCatalog.count()
		main._debug_key(KEY_F6)
		main.advance_tick()
		var expected: StringName = ChapterCatalog.stage(chapter).boss
		t.check([main.run_chapter, main.encounter.stage.boss], [chapter, expected], "F6 moves the boss shortcut to chapter %d" % (chapter + 1))
	main.sfx.stop_all()
	await t.process_frame
	main.free()


# ---- menus -----------------------------------------------------------------

func _targets_apart(menu: Control, area: Rect2, actions: Array, label: String) -> void:
	for i in actions.size():
		var rect: Rect2 = menu.hit_rect(actions[i])
		t.check(rect.size.x >= menu.min_touch - 0.01 and rect.size.y >= menu.min_touch - 0.01, true, "%s: %s is big enough (%s)" % [label, actions[i], rect])
		t.check(area.grow(0.01).encloses(rect), true, "%s: %s inside %s" % [label, actions[i], rect])
		for k in i:
			t.check(rect.grow(-0.01).intersects(menu.hit_rect(actions[k])), false, "%s: %s clear of %s" % [label, actions[i], actions[k]])


func test_campaign_menus_fit_both_phones_and_large_text() -> void:
	for height in [640, 800]:
		for large in [false, true]:
			var main: Node = await t.start_main()
			t.root.size = Vector2i(720, height * 2)
			await t.process_frame
			await t.process_frame
			var area := Rect2(4, 30, 352, height - 46) if large else Rect2(0, 0, 360, height)
			main.hud.fit(area, 1.25 if large else 1.0)
			var menu: Control = main.hud.menu
			main._choose()
			for chapter in ChapterCatalog.count():
				main.chapters_cleared = chapter
				main.chapter_index = chapter
				main._refresh_view()
				var label := "%d high, large %s, chapter %d" % [height, large, chapter + 1]
				_targets_apart(menu, area, [&"back", &"chapter_prev", &"chapter_next", &"log", &"launch", &"sector_0", &"sector_1", &"sector_2", &"sector_3"], label + " map")
				main.chapters_cleared = 0
				if chapter > 0:
					main._refresh_view()
					_targets_apart(menu, area, [&"back", &"chapter_prev", &"chapter_next", &"launch"], label + " locked map")
					t.check(menu.hit_rect(&"log").has_area(), false, "a locked chapter's log stays shut")
				main.chapters_cleared = chapter
				main._open_log(2, 0)
				var actions: Array = [&"close", &"route", &"craft", &"threats"]
				actions.append_array(main.LogBook.roster(chapter).keys())
				_targets_apart(menu, area, actions, label + " log")
				for line: String in ["STAGE 3", "EASY", "NORMAL", "HARD"]:
					t.check(menu.Art.text_width(menu.FONT, line, 11) <= menu.log_heading_rect().size.x, true, label + " log heading: " + line)
				main._close_log()
			for chapter in ChapterCatalog.count():
				main.run_chapter = chapter
				main.screen = Main.Screen.CLEAR
				main._refresh_view()
				var ways: Array = [&"replay", &"map"]
				if chapter + 1 < ChapterCatalog.count():
					ways.append(&"next")
				_targets_apart(menu, area, ways, "%d high, large %s, clear %d" % [height, large, chapter + 1])
			main.screen = Main.Screen.FIGHTER
			main.free()


## Every line of story and log copy fits where it is drawn, down to the smallest size
## the page allows.
func test_campaign_copy_fits_its_boxes() -> void:
	var log_book: GDScript = load("res://field_log.gd")
	var font: Font = log_book.FONT
	var width := func(text: String, size: int) -> float: return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	for tip: Array in log_book.LOSS_TIPS.values():
		var lines := Main.LogBook.loss_lines(tip[1], 248)
		t.check(lines.size() <= 2 and " ".join(lines) == tip[1], true, "loss tip fits: " + tip[0])
	for chapter in ChapterCatalog.count():
		var stage: LaunchRail = t.DIFFICULTY_LIST[1].build_stage(chapter)
		var story: Dictionary = log_book.story(chapter)
		var view := ChapterCatalog.presentation(chapter)
		if view != null:
			for source: StringName in view.tips:
				var tip: Array = log_book.loss_tip(chapter, source)
				t.check(tip, view.tips[source], "chapter tip for " + String(source))
				var lines := Main.LogBook.loss_lines(tip[1], 248)
				t.check(lines.size() <= 2 and " ".join(lines) == tip[1], true, "loss tip fits: " + tip[0])
		for line: String in [story.order, story.need]:
			t.check(width.call(line, 12) <= 310.0, true, "brief: " + line)
		t.check(width.call(story.pilot, 11) <= 256.0, true, "pilot: " + story.pilot)
		t.check(story.clear.size() <= 3, true, "dispatch fits above the card")
		for line: String in story.clear:
			t.check(width.call(line, 10) <= 280.0, true, "clear: " + line)
		t.check(width.call(story.hook, 10) <= 256.0, true, "hook: " + story.hook)
		if story.has("follow_up"):
			t.check(width.call(story.follow_up, 11) <= 256.0, true, "follow-up: " + story.follow_up)
		for name in stage.sector_names:
			t.check(name.split(" ").size(), 2, name + " is two words, as the pins need")
		for row: String in log_book.routes(chapter):
			t.check(log_book._wrap(row, 10, 236.0).size() <= 5, true, "route: " + row)
		t.check(log_book.routes(chapter).size(), 5, "four sectors and what the clear adds")
		for action: StringName in log_book.roster(chapter):
			var entry: Dictionary = log_book.roster(chapter)[action]
			var stats: Vector2i = log_book.threat_stats(stage, action)
			t.check(stats.x > 0, not entry.get("solid", false), "%s quotes live health" % action)
			t.check(stats.y, entry.get("damage", stage.heavy_shell_damage if action == &"foe_siege" else LaunchRail.STANDARD_DAMAGE), "%s quotes damage" % action)
			for key in ["story", "attack", "counter"]:
				t.check(log_book._wrap(entry[key], 11, 240.0 if key != "story" else 310.0).size() <= 3, true, "%s %s" % [action, key])


## The log lists exactly what a chapter sends, so no threat comes unannounced.
func test_each_log_covers_its_own_schedule() -> void:
	var log_book: GDScript = load("res://field_log.gd")
	var pages := {&"scout": &"foe_scout", &"weaver": &"foe_weaver", &"bulwark": &"foe_bulwark", &"skiff": &"foe_skiff", &"escort": &"foe_escort",
		&"sentry": &"foe_sentry", &"twin_sentry": &"foe_twin", &"battery": &"foe_battery", &"carriage_battery": &"foe_carriage",
		&"turret": &"foe_turret", &"siege_tower": &"foe_siege", &"small": &"foe_small", &"large": &"foe_large",
		&"winch": &"foe_winch", &"magpie": &"foe_magpie", &"echo": &"foe_echo", &"warden": &"foe_warden", &"gate": &"foe_gate", &"wreck": &"foe_wreck"}
	var extra_pages := {
		3: [&"foe_heliostat"],
		4: [&"foe_admiral"],
		5: [&"foe_well", &"foe_stabilizer", &"foe_anchor"],
	}
	for chapter in range(1, ChapterCatalog.count()):
		var seen := {}
		for level in 3:
			for entry in t.DIFFICULTY_LIST[level].build_stage(chapter).spawns:
				var kind: StringName = entry.kind if entry.kind == &"wreck" else entry.get("variant", entry.kind)
				seen[pages.get(kind, StringName("foe_" + String(kind)))] = true
		var listed: Array = log_book.roster(chapter).keys()
		t.check(listed.size() <= 15, true, "the grid holds chapter %d" % (chapter + 1))
		for action in seen:
			t.check(listed.has(action), true, "chapter %d lists %s" % [chapter + 1, action])
		var extras := listed.filter(func(a: StringName) -> bool: return not seen.has(a))
		if extra_pages.has(chapter):
			t.check(extras, extra_pages[chapter], "only the field and boss pages remain")
		else:
			t.check(extras.size(), 2, "and adds only its two boss parts (%s)" % [extras])


# ---- drawing and sound -----------------------------------------------------

## The view must survive every state of the campaign chapters, and never touch the rules.
func test_the_view_follows_a_whole_chapter_without_changing_it() -> void:
	for chapter in range(1, ChapterCatalog.count()):
		var main: Node = await t.start_main()
		main.chapters_cleared = chapter
		main.chapter_index = chapter
		main._choose()
		main._launch()
		t.tick_main(main, 120)
		var alone := Encounter.new(t.DIFFICULTY_LIST[1].build_stage(chapter), t.SHIPPED[1])
		var pilot: RefCounted = ROUTE_PILOTS[chapter].new()
		while main.screen == Main.Screen.PLAYING:
			main._drag = pilot.drag(main.encounter)
			alone.step(main._drag)
			main.advance_tick()
			if main.encounter.ticks % 400 == 0:
				await t.process_frame
		t.check([alone.ticks, alone.outcome, alone.ship], [main.encounter.ticks, Encounter.Outcome.WON, main.encounter.ship], "the same run with and without a screen")
		for i in 420:
			main.advance_tick()
			if i % 30 == 0:
				await t.process_frame
		t.check(main.screen, Main.Screen.CLEAR, "the ending plays through")
		main.free()


func test_every_campaign_sprite_has_visible_pixels() -> void:
	var art: GDScript = load("res://campaign_art.gd")
	var ids: Array = art.SCRAP.keys() + art.CROWN.keys()
	for name in ["scrap", "crown"]:
		for i in 4:
			ids.append(StringName("%s_sky_%d" % [name, i]))
		for i in 2:
			ids.append(StringName("%s_mural_%d" % [name, i]))
	for id: StringName in ids:
		t.check(art.texture(id).get_image().get_used_rect().size.x >= 12, true, "%s is drawn" % id)


## Cover has to look like the box that stops shots.
func test_solid_bodies_are_drawn_at_their_real_size() -> void:
	var art: GDScript = load("res://campaign_art.gd")
	var stage := ScrapBelt.new()
	var sizes: Dictionary = stage.wreck_sizes.duplicate()
	sizes[&"shear_slab"] = stage.shear_slab_size
	for id: StringName in sizes:
		var drawn := Vector2(art.texture(id).get_image().get_used_rect().size)
		t.check(absf(drawn.x - sizes[id].x) <= 4.0 and absf(drawn.y - sizes[id].y) <= 4.0, true, "%s is drawn %s for a body of %s" % [id, drawn, sizes[id]])


func test_new_mechanics_have_their_own_sounds() -> void:
	var main: Node = await t.start_main()
	for id: StringName in [&"winch", &"clank", &"steal", &"sweep", &"chute", &"jam", &"gate_warn", &"gate_live", &"echo", &"shield", &"link", &"blink_one", &"blink_two", &"ring"]:
		t.check(main.sfx._streams.has(id), true, "%s is synthesized" % id)
	main.free()

func test_unavailable_store_keeps_session_and_warns() -> void:
	var store := ProgressStore.memory(false)
	var main: Node = await t.start_main(store)
	t.check(main.hud.menu.session_only, true, "storage warning on startup")
	_tap(main, &"choose")
	_tap(main, &"launch")
	t.tick_main(main, Main.LAUNCH_TICKS)
	_play(main)
	t.tick_main(main, Main.VICTORY_TICKS)
	t.check([main.is_open(1), main.hud.menu.session_only], [true, true], "session unlock even when save fails")
	main.free()
	var fresh: Node = await t.start_main(store)
	t.check(fresh.is_open(1), false, "unavailable store cannot promise a saved unlock")
	fresh.free()


func test_debug_boss_never_records_a_clear() -> void:
	var store := ProgressStore.memory()
	var main: Node = await t.start_main(store)
	main._debug_rank = 3
	main.start_boss_debug()
	t.run_scripted_stage(main)
	t.tick_main(main, Main.VICTORY_TICKS)
	t.check([main.screen, main.chapters_cleared], [Main.Screen.CLEAR, 1], "shortcut opens only the practice map")
	t.check([main.progress.chapters_cleared, store.load_progress().progress.chapters_cleared], [0, 0], "practice earns nothing")
	main.free()
