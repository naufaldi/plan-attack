extends BossFight

const ARMS := [Vector2(82, 132), Vector2(278, 132)]
const KEYS := [&"port", &"starboard"]
const CORE := Vector2(180, 112)
const MUZZLE := Vector2(180, 148)
const INTACT_SPREAD := 0.46
const ARM_BIAS := 0.16
const CORE_NARROW := 0.30
const CORE_WIDE := 0.59

var health := PackedInt32Array()
var core_health: int
var polarity := 1
var directions := PackedVector2Array()
var _wide_next := false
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
		_lock(e.ship)
		if not preview:
			e.events.append({"type": &"boss_warning", "at": MUZZLE, "tick": e.ticks})
	if age != fire or preview:
		return
	for direction in directions:
		var shot := Encounter.EnemyShot.new()
		shot.position = MUZZLE
		shot.prev_position = MUZZLE
		shot.kind = &"anchor_pulse"
		shot.velocity = direction * e.stage.pulse_speed
		e.enemy_shots.append(shot)


func _lock(ship: Vector2) -> void:
	# Snapshot all three barrels before this tick's hits can break an arm.
	var bearing := clampf(Vector2.DOWN.angle_to(ship - MUZZLE), -0.56, 0.56)
	var spread := INTACT_SPREAD
	if exposed():
		spread = CORE_WIDE if _wide_next else CORE_NARROW
		_wide_next = not _wide_next
	elif health[0] == 0 or health[1] == 0:
		# Positive rotation from DOWN points to port. Even at maximum
		# deflection the outer round must stay inside the forward cone.
		bearing += ARM_BIAS if health[0] > 0 else -ARM_BIAS
		spread = 0.40
	var center := Vector2.DOWN.rotated(bearing)
	directions = PackedVector2Array([center.rotated(-spread), center, center.rotated(spread)])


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


func hurt(target: StringName, damage: int, e: Encounter) -> void:
	var arm := KEYS.find(target)
	if arm >= 0 and health[arm] > 0:
		health[arm] = maxi(0, health[arm] - damage)
		if health[arm] == 0 and e.phase == Encounter.Phase.BOSS:
			e.events.append({"type": &"arm_broken", "arm": arm, "at": ARMS[arm], "tick": e.ticks})
			if exposed():
				e.events.append({"type": &"drive_open", "at": CORE, "tick": e.ticks})
	elif target == &"heart" and exposed():
		core_health = maxi(0, core_health - damage)
		defeated = core_health == 0
