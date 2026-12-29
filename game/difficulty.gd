class_name Difficulty
extends Resource
## One difficulty (T25). It owns percentages, timings and which schedule to fly.
## build_stage() always returns a new LaunchRail, so no run can change another.

const HEALTH_FIELDS: Array[StringName] = [
	&"scout_health", &"sentry_health", &"twin_sentry_health", &"battery_health",
	&"bulwark_health", &"rail_turret_health", &"siege_health", &"clamp_health", &"drive_health",
	&"winch_health", &"magpie_health", &"shear_arm_health", &"shear_core_health",
	&"echo_health", &"warden_health", &"transmitter_health", &"choir_core_health",
]
const SHOT_SPEED_FIELDS: Array[StringName] = [
	&"sentry_shot_speed", &"rail_turret_shot_speed", &"siege_shot_speed", &"drive_wall_speed",
	&"shear_sweep_speed", &"transmitter_shot_speed", &"choir_ring_speed",
]
## Warnings and rests of Chapters 2 and 3, which one percentage stretches.
const PACE_FIELDS: Array[StringName] = [
	&"winch_charge_ticks", &"gate_warning_ticks", &"echo_flash_ticks",
	&"shear_warning_ticks", &"shear_rest_ticks", &"shear_rest_alone_ticks", &"hopper_pair_rest_ticks",
	&"transmitter_charge_ticks", &"transmitter_rest_ticks", &"choir_ring_ticks",
]

@export var id: StringName = &"normal"
@export var title := "NORMAL"
@export var hint := "THE ARCADE CHALLENGE"
## Which of a chapter's schedules to fly.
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
@export var pace_percent := 100


static func new_stage(chapter: int) -> LaunchRail:
	return ChapterCatalog.stage(chapter)


func build_stage(chapter: int = 0) -> LaunchRail:
	return tune_stage(new_stage(chapter))


## Also used by standalone chapter tests before catalog registration.
func tune_stage(stage: LaunchRail) -> LaunchRail:
	if stage == null:
		return null
	for field in HEALTH_FIELDS:
		stage.set(field, maxi(roundi(int(stage.get(field)) * health_percent / 100.0), 1))
	for field in SHOT_SPEED_FIELDS:
		stage.set(field, float(stage.get(field)) * shot_speed_percent / 100.0)
	for field in PACE_FIELDS:
		stage.set(field, roundi(int(stage.get(field)) * pace_percent / 100.0))
	stage.sentry_flash_ticks = sentry_flash_ticks
	stage.rail_turret_charge_ticks = rail_turret_charge_ticks
	stage.rail_turret_alternates = rail_turret_alternates
	stage.siege_charge_ticks = siege_charge_ticks
	stage.stripe_warning_ticks = stripe_warning_ticks
	stage.clamp_rest_ticks = clamp_rest_ticks
	stage.drive_warning_ticks = drive_warning_ticks
	stage.drive_parting_ticks = drive_parting_ticks
	stage.drive_open_ticks = drive_open_ticks
	stage.apply_chapter_difficulty(self)
	stage.spawns = stage.schedule(level)
	return stage
