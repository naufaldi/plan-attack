class_name BossShear
extends BossFight
## Shear, the sorting ship. First two cutter heads ride a rail and sweep the arena,
## and the slab Shear lowers is the only shade. Then its hopper throws scrap: shoot a
## block back up into the mouth and it jams open for a while.

enum Step { WAIT, LOWER, WARN, SWEEP, REST, BREAK, FEED, JAMMED }

const REEL_TICKS := 60
const FIRST_WAIT_TICKS := 40

var step := Step.WAIT
var step_start := 0
var step_end := 0
var arm_health := PackedInt32Array([0, 0])
var arm_x := PackedFloat32Array([0.0, 0.0])
## The head whose turn it is, 0 left or 1 right.
var arm := 0
var slab: Encounter.Enemy = null
var slab_home := 180.0
var _reel_from := 0.0
var sweeps := 0
var core_health := 0

## Loose scrap. Each entry is {body, loose, lift}.
var blocks: Array[Dictionary] = []
var thrown := 0
## Column and tick of the chute that is lit now. Tick -1 means none is.
var chute_x := 0.0
var chute_tick := -1
var next_chute := 0
## The hopper's aimed pair: lit from pair_tick until it fires.
var pair_lit := false
var pair_tick := 0
var pair_directions := PackedVector2Array()
var pair_target := Vector2.ZERO
var jams := 0

var _beam: Encounter.LaneStripe = null
var _preview := false
var _push := 0.0
var _fighting := false


func _init(stage: LaunchRail) -> void:
	arm_health = PackedInt32Array([stage.shear_arm_health, stage.shear_arm_health])
	arm_x = stage.shear_arm_xs.duplicate()
	core_health = stage.shear_core_health
	_push = stage.block_push


func begin(e: Encounter) -> void:
	_fighting = true
	_preview = false
	slab = null
	_beam = null
	arm = 0
	sweeps = 0
	arm_x = e.stage.shear_arm_xs.duplicate()
	_enter(Step.WAIT, e, FIRST_WAIT_TICKS)


func _enter(next: Step, e: Encounter, ticks: int) -> void:
	step = next
	step_start = e.ticks
	step_end = e.ticks + ticks
	if slab != null:
		_reel_from = slab.position.y


## How far the current step has come, 0 to 1.
func progress(e: Encounter) -> float:
	return clampf(float(e.ticks - step_start) / maxi(step_end - step_start, 1), 0.0, 1.0)


func arms_left() -> int:
	return int(arm_health[0] > 0) + int(arm_health[1] > 0)


func in_hopper() -> bool:
	return step == Step.FEED or step == Step.JAMMED


func arm_position(index: int, stage: LaunchRail) -> Vector2:
	return Vector2(arm_x[index], stage.shear_arm_y)


func arm_muzzle(index: int, stage: LaunchRail) -> Vector2:
	return arm_position(index, stage) + Vector2(0.0, stage.shear_arm_size.y / 2.0)


func core_position(stage: LaunchRail) -> Vector2:
	return stage.shear_core_position


func plan(e: Encounter) -> void:
	if not _fighting:
		_plan_preview(e)
		return
	match step:
		Step.WAIT, Step.LOWER, Step.WARN, Step.SWEEP, Step.REST:
			_plan_arms(e)
		Step.BREAK:
			if e.ticks >= step_end:
				_enter(Step.FEED, e, 0)
				next_chute = e.ticks
				pair_tick = e.ticks + e.stage.hopper_feed_ticks
				e.events.append({"type": &"hopper_open", "tick": e.ticks})
		Step.FEED:
			_plan_feed(e)
		Step.JAMMED:
			if e.ticks >= step_end:
				_enter(Step.FEED, e, 0)
				next_chute = e.ticks + 20
				pair_tick = e.ticks + 60
				e.events.append({"type": &"hopper_cleared", "tick": e.ticks})


## One slow pass with the cutter off, so the shade is seen before it matters.
func _plan_preview(e: Encounter) -> void:
	var age := e.ticks - e.stage.calm_tick
	if age == 150:
		_preview = true
		arm = 0
		_enter(Step.LOWER, e, e.stage.shear_lower_ticks)
		_lower_slab(e, 180.0)
	elif _preview:
		_plan_arms(e)
		if step == Step.REST and e.ticks >= step_start + REEL_TICKS:
			_preview = false


func _plan_arms(e: Encounter) -> void:
	var stage := e.stage
	match step:
		Step.WAIT:
			if e.ticks >= step_end:
				if arm_health[arm] <= 0:
					arm = 1 - arm
				_enter(Step.LOWER, e, stage.shear_lower_ticks)
				_lower_slab(e, stage.shear_slab_xs[sweeps % stage.shear_slab_xs.size()])
		Step.LOWER:
			if e.ticks >= step_end:
				_enter(Step.WARN, e, stage.shear_warning_ticks)
				_start_beam(e)
		Step.WARN:
			if e.ticks >= step_end:
				var from := arm_x[arm]
				var to := stage.shear_arm_xs[1 - arm]
				_enter(Step.SWEEP, e, _sweep_ticks(stage))
				e.events.append({"type": &"sweep_started", "arm": arm, "at": arm_muzzle(arm, stage),
					"from_x": from, "to_x": to, "harmful": _fighting})
		Step.SWEEP:
			if e.ticks >= step_end:
				_beam = null
				sweeps += 1
				_enter(Step.REST, e, _rest_ticks(stage))
		Step.REST:
			if e.ticks >= step_end and _fighting:
				# The next head takes its turn, unless it is gone.
				if arm_health[1 - arm] > 0:
					arm = 1 - arm
				_enter(Step.LOWER, e, stage.shear_lower_ticks)
				_lower_slab(e, stage.shear_slab_xs[sweeps % stage.shear_slab_xs.size()])


func _sweep_ticks(stage: LaunchRail) -> int:
	return ceili(absf(stage.shear_arm_xs[1] - stage.shear_arm_xs[0]) * Encounter.TICKS_PER_SECOND / stage.shear_sweep_speed)


func _rest_ticks(stage: LaunchRail) -> int:
	return maxi(stage.shear_rest_ticks if arms_left() == 2 else stage.shear_rest_alone_ticks, REEL_TICKS + 4)


func _lower_slab(e: Encounter, x: float) -> void:
	slab = _add_body(e, &"slab", e.stage.shear_slab_size, Vector2(x, -20.0))
	slab.harmless = not _fighting
	slab_home = x
	e.events.append({"type": &"slab_lowered", "x": x, "tick": e.ticks})


func _add_body(e: Encounter, variant: StringName, size: Vector2, at: Vector2) -> Encounter.Enemy:
	var body := Encounter.Enemy.new()
	body.id = e.next_enemy_id
	e.next_enemy_id += 1
	body.kind = &"wreck"
	body.variant = variant
	body.motion = &"held"
	body.size = size
	body.health = 1
	body.max_health = 1
	body.entry_tick = e.ticks
	body.position = at
	body.prev_position = at
	e.enemies.append(body)
	return body


func _start_beam(e: Encounter) -> void:
	var stage := e.stage
	_beam = Encounter.LaneStripe.new()
	var muzzle := arm_muzzle(arm, stage)
	_beam.center_x = muzzle.x
	_beam.prev_center_x = muzzle.x
	_beam.top = muzzle.y
	_beam.width = stage.shear_beam_width
	_beam.start_tick = e.ticks
	_beam.source = &"sweep"
	_beam.owner_id = arm
	_beam.harmful = _fighting
	_beam.warning_ticks = stage.shear_warning_ticks
	_beam.strike_ticks = _sweep_ticks(stage)
	e.stripes.append(_beam)
	e.events.append({
		"type": &"stripe_warning", "center_x": muzzle.x, "top": muzzle.y, "width": _beam.width,
		"source": &"sweep", "owner_id": arm, "harmful": _beam.harmful,
		"strike_tick": e.ticks + stage.shear_warning_ticks,
	})


func move(e: Encounter) -> void:
	var stage := e.stage
	if slab != null:
		_move_slab(e)
	for i in 2:
		if step == Step.SWEEP and i == arm:
			arm_x[i] = lerpf(stage.shear_arm_xs[i], stage.shear_arm_xs[1 - i], progress(e))
		else:
			arm_x[i] = move_toward(arm_x[i], stage.shear_arm_xs[i], 5.0)
	if _beam != null:
		_beam.prev_center_x = _beam.center_x
		_beam.center_x = arm_x[_beam.owner_id]
	if in_hopper():
		_move_blocks(e)


func _move_slab(e: Encounter) -> void:
	slab.prev_position = slab.position
	var y := e.stage.shear_slab_y
	match step:
		Step.LOWER:
			y = lerpf(-20.0, y, smoothstep(0.0, 1.0, progress(e)))
		Step.SWEEP:
			if arms_left() == 1 and _fighting:
				var side := 1.0 if slab_home < 180.0 else -1.0
				slab.position.x = slab_home + side * e.stage.shear_slab_sway * smoothstep(0.0, 1.0, progress(e))
		Step.REST, Step.BREAK:
			y = lerpf(_reel_from, -30.0, smoothstep(0.0, 1.0, clampf(float(e.ticks - step_start) / REEL_TICKS, 0.0, 1.0)))
			if e.ticks >= step_start + REEL_TICKS:
				e.enemies.erase(slab)
				slab = null
				return
	slab.position.y = y


func _plan_feed(e: Encounter) -> void:
	var stage := e.stage
	if chute_tick >= 0 and e.ticks >= chute_tick:
		chute_tick = -1
		var body := _add_body(e, &"block", stage.wreck_sizes[&"block"], Vector2(chute_x, stage.hopper_mouth_y - 8.0))
		blocks.append({"body": body, "loose": false, "lift": 0.0})
		thrown += 1
		next_chute = e.ticks + stage.hopper_feed_ticks
		e.events.append({"type": &"block_thrown", "enemy_id": body.id, "at": body.position})
	elif chute_tick < 0 and blocks.size() < 2 and e.ticks >= next_chute:
		chute_x = stage.hopper_columns[thrown % 2]
		for block in blocks:
			if block.body.position.x == chute_x:
				chute_x = stage.hopper_columns[(thrown + 1) % 2]
		chute_tick = e.ticks + stage.hopper_chute_ticks
		e.events.append({"type": &"chute_lit", "x": chute_x, "tick": e.ticks})
	if pair_lit and e.ticks >= pair_tick + stage.sentry_flash_ticks:
		_fire_pair(e)
	elif not pair_lit and e.ticks >= pair_tick:
		pair_lit = true
		pair_tick = e.ticks
		pair_target = e.ship
		pair_directions = PackedVector2Array()
		for muzzle in stage.hopper_muzzles:
			pair_directions.append((e.ship - muzzle).normalized())
		e.events.append({
			"type": &"hopper_flash", "at": stage.hopper_muzzles[0], "muzzles": stage.hopper_muzzles,
			"directions": pair_directions.duplicate(), "fires_tick": e.ticks + stage.sentry_flash_ticks,
		})


func _fire_pair(e: Encounter) -> void:
	var stage := e.stage
	pair_lit = false
	pair_tick = e.ticks + stage.hopper_pair_rest_ticks
	for i in pair_directions.size():
		var shot := Encounter.EnemyShot.new()
		shot.position = stage.hopper_muzzles[i]
		shot.prev_position = shot.position
		shot.velocity = pair_directions[i] * stage.sentry_shot_speed
		shot.radius = stage.enemy_shot_radius
		shot.kind = &"hopper"
		e.enemy_shots.append(shot)
	e.events.append({"type": &"hopper_fired", "at": stage.hopper_muzzles[0], "muzzles": stage.hopper_muzzles,
		"directions": pair_directions.duplicate(), "count": pair_directions.size()})


func _move_blocks(e: Encounter) -> void:
	var stage := e.stage
	var kept: Array[Dictionary] = []
	for block in blocks:
		var body: Encounter.Enemy = block.body
		body.prev_position = body.position
		if not block.loose:
			body.position.y += stage.block_eject_speed / Encounter.TICKS_PER_SECOND
			block.loose = body.position.y >= stage.hopper_loose_y
			kept.append(block)
			continue
		var rise := minf(block.lift, stage.block_lift_speed)
		block.lift -= rise
		body.position.y += (0.0 if rise > 0.0 else stage.block_fall_speed / Encounter.TICKS_PER_SECOND) - rise
		if body.position.y - body.size.y / 2.0 >= Encounter.ARENA.y:
			e.enemies.erase(body)
			next_chute = mini(next_chute, e.ticks + 30)
			e.events.append({"type": &"block_missed", "enemy_id": body.id})
		elif body.position.y <= stage.hopper_mouth_y and step == Step.FEED:
			e.enemies.erase(body)
			_jam(e, body.position)
		else:
			kept.append(block)
	blocks = kept


func _jam(e: Encounter, at: Vector2) -> void:
	jams += 1
	pair_lit = false
	chute_tick = -1
	_enter(Step.JAMMED, e, e.stage.hopper_jam_ticks)
	e.events.append({"type": &"hopper_jammed", "at": at, "tick": e.ticks})


func push_block(body: Encounter.Enemy, damage: int) -> void:
	for block in blocks:
		if block.body == body and block.loose:
			block.lift += damage * _push


func targets(e: Encounter) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stage := e.stage
	if step == Step.JAMMED:
		out.append({"target": &"shear_core", "id": -13, "pos": stage.shear_core_position, "size": stage.shear_core_size})
	elif not in_hopper() and step != Step.BREAK:
		for i in 2:
			if arm_health[i] > 0:
				out.append({"target": &"shear_left" if i == 0 else &"shear_right", "id": -11 - i,
					"pos": arm_position(i, stage), "size": stage.shear_arm_size})
	return out


func hurt(target: StringName, damage: int, e: Encounter) -> void:
	if target == &"shear_core":
		core_health = maxi(core_health - damage, 0)
		defeated = core_health == 0
		return
	var index := 0 if target == &"shear_left" else 1
	if arm_health[index] <= 0:
		return
	arm_health[index] = maxi(arm_health[index] - damage, 0)
	if arm_health[index] > 0:
		return
	e.events.append({"type": &"arm_broken", "arm": index, "at": arm_position(index, e.stage), "tick": e.ticks})
	# A broken head drops its own warning or beam at once.
	if _beam != null and _beam.owner_id == index:
		e.stripes.erase(_beam)
		_beam = null
	if arms_left() == 0:
		e.stripes.clear()
		_beam = null
		e.enemy_shots.clear()
		_enter(Step.BREAK, e, e.stage.shear_break_ticks)
	elif index == arm and step in [Step.LOWER, Step.WARN, Step.SWEEP]:
		sweeps += 1
		_enter(Step.REST, e, _rest_ticks(e.stage))
