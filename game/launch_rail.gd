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
		spawns = opening_spawns()


## W1 to W3 and W4's first two scout pairs, in ticks (60 a second). The rest of
## the nine waves is added in step 4b.
static func opening_spawns() -> Array[Dictionary]:
	return [
		# W1 Crossing (0:00)
		{"tick": 0, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 0, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 150, "kind": &"sentry", "move": &"hover", "x": 230.0, "y": 150.0, "leave_tick": 510, "flashes": PackedInt32Array([300])},
		{"tick": 210, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 300, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		# W2 Bait (0:09)
		{"tick": 570, "kind": &"sentry", "move": &"hover", "x": 130.0, "y": 150.0, "leave_tick": 930, "flashes": PackedInt32Array([720])},
		{"tick": 750, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 798, "kind": &"scout", "move": &"drop", "x": 110.0, "y": 0.0},
		{"tick": 846, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		# W3 First skiff (0:20)
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		# W4 Flanks, first pair: 0:30 and 0:33
		{"tick": 1800, "kind": &"scout", "move": &"drop", "x": 95.0, "y": 0.0},
		{"tick": 1800, "kind": &"scout", "move": &"drop", "x": 265.0, "y": 0.0},
		{"tick": 1980, "kind": &"scout", "move": &"drop", "x": 95.0, "y": 0.0},
		{"tick": 1980, "kind": &"scout", "move": &"drop", "x": 265.0, "y": 0.0},
	]


static func practice_spawns() -> Array[Dictionary]:
	return opening_spawns()
