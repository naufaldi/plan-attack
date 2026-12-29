extends RefCounted
## Steer toward the shade as seen 0.2 seconds ago. Return to the
## firing line when the path clears. A collector follows visible skiffs.
var collect := false
var firing_x := 180.0
var _memory := PackedFloat32Array()
var _cursor := 0


func _init() -> void:
	_memory.resize(12)
	_memory.fill(180.0)


func drag(e: Encounter) -> Vector2:
	var target := firing_x
	if e.rules.charging or e.rules.live:
		target = e.rules.shade_x
	elif collect:
		for body in e.enemies:
			if body.kind == &"skiff" and body.position.y > 0:
				target = body.position.x
		for cell in e.cells:
			target = cell.position.x
	var seen := _memory[_cursor]
	_memory[_cursor] = target
	_cursor = (_cursor + 1) % _memory.size()
	if e.ticks < _memory.size():
		return Vector2.ZERO
	return (Vector2(seen, 320.0) - e.ship).limit_length(6.0)
