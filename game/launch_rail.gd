class_name LaunchRail
extends Resource
## Tuning values and the spawn list for Stage 1. Holds no run state.
## T9 in docs/trd.md owns every default here.

## Body contact, beams and regular rounds all cost one hull point.
const STANDARD_DAMAGE := 1

@export var start := Vector2(180, 520)
@export var flight_area := Rect2(28, 220, 304, 350)
@export var hit_radius := 15.0
## Shared solid hull: the core circle at ship, joined to the same radius
## this far above it for the central nose. Outer tips and exhaust stay safe.
@export var nose_offset := 14.0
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
@export var twin_sentry_health := 14
@export var sentry_size := Vector2(36, 36)
@export var skiff_health := 8
@export var skiff_size := Vector2(48, 48)
@export var battery_health := 22
@export var battery_size := Vector2(40, 40)

## Gun positions, mounted weapons and debris (TRD T9/T21).
@export var battery_beam_width := 40.0
@export var clamp_beam_width := 48.0
@export var sentry_muzzle_offset := Vector2(0.0, 22.0)
@export var twin_muzzle_offsets := PackedVector2Array([Vector2(-12.0, 21.0), Vector2(12.0, 21.0)])
@export var rail_speed := 40.0
@export var turret_aim_snap_deg := 5.0
@export var rail_turret_health := 18
@export var rail_turret_size := Vector2(38.0, 38.0)
@export var rail_turret_charge_ticks := 42
@export var rail_turret_shot_speed := 210.0
@export var rail_turret_spread_deg := 15.0
## Ticks between the rounds of one sweep.
@export var rail_turret_burst_gap_ticks := 10
@export var rail_turret_aim_limit_deg := 60.0
@export var rail_turret_barrel_offsets := PackedVector2Array([Vector2(-10.0, 16.0), Vector2(0.0, 18.0), Vector2(10.0, 16.0)])
@export var siege_health := 32
@export var siege_size := Vector2(48.0, 48.0)
@export var siege_charge_ticks := 78
@export var siege_shot_speed := 180.0
@export var siege_aim_limit_deg := 25.0
@export var heavy_shell_radius := 9.0
@export var heavy_shell_damage := 2
@export var siege_barrel_offsets := PackedVector2Array([Vector2(0.0, 22.0)])
@export var small_asteroid_health := 3
@export var small_asteroid_size := Vector2(24.0, 24.0)
@export var large_asteroid_health := 10
@export var large_asteroid_size := Vector2(48.0, 44.0)
@export var asteroid_split_dx := 14.0
@export var asteroid_split_dvx := 38.0
@export var asteroid_split_dvy_add := 45.0
@export var asteroid_split_min_vy := 110.0
@export var asteroid_split_x_min := 20.0
@export var asteroid_split_x_max := 340.0

## Subtype tuning (T21).
@export var weaver_amplitude := 40.0
@export var weaver_period_ticks := 90
@export var bulwark_health := 12
@export var bulwark_size := Vector2(48, 40)
@export var bulwark_speed := 60.0
@export var twin_spread_deg := 14.0
@export var twin_aim_limit_deg := 70.0
@export var carriage_speed := 60.0
@export var escort_pause_y := 220.0
@export var escort_pause_ticks := 60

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

@export var stripe_warning_ticks := 60
@export var stripe_strike_ticks := 15
@export var stripe_rest_ticks := 120

@export var calm_tick := 6600
@export var clamps_tick := 7200
@export var calm_clamps_close_offset := 180
@export var calm_preview_offsets := PackedInt32Array([300, 420])
@export var clamp_positions: Array[Vector2] = [Vector2(90, 100), Vector2(270, 100)]
@export var clamp_size := Vector2(64, 80)
@export var clamp_health := 160
@export var clamp_rest_ticks := 120
@export var tilt_ticks := 60

@export var drive_health := 90
@export var drive_position := Vector2(180, 110)
@export var drive_size := Vector2(72, 56)
@export var drive_warning_ticks := 30
@export var drive_parting_ticks := 24
@export var drive_open_ticks := 120
@export var drive_wall_start_y := 150.0
@export var drive_wall_speed := 150.0
@export var drive_gap_width := 80.0
@export var drive_gap_centers := PackedFloat32Array([180.0, 125.0, 235.0, 290.0, 180.0, 70.0])
@export var wall_shot_spacing := 20.0
@export var wall_first_x := 10.0
@export var wall_last_x := 350.0

## Route sectors (T20). Boundary ticks, names and display labels.
@export var sector_ticks := PackedInt32Array([0, 1200, 3900, 6600])
@export var sector_names := PackedStringArray(["BERTH YARD", "CAPACITOR SPINE", "LOCKDOWN GATE", "CLAMP HEAD"])
@export var sector_labels := PackedStringArray(["0:00", "0:20", "1:05", "1:50"])

## Entries are dictionaries: tick, kind, move, x, y, and per-kind keys
## (variant, flashes / warnings / rail_xs / vx / vy / leave_tick).
@export var spawns: Array[Dictionary] = []


func _init() -> void:
	if spawns.is_empty():
		spawns = stage_spawns()


## The nine waves of T9 in ticks (60 a second). 46 scheduled entries.
static func stage_spawns() -> Array[Dictionary]:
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
		# W4 Flanks (0:30, 0:33 unchanged; rail turret 0:35, sweeps 0:36.5, 0:39, 0:41.25; twin-arc 0:41; weave pair 0:41.5; asteroids 0:45.5)
		{"tick": 1800, "kind": &"scout", "move": &"drop", "x": 95.0, "y": 0.0},
		{"tick": 1800, "kind": &"scout", "move": &"drop", "x": 265.0, "y": 0.0},
		{"tick": 1980, "kind": &"scout", "move": &"drop", "x": 95.0, "y": 0.0},
		{"tick": 1980, "kind": &"scout", "move": &"drop", "x": 265.0, "y": 0.0},
		{"tick": 2100, "kind": &"turret", "move": &"rail_anchor", "x": 292.0, "y": -19.0, "warnings": PackedInt32Array([2190, 2340, 2475])},
		{"tick": 2460, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 2830, "flashes": PackedInt32Array([2555, 2665, 2775])},
		{"tick": 2490, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 95.0, "y": 0.0},
		{"tick": 2490, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 265.0, "y": 0.0},
		{"tick": 2730, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 265.0, "y": -12.0, "vx": -26.0, "vy": 125.0},
		{"tick": 2730, "kind": &"asteroid", "variant": &"large", "move": &"drift", "x": 105.0, "y": -22.0, "vx": 14.0, "vy": 72.0},
		# W5 Battery (0:52; center battery behind a bulwark; warnings 0:54.4, 0:56.7, 0:58.9, 1:01.2, 1:03.2)
		{"tick": 3120, "kind": &"scout", "variant": &"bulwark", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 3190, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "leave_tick": 3870, "warnings": PackedInt32Array([3265, 3400, 3535, 3670, 3790])},
		{"tick": 3450, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 295.0, "y": -12.0, "vx": -28.0, "vy": 120.0},
		{"tick": 3570, "kind": &"scout", "move": &"drop", "x": 120.0, "y": 0.0},
		{"tick": 3660, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 245.0, "y": 0.0},
		# W6 Turret and carriage (1:05; sweeps 1:06.5, 1:09.4, 1:12.3 take turns with beams 1:07.8, 1:10.75, 1:13.7, 1:16, 1:18.2)
		{"tick": 3900, "kind": &"turret", "move": &"rail_anchor", "x": 68.0, "y": -19.0, "warnings": PackedInt32Array([3990, 4165, 4340])},
		{"tick": 3900, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 300.0, "y": 130.0, "leave_tick": 4770, "warnings": PackedInt32Array([4070, 4245, 4420, 4560, 4690]), "rail_xs": PackedFloat32Array([240.0, 180.0, 120.0, 180.0, 235.0])},
		{"tick": 3990, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 4230, "kind": &"asteroid", "variant": &"large", "move": &"drift", "x": 180.0, "y": -22.0, "vx": 8.0, "vy": 70.0},
		{"tick": 4320, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 4440, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 200.0, "y": 0.0},
		{"tick": 4560, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		# W7 Covered skiff (1:20; shielded twin-arc 1:23 to 1:28.5; closing scouts 1:30; second twin-arc 1:32.1 to 1:35.4)
		{"tick": 4800, "kind": &"scout", "variant": &"bulwark", "move": &"drop", "x": 120.0, "y": 0.0},
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		{"tick": 4890, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 120.0, "y": 150.0, "leave_tick": 5430, "flashes": PackedInt32Array([4980, 5090, 5200, 5310])},
		{"tick": 5310, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 185.0, "y": -12.0, "vx": 20.0, "vy": 125.0},
		{"tick": 5400, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 5400, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 5430, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 240.0, "y": 150.0, "leave_tick": 5800, "flashes": PackedInt32Array([5525, 5625, 5725])},
		{"tick": 5520, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 110.0, "y": -12.0, "vx": 24.0, "vy": 120.0},
		# W8 Siege gate (1:38; Siege charges 1:39.3, 1:41.8, 1:44.3, 1:46.8 take turns with twin-arc flashes 1:40.9, 1:43.4, 1:45.9, 1:48.4)
		{"tick": 5880, "kind": &"turret", "variant": &"siege_tower", "move": &"rail_anchor", "x": 136.0, "y": -24.0, "warnings": PackedInt32Array([5960, 6110, 6260, 6410])},
		{"tick": 5904, "kind": &"scout", "variant": &"bulwark", "move": &"drop", "x": 156.0, "y": 0.0},
		{"tick": 5965, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 260.0, "y": 150.0, "leave_tick": 6560, "flashes": PackedInt32Array([6055, 6205, 6355, 6505])},
		{"tick": 5970, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 6090, "kind": &"asteroid", "variant": &"large", "move": &"drift", "x": 205.0, "y": -22.0, "vx": -14.0, "vy": 72.0},
		{"tick": 6360, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 265.0, "y": 0.0},
	]
