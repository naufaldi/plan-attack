extends CanvasLayer
## Shows the run HUD and the pause overlay, and passes read-only Main state to
## the menu layer. Main reads every button's touch rect from here.

const MIN_TOUCH_DP := 48.0
## The raised clamp reaches y=38 after the crossbar tilts (100 - 18 - 44).
const CLAMP_TOP := 38.0
const STATUS_TOP := 0.0
const STATUS_BOTTOM := 6.0
const STATUS_HEIGHT := 28.0
const HULL_TEX: Texture2D = preload("res://art/hull.png")

var _min_touch := MIN_TOUCH_DP
var _area := Rect2(0, 0, 360, 640)
var _main: Node = null
var _pip_full: AtlasTexture
var _pip_empty: AtlasTexture

@onready var menu: Control = $Menu
@onready var safe: Control = $Safe
@onready var status: Control = $Safe/Status
@onready var band: ColorRect = $Safe/Status/Band
@onready var pips: Array[TextureRect] = [$Safe/Status/Pip1, $Safe/Status/Pip2, $Safe/Status/Pip3]
@onready var pause_button: Button = $Safe/Pause
@onready var gun_label: Label = $Safe/Status/Gun
@onready var stage_label: Label = $Safe/Status/Stage
@onready var shade: ColorRect = $Shade
@onready var resume_button: Button = $Safe/Resume


func _ready() -> void:
	_pip_full = AtlasTexture.new()
	_pip_full.atlas = HULL_TEX
	_pip_full.region = Rect2(16, 0, 16, 10)
	_pip_empty = AtlasTexture.new()
	_pip_empty.atlas = HULL_TEX
	_pip_empty.region = Rect2(0, 0, 16, 10)
	for pip in pips:
		pip.texture = _pip_full
	get_viewport().size_changed.connect(_fit_safe_area)
	_fit_safe_area()


## Called every frame and after every state change in Main.
func refresh(main: Node) -> void:
	_main = main
	var encounter: Encounter = main.encounter
	var paused: bool = main.paused
	var hud_active: bool = main.hud_active()
	status.visible = hud_active and encounter != null
	if encounter != null:
		for i in pips.size():
			pips[i].texture = _pip_full if i < encounter.hull else _pip_empty
		gun_label.text = "GUN %d" % encounter.rank
	pause_button.visible = hud_active and not paused
	shade.visible = paused
	resume_button.visible = paused
	resume_button.set_pressed_no_signal(paused and main._finger != main.NO_FINGER)
	_sync_menu()


func _sync_menu() -> void:
	if _main == null:
		return
	menu.update({
		"screen": _main.screen,
		"fighter_index": _main.fighter_index,
		"gun_mode": _main.gun_mode,
		"scrap_belt_revealed": _main.scrap_belt_revealed,
		"log_open": _main.log_open,
		"log_tab": _main.log_tab,
		"log_sector": _main.log_sector,
		"state_ticks": _main.state_ticks,
		"opening_mode": _main.opening_mode,
		"visible_size": get_viewport().get_visible_rect().size,
		"area": _area,
		"min_touch": _min_touch,
	})


func button_at(at: Vector2) -> StringName:
	return menu.button_at(at)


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
	_area = area
	safe.position = area.position.ceil()
	safe.size = area.end.floor() - safe.position
	band.size = Vector2(safe.size.x, STATUS_HEIGHT)
	gun_label.position.x = roundf(safe.size.x * 0.5 - 30.0)
	stage_label.position.x = safe.size.x - 115.0
	var arena_top := floorf((get_viewport().get_visible_rect().size.y - Encounter.ARENA.y) / 2.0)
	var room := arena_top + CLAMP_TOP - safe.position.y - status.size.y
	if room >= 0:
		status.position.y = minf(room, STATUS_TOP)
	else:
		status.position.y = safe.size.y - status.size.y - STATUS_BOTTOM
	# When the bar moves below the playfield, keep the two pause marks legible
	# against the moving transport windows at the top right.
	$Safe/Pause/Backdrop.visible = room < 0
	_sync_menu()


## The button, widened where needed to the smallest size a thumb can hit.
func _touch_rect(button: Button) -> Rect2:
	var rect := button.get_global_rect()
	var size := rect.size.max(Vector2(_min_touch, _min_touch))
	var screen := safe.get_global_rect()
	return Rect2((rect.get_center() - size / 2).clamp(screen.position, screen.end - size), size)
