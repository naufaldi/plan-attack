class_name Encounter
extends RefCounted
## All rules and run state. Never touches nodes, input or wall-clock time.

const ARENA := Vector2(360, 640)

var ticks: int = 0


func step(_drag: Vector2) -> void:
	ticks += 1
