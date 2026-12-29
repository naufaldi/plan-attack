extends RefCounted
## A thumb with human limits, for proving that a dodge exists.
## It moves at most MAX_STEP a tick at a fixed height, and only through the drag
## it returns. It notices a new gun, light or beam REACTION ticks late. It reads
## what the screen shows (bodies, live shots, lit muzzles and their locked aim)
## and never the schedule: no flashes, warnings, rail_xs, spawns or later ticks.

const Pilot := preload("res://test/pilot.gd")

const MAX_STEP := 6.0
const REACTION := 12
const REPLAN := 4
const LOOKAHEAD := 100
const COLUMNS := 26
## Spare units kept around every hazard.
const AIR := 3.0

## Off makes a hunter that chases guns and never gets out of the way.
var dodges := true
## Off holds the column it is in unless something has to be dodged.
var hunts := true
## On catches cells. Off keeps clear of them, so the run stays at rank 1.
var collects := false

var _seen := {}
var _want := -1.0
var _goal := 0.0
## Rounds as [origin, velocity per tick, ticks until release, reach].
var _rounds: Array[Array] = []
## Beams as [center x, reach, first harmful tick, last harmful tick], from now.
var _beams: Array[Array] = []


func drag(encounter: Encounter) -> Vector2:
	if _want < 0.0:
		_want = encounter.ship.x
		_goal = _want
	if hunts:
		_want = _target_x(encounter)
	if collects:
		for cell in encounter.cells:
			if cell.position.y < encounter.ship.y + 10.0:
				_want = cell.position.x
	var area: Rect2 = encounter.stage.flight_area
	_want = clampf(_want, area.position.x, area.end.x)
	if not dodges:
		_goal = _want
	elif encounter.ticks % REPLAN == 0:
		_goal = _safest_x(encounter)
	return _toward(encounter, _goal)


## Boss control under the same limits. It leaves a lit jaw early enough to
## walk out of the beam, then follows the ordinary boss pilot.
func boss_drag(encounter: Encounter, side: int) -> Vector2:
	if encounter.phase == Encounter.Phase.CLAMPS:
		var stage: LaunchRail = encounter.stage
		var home: float = stage.clamp_positions[side].x
		for stripe in encounter.stripes:
			if not stripe.harmful or stripe.owner_id != side:
				continue
			var age: int = encounter.ticks - stripe.start_tick
			var walk: int = ceili((stripe.width / 2.0 + stage.hit_radius + AIR) / MAX_STEP)
			if age >= maxi(REACTION, stage.stripe_warning_ticks - walk - 2) \
					and age < stage.stripe_warning_ticks + stage.stripe_strike_ticks - 1:
				return _toward(encounter, Pilot.clamp_safe_x(stage, side))
		return _toward(encounter, home)
	return _toward(encounter, encounter.ship.x + Pilot.boss_drag(encounter, side, false, encounter.ship.y).x)


func _toward(encounter: Encounter, x: float) -> Vector2:
	return Vector2(clampf(x - encounter.ship.x, -MAX_STEP, MAX_STEP), 0.0)


func _noticed(key: String, encounter: Encounter) -> bool:
	if not _seen.has(key):
		_seen[key] = encounter.ticks
	return encounter.ticks - int(_seen[key]) >= REACTION


## Nearest gun, then a skiff, then a scout or rock, led by the shot's flight.
func _target_x(encounter: Encounter) -> float:
	var best: Encounter.Enemy = null
	var best_score := -INF
	for enemy in encounter.enemies:
		if enemy.position.y < 4.0 or enemy.position.y > encounter.ship.y - 60.0 \
				or not _noticed("enemy %d" % enemy.id, encounter):
			continue
		var score := -0.5 * absf(enemy.position.x - encounter.ship.x)
		if enemy.kind in [&"sentry", &"battery", &"turret"]:
			score += 400.0
		elif enemy.kind == &"skiff":
			score += 300.0
		if score > best_score:
			best_score = score
			best = enemy
	if best == null:
		return _want
	var flight: float = (encounter.ship.y - best.position.y) * 60.0 / encounter.stage.friendly_shot_speed
	return _body_at(best, encounter.stage, flight).x


func _safest_x(encounter: Encounter) -> float:
	_read_attacks(encounter)
	var area: Rect2 = encounter.stage.flight_area
	var choices: Array[float] = [_want, encounter.ship.x]
	for i in COLUMNS:
		choices.append(lerpf(area.position.x, area.end.x, float(i) / float(COLUMNS - 1)))
	var best: float = encounter.ship.x
	var best_cost := INF
	for x in choices:
		var cost := absf(x - _want) + 0.35 * absf(x - encounter.ship.x)
		if cost >= best_cost:
			continue
		var hit := _first_hit(encounter, x)
		if hit >= 0:
			# With no clean column, prefer the one that is hit last.
			cost += 5000.0 - 40.0 * hit
		elif not collects and _touches_cell(encounter, x):
			cost += 900.0
		if cost < best_cost:
			best_cost = cost
			best = x
	return best


func _read_attacks(encounter: Encounter) -> void:
	_rounds.clear()
	_beams.clear()
	var stage: LaunchRail = encounter.stage
	for shot in encounter.enemy_shots:
		if not shot.passing:
			_rounds.append([shot.position, shot.velocity / 60.0, 0.0, shot.radius + stage.hit_radius + AIR])
	for enemy in encounter.enemies:
		var muzzles: PackedVector2Array = encounter.enemy_muzzles(enemy)
		if enemy.flashing and _noticed("flash %d %d" % [enemy.id, enemy.flash_start_tick], encounter):
			var left: int = enemy.flash_start_tick + stage.sentry_flash_ticks - encounter.ticks
			for i in enemy.lock_directions.size():
				_rounds.append([muzzles[i], enemy.lock_directions[i] * stage.sentry_shot_speed / 60.0,
					float(left), stage.enemy_shot_radius + stage.hit_radius + AIR])
		if enemy.kind != &"turret":
			continue
		var lit: PackedInt32Array = encounter.unfired_barrels(enemy)
		if lit.is_empty() or not _noticed("charge %d %d" % [enemy.id, enemy.charge_start_tick], encounter):
			continue
		var siege: bool = enemy.variant == &"siege_tower"
		var speed: float = stage.siege_shot_speed if siege else stage.rail_turret_shot_speed
		var radius: float = stage.heavy_shell_radius if siege else stage.enemy_shot_radius
		var due: int = enemy.charge_start_tick + enemy.charge_total if enemy.charging else enemy.burst_tick
		for i in lit.size():
			var wait: float = due - encounter.ticks + i * stage.rail_turret_burst_gap_ticks
			_rounds.append([muzzles[lit[i]] + Vector2(0.0, wait * stage.rail_speed / 60.0),
				enemy.lock_directions[lit[i]] * speed / 60.0, wait, radius + stage.hit_radius + AIR])
	for stripe in encounter.stripes:
		if stripe.harmful and _noticed("beam %d" % stripe.start_tick, encounter):
			var from: int = stripe.start_tick + stage.stripe_warning_ticks - encounter.ticks
			_beams.append([stripe.center_x, stripe.width / 2.0 + stage.hit_radius + AIR,
				from, from + stage.stripe_strike_ticks])


## Ticks until a walk to x is hit, or -1 if it stays clean.
func _first_hit(encounter: Encounter, x: float) -> int:
	var stage: LaunchRail = encounter.stage
	var from: Vector2 = encounter.ship
	for round_data in _rounds:
		var origin: Vector2 = round_data[0]
		var velocity: Vector2 = round_data[1]
		var wait: float = round_data[2]
		var reach: float = round_data[3]
		if velocity.y <= 0.01:
			continue
		var t: float = maxf(wait + (from.y - stage.nose_offset - reach - origin.y) / velocity.y, 0.0)
		var last: float = wait + (from.y + reach - origin.y) / velocity.y
		while t <= last:
			var at: Vector2 = origin + velocity * (t - wait)
			var hull := Vector2(move_toward(from.x, x, MAX_STEP * t), clampf(at.y, from.y - stage.nose_offset, from.y))
			if at.distance_squared_to(hull) < reach * reach:
				return int(t)
			t += 2.0
	for beam in _beams:
		var t: float = maxf(beam[2], 0.0)
		while t <= beam[3]:
			if absf(move_toward(from.x, x, MAX_STEP * t) - beam[0]) < beam[1]:
				return int(t)
			t += 1.0
	for enemy in encounter.enemies:
		if enemy.motion == &"hover":
			continue
		var half: Vector2 = enemy.size * 0.5
		var t := 0
		while t <= LOOKAHEAD:
			var body := _body_at(enemy, stage, t)
			if body.y + half.y > from.y - stage.nose_offset - stage.hit_radius - 5.0 \
					and body.y - half.y < from.y + stage.hit_radius + 5.0 \
					and absf(move_toward(from.x, x, MAX_STEP * t) - body.x) < half.x + stage.hit_radius + AIR + 1.0:
				return t
			t += REPLAN
	return -1


func _touches_cell(encounter: Encounter, x: float) -> bool:
	var stage: LaunchRail = encounter.stage
	for cell in encounter.cells:
		var t := 0
		while t <= LOOKAHEAD:
			var at: Vector2 = cell.position + Vector2(0.0, stage.cell_fall_speed * t / 60.0)
			var ship := Vector2(move_toward(encounter.ship.x, x, MAX_STEP * t), encounter.ship.y)
			if at.distance_to(ship) < stage.cell_collect_radius + 6.0:
				return true
			t += 3
	return false


## Where a body will be, from the motion it is visibly in.
func _body_at(enemy: Encounter.Enemy, stage: LaunchRail, t: float) -> Vector2:
	match enemy.motion:
		&"flank":
			return Encounter.flank_at(enemy.move_start.x, enemy.move_ticks + t)
		&"drop":
			var m: float = enemy.move_ticks + t
			var speed: float = stage.bulwark_speed if enemy.variant == &"bulwark" else stage.scout_drop_speed
			return Vector2(Pilot._drop_x_at(enemy, stage, m), m * speed / 60.0)
		&"cross_left":
			return enemy.position + Vector2(stage.scout_cross_speed, stage.scout_descend_speed) * t / 60.0
		&"cross_right":
			return enemy.position + Vector2(-stage.scout_cross_speed, stage.scout_descend_speed) * t / 60.0
		&"skiff_cross":
			return enemy.position + Vector2(stage.skiff_cross_speed, 0.0) * t / 60.0
		&"skiff_down":
			return enemy.position + Vector2(0.0, stage.skiff_down_speed) * t / 60.0
		&"rail_anchor":
			return enemy.position + Vector2(0.0, stage.rail_speed) * t / 60.0
		&"drift":
			return enemy.position + enemy.drift * t / 60.0
	return enemy.position
