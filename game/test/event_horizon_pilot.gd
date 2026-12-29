extends RefCounted
## Decide from visible bodies and shots. A FIFO delays every decision,
## including the first reaction to a newly exposed part, by 0.2 seconds.

const REACTION := 12
const HEIGHT := 494.0

var collects := false
var starboard_first := false
var _orders: Array[Vector2] = []


func drag(e: Encounter) -> Vector2:
	var aim := 180.0
	if e.boss != null:
		var parts := e.boss.targets(e)
		if not parts.is_empty():
			aim = parts.back().pos.x if starboard_first else parts.front().pos.x
	else:
		for gun in e.enemies:
			if gun.kind == &"sentry" and gun.position.y >= 60:
				aim = gun.position.x
	if collects:
		for body in e.enemies:
			if body.kind == &"skiff":
				aim = body.position.x
		for cell in e.cells:
			aim = cell.position.x
	# Estimate crossings at our altitude, revising as shots curve.
	var avoid := PackedVector2Array()
	for shot in e.enemy_shots:
		var eta := (HEIGHT - shot.position.y) * 60.0 / shot.velocity.y
		if eta >= -2 and eta < 46:
			avoid.append(Vector2(shot.position.x + shot.velocity.x * eta / 60.0, 45))
	for body in e.enemies:
		if body.position.y > HEIGHT - 154 and body.position.y < HEIGHT + 38:
			if body.kind == &"skiff" and collects:
				continue
			var dx := body.position.x - body.prev_position.x
			avoid.append(Vector2(body.position.x + dx * 14.0, 64))
	if not collects:
		for skiff in e.enemies:
			if skiff.kind == &"skiff":
				avoid.append(Vector2(skiff.position.x, 58))
		for cell in e.cells:
			avoid.append(Vector2(cell.position.x, 46))
	var best := INF
	var goal := aim
	for x in range(30, 331, 6):
		if avoid.is_empty():
			break
		var cost := absf(x - aim) + 0.35 * absf(x - e.ship.x)
		for zone in avoid:
			cost += 12.0 * maxf(0.0, zone.y - absf(x - zone.x))
		if cost < best:
			best = cost
			goal = x
	_orders.append(Vector2(goal, HEIGHT))
	if _orders.size() <= REACTION:
		return Vector2.ZERO
	var order: Vector2 = _orders.pop_front()
	return (order - e.ship).limit_length(6.0)
