extends ChapterRules

const RADIUS := 128.0
const ACCELERATION := 255.0
const STEER := 0.26
const NEEDLE_SIZE := Vector2(26, 32)

var wells := PackedVector2Array()
var polarity := 1


func configure_enemy(e: Encounter, enemy: Encounter.Enemy, _entry: Dictionary) -> void:
	if enemy.kind == &"needle":
		enemy.size = NEEDLE_SIZE
		enemy.health = e.stage.needle_health


func plan(e: Encounter) -> void:
	# One stationary field to learn the pull. Then a pair, then crossing tides.
	# Keep a clear lane along each skiff's descent.
	match e.phase:
		Encounter.Phase.APPROACH:
			if e.ticks < 1200:
				if wells.is_empty():
					wells.append(Vector2(142, 438))
			elif e.ticks < 3900:
				wells.resize(2)
				wells[0] = Vector2(102, 348)
				wells[1] = Vector2(148 + 100 * smoothstep(1590, 1770, e.ticks), 494)
			else:
				wells.resize(2)
				var drift := 64.0 * sin((e.ticks - 3900) * TAU / 660.0)
				wells[0] = Vector2(180 + drift, 302)
				wells[1] = Vector2(180 - drift, 484)
		Encounter.Phase.BOSS:
			polarity = e.boss.polarity
			if wells.is_empty():
				wells.append(Vector2(128, 348))
				wells.append(Vector2(232, 348))


func field(at: Vector2) -> Vector2:
	var force := Vector2.ZERO
	for center in wells:
		var delta := center - at
		var distance := delta.length()
		if distance < RADIUS:
			# A soft center keeps the vector continuous even at zero separation.
			force += delta / maxf(18.0, distance) * (1.0 - distance / RADIUS)
	return force.limit_length() * polarity


func ship_delta(e: Encounter, drag: Vector2) -> Vector2:
	return drag + field(e.ship) * (STEER * minf(drag.length(), e.speed_limit()))


func move_shot(_e: Encounter, shot: Encounter.Projectile, _friendly: bool) -> void:
	# Bend without changing muzzle speed. The forward cone guarantees every
	# shot leaves the arena, even under many consecutive reversals.
	var kick := field(shot.position) * (ACCELERATION / Encounter.TICKS_PER_SECOND)
	var speed := shot.velocity.length()
	if kick == Vector2.ZERO or speed == 0.0:
		return
	var direction := shot.velocity / speed
	var turn := clampf(direction.cross(kick) / speed, -0.08, 0.08)
	var next := direction.rotated(turn)
	if absf(next.y) >= 0.4 and next.y * direction.y > 0.0:
		shot.velocity = next * speed


func move(e: Encounter) -> void:
	for body in e.enemies:
		if body.kind == &"needle":
			var age := e.ticks - body.entry_tick
			var side := 1 if body.move_start.x < 180 else -1
			body.position = body.move_start + Vector2(side * 38 * sin(age * TAU / 180.0), age * 3)


func clear(_e: Encounter) -> void:
	wells.clear()
	polarity = 1
