extends BossFight

const Rules = preload("rules.gd")
const OPEN_TICKS := 156
const CORE := Vector2(180, 116)
const SIZE := Vector2(54, 52)

var core_health: int
var exposed := false
var openings := 0
var _next_charge := -1
var _open_tick := -1


func _init(stage: LaunchRail) -> void:
	core_health = stage.core_health


func begin(e: Encounter) -> void:
	_next_charge = e.ticks + 36


func plan(e: Encounter) -> void:
	if e.phase == Encounter.Phase.CALM:
		if e.ticks - e.stage.calm_tick in [180, 410]:
			e.rules.ignite(e.ticks, true)
		return
	if e.ticks == _next_charge:
		exposed = false
		var sweep := Rules.Sweep.STANDARD
		if openings >= 2:
			sweep = Rules.Sweep.SHALLOW if openings % 2 == 0 else Rules.Sweep.DEEP
		e.rules.ignite(e.ticks, false, sweep)
		_open_tick = e.ticks + e.stage.charge_ticks + Rules.LIVE_TICKS
		_next_charge = _open_tick + OPEN_TICKS
	elif e.ticks == _open_tick:
		exposed = true
		openings += 1
		e.events.append({"type": &"drive_open", "boss": &"heliostat", "openings": openings, "at": CORE})


func core_position(_stage: LaunchRail) -> Vector2:
	return CORE


func targets(_e: Encounter) -> Array[Dictionary]:
	if exposed and not defeated:
		return [{"id": -41, "target": &"heliostat_core", "pos": CORE, "size": SIZE}]
	return []


func hurt(target: StringName, damage: int, _e: Encounter) -> void:
	if target == &"heliostat_core" and exposed:
		core_health = maxi(0, core_health - damage)
		defeated = core_health == 0
