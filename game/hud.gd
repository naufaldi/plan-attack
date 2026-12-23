extends CanvasLayer
## Shows the run and the pause state. Main reads the button positions from here.

const MIN_TOUCH_DP := 48.0
## Deadbolt's clamps start this far down the arena. The HUD never covers them.
const CLAMP_TOP := 60.0
const STATUS_TOP := 14.0
const STATUS_BOTTOM := 6.0

var _min_touch := MIN_TOUCH_DP

@onready var safe: Control = $Safe
@onready var status: Control = $Safe/Status
@onready var pips: Array[Node] = $Safe/Status/Row/Hull.get_children()
@onready var pause_button: Button = $Safe/Pause
@onready var gun_label: Label = $Safe/Status/Row/Gun
@onready var shade: ColorRect = $Shade
@onready var resume_button: Button = $Safe/Resume


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_safe_area)
	_fit_safe_area()


func show_run(encounter: Encounter, paused: bool, resume_held: bool, active: bool = true) -> void:
	for i in pips.size():
		pips[i].get_node("Fill").visible = i < encounter.hull
	gun_label.text = "GUN %d" % encounter.rank
	pause_button.visible = active and not paused and encounter.outcome == Encounter.Outcome.RUNNING
	shade.visible = paused
	resume_button.visible = paused
	resume_button.set_pressed_no_signal(resume_held)


func pause_rect() -> Rect2:
	return _touch_rect(pause_button)


func resume_rect() -> Rect2:
	return _touch_rect(resume_button)


## The part of the view clear of cutouts, in viewport units.
static func safe_rect(view: Rect2, to_screen: Transform2D, safe_pixels: Rect2) -> Rect2:
	return view.intersection(to_screen.affine_inverse() * safe_pixels)


func _fit_safe_area() -> void:
	var view := get_viewport().get_visible_rect()
	var area := view
	var units_per_dp := 1.0
	if OS.has_feature("mobile"):
		area = safe_rect(view, get_viewport().get_final_transform(), DisplayServer.get_display_safe_area())
		units_per_dp = DisplayServer.screen_get_dpi() / 160.0 / get_viewport().get_final_transform().get_scale().x
	fit(area, units_per_dp)


## Lays the HUD out in the area clear of cutouts. On a short phone the cutout
## leaves less room above the clamps, so the status moves up, or below the flight
## area when nothing fits there. Pause sits beside the clamps.
func fit(area: Rect2, units_per_dp: float) -> void:
	_min_touch = MIN_TOUCH_DP * units_per_dp
	safe.position = area.position.ceil()
	safe.size = area.end.floor() - safe.position
	var arena_top := floorf((get_viewport().get_visible_rect().size.y - Encounter.ARENA.y) / 2)
	var room := arena_top + CLAMP_TOP - safe.position.y - status.size.y
	if room >= 0:
		status.position.y = minf(room, STATUS_TOP)
	else:
		status.position.y = safe.size.y - status.size.y - STATUS_BOTTOM


## The button, widened where needed to the smallest size a thumb can hit.
func _touch_rect(button: Button) -> Rect2:
	var rect := button.get_global_rect()
	var size := rect.size.max(Vector2(_min_touch, _min_touch))
	var screen := safe.get_global_rect()
	return Rect2((rect.get_center() - size / 2).clamp(screen.position, screen.end - size), size)
