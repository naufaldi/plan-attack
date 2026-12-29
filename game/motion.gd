extends RefCounted
## Fixed-tick motion for the view (T26). One call is one unpaused 1/60 s tick, so a
## pause freezes every curve and the same input always draws the same frames.
## Nothing here touches a node or feeds back into the rules.


static func unit(tick: float, length: float) -> float:
	return clampf(tick / maxf(length, 1.0), 0.0, 1.0)


## Starts fast and lands softly.
static func ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)


## Starts softly and keeps gaining speed.
static func ease_in(t: float) -> float:
	return clampf(t, 0.0, 1.0) * clampf(t, 0.0, 1.0)


static func ease_both(t: float) -> float:
	return smoothstep(0.0, 1.0, t)


## A value that chases a target and can be sent back at any moment without a jump.
class Spring:
	var value := 0.0
	var speed := 0.0
	var target := 0.0

	func snap(to: float) -> void:
		value = to
		target = to
		speed = 0.0

	func step(pull: float, keep: float) -> void:
		speed = (speed + (target - value) * pull) * keep
		value += speed
		if absf(target - value) < 0.004 and absf(speed) < 0.002:
			snap(target)

	func resting() -> bool:
		return value == target and speed == 0.0


## A rectangle that travels to the latest one it was given.
class Glider:
	const TICKS := 8
	var _from := Rect2()
	var _to := Rect2()
	var _tick := TICKS

	func now() -> Rect2:
		if _tick >= TICKS:
			return _to
		var t := 1.0 - pow(1.0 - float(_tick) / TICKS, 3.0)
		return Rect2(_from.position.lerp(_to.position, t).round(), _from.size.lerp(_to.size, t).round())

	func send(to: Rect2, snap: bool) -> void:
		if to == _to and not snap:
			return
		_from = now()
		_to = to
		_tick = TICKS if snap or _from.size == Vector2.ZERO else 0

	## True while it still travels, including the tick it arrives.
	func step() -> bool:
		if _tick >= TICKS:
			return false
		_tick += 1
		return true


## How one craft leans, burns and leaves a wake. It reads the distance the craft
## already moved this tick and never moves the craft itself.
class Flight:
	const LEAN_AT := 0.75
	const HARD_AT := 3.5
	const HOLD_TICKS := 3
	const WAKE := 10
	const JET_TICKS := 6

	## Drawn bank frame, -2 hard left to 2 hard right. It only ever steps to a neighbor.
	var frame := 0
	## Throttle: 1 while climbing flat out, -1 while falling back.
	var surge := 0.0
	## Where the craft was, newest first.
	var wake: Array[Vector2] = []
	## A short thruster burst on the side that pushes a new dodge.
	var jet_side := 0
	var jet_ticks := 0

	var _lean := 0.0
	var _speed := 0.0
	var _hold := 0
	var _target := 0.0

	func reset() -> void:
		frame = 0
		surge = 0.0
		wake.clear()
		jet_side = 0
		jet_ticks = 0
		_lean = 0.0
		_speed = 0.0
		_hold = 0
		_target = 0.0

	## `limit` is the craft's top speed a tick. `agility` is 1 for a 100% craft.
	func step(at: Vector2, move: Vector2, limit: float, agility: float) -> void:
		jet_ticks = maxi(jet_ticks - 1, 0)
		var goal := 0.0
		if absf(move.x) >= LEAN_AT:
			goal = signf(move.x) * (2.0 if absf(move.x) >= HARD_AT else 1.0)
		if goal != 0.0:
			if absf(goal) == 2.0 and signf(goal) != signf(_target):
				jet_side = -int(signf(goal))
				jet_ticks = JET_TICKS
			_target = goal
			_hold = HOLD_TICKS
		elif _hold > 0:
			_hold -= 1
		else:
			_target = 0.0
		if _target != 0.0:
			# Answer on the first tick, then lean into it.
			if _lean * signf(_target) < 0.0:
				_lean *= 0.35
				_speed = 0.0
			if absf(_lean) < 0.5:
				_lean = 0.5 * signf(_target)
			_speed = (_speed + (_target - _lean) * 0.30 * agility) * 0.72
		else:
			# Let go: swing back past level once, then rest.
			_speed = (_speed - _lean * 0.12 * agility) * 0.80
		_lean = clampf(_lean + _speed, -2.0, 2.0)
		if absf(_lean) == 2.0:
			_speed = 0.0
		var size := absf(_lean)
		var want := int(signf(_lean)) * (0 if size < 0.45 else (1 if size < 1.4 else 2))
		frame += signi(want - frame)
		surge += (clampf(-move.y / maxf(limit, 0.01), -1.0, 1.0) - surge) * 0.35
		if absf(surge) < 0.02:
			surge = 0.0
		wake.push_front(at)
		if wake.size() > WAKE:
			wake.pop_back()

	## True once nothing is left to draw or settle.
	func resting() -> bool:
		return frame == 0 and surge == 0.0 and jet_ticks == 0 and absf(_lean) < 0.05
