class_name LaunchRail
extends Resource
## Tuning values and the spawn list for Stage 1. Holds no run state.
## T9 in docs/trd.md owns every default here.

@export var start := Vector2(180, 520)
@export var flight_area := Rect2(28, 220, 304, 350)
@export var hit_radius := 8.0
@export var immunity_ticks := 60
@export var fire_interval := 12
@export var friendly_shot_speed := 600.0

@export var diagonal_angle_deg := 16.0
@export var diagonal_offset := 20.0
@export var diagonal_damage := 1

@export var cell_fall_speed := 150.0
@export var cell_collect_radius := 26.0
@export var cell_collect_delay := 30

@export var enemy_shot_radius := 5.0
@export var scout_health := 3
@export var scout_size := Vector2(28, 28)
@export var sentry_health := 10
@export var sentry_size := Vector2(36, 36)
@export var skiff_health := 8
@export var skiff_size := Vector2(48, 48)
@export var battery_health := 16
@export var battery_size := Vector2(40, 40)

@export var sentry_flash_ticks := 36
@export var sentry_shot_speed := 240.0
@export var scout_drop_speed := 160.0
@export var scout_cross_speed := 80.0
@export var scout_descend_speed := 160.0
@export var cross_x_min := 20.0
@export var cross_x_max := 340.0
@export var skiff_cross_speed := 40.0
@export var skiff_down_speed := 85.0
@export var hover_ticks := 60

@export var lane_centers := PackedFloat32Array([60.0, 120.0, 180.0, 240.0, 300.0])
@export var lane_width := 60.0
@export var stripe_warning_ticks := 60
@export var stripe_strike_ticks := 15
@export var stripe_rest_ticks := 120

@export var calm_tick := 6600
@export var clamps_tick := 7200

## Entries are dictionaries: tick, kind, move, x, y, and per-kind keys
## (flashes / warnings / strike_side / leave_tick).
@export var spawns: Array[Dictionary] = []


func _init() -> void:
	if spawns.is_empty():
		spawns = practice_spawns()


## Temporary target field for step 3; the real nine waves replace it in 4a/4b.
static func practice_spawns() -> Array[Dictionary]:
	return [
		{"tick": 0, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 0, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 30, "kind": &"sentry", "move": &"hover", "x": 230.0, "y": 150.0, "leave_tick": 2400, "flashes": PackedInt32Array([480, 660, 840, 1020, 1200, 1380, 1560, 1740, 1920, 2100, 2280])},
		{"tick": 120, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 180, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 180.0},
		{"tick": 240, "kind": &"scout", "move": &"drop", "x": 95.0, "y": 0.0},
		{"tick": 300, "kind": &"scout", "move": &"drop", "x": 265.0, "y": 0.0},
		{"tick": 360, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 480, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 540, "kind": &"scout", "move": &"drop", "x": 120.0, "y": 0.0},
		{"tick": 600, "kind": &"skiff", "move": &"skiff_down", "x": 260.0, "y": -24.0},
		{"tick": 660, "kind": &"scout", "move": &"drop", "x": 200.0, "y": 0.0},
		{"tick": 780, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 840, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 960, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 1080, "kind": &"scout", "move": &"drop", "x": 110.0, "y": 0.0},
		{"tick": 1200, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 1260, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 1320, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
	]
