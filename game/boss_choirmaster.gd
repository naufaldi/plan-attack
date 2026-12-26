class_name BossChoirmaster
extends BossFight
## Choirmaster, the crown's mast. Three transmitters circle it, and only the one that
## is singing can be hurt. Then the crown itself broadcasts: one blink is a ring with
## one gap, and two blinks, the sisters' sign for safe, open the core.

enum Step { WAIT, CHARGE, COOL, REST, BREAK, BLINK, RING, SAFE, OPEN, CLOSE }

const COUNT := 3
const FIRST_WAIT_TICKS := 40

var step := Step.WAIT
var step_start := 0
var step_end := 0
var health := PackedInt32Array([0, 0, 0])
## Orbit angle of the first transmitter in degrees, 90 is nearest the player.
var orbit := 90.0
var singer := -1
var lock_target := Vector2.ZERO
var core_health := 0

## Row of the gap table, and the next ring in it.
var verse := 0
var ring := 0
var openings := 0
## The lamp. One blink is a ring, two are safe. Read through lamp_on().
var blink_count := 0
var blink_tick := -1000

var _fighting := false


func _init(stage: LaunchRail) -> void:
	health.fill(stage.transmitter_health)
	core_health = stage.choir_core_health


func begin(e: Encounter) -> void:
	_fighting = true
	_enter(Step.WAIT, e, FIRST_WAIT_TICKS)


func _enter(next: Step, e: Encounter, ticks: int) -> void:
	step = next
	step_start = e.ticks
	step_end = e.ticks + ticks


func progress(e: Encounter) -> float:
	return clampf(float(e.ticks - step_start) / maxi(step_end - step_start, 1), 0.0, 1.0)


func left() -> int:
	var count := 0
	for value in health:
		count += int(value > 0)
	return count


func in_broadcast() -> bool:
	return step in [Step.BLINK, Step.RING, Step.SAFE, Step.OPEN, Step.CLOSE]


## 1 with all three, and faster with every loss.
func haste(stage: LaunchRail) -> float:
	return 1.0 + stage.transmitter_haste * (COUNT - maxi(left(), 1))


func transmitter_position(index: int, stage: LaunchRail) -> Vector2:
	var angle := deg_to_rad(orbit + 360.0 * index / COUNT)
	return stage.choir_position + Vector2(cos(angle) * stage.choir_orbit.x, sin(angle) * stage.choir_orbit.y)


func transmitter_muzzle(index: int, stage: LaunchRail) -> Vector2:
	return transmitter_position(index, stage) + Vector2(0.0, stage.transmitter_size.y / 2.0)


func core_position(stage: LaunchRail) -> Vector2:
	return stage.choir_position


## The lamp is lit for 12 ticks, dark for 10, then lit again for a second blink.
func lamp_on(tick: int) -> bool:
	var age := tick - blink_tick
	return (age >= 0 and age < 12) or (blink_count == 2 and age >= 22 and age < 34)


func _blink(e: Encounter, count: int, harmful: bool) -> void:
	blink_count = count
	blink_tick = e.ticks
	e.events.append({"type": &"choir_blink", "count": count, "at": core_position(e.stage), "harmful": harmful, "tick": e.ticks})


func plan(e: Encounter) -> void:
	var stage := e.stage
	if not _fighting:
		# The sisters' code, shown twice before it matters: one, then two.
		var age := e.ticks - stage.calm_tick
		if age == 200 or age == 380:
			_blink(e, 1, false)
		elif age == 280 or age == 460:
			_blink(e, 2, false)
		return
	if e.ticks < step_end:
		return
	match step:
		Step.WAIT, Step.REST:
			_next_singer(e)
		Step.CHARGE:
			_sing(e)
			_enter(Step.COOL, e, stage.transmitter_cool_ticks)
		Step.COOL:
			_enter(Step.REST, e, maxi(roundi(stage.transmitter_rest_ticks / haste(stage)), 16))
		Step.BREAK, Step.CLOSE:
			ring = 0
			_enter(Step.BLINK, e, stage.choir_blink_ticks)
			_blink(e, 1, true)
		Step.BLINK:
			_release_ring(e)
			_enter(Step.RING, e, stage.choir_ring_ticks - stage.choir_blink_ticks)
		Step.RING:
			ring += 1
			if ring < stage.choir_gaps[verse % stage.choir_gaps.size()].size():
				_enter(Step.BLINK, e, stage.choir_blink_ticks)
				_blink(e, 1, true)
			else:
				_enter(Step.SAFE, e, stage.choir_blink_ticks + 6)
				_blink(e, 2, false)
		Step.SAFE:
			openings += 1
			verse += 1
			_enter(Step.OPEN, e, stage.choir_open_ticks)
			e.events.append({"type": &"choir_open", "openings": openings, "at": core_position(stage), "tick": e.ticks})
		Step.OPEN:
			_enter(Step.CLOSE, e, stage.choir_close_ticks)
			e.events.append({"type": &"choir_closed", "tick": e.ticks})


func _next_singer(e: Encounter) -> void:
	for i in range(1, COUNT + 1):
		var index := posmod(singer + i, COUNT)
		if health[index] > 0:
			singer = index
			break
	lock_target = e.ship
	var ticks := roundi(e.stage.transmitter_charge_ticks / haste(e.stage))
	_enter(Step.CHARGE, e, ticks)
	e.events.append({
		"type": &"transmitter_charge", "index": singer, "at": transmitter_muzzle(singer, e.stage),
		"muzzles": PackedVector2Array([transmitter_muzzle(singer, e.stage)]), "target": lock_target,
		"fires_tick": e.ticks + ticks, "charge_ticks": ticks,
	})


## Where the singer's three rounds go if it fires from `muzzle`.
func song(muzzle: Vector2, stage: LaunchRail) -> PackedVector2Array:
	var aim := lock_target - muzzle
	var base := atan2(aim.x, maxf(aim.y, 1.0))
	var out := PackedVector2Array()
	for k in [-1.0, 0.0, 1.0]:
		var angle: float = base + deg_to_rad(stage.transmitter_fan_deg) * k
		out.append(Vector2(sin(angle), cos(angle)))
	return out


func _sing(e: Encounter) -> void:
	var muzzle := transmitter_muzzle(singer, e.stage)
	var directions := song(muzzle, e.stage)
	for direction in directions:
		_add_shot(e, muzzle, direction * e.stage.transmitter_shot_speed, &"song")
	e.events.append({"type": &"transmitter_fired", "index": singer, "at": muzzle,
		"muzzles": PackedVector2Array([muzzle]), "directions": directions, "count": directions.size()})


func _add_shot(e: Encounter, at: Vector2, velocity: Vector2, kind: StringName) -> void:
	var shot := Encounter.EnemyShot.new()
	shot.position = at
	shot.prev_position = at
	shot.velocity = velocity
	shot.radius = e.stage.enemy_shot_radius
	shot.kind = kind
	e.enemy_shots.append(shot)


func _release_ring(e: Encounter) -> void:
	var stage := e.stage
	var gap := current_gap(stage)
	var from := core_position(stage)
	var count := 0
	var angle := -stage.choir_ring_half_deg
	while angle <= stage.choir_ring_half_deg + 0.01:
		if absf(angle - gap) >= stage.choir_gap_half_deg:
			var direction := Vector2(sin(deg_to_rad(angle)), cos(deg_to_rad(angle)))
			_add_shot(e, from + direction * 26.0, direction * stage.choir_ring_speed, &"ring")
			count += 1
		angle += stage.choir_ring_step_deg
	e.events.append({"type": &"ring_released", "gap": gap, "count": count, "at": from, "ring": ring, "tick": e.ticks})


func current_gap(stage: LaunchRail) -> float:
	var row := stage.choir_gaps[verse % stage.choir_gaps.size()]
	return row[mini(ring, row.size() - 1)]


func move(e: Encounter) -> void:
	# The mast turns from the moment it arrives.
	orbit = fposmod(orbit + e.stage.transmitter_turn_deg * haste(e.stage), 360.0)


func targets(e: Encounter) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if step == Step.CHARGE or step == Step.COOL:
		if health[singer] > 0:
			out.append({"target": &"transmitter", "id": -21 - singer,
				"pos": transmitter_position(singer, e.stage), "size": e.stage.transmitter_size})
	elif step == Step.OPEN:
		out.append({"target": &"choir_core", "id": -24, "pos": core_position(e.stage), "size": e.stage.choir_core_size})
	return out


func hurt(target: StringName, damage: int, e: Encounter) -> void:
	if target == &"choir_core":
		core_health = maxi(core_health - damage, 0)
		defeated = core_health == 0
		return
	health[singer] = maxi(health[singer] - damage, 0)
	if health[singer] > 0:
		return
	e.events.append({"type": &"transmitter_broken", "index": singer, "at": transmitter_position(singer, e.stage), "tick": e.ticks})
	if left() == 0:
		e.enemy_shots.clear()
		_enter(Step.BREAK, e, e.stage.choir_break_ticks)
	else:
		_enter(Step.REST, e, 30)
