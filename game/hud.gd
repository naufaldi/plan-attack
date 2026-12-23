extends CanvasLayer
## Shows the run and the pause state. Main reads the button positions from here.

@onready var safe: Control = $Safe
@onready var pips: Array[Node] = $Safe/Status/Row/Hull.get_children()
@onready var pause_button: Button = $Safe/Pause
@onready var shade: ColorRect = $Shade
@onready var resume_button: Button = $Safe/Resume


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_safe_area)
	_fit_safe_area()


func show_run(encounter: Encounter, paused: bool, resume_held: bool) -> void:
	for i in pips.size():
		pips[i].get_node("Fill").visible = i < encounter.hull
	pause_button.visible = not paused and encounter.outcome == Encounter.Outcome.RUNNING
	shade.visible = paused
	resume_button.visible = paused
	resume_button.set_pressed_no_signal(resume_held)


func pause_rect() -> Rect2:
	return pause_button.get_global_rect()


func resume_rect() -> Rect2:
	return resume_button.get_global_rect()


## The part of the view clear of cutouts, in viewport units.
static func safe_rect(view: Rect2, to_screen: Transform2D, safe_pixels: Rect2) -> Rect2:
	return view.intersection(to_screen.affine_inverse() * safe_pixels)


func _fit_safe_area() -> void:
	var view := get_viewport().get_visible_rect()
	var area := view
	if OS.has_feature("mobile"):
		area = safe_rect(view, get_viewport().get_final_transform(), DisplayServer.get_display_safe_area())
	safe.position = area.position.ceil()
	safe.size = area.end.floor() - safe.position
