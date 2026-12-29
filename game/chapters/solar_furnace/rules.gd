extends ChapterRules
## The two leaves of one sunshade orbit on a foreshortened track. Only
## their projection along X matters. Keep the full hull inside that strip.

enum Sweep { STANDARD, SHALLOW, DEEP }

const LIVE_TICKS := 54
const RADIUS := 108.0
const SHALLOW_RADIUS := 72.0

var charging := false
var live := false
var preview := false
var angle := 0.0
var charge := 0.0
var shade_x := 180.0
var previous_x := 180.0
var sweep := Sweep.STANDARD
var return_direction := 0
var _start_angle := 0.0
var _start_radius := RADIUS
var _radius := RADIUS
var _start := -1
var _cycle := 0


func configure_enemy(e: Encounter, body: Encounter.Enemy, entry: Dictionary) -> void:
	match body.kind:
		&"sun_lamp":
			body.warnings = entry.warnings
			body.size = Vector2(72, 64)
		&"cinder":
			body.health = e.stage.scout_health
			body.size = Vector2(28, 28)


func can_hit_enemy(_e: Encounter, body: Encounter.Enemy) -> bool:
	return body.kind != &"sun_lamp"


func can_contact(_e: Encounter, body: Encounter.Enemy) -> bool:
	return body.kind != &"sun_lamp"


func ignite(tick: int, practice: bool = false, pattern := Sweep.STANDARD) -> void:
	_start = tick
	preview = practice
	sweep = pattern
	_start_angle = angle
	_start_radius = _radius
	_radius = SHALLOW_RADIUS if sweep == Sweep.SHALLOW else RADIUS
	return_direction = -1 if _cycle % 2 == 0 else 1
	_cycle += 1


func plan(e: Encounter) -> void:
	for body in e.enemies:
		if body.kind == &"sun_lamp" and body.warnings.has(e.ticks):
			ignite(e.ticks)
	if _start < 0:
		return
	var age := e.ticks - _start
	var warning: int = e.stage.charge_ticks
	if age == 0 or age == warning:
		# Use the shared warning and discharge sound cues for this light gate.
		e.events.append({"type": &"gate_warning" if age == 0 else &"gate_live",
			"source": &"solar_flare", "at": Vector2(180, 116 if e.boss else 112),
			"live_tick": _start + warning, "charge_ticks": warning + LIVE_TICKS})
	charging = age < warning
	live = age >= warning and age < warning + LIVE_TICKS
	charge = minf(float(age) / warning, 1.0)
	previous_x = shade_x
	# Half a turn per pulse. During discharge the shade sweeps back
	# toward the middle. The next pulse continues around the same orbit.
	var base := PI * (_cycle - 1)
	var discharge := clampf(float(age - warning) / LIVE_TICKS, 0.0, 1.0)
	if sweep == Sweep.STANDARD:
		angle = base + PI * (0.66 * charge + 0.34 * discharge) - 0.5
	else:
		# Start exactly where the last pulse stopped. Change the radius
		# during charge only, then turn back from the announced extreme.
		var turn := base + PI / 2
		var stop := base + PI - (0.22 if sweep == Sweep.DEEP else 0.5)
		angle = lerpf(_start_angle, turn, charge) if charging else lerpf(turn, stop, discharge)
	var radius := lerpf(_start_radius, _radius, smoothstep(0.0, 1.0, charge))
	shade_x = roundf(180.0 + radius * sin(angle))
	if not charging and not live:
		_start = -1
		preview = false
		charge = 0.0


func hazard_hit(e: Encounter) -> StringName:
	if not live or preview:
		return &""
	# Relative movement is linear within one tick. Both endpoints must fit.
	var room: float = e.stage.shade_width * 0.5 - e.stage.hit_radius
	if absf(e.prev_ship.x - previous_x) > room or absf(e.ship.x - shade_x) > room:
		return &"solar_flare"
	return &""


func clear(_e: Encounter) -> void:
	_start = -1
	_cycle = 0
	sweep = Sweep.STANDARD
	return_direction = 0
	_radius = RADIUS
	angle = 0.0
	charge = 0.0
	charging = false
	live = false
	preview = false
	shade_x = 180.0
	previous_x = shade_x
