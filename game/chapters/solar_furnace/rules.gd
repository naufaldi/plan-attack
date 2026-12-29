extends ChapterRules
## The two leaves of one sunshade orbit on a foreshortened track. Only
## their projection along X matters. Keep the full hull inside that strip.

const LIVE_TICKS := 54
const RADIUS := 108.0

var charging := false
var live := false
var preview := false
var angle := 0.0
var charge := 0.0
var shade_x := 180.0
var previous_x := 180.0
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


func ignite(tick: int, practice: bool = false) -> void:
	_start = tick
	preview = practice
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
	var progress := 0.66 * charge
	if not charging:
		progress += 0.34 * minf(float(age - warning) / LIVE_TICKS, 1.0)
	angle = PI * (_cycle - 1 + progress) - 0.5
	shade_x = roundf(180.0 + RADIUS * sin(angle))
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
	angle = 0.0
	charge = 0.0
	charging = false
	live = false
	preview = false
	shade_x = 180.0
	previous_x = shade_x
