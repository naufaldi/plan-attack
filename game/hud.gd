extends CanvasLayer
## Shows the run HUD and the pause overlay, and passes read-only Main state to
## the menu layer. Main reads every button's touch rect from here.

const MIN_TOUCH_DP := 48.0
## The raised clamp reaches y=38 after the crossbar tilts (100 - 18 - 44).
const CLAMP_TOP := 38.0
const STATUS_TOP := 0.0
const STATUS_BOTTOM := 6.0
const STATUS_HEIGHT := 28.0
const Motion := preload("res://motion.gd")
## Ticks a lost hull point and a new gun rank take to cool to their normal color.
const PIP_COOL_TICKS := 20
const GUN_COOL_TICKS := 28
const FADE_TICKS := 12
const HULL_TEX: Texture2D = preload("res://art/hull.png")

var navigation := preload("res://navigation.gd").new()
var _min_touch := MIN_TOUCH_DP
var _area := Rect2(0, 0, 360, 640)
var _main: Node = null
var _pip_full: AtlasTexture
var _pip_empty: AtlasTexture
## What the bar last showed, so it can tint what changed. A new run starts clean.
var _shown: Encounter = null
var _shown_hull := 0
var _shown_rank := 1
var _pip_heat := PackedInt32Array([0, 0, 0, 0, 0])
var _gun_heat := 0

@onready var menu: Control = $Menu
@onready var safe: Control = $Safe
@onready var status: Control = $Safe/Status
@onready var band: ColorRect = $Safe/Status/Band
@onready var pips: Array[TextureRect] = [
	$Safe/Status/Pip1, $Safe/Status/Pip2, $Safe/Status/Pip3, $Safe/Status/Pip4, $Safe/Status/Pip5,
]
@onready var pause_button: Button = $Safe/Pause
@onready var gun_label: Label = $Safe/Status/Gun
@onready var stage_label: Label = $Safe/Status/Stage
@onready var shade: ColorRect = $Shade
@onready var resume_button: Button = $Safe/Resume


func _ready() -> void:
	# The menu also paints the pause actions, above the dimmer but below Resume.
	move_child(shade, 0)
	add_child(navigation)
	pause_button.accessibility_name = "Pause"
	band.draw.connect(_draw_rail_progress)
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
func refresh(main: Node, sync_menu := true) -> void:
	_main = main
	var encounter: Encounter = main.encounter
	var paused: bool = main.paused
	var hud_active: bool = main.hud_active()
	status.visible = hud_active and encounter != null
	if encounter != null:
		band.queue_redraw()
		if encounter != _shown or encounter.hull != _shown_hull:
			for i in pips.size():
				pips[i].visible = i < encounter.max_hull
				pips[i].texture = _pip_full if i < encounter.hull else _pip_empty
		if sync_menu or encounter != _shown or encounter.rank != _shown_rank:
			gun_label.text = "GUN %d" % encounter.rank if main.firing else "OFF"
		if sync_menu or encounter != _shown:
			stage_label.text = "STAGE %d" % (encounter.stage.chapter + 1)
			if main.run_spec != null:
				if main.run_spec.mode == &"daily":
					stage_label.text = "DAILY"
				elif main.run_spec.mode == &"endless":
					# Reserve eight glyphs beside Pause. Cards retain the exact count.
					stage_label.text = "LAP %d" % main.lap if main.lap < 1000 else "LAP 999+"
	if not sync_menu and encounter != null and (encounter.hull != _shown_hull or encounter.rank != _shown_rank):
		navigation.announce_flight(main)
	_tint_changes(encounter)
	pause_button.visible = hud_active and not paused
	shade.visible = paused
	resume_button.visible = paused and not main.confirming_end
	resume_button.set_pressed_no_signal(paused and main._finger != main.NO_FINGER)
	if sync_menu:
		_sync_menu()


## One unpaused tick.
func advance_motion() -> void:
	for i in _pip_heat.size():
		_pip_heat[i] = maxi(_pip_heat[i] - 1, 0)
	_gun_heat = maxi(_gun_heat - 1, 0)
	menu.advance_motion()


## The numbers change at once. Only their color takes time to settle.
func _tint_changes(encounter: Encounter) -> void:
	if encounter != _shown:
		_shown = encounter
		_pip_heat.fill(0)
		_gun_heat = 0
	elif encounter != null:
		for i in range(maxi(encounter.hull, 0), mini(_shown_hull, _pip_heat.size())):
			_pip_heat[i] = PIP_COOL_TICKS
		if encounter.rank > _shown_rank:
			_gun_heat = GUN_COOL_TICKS
	if encounter == null:
		return
	_shown_hull = encounter.hull
	_shown_rank = encounter.rank
	for i in pips.size():
		pips[i].modulate = Color.WHITE.lerp(Color(5.0, 1.7, 1.3), float(_pip_heat[i]) / PIP_COOL_TICKS)
	gun_label.modulate = Color.WHITE.lerp(Color(0.40, 1.05, 0.98), float(_gun_heat) / GUN_COOL_TICKS)
	var strength := 1.0
	if _main.screen == Main.Screen.LAUNCH:
		strength = Motion.unit(_main.state_ticks, FADE_TICKS)
	elif _main.screen == Main.Screen.VICTORY:
		strength = Motion.unit(_main.victory_ticks() - _main.state_ticks, FADE_TICKS)
	status.modulate.a = strength


func _sync_menu() -> void:
	if _main == null:
		return
	var result: Encounter = _main.encounter if _main.screen in [Main.Screen.LOST, Main.Screen.CLEAR] else null
	var lost: bool = result != null and _main.screen == Main.Screen.LOST
	menu.update({
		"paused": _main.paused,
		"reduced_motion": _main.reduced_motion,
		"confirming_end": _main.confirming_end,
		"arcade_page": _main.arcade_page,
		"today": _main.today,
		"run_spec": _main.run_spec,
		"lap": _main.lap,
		"hull": _main.encounter.hull if _main.encounter != null else 0,
		"records": _main.records,
		"arcade_session_only": _main.arcade_session_only,
		"active_color": _main.active_color,
		"color_index": _main.color_index,
		"notes": _main.notes,
		"note_index": _main.note_index,
		"screen": _main.screen,
		"fighter_index": _main.fighter_index,
		"gun_mode": _main.gun_mode,
		"difficulty_index": _main.difficulty_index,
		"stage": _main.briefing(),
		"chapter": _main.chapter_index,
		"run_chapter": _main.run_chapter,
		"chapters_cleared": _main.chapters_cleared,
		"progress": _main.progress,
		"session_only": _main.session_only,
		"clear_result": _main.clear_result,
		"run_ticks": result.ticks + _main.prior_ticks if result != null else 0,
		"damage_source": result.last_damage_source if lost else &"",
		"loss_sector": result.stage.sector_names[result.sector_index()] if lost else "",
		"loss_at_boss": lost and result.phase > Encounter.Phase.CALM,
		"log_open": _main.log_open,
		"log_tab": _main.log_tab,
		"log_sector": _main.log_sector,
		"log_threat": _main.log_threat,
		"state_ticks": _main.state_ticks,
		"opening_mode": _main.opening_mode,
		"visible_size": get_viewport().get_visible_rect().size,
		"area": _area,
		"min_touch": _min_touch,
	})
	navigation.sync(_main, menu, resume_button.get_global_rect())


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
	elif OS.has_feature("web"):
		units_per_dp = _canvas_pixel_ratio() / get_viewport().get_final_transform().get_scale().x
	fit(area, units_per_dp)


## Canvas pixels in one CSS pixel. The website's frame can draw the canvas larger
## than it is shown (T28). Any other page uses the browser's own ratio.
func _canvas_pixel_ratio() -> float:
	var page: JavaScriptObject = JavaScriptBridge.get_interface("breakOrbitPage")
	return float(page.pixelRatio) if page != null else DisplayServer.screen_get_scale()


## Lays the HUD out in the area clear of cutouts. On a short phone the cutout
## leaves less room above the clamps, so the status moves up, or below the flight
## area when nothing fits there. Pause sits beside the clamps.
func fit(area: Rect2, units_per_dp: float) -> void:
	_min_touch = MIN_TOUCH_DP * units_per_dp
	_area = area
	safe.position = area.position.ceil()
	safe.size = area.end.floor() - safe.position
	band.size = Vector2(safe.size.x, STATUS_HEIGHT)
	# Reserve Pause's expanded hit area and both labels first. Trim the
	# two pip atlases equally on compact screens, keeping whole pixels.
	status.size.x = safe.size.x - ceilf(_min_touch) - 6.0
	stage_label.position.x = status.size.x - 76.0
	gun_label.position.x = minf(150.0, stage_label.position.x - 54.0)
	var first := pips[0].position.x
	var width := clampf(floorf((gun_label.position.x - first - 9.0) / pips.size()) - 1.0, 1.0, 16.0)
	_pip_full.region = Rect2(16, 0, width, 10)
	_pip_empty.region = Rect2(0, 0, width, 10)
	for i in pips.size():
		pips[i].position.x = first + i * (width + 1.0)
		pips[i].size.x = width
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


## Time to the boss, measured from the first interactive tick. Keep the
## lock inside the same 28-unit band so it follows cutout avoidance.
func _draw_rail_progress() -> void:
	if _main == null or _main.encounter == null:
		return
	var flight: Encounter = _main.encounter
	var stage := flight.stage
	var width := band.size.x - 32.0
	var arrival := maxi(1, stage.calm_tick)
	# The fourth short segment is the physical stop at the boss. The
	# separate lock stays hollow through both harmless practice stripes.
	var travel := width - 18.0
	var progress := clampf(float(flight.ticks) / arrival, 0.0, 1.0)
	var playhead := 9.0 + floorf(travel * progress)
	if flight.sector_index() == 3:
		playhead = 9.0 + width
	for i in 4:
		var start := 9.0 + floorf(travel * stage.sector_ticks[i] / stage.sector_ticks[3])
		var next := 9.0 + width if i == 3 else 9.0 + floorf(travel * stage.sector_ticks[i + 1] / stage.sector_ticks[3])
		var stop := next - 3.0
		band.draw_rect(Rect2(start, 25, stop - start, 1), Color("7592aa"))
		var filled := clampf(playhead - start, 0.0, stop - start)
		if filled > 0:
			band.draw_rect(Rect2(start, 24, filled, 3), Color("64f8cc"))
	if flight.sector_index() < 3:
		band.draw_rect(Rect2(playhead - 1, 23, 3, 5), Color("ffeed0"))
	var lock := Vector2(11 + width, 23)
	band.draw_rect(Rect2(lock, Vector2(8, 5)), Color("ffca74"))
	if flight.ticks < stage.clamps_tick:
		band.draw_rect(Rect2(lock + Vector2(2, 0), Vector2(4, 3)), Color("040e1b"))
