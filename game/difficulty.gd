class_name Difficulty
extends Resource
## One difficulty (T25). It owns percentages, timings and which schedule to fly.
## build_stage() always returns a new LaunchRail, so no run can change another.

const HEALTH_FIELDS: Array[StringName] = [
	&"scout_health", &"sentry_health", &"twin_sentry_health", &"battery_health",
	&"bulwark_health", &"rail_turret_health", &"siege_health", &"clamp_health", &"drive_health",
]
const SHOT_SPEED_FIELDS: Array[StringName] = [
	&"sentry_shot_speed", &"rail_turret_shot_speed", &"siege_shot_speed", &"drive_wall_speed",
]

@export var id: StringName = &"normal"
@export var title := "NORMAL"
@export var hint := "THE ARCADE CHALLENGE"
## Which schedule of LaunchRail.stage_spawns() to fly.
@export var level := 1
@export var health_percent := 100
@export var shot_speed_percent := 100
@export var sentry_flash_ticks := 36
@export var rail_turret_charge_ticks := 42
@export var rail_turret_alternates := false
@export var siege_charge_ticks := 78
@export var stripe_warning_ticks := 60
@export var clamp_rest_ticks := 120
@export var drive_warning_ticks := 30
@export var drive_parting_ticks := 24
@export var drive_open_ticks := 120


func build_stage() -> LaunchRail:
	var stage := LaunchRail.new()
	for field in HEALTH_FIELDS:
		stage.set(field, maxi(roundi(int(stage.get(field)) * health_percent / 100.0), 1))
	for field in SHOT_SPEED_FIELDS:
		stage.set(field, float(stage.get(field)) * shot_speed_percent / 100.0)
	stage.sentry_flash_ticks = sentry_flash_ticks
	stage.rail_turret_charge_ticks = rail_turret_charge_ticks
	stage.rail_turret_alternates = rail_turret_alternates
	stage.siege_charge_ticks = siege_charge_ticks
	stage.stripe_warning_ticks = stripe_warning_ticks
	stage.clamp_rest_ticks = clamp_rest_ticks
	stage.drive_warning_ticks = drive_warning_ticks
	stage.drive_parting_ticks = drive_parting_ticks
	stage.drive_open_ticks = drive_open_ticks
	stage.spawns = LaunchRail.stage_spawns(level)
	return stage
