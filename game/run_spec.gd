class_name RunSpec
extends RefCounted
## Frozen at launch by convention. Only entering Daily needs a clock read.

const DIFFICULTIES: Array[Difficulty] = [
	preload("res://difficulties/easy.tres"), preload("res://difficulties/normal.tres"),
	preload("res://difficulties/hard.tres"),
]
const NORMAL := 1
const HARD := 2
const DAY_SECONDS := 86400
## Recipe v1. Repeat the six hangar pairs with the opposite pattern next time.
const DAILY_V1 := [0, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0]
const PATTERNS := ["TIGHT ARC", "WIDE SWEEP"]

var mode: StringName
var chapter := 0
var fighter_index: int
var gun: int
var level := NORMAL
var day := 0
var pattern := 0


static func campaign(route: int, fighter: int, weapon: int, difficulty: int) -> RunSpec:
	var spec := RunSpec.new()
	spec.mode = &"campaign"
	spec.chapter = route
	spec.fighter_index = fighter
	spec.gun = weapon
	spec.level = difficulty
	return spec


static func daily(epoch_day: int) -> RunSpec:
	var spec := RunSpec.new()
	spec.mode = &"daily"
	spec.day = epoch_day
	var slot := posmod(epoch_day, DAILY_V1.size())
	spec.fighter_index = slot % 3
	spec.gun = int(slot % 6 >= 3)
	spec.pattern = DAILY_V1[slot]
	return spec


static func endless(fighter: int, weapon: int) -> RunSpec:
	var spec := RunSpec.new()
	spec.mode = &"endless"
	spec.fighter_index = fighter
	spec.gun = weapon
	return spec


static func utc_day(unix_seconds: float = Time.get_unix_time_from_system()) -> int:
	return floori(unix_seconds / DAY_SECONDS)


static func date_label(epoch_day: int) -> String:
	return Time.get_date_string_from_unix_time(epoch_day * DAY_SECONDS)


static func distance_step(e: Encounter) -> int:
	if e.phase in [Encounter.Phase.APPROACH, Encounter.Phase.CALM]:
		return clampi(e.sector_index() + 1, 1, 4)
	return 5


func level_for(lap: int = 1) -> int:
	return HARD if mode == &"endless" and lap >= 2 else level


func _pattern_for(lap: int) -> int:
	return (maxi(lap, 1) - 1) % 2 if mode == &"endless" else pattern


func pattern_name(lap: int = 1) -> String:
	return "" if mode == &"campaign" else PATTERNS[_pattern_for(lap)]


func build_stage(lap: int = 1) -> LaunchRail:
	var stage := DIFFICULTIES[level_for(lap)].build_stage(chapter)
	if mode == &"campaign":
		return stage
	# Twin sentries first appear after onboarding. Keep the first wall centered,
	# then weave across the middle or sweep out to each edge in two steps.
	if _pattern_for(lap) == 0:
		stage.twin_spread_deg = 9.0
		stage.drive_gap_centers = PackedFloat32Array([180, 130, 230, 130, 230, 180])
	else:
		stage.twin_spread_deg = 19.0
		stage.drive_gap_centers = PackedFloat32Array([180, 235, 290, 180, 125, 70])
	return stage
