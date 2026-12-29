extends ChapterRules
## A wake settles at the top of the field. Its lock is sampled exactly once,
## when the hull appears. The lit nose, dart and dive share that bearing.

const REVEAL := 64
const PERCH := 120.0


func configure_enemy(e: Encounter, body: Encounter.Enemy, _entry: Dictionary) -> void:
	match body.kind:
		&"needle":
			body.health = e.stage.needle_health
			body.size = Vector2(32, 36)
		&"corsair":
			body.health = e.stage.corsair_health
			body.size = Vector2(44, 36)


func can_hit_enemy(_e: Encounter, body: Encounter.Enemy) -> bool:
	return body.motion != &"chapter" or body.move_ticks >= REVEAL


func can_contact(e: Encounter, body: Encounter.Enemy) -> bool:
	return body.motion != &"chapter" or body.move_ticks >= REVEAL + e.stage.reveal_ticks


func move(e: Encounter) -> void:
	for body in e.enemies:
		if body.motion != &"chapter":
			continue
		var age := body.move_ticks
		var launch: int = REVEAL + e.stage.reveal_ticks
		if age <= REVEAL:
			body.position.y = PERCH * smoothstep(0.0, REVEAL, age)
		if age == REVEAL:
			body.lock_target = e.ship
			body.lock_direction = body.position.direction_to(e.ship)
			body.flashing = true
			body.flash_start_tick = e.ticks
		elif age == launch:
			body.flashing = false
			if body.kind == &"corsair":
				dart(e, nose(body), body.lock_direction, body.kind)
		elif age > launch:
			body.position += body.lock_direction * e.stage.rush_speed / 60.0
			if not Rect2(Vector2.ZERO, Encounter.ARENA).grow(26).has_point(body.position):
				body.leave_tick = e.ticks


static func nose(body: Encounter.Enemy) -> Vector2:
	return body.position + body.lock_direction * 20


static func dart(e: Encounter, at: Vector2, direction: Vector2, source: StringName) -> void:
	var shot := Encounter.EnemyShot.new()
	shot.position = at
	shot.prev_position = at
	shot.kind = source
	shot.velocity = direction * e.stage.dart_speed
	e.enemy_shots.append(shot)
