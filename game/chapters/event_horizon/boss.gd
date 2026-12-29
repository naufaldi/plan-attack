extends BossFight

const ARMS := [Vector2(82, 132), Vector2(278, 132)]
const KEYS := [&"port", &"starboard"]
const CORE := Vector2(180, 112)
const MUZZLE := Vector2(180, 148)
const FAN := [-0.46, 0.0, 0.46]

var health := PackedInt32Array()
var core_health: int
var polarity := 1
var locked := Vector2.DOWN
var charging := false
var age := 0


func _init(stage: LaunchRail) -> void:
	health = PackedInt32Array([stage.stabilizer_health, stage.stabilizer_health])
	core_health = stage.anchor_health


func core_position(_stage: LaunchRail) -> Vector2:
	return CORE


func exposed() -> bool:
	return health[0] + health[1] == 0


func plan(e: Encounter) -> void:
	# Rehearse the same tell during the approach, without changing flight.
	var preview := e.phase == Encounter.Phase.CALM
	var start := e.stage.calm_tick if preview else e.stage.clamps_tick
	var period: int = e.stage.cycle_ticks
	age = (e.ticks - start) % period
	polarity = 1 if (e.ticks - start) % (2 * period) < period else -1
	var fire: int = period - 1
	charging = age >= fire - e.stage.lock_ticks and age < fire
	if age == fire - e.stage.lock_ticks:
		locked = Vector2.DOWN.rotated(clampf(Vector2.DOWN.angle_to(e.ship - MUZZLE), -0.56, 0.56))
	if age != fire or preview:
		return
	for offset: float in FAN:
		var shot := Encounter.EnemyShot.new()
		shot.position = MUZZLE
		shot.prev_position = MUZZLE
		shot.kind = &"anchor_pulse"
		shot.velocity = locked.rotated(offset) * e.stage.pulse_speed
		e.enemy_shots.append(shot)


func targets(e: Encounter) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	if e.phase != Encounter.Phase.BOSS or defeated:
		return parts
	for i in 2:
		if health[i] > 0:
			parts.append({"target": KEYS[i], "id": -1 - i, "pos": ARMS[i], "size": Vector2(44, 44)})
	if exposed():
		parts.append({"target": &"heart", "id": -3, "pos": CORE, "size": Vector2(54, 54)})
	return parts


func hurt(target: StringName, damage: int, _e: Encounter) -> void:
	var arm := KEYS.find(target)
	if arm >= 0:
		health[arm] = maxi(0, health[arm] - damage)
	elif target == &"heart" and exposed():
		core_health = maxi(0, core_health - damage)
		defeated = core_health == 0
