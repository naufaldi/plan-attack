class_name LaunchRail
extends Resource
## Tuning values for the stage. Holds no run state. TRD T9 lists the player values.
## The target and its shots are practice values until the waves replace them.

@export var start := Vector2(180, 520)
@export var flight_area := Rect2(28, 220, 304, 350)
@export var hit_radius := 8.0
@export var fire_interval := 12
@export var friendly_shot_speed := 600.0

@export var target_position := Vector2(180, 150)
@export var target_size := Vector2(36, 36)
@export var target_health := 300
## Ticks when the target fires at the ship.
@export var enemy_shot_ticks := PackedInt32Array(range(120, 3720, 240))
@export var enemy_shot_speed := 130.0
@export var enemy_shot_radius := 5.0
