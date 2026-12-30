extends BossFight
## Scan, lock a three-dart fan, then unfold the command hull. The calm
## rehearses the same sequence without creating shots or hit candidates.

const Rules = preload("rules.gd")
const BERTHS := [Vector2(72, 126), Vector2(180, 126), Vector2(288, 126)]
const ORDER := [1, 2, 0, 2, 1, 0]
const SCAN := 60
const SPREAD := 0.14
const NARROW := 0.08
const WIDE := 0.22
const HULL := Vector2(64, 48)

var health: int
var maximum: int
var cycle := 0
var slot := 1
var warning := false
var exposed := false
var aim := Vector2.DOWN
var spread := SPREAD
var age := 0
var fire_at: int
var period: int


func _init(stage: LaunchRail) -> void:
	maximum = stage.admiral_health
	health = maximum
	fire_at = SCAN + stage.reveal_ticks
	period = fire_at + stage.drive_open_ticks + 122


func begin(_e: Encounter) -> void:
	exposed = false
	warning = false


func plan(e: Encounter) -> void:
	var preview := e.phase == Encounter.Phase.CALM
	var elapsed := e.ticks - (e.stage.calm_tick if preview else e.stage.clamps_tick)
	cycle = floori(float(elapsed) / period)
	age = elapsed % period
	slot = ORDER[cycle % ORDER.size()]
	warning = age >= SCAN and age < fire_at
	exposed = age >= fire_at
	if age == SCAN:
		aim = core_position(e.stage).direction_to(e.ship)
		spread = SPREAD if cycle < 2 else (NARROW if cycle % 2 == 0 else WIDE)
		if not preview:
			e.events.append({"type": &"boss_warning", "boss": &"pale_admiral"})
	if age == fire_at and not preview:
		e.events.append({"type": &"drive_open", "boss": &"pale_admiral",
			"openings": cycle + 1, "at": core_position(e.stage)})
		for side in range(-1, 2):
			Rules.dart(e, muzzle(side), direction(side), &"pale_admiral")


func direction(side: int) -> Vector2:
	return aim.rotated(side * spread)


func muzzle(side: int) -> Vector2:
	# The three barrels pivot on separate sockets across the Admiral's bow.
	return BERTHS[slot] + Vector2(-side * 15, 18) + direction(side) * 10


func core_position(_stage: LaunchRail) -> Vector2:
	return BERTHS[slot]


func targets(e: Encounter) -> Array[Dictionary]:
	if not exposed or e.phase != Encounter.Phase.BOSS or defeated:
		return []
	return [{"id": -50, "target": &"command", "pos": core_position(e.stage), "size": HULL}]


func hurt(target: StringName, damage: int, e: Encounter) -> void:
	if target == &"command" and exposed and e.phase == Encounter.Phase.BOSS:
		health = maxi(0, health - damage)
		defeated = health == 0
