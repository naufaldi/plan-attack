extends RefCounted
## The bounded thumb for Chapters 2 and 3. It has the limits of bounded_pilot.gd (six
## units a tick, 12 ticks to notice a new light) but moves in both directions, because
## gates and shade ask for height. It reads bodies, live shots, lit lamps and locked
## aim. It never reads a schedule, a later tick or the boss's next step.

const MAX_STEP := 6.0
const REACTION := 12
const REPLAN := 4
const LOOKAHEAD := 96
const AIR := 3.0
const HOME_Y := 520.0
const COLUMNS := 17

## Off makes a hunter that chases guns and never gets out of the way.
var dodges := true
## Off holds its column unless something has to be dodged.
var hunts := true
var collects := false
## Height it likes to fly at.
var home_y := HOME_Y

var _seen := {}
var _want := Vector2(-1, 0)
var _goal := Vector2.ZERO
## [origin, velocity a tick, ticks until release, reach, tick a wreck stops it]
var _rounds: Array[Array] = []
## [center x, half width, first harmful tick, last harmful tick, muzzle y]
var _beams: Array[Array] = []


func drag(e: Encounter) -> Vector2:
	if _want.x < 0.0:
		_want = Vector2(e.ship.x, home_y)
		_goal = e.ship
	_want.y = home_y
	if e.boss != null and e.phase == Encounter.Phase.BOSS:
		_aim_at_boss(e)
	elif hunts:
		_want.x = _target_x(e)
	if collects:
		for cell in e.cells:
			if cell.position.y < e.ship.y + 10.0:
				_want.x = cell.position.x
	var area: Rect2 = e.stage.flight_area
	_want = _want.clamp(area.position, area.end)
	if not dodges:
		_goal = _want
	elif e.ticks % REPLAN == 0:
		_goal = _safest(e)
	return (_goal - e.ship).limit_length(MAX_STEP)


func _noticed(key: String, e: Encounter) -> bool:
	if not _seen.has(key):
		_seen[key] = e.ticks
	return e.ticks - int(_seen[key]) >= REACTION


func _target_x(e: Encounter) -> float:
	var best: Encounter.Enemy = null
	var best_score := -INF
	for enemy in e.enemies:
		if Encounter.is_solid(enemy) or enemy.position.y < 4.0 or enemy.position.y > e.ship.y - 60.0 \
				or not _noticed("enemy %d" % enemy.id, e):
			continue
		var score := -0.5 * absf(enemy.position.x - e.ship.x)
		if enemy.kind == &"warden":
			score += 450.0
		elif Encounter.is_armed(enemy):
			score += 400.0 if not e.is_shielded(enemy) else 100.0
		elif collects and enemy.kind == &"magpie":
			score += 500.0
		elif enemy.kind in [&"skiff", &"magpie"]:
			score += 300.0
		if score > best_score:
			best_score = score
			best = enemy
	if best == null:
		return _want.x
	return _body_at(best, e.stage, (e.ship.y - best.position.y) * 60.0 / e.stage.friendly_shot_speed).x


func _aim_at_boss(e: Encounter) -> void:
	var stage: LaunchRail = e.stage
	var flight := (e.ship.y - 110.0) * 60.0 / stage.friendly_shot_speed
	if e.boss is BossShear:
		var shear: BossShear = e.boss
		for stripe in e.stripes:
			if stripe.source == &"sweep" and _noticed("sweep %d" % stripe.start_tick, e):
				_want = Vector2(shear.slab.position.x, maxf(e.ship.y, shear.slab.position.y + 70.0))
				return
		if shear.step == BossShear.Step.JAMMED:
			_want.x = stage.shear_core_position.x
		elif shear.step == BossShear.Step.FEED:
			# Finish the block nearest the mouth. Swapping between two lifts neither.
			var nearest: Encounter.Enemy = null
			for block in shear.blocks:
				if block.loose and (nearest == null or block.body.position.y < nearest.position.y - 40.0):
					nearest = block.body
			if nearest != null:
				_want.x = nearest.position.x
		elif shear.arms_left() > 0:
			var best := INF
			for i in 2:
				var x := shear.arm_x[i]
				if shear.arm_health[i] <= 0:
					continue
				var cost := absf(x - e.ship.x)
				if shear.slab != null and absf(shear.slab.position.x - x) < shear.slab.size.x / 2.0:
					cost += 200.0
				if cost < best:
					best = cost
					_want.x = x
	else:
		var choir: BossChoirmaster = e.boss
		if choir.step in [BossChoirmaster.Step.CHARGE, BossChoirmaster.Step.COOL]:
			var now := choir.orbit
			choir.orbit = now + stage.transmitter_turn_deg * choir.haste(stage) * flight
			_want.x = choir.transmitter_position(choir.singer, stage).x
			choir.orbit = now
		elif choir.in_broadcast() or choir.step == BossChoirmaster.Step.BREAK:
			_want.x = 180.0


func _safest(e: Encounter) -> Vector2:
	_read_attacks(e)
	var area: Rect2 = e.stage.flight_area
	var rows: Array[float] = [_want.y, e.ship.y, 560.0, 470.0, 420.0, 360.0, 300.0, 245.0]
	for enemy in e.enemies:
		if enemy.kind == &"gate":
			rows.append(clampf(enemy.position.y - 44.0, area.position.y, area.end.y))
	var columns: Array[float] = [_want.x, e.ship.x]
	for i in COLUMNS:
		columns.append(lerpf(area.position.x, area.end.x, float(i) / (COLUMNS - 1)))
	for enemy in e.enemies:
		if enemy.kind == &"wreck":
			columns.append(clampf(enemy.position.x, area.position.x, area.end.x))
	var choices: Array[Array] = []
	for y in rows:
		for x in columns:
			var at := Vector2(x, y)
			choices.append([absf(x - _want.x) + 0.35 * at.distance_to(e.ship) + 0.9 * absf(y - _want.y), at])
	choices.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best := e.ship
	var best_hit := -1
	for choice in choices:
		var hit := _first_hit(e, choice[1])
		if hit < 0 and (collects or not _touches_cell(e, choice[1])):
			return choice[1]
		if hit < 0:
			hit = LOOKAHEAD
		if hit > best_hit:
			best_hit = hit
			best = choice[1]
	return best


func _touches_cell(e: Encounter, to: Vector2) -> bool:
	for cell in e.cells:
		for t in range(0, LOOKAHEAD, 4):
			var at := cell.position + Vector2(0.0, e.stage.cell_fall_speed * t / 60.0)
			if at.distance_to(e.ship.move_toward(to, MAX_STEP * t)) < e.stage.cell_collect_radius + 6.0:
				return true
	return false


func _read_attacks(e: Encounter) -> void:
	_rounds.clear()
	_beams.clear()
	var stage: LaunchRail = e.stage
	var reach := stage.enemy_shot_radius + stage.hit_radius + AIR
	for shot in e.enemy_shots:
		if not shot.passing:
			_add_round(e, shot.position, shot.velocity / 60.0, 0.0, shot.radius + stage.hit_radius + AIR)
	for enemy in e.enemies:
		var muzzles := e.enemy_muzzles(enemy)
		if enemy.flashing and _noticed("flash %d %d" % [enemy.id, enemy.flash_start_tick], e):
			var length := stage.echo_flash_ticks if enemy.kind == &"echo" else stage.sentry_flash_ticks
			for i in enemy.lock_directions.size():
				_add_round(e, muzzles[mini(i, muzzles.size() - 1)], enemy.lock_directions[i] * stage.sentry_shot_speed / 60.0,
					enemy.flash_start_tick + length - e.ticks, reach)
		if enemy.kind != &"turret":
			continue
		var lit := e.unfired_barrels(enemy)
		if lit.is_empty() or not _noticed("charge %d %d" % [enemy.id, enemy.charge_start_tick], e):
			continue
		var siege := enemy.variant == &"siege_tower"
		var speed := stage.siege_shot_speed if siege else stage.rail_turret_shot_speed
		var radius := stage.heavy_shell_radius if siege else stage.enemy_shot_radius
		var due := enemy.charge_start_tick + enemy.charge_total if enemy.charging else enemy.burst_tick
		for i in lit.size():
			var wait: float = due - e.ticks + i * stage.rail_turret_burst_gap_ticks
			_add_round(e, muzzles[lit[i]] + Vector2(0.0, wait * stage.rail_speed / 60.0),
				enemy.lock_directions[lit[i]] * speed / 60.0, wait, radius + stage.hit_radius + AIR)
	for stripe in e.stripes:
		if stripe.harmful and stripe.source != &"sweep" and _noticed("beam %d" % stripe.start_tick, e):
			var from := stripe.start_tick + e.stripe_warning(stripe) - e.ticks
			_beams.append([stripe.center_x, stripe.width / 2.0, from, stripe.start_tick + e.stripe_life(stripe) - e.ticks, stripe.top])
	if e.boss is BossShear and e.boss.pair_lit and _noticed("pair %d" % e.boss.pair_tick, e):
		for i in 2:
			_add_round(e, stage.hopper_muzzles[i], e.boss.pair_directions[i] * stage.sentry_shot_speed / 60.0,
				e.boss.pair_tick + stage.sentry_flash_ticks - e.ticks, reach)
	if e.boss is BossChoirmaster and e.boss.step == BossChoirmaster.Step.CHARGE \
			and _noticed("song %d" % e.boss.step_start, e):
		# The singer keeps circling, so its rounds leave from where it will be.
		var choir: BossChoirmaster = e.boss
		var wait := choir.step_end - e.ticks
		var now := choir.orbit
		choir.orbit = now + stage.transmitter_turn_deg * choir.haste(stage) * wait
		var muzzle := choir.transmitter_muzzle(choir.singer, stage)
		choir.orbit = now
		for direction in choir.song(muzzle, stage):
			_add_round(e, muzzle, direction * stage.transmitter_shot_speed / 60.0, wait, reach + 2.0)


func _add_round(e: Encounter, origin: Vector2, velocity: Vector2, wait: float, reach: float) -> void:
	if velocity.y <= 0.01:
		return
	var stops := INF
	for wreck in e.enemies:
		if wreck.kind != &"wreck":
			continue
		var drift := wreck.position - wreck.prev_position
		var t := wait
		while t < wait + LOOKAHEAD and t < stops:
			var at := origin + velocity * (t - wait) - (wreck.position + drift * t)
			if absf(at.x) < wreck.size.x / 2.0 and absf(at.y) < wreck.size.y / 2.0:
				stops = t
			t += 3.0
	_rounds.append([origin, velocity, wait, reach, stops])


## Ticks until a walk to `to` is hit, or -1 if it stays clean.
func _first_hit(e: Encounter, to: Vector2) -> int:
	var stage: LaunchRail = e.stage
	var first := LOOKAHEAD + 1
	var low := minf(e.ship.y, to.y) - stage.nose_offset
	var high := maxf(e.ship.y, to.y)
	for data in _rounds:
		var origin: Vector2 = data[0]
		var velocity: Vector2 = data[1]
		var wait: float = data[2]
		var reach: float = data[3]
		var t := maxf(wait + (low - reach - origin.y) / velocity.y, maxf(wait, 0.0))
		var last := minf(minf(wait + (high + reach - origin.y) / velocity.y, data[4]), first)
		while t <= last:
			var at := origin + velocity * (t - wait)
			var hull := e.ship.move_toward(to, MAX_STEP * t)
			if absf(at.x - hull.x) < reach and at.distance_squared_to(Vector2(hull.x, clampf(at.y, hull.y - stage.nose_offset, hull.y))) < reach * reach:
				first = mini(first, int(t))
				break
			t += 2.0
	for beam in _beams:
		var t := maxf(beam[2], 0.0)
		while t <= minf(beam[3], first):
			var hull := e.ship.move_toward(to, MAX_STEP * t)
			var room: float = stage.hit_radius + AIR
			if absf(hull.x - beam[0]) < beam[1] + room and not _shaded(e, hull, beam, t):
				first = mini(first, int(t))
				break
			t += 1.0
	for enemy in e.enemies:
		if enemy.motion == &"hover" and enemy.position.y < 180.0 or enemy.harmless:
			continue
		var half := enemy.size * 0.5 + Vector2.ONE * (stage.hit_radius + AIR + 1.0)
		var gate := enemy.kind == &"gate"
		var opens := 0
		var shuts := 0
		if gate:
			# Dark now can be lit next tick, so it is only trusted for one warning.
			opens = maxi(stage.gate_warning_ticks - 4, 0)
			shuts = LOOKAHEAD
			if enemy.charging and _noticed("gate %d %d" % [enemy.id, enemy.charge_start_tick], e):
				opens = maxi(enemy.charge_start_tick + stage.gate_warning_ticks - e.ticks - 1, 0)
		for t in range(0, first, 3):
			var body := _body_at(enemy, stage, t)
			var hull := e.ship.move_toward(to, MAX_STEP * t)
			var dy := clampf(body.y, hull.y - stage.nose_offset, hull.y) - body.y
			if absf(hull.x - body.x) < half.x and absf(dy) < half.y:
				first = mini(first, t)
				break
			if gate and t >= opens and t <= shuts and hull.x > enemy.span.x - stage.hit_radius - AIR \
					and hull.x < enemy.span.y + stage.hit_radius + AIR \
					and absf(dy) < stage.gate_arc_half + stage.hit_radius + AIR + 1.0:
				first = mini(first, t)
				break
	return first if first <= LOOKAHEAD else -1


## In the shade of a wreck that will hang between the muzzle and the hull.
func _shaded(e: Encounter, hull: Vector2, beam: Array, t: float) -> bool:
	var room: float = e.stage.hit_radius + AIR
	var left := maxf(hull.x - room, beam[0] - beam[1])
	var right := minf(hull.x + room, beam[0] + beam[1])
	for wreck in e.enemies:
		if wreck.kind != &"wreck":
			continue
		var at := wreck.position + (wreck.position - wreck.prev_position) * t
		if at.y - wreck.size.y / 2.0 > beam[4] and at.y < hull.y - 20.0 \
				and at.x - wreck.size.x / 2.0 <= left and at.x + wreck.size.x / 2.0 >= right:
			return true
	return false


## Where a body will be, from the motion it is visibly in.
func _body_at(enemy: Encounter.Enemy, stage: LaunchRail, t: float) -> Vector2:
	if enemy.motion == &"drop" and enemy.variant == &"weaver":
		var m := enemy.move_ticks + t
		return Vector2(enemy.move_start.x + stage.weaver_amplitude * sin(TAU * m / stage.weaver_period_ticks),
			m * stage.scout_drop_speed / 60.0)
	return enemy.position + (enemy.position - enemy.prev_position) * t
