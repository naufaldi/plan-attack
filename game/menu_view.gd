extends Control
## Draws the menu and result screens and keeps their touch rects. Text and
## crisp chrome live here; the world behind them is drawn by arena_view.

const LogBook := preload("res://field_log.gd")
const Arcade := preload("res://arcade_view.gd")
const MODE_ICONS: Texture2D = preload("res://art/gun_select.png")
const VIPER_ICONS: Texture2D = preload("res://art/viper_guns.png")
const PILOT_LOG: Texture2D = preload("res://art/logbook.png")
const LEVEL_ACTIONS: Array[StringName] = [&"easy", &"normal", &"hard"]
const MODE_ACTIONS: Array[StringName] = [&"mode_0", &"mode_1"]
const PIN_ACTIONS := [&"sector_0", &"sector_1", &"sector_2", &"sector_3"]
const LOG_ACTIONS := [&"route", &"craft", &"threats"]
const PIN_ANCHORS := [Vector2(-111, 62), Vector2(111, 19), Vector2(-111, -48), Vector2(116, -101)]

const Art := preload("res://pixel_art.gd")
const ChapterArt := preload("res://campaign_art.gd")
const Motion := preload("res://motion.gd")

# Motion (T26). Every action and touch rect is final on the tap, and so is the face
# drawn on it. Only copy, marks and light travel, under and around the controls.
const PAGE_TICKS := 9
const PIN_TICKS := 7
const PRESS_TICKS := 6
const PRESS_DEPTH := 3.0
const NAME_TICKS := 8
const CONTENT_TICKS := 8

const FONT: Font = preload("res://art/orbit_relay.ttf")
const TEX_EMBLEMS: Texture2D = preload("res://art/emblems.png")
const EMBLEM_FRAME := Vector2i(64, 56)
const EMBLEM_PIVOT := Vector2(32.0, 28.0)

const IVORY := Color("ffeed0")
const INK := Color("03070f")
const PANEL := Color("071427")
const PANEL_DARK := Color("0b1d30")
const STEEL := Color("486273")
const STEEL_LINE := Color("29455c")
const MINT := Color("64f8cc")
const AMBER := Color("f6a938")
const MUTED := Color("b9c7d4")
const DEEP_SHADOW := Color("020810")

## Tuning of the selected difficulty, for the map and Field Log to quote.
var _stage: LaunchRail = null
var gun_mode := 0
var difficulty_index := 1
var log_open := false
var log_tab := 0
var log_sector := 0
var log_threat: StringName = LogBook.FIRST_THREAT
var _log_box := Rect2()
var _page := Rect2()
var _brief := Rect2()
var _layout_key: Array = []
var _state: Dictionary

var screen: int = 0
var selected_fighter: int = 0
## Chapter on the map, chapter of the last run, and how many are cleared.
var chapter := 0
var run_chapter := 0
var chapters_cleared := 0
var session_only := false
var damage_source: StringName = &""
var loss_sector := ""
var _progress: Progress
var _clear_result: Dictionary
var _run_ticks := 0
var lost_ready: bool = false
var opening_mode: bool = false
var state_ticks: int = 0
var lost_hold_ticks: int = 48
var visible_size: Vector2 = Vector2(360, 640)
var area: Rect2 = Rect2(0, 0, 360, 640)
var min_touch: float = 48.0
var own: bool = true  # false when the game runs a debug-only route

## The hangar window. ArenaView draws the craft inside it.
var bay_rect := Rect2()
var _name_row := Rect2()
var _notes := Rect2()
var _bars := Rect2()
var _gun_copy := Rect2()
var _level_copy := Rect2()
var map_scope: Rect2 = Rect2()

var _visual: Dictionary = {}
var _hit: Dictionary = {}
var _order: Array[StringName] = []

var _page_key: Array = []
var _page_tick := 0
var _page_from := Vector2.ZERO
## How far the page's copy still is from its place. Never applied to a control.
var _drift := Vector2.ZERO
var _press: Dictionary[StringName, int] = {}
var _name_side := 0
var _name_tick := NAME_TICKS
var _content_side := 0
var _content_tick := CONTENT_TICKS
var _profile_tick := CONTENT_TICKS
## Steps shown on HULL, SPEED, FIREPOWER and COVERAGE.
var _steps := PackedInt32Array([0, 0, 0, 0])
var _step_tick := 0
var _marks: Dictionary[StringName, Motion.Glider] = {
	&"name": Motion.Glider.new(), &"gun": Motion.Glider.new(), &"level": Motion.Glider.new(),
	&"tab": Motion.Glider.new(), &"tile": Motion.Glider.new(),
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Called by HUD every refresh with read-only state from Main.
func update(state: Dictionary) -> void:
	# The shooting previews live in ArenaView. Static log text needs layout only
	# on a page, selection or viewport change, never for every physics tick.
	var reveal_loss: bool = state.screen == Main.Screen.LOST and state.state_ticks >= lost_hold_ticks
	var key: Array = [
		state.get("reduced_motion", false), state.arcade_page, state.today, state.run_spec, state.lap, state.paused, state.confirming_end,
		state.arcade_session_only, state.active_color, state.color_index, state.notes.enabled,
		state.note_index, state.notes.rows.size(),
		state.screen, state.fighter_index, state.chapter, state.run_chapter, state.chapters_cleared,
		state.run_ticks, state.loss_sector, state.loss_at_boss,
		state.session_only, state.damage_source, reveal_loss, state.opening_mode, state.visible_size,
		state.area, state.min_touch, state.gun_mode, state.difficulty_index, state.log_open, state.log_tab, state.log_sector, state.log_threat,
	]
	if _layout_key == key:
		return
	var resized: bool = _layout_key.is_empty() or visible_size != state.visible_size or area != state.area
	var old_tab := log_tab
	var old_threat := log_threat
	_layout_key = key
	_state = state
	gun_mode = state.gun_mode
	difficulty_index = state.difficulty_index
	_stage = state.stage
	log_open = state.log_open
	log_tab = state.log_tab
	log_sector = state.log_sector
	log_threat = state.log_threat
	screen = int(state.screen)
	selected_fighter = int(state.fighter_index)
	chapter = int(state.chapter)
	run_chapter = int(state.run_chapter)
	chapters_cleared = int(state.chapters_cleared)
	session_only = state.session_only
	damage_source = state.damage_source
	loss_sector = state.loss_sector
	_progress = state.progress
	_clear_result = state.clear_result
	_run_ticks = state.run_ticks
	state_ticks = int(state.state_ticks)
	lost_ready = reveal_loss
	opening_mode = bool(state.opening_mode)
	visible_size = state.visible_size
	area = state.area
	min_touch = float(state.min_touch)
	_layout()
	_start_motion(resized, old_tab, old_threat)
	queue_redraw()


## Works out what this change should move. A new page fades up while its copy slides
## in from the side it lies on: the map is to the right of the hangar, and the log
## rises over the map.
func _start_motion(resized: bool, old_tab: int, old_threat: StringName) -> void:
	if _state.paused:
		# Show pause immediately without advancing or resetting the flight fade.
		modulate.a = 1.0
		return
	var page := [screen, log_open, lost_ready, _state.arcade_page]
	var turned := page != _page_key
	if turned:
		var from: int = _page_key[0] if not _page_key.is_empty() else -1
		var closed: bool = not _page_key.is_empty() and _page_key[1] and not log_open
		_page_from = Vector2(0.0, 10.0)
		if screen == 0:
			_page_from = Vector2(-14.0 if from == 1 else 0.0, 0.0)
		elif from == 0:
			_page_from = Vector2(14.0, 0.0)
		elif closed:
			_page_from = Vector2(0.0, -10.0)
		_page_key = page
		_page_tick = 0
		_press.clear()
		_name_tick = NAME_TICKS
		_content_tick = CONTENT_TICKS
		_profile_tick = CONTENT_TICKS
		_steps = _step_goals()
	elif log_open and log_tab != old_tab:
		_content_side = signi(log_tab - old_tab)
		_content_tick = 0
	elif log_threat != old_threat:
		_profile_tick = 0
	if _state.get("reduced_motion", false):
		resized = true
		_name_tick = NAME_TICKS
		_content_tick = CONTENT_TICKS
		_profile_tick = CONTENT_TICKS
		_steps = _step_goals()
	if resized or _state.arcade_page != &"":
		_page_tick = PAGE_TICKS + 8
	var snap := turned or resized
	match screen:
		0 when _state.arcade_page == &"":
			_marks.name.send(Rect2(_name_mark(selected_fighter) - Vector2(0, 2), Vector2(16, 6)), snap)
			_marks.gun.send(_choice_bar(MODE_ACTIONS[gun_mode]), snap)
			_marks.level.send(_choice_bar(LEVEL_ACTIONS[difficulty_index]), snap)
		1:
			if log_open:
				_marks.tab.send(visual_rect(LOG_ACTIONS[log_tab]), snap)
				if log_tab == 2:
					_marks.tile.send(visual_rect(log_threat), snap or old_tab != 2)
	_pose()


## One unpaused tick.
func advance_motion() -> void:
	var paging := _page_tick < PAGE_TICKS + 8
	# The fade needs no redraw. The copy asks for its own in _pose().
	var moving := (paging and screen == 1 and not log_open) or not _press.is_empty() or _name_tick < NAME_TICKS \
		or _content_tick < CONTENT_TICKS or _profile_tick < CONTENT_TICKS
	_page_tick = mini(_page_tick + 1, PAGE_TICKS + 8)
	_name_tick = mini(_name_tick + 1, NAME_TICKS)
	_content_tick = mini(_content_tick + 1, CONTENT_TICKS)
	_profile_tick = mini(_profile_tick + 1, CONTENT_TICKS)
	for action: StringName in _press.keys():
		_press[action] -= 1
		if _press[action] <= 0:
			_press.erase(action)
	for glider: Motion.Glider in _marks.values():
		moving = glider.step() or moving
	if screen == 0:
		var goals := _step_goals()
		if _steps != goals:
			moving = true
			_step_tick += 1
			if _step_tick % 2 == 0:
				for i in 4:
					_steps[i] += signi(goals[i] - _steps[i])
	if paging:
		_pose()
	if moving:
		queue_redraw()


func _pose() -> void:
	var t := Motion.ease_out(Motion.unit(_page_tick + 1, PAGE_TICKS + 1))
	modulate.a = t
	var drift := (_page_from * (1.0 - t)).round()
	if drift != _drift:
		_drift = drift
		queue_redraw()


## What is drawn next rides in with the page. Always follow it with _hold().
func _ride() -> void:
	draw_set_transform(_drift)


## What is drawn next stays put: controls, their marks and the bay.
func _hold() -> void:
	draw_set_transform(Vector2.ZERO)


## The control under the thumb is pushed down on the same tick.
func press(action: StringName) -> void:
	if _visual.has(action):
		_press[action] = PRESS_TICKS
		queue_redraw()


## The name slides in from the side the new craft comes from.
func turn(side: int) -> void:
	_name_side = side
	_name_tick = 0


## The face as drawn. A press lowers its top edge only, so it never leaves the
## touch area.
func face_rect(action: StringName) -> Rect2:
	var rect := visual_rect(action)
	var depth := ceilf(PRESS_DEPTH * _press.get(action, 0) / PRESS_TICKS)
	return rect.grow_side(SIDE_TOP, -depth)


func _name_mark(index: int) -> Vector2:
	var center := _name_row.get_center()
	return Vector2(center.x - 26.0 + 18.0 * index, center.y + 18.0).round()


func _choice_bar(action: StringName) -> Rect2:
	var r := visual_rect(action)
	return Rect2(r.position.x + 10, r.end.y - 7, r.size.x - 20, 3)


func _step_goals() -> PackedInt32Array:
	var fighter := Main.FIGHTERS[selected_fighter]
	return PackedInt32Array([fighter.max_hull, fighter.speed_rating(), fighter.firepower(gun_mode), fighter.coverage_rating(gun_mode)])


func _layout() -> void:
	_visual.clear()
	_hit.clear()
	_order.clear()
	bay_rect = Rect2()
	map_scope = Rect2()
	if _state.paused or _state.arcade_page != &"" or (_challenge() and screen in [Main.Screen.LOST, Main.Screen.CLEAR]):
		Arcade.layout(self, _state)
		return
	match screen:
		0:  # FIGHTER
			_layout_fighter()
		1:  # MAP
			_layout_map()
		5:  # LOST
			_layout_lost()
		6:  # CLEAR
			_layout_clear()


func _register(action: StringName, rect: Rect2) -> void:
	_visual[action] = rect
	var size: Vector2 = rect.size.max(Vector2(min_touch, min_touch))
	var expanded := Rect2(rect.get_center() - size / 2.0, size)
	expanded.position = expanded.position.clamp(area.position, area.end - size)
	_hit[action] = expanded
	_order.append(action)


func _menu_bounds() -> Rect2:
	# Center the optional pages in the usable height, leaving room for the
	# sky above and below on tall phones.
	var size := area.size.min(Vector2(360.0, 724.0))
	return Rect2((area.get_center() - size / 2.0).round(), size)


## Rows stack up from Choose and Arcade. The bay takes whatever height is left.
func _layout_fighter() -> void:
	var frame := _menu_bounds()
	var left := frame.position.x + 12.0
	var width := frame.size.x - 24.0
	var row := maxf(ceilf(min_touch), 48.0)
	var y := frame.end.y - 14.0 - maxf(row, 52.0)
	var primary := floorf(width * 0.58)
	_register(&"choose", Rect2(left, y, primary, maxf(row, 52.0)))
	_register(&"arcade", Rect2(left + primary + 10, y, width - primary - 10, maxf(row, 52.0)))
	y -= 9.0 + row
	var third := floorf((width - 16.0) / 3.0)
	for i in LEVEL_ACTIONS.size():
		_register(LEVEL_ACTIONS[i], Rect2(left + i * (third + 8.0), y, third, row))
	_level_copy = Rect2(left, y - 17.0, width, 15.0)
	y = _level_copy.position.y - 3.0 - row
	var half := floorf((width - 8.0) / 2.0)
	for i in MODE_ACTIONS.size():
		_register(MODE_ACTIONS[i], Rect2(left + i * (half + 8.0), y, half, row))
	_gun_copy = Rect2(left, y - 33.0, width, 31.0)
	_bars = Rect2(left, _gun_copy.position.y - 37.0, width, 33.0)
	_notes = Rect2(left, _bars.position.y - 18.0, width, 14.0)
	var arrow := maxf(row, 52.0)
	y = _notes.position.y - 2.0 - row
	_name_row = Rect2(left + arrow, y, width - 2.0 * arrow, row)
	_register(&"prev", Rect2(left, y, arrow, row))
	_register(&"next", Rect2(left + width - arrow, y, arrow, row))
	_register(&"guide", Rect2(left + width - 113, frame.position.y + 3, 113, 26))
	var top := frame.position.y + 33.0
	bay_rect = Rect2(left, top, width, y - 5.0 - top)


## Launch stays above the Choose button of the hangar before it, and Map on the clear
## screen stays above Launch, so a double tap on either cannot start a flight.
func _launch_top() -> float:
	return _menu_bounds().end.y - maxf(min_touch, 56.0) - 101.0


func _layout_map() -> void:
	var frame := _menu_bounds()
	var y := frame.position.y
	var edge := frame.position.x + 12.0
	var width := frame.size.x - 24.0
	var h := maxf(min_touch, 56.0)
	var actions_y := _launch_top()
	var top := y + (124.0 if frame.size.y > 600 else 108.0)
	_brief = Rect2(edge, y + 61.0, width, top - y - 64.0)
	map_scope = Rect2(frame.position.x, top, frame.size.x, actions_y - top - 34.0)
	if log_open:
		_layout_log(frame)
		return
	_register(&"back", Rect2(edge, y + 10.0, 74.0, 42.0))
	var arrow := maxf(ceilf(min_touch), 48.0)
	var arrow_y := y + 31.0 - arrow / 2.0
	_register(&"chapter_next", Rect2(edge + width - arrow, arrow_y + 3.0, arrow, arrow - 6.0))
	_register(&"chapter_prev", Rect2(edge + 80.0, arrow_y + 3.0, arrow, arrow - 6.0))
	if not is_open():
		_register(&"launch", Rect2(edge, actions_y, width, h))
		return
	var log_w := floorf(width * 0.32)
	_register(&"log", Rect2(edge, actions_y, log_w, h))
	_register(&"launch", Rect2(edge + log_w + 10, actions_y, width - log_w - 10, h))
	for i in PIN_ACTIONS.size():
		var pin: Vector2 = map_scope.get_center().round() + PIN_ANCHORS[i]
		var size := Vector2(84 if i < 3 else 76, 44)
		_register(PIN_ACTIONS[i], Rect2(pin - size * 0.5, size))


func is_open() -> bool:
	return chapter <= chapters_cleared


func _layout_log(frame: Rect2) -> void:
	_log_box = frame.grow(-9.0)
	var edge := _log_box.position + Vector2(10, 11)
	var tab_h := maxf(min_touch, 48.0)
	_register(&"close", Rect2(_log_box.end.x - 98.0, edge.y, 86.0, tab_h))
	var tab_w := floorf((_log_box.size.x - 32.0) / 3.0)
	var top := edge.y + tab_h + 10
	for i in LOG_ACTIONS.size():
		_register(LOG_ACTIONS[i], Rect2(edge.x + (tab_w + 6.0) * i, top, tab_w, tab_h))
	var content_y := top + tab_h + 10.0
	_page = Rect2(edge.x, content_y, _log_box.size.x - 20, _log_box.end.y - content_y - 9)
	if log_tab == 2:
		var slots := LogBook.threat_rects(_page, min_touch, chapter)
		for action: StringName in slots:
			_register(action, slots[action])


func _layout_lost() -> void:
	var panel_w: float = minf(296.0, area.size.x - 32.0)
	var panel_h: float = 222.0 if opening_mode else 326.0
	var cy: float = area.position.y + area.size.y * 0.46
	var panel := Rect2(area.position.x + (area.size.x - panel_w) / 2.0, cy - panel_h / 2.0, panel_w, panel_h)
	_hit[&"_panel"] = panel
	var retry_y: float = panel.position.y + (104.0 if opening_mode else 170.0)
	_register(&"retry", Rect2(panel.position.x + (panel_w - 220.0) / 2.0, retry_y, 220.0, 56.0))
	if not opening_mode:
		_register(&"map", Rect2(panel.position.x + (panel_w - 120.0) / 2.0, retry_y + 74.0, 120.0, 46.0))


func _layout_clear() -> void:
	var panel_w: float = minf(304.0, area.size.x - 28.0)
	var panel_h: float = 416.0
	var cy: float = area.position.y + area.size.y * 0.5
	# The lower row leads back to the map. Keep its whole touch area above Launch.
	var row_end := 362.0 + maxf(min_touch, 56.0) / 2.0
	var top: float = maxf(area.position.y + 12.0, minf(cy - panel_h / 2.0, _launch_top() - row_end))
	var panel := Rect2(area.position.x + (area.size.x - panel_w) / 2.0, top, panel_w, panel_h)
	_hit[&"_panel"] = panel
	var x := panel.position.x + (panel_w - 220.0) / 2.0
	var y := panel.position.y + 258.0
	if run_chapter + 1 < ChapterCatalog.count():
		# A second tap on Next must also miss the pins on both sides of the new map.
		_register(&"replay", Rect2(x - 12.0, y + 14.0, 116.0, 48.0))
		_register(&"map", Rect2(x + 116.0, y + 14.0, 116.0, 48.0))
		_register(&"next", Rect2(x, y + 76.0, 220.0, 56.0))
	else:
		_register(&"replay", Rect2(x, y + 7, 220.0, 56.0))
		_register(&"map", Rect2(x + 50.0, y + 80.0, 120.0, 48.0))


## Returns the action whose touch rect contains at (viewport units), or &"".
func button_at(at: Vector2) -> StringName:
	if screen == 5 and not lost_ready:
		return &""
	for action in _order:
		if _hit.has(action) and (_hit[action] as Rect2).has_point(at):
			return action
	return &""


func visual_rect(action: StringName) -> Rect2:
	return _visual.get(action, Rect2())


func hit_rect(action: StringName) -> Rect2:
	return _hit.get(action, Rect2())


func panel_rect() -> Rect2:
	return _hit.get(&"_panel", Rect2())


func _challenge() -> bool:
	return _state.run_spec != null and _state.run_spec.mode != &"campaign"


func _draw() -> void:
	if _state.is_empty():
		return
	if _state.paused or _state.arcade_page != &"" or (_challenge() and screen in [Main.Screen.LAUNCH, Main.Screen.LOST, Main.Screen.CLEAR]):
		Arcade.paint(self, _state)
		return
	match screen:
		0:
			_draw_fighter()
		1:
			_draw_map()
		5:
			_draw_lost()
		6:
			_draw_clear()


# ---- drawing helpers -------------------------------------------------------

func _text_in(text: String, rect: Rect2, size: int, color: Color, centered: bool = true) -> void:
	Art.text_in(self, FONT, text, rect, size, color, centered)


## Primary action: generous cream slab with dark letters, cut corners, ink
## outline and a small amber hardware lip. Secondary: dark framed slab.
func _draw_button(action: StringName, label: String, primary: bool, preferred_size: int = 18) -> void:
	var housing: Rect2 = _visual[action]
	var rect := face_rect(action)
	var cut := 5.0
	if primary:
		Art.fill_cut(self, Rect2(housing.position + Vector2(0.0, 4.0), housing.size), cut, Color("8a5518"))
		Art.fill_cut(self, rect, cut, IVORY)
		Art.stroke_cut(self, rect, cut, INK, 2.0)
		draw_line(Vector2(rect.position.x + cut + 2.0, rect.position.y + 2.0),
			Vector2(rect.end.x - cut - 2.0, rect.position.y + 2.0), Color("fff9e8"), 1.0)
		draw_rect(Rect2(rect.position.x + 8.0, rect.end.y - 7.0, 12.0, 2.0), AMBER)
		draw_rect(Rect2(rect.end.x - 20.0, rect.end.y - 7.0, 12.0, 2.0), AMBER)
		var size := Art.fit_size(FONT, label, preferred_size, rect.size.x - 36.0)
		_text_in(label, rect, size, INK)
	else:
		Art.fill_cut(self, Rect2(housing.position + Vector2(0.0, 3.0), housing.size), cut, DEEP_SHADOW)
		Art.fill_cut(self, rect, cut, PANEL_DARK)
		Art.stroke_cut(self, rect, cut, STEEL, 2.0)
		var size2 := Art.fit_size(FONT, label, preferred_size, rect.size.x - 24.0)
		_text_in(label, rect, size2, IVORY)


## Dark chamfered panel with an ink shadow, steel edge and a small amber tab.
func _draw_panel(rect: Rect2, cut: float = 8.0, edge: Color = STEEL) -> void:
	Art.fill_cut(self, Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), cut, DEEP_SHADOW)
	Art.fill_cut(self, rect, cut, PANEL)
	Art.stroke_cut(self, rect, cut, edge, 2.0)
	draw_rect(Rect2(rect.position.x + 5.0, rect.position.y + 9.0, 3.0, 18.0), AMBER)


# ---- FIGHTER ---------------------------------------------------------------

func _draw_fighter() -> void:
	var fighter := Main.FIGHTERS[selected_fighter]
	var frame := _menu_bounds()
	# The bay is part of the world, so its frame never moves.
	var bay := bay_rect
	Art.stroke_cut(self, bay, 8.0, MINT, 2.0)
	draw_rect(Rect2(bay.position + Vector2(12, 4), Vector2(14, 3)), AMBER)
	draw_rect(Rect2(bay.end - Vector2(26, 7), Vector2(14, 3)), AMBER)

	_draw_button(&"guide", "HOW TO PLAY", false, 13)
	var row := Rect2(bay.position.x, frame.position.y + 1, bay.size.x - 118, 16)
	_text_in("CHOOSE YOUR FIGHTER", row, 14, IVORY, false)
	row.position.y += 14
	var hint := "SAVE UNAVAILABLE / SESSION ONLY" if session_only else "ARROWS OR DRAG TO MOVE"
	_text_in(hint, row, Art.fit_size(FONT, hint, 11, row.size.x), AMBER if session_only else MINT, false)
	_ride()
	var center := _name_row.get_center()
	var slide := roundf(_name_side * 14.0 * (1.0 - Motion.ease_out(Motion.unit(_name_tick, NAME_TICKS))))
	_text_in(fighter.title, Rect2(_name_row.position.x + slide, center.y - 23.0, _name_row.size.x, 24.0),
		Art.fit_size(FONT, fighter.title, 22, _name_row.size.x - 12.0), IVORY)
	_text_in(fighter.role, Rect2(_name_row.position.x, center.y + 1.0, _name_row.size.x, 13.0), 12, AMBER)
	for i in Main.FIGHTERS.size():
		draw_rect(Rect2(_name_mark(i), Vector2(16, 4)), STEEL_LINE)
	draw_rect(_marks.name.now(), MINT)

	# What it is good at, beside what to watch out for.
	var plus := "+ " + fighter.strength
	var minus := "- " + fighter.weakness
	var gap := 16.0
	var size := 11
	while size > 8 and Art.text_width(FONT, plus, size) + gap + Art.text_width(FONT, minus, size) > _notes.size.x:
		size -= 1
	var plus_w := Art.text_width(FONT, plus, size)
	var x := _notes.get_center().x - (plus_w + gap + Art.text_width(FONT, minus, size)) / 2.0
	_text_in(plus, Rect2(x, _notes.position.y, plus_w, _notes.size.y), size, MINT, false)
	_text_in(minus, Rect2(x + plus_w + gap, _notes.position.y, 200.0, _notes.size.y), size, Color("ff9b84"), false)

	var firepower := fighter.firepower(gun_mode)
	var coverage := fighter.coverage_rating(gun_mode)
	_draw_bar(0, "HULL", str(fighter.max_hull))
	_draw_bar(1, "SPEED", "%d%%" % fighter.speed_percent)
	_draw_bar(2, "FIREPOWER", str(firepower))
	_draw_bar(3, "COVERAGE", "SLIM" if coverage < 2 else ("MID" if coverage < 4 else "WIDE"))

	var copy := _gun_copy
	_text_in(fighter.mode_tip(gun_mode), Rect2(copy.position.x, copy.position.y, copy.size.x, 16), 12, IVORY)
	_text_in(fighter.fire_line(gun_mode), Rect2(copy.position.x, copy.position.y + 15, copy.size.x, 15), 11, MUTED)
	_draw_caption(Main.DIFFICULTIES[difficulty_index].hint, _level_copy)
	_hold()

	_draw_arrow(&"prev", -1, true)
	_draw_arrow(&"next", 1, true)
	for mode in MODE_ACTIONS.size():
		var r := _draw_choice(MODE_ACTIONS[mode], mode == gun_mode, MINT, Color("0b3437"))
		var icons := VIPER_ICONS if selected_fighter == 2 else MODE_ICONS
		Art.frame(self, icons, Vector2i(24, 24), mode + (0 if selected_fighter == 2 else selected_fighter * 2), 0,
			Vector2(12, 12), r.get_center() + Vector2(-42, 0))
		_text_in(fighter.mode_title(mode), Rect2(r.position.x + 28, r.position.y, r.size.x - 28, r.size.y), 15,
			MINT if mode == gun_mode else IVORY)
	draw_rect(_marks.gun.now(), MINT)
	for level in LEVEL_ACTIONS.size():
		var r := _draw_choice(LEVEL_ACTIONS[level], level == difficulty_index, AMBER, Color("3a2810"))
		_text_in(Main.DIFFICULTIES[level].title, r, 15, Color("ffd68c") if level == difficulty_index else IVORY)
	draw_rect(_marks.level.now(), AMBER)
	_draw_button(&"choose", "CHOOSE", true, 20)
	_draw_button(&"arcade", "ARCADE", false, 17)


## A stepped arrow on a dark slab, drawn on the pixel grid. An arrow with nowhere to
## go is dim.
func _draw_arrow(action: StringName, side: int, live: bool) -> void:
	var r := face_rect(action) if live else visual_rect(action)
	if live:
		Art.fill_cut(self, Rect2(visual_rect(action).position + Vector2(0, 3), visual_rect(action).size), 6.0, DEEP_SHADOW)
	Art.fill_cut(self, r, 6.0, PANEL_DARK if live else Color(PANEL_DARK, 0.55))
	Art.stroke_cut(self, r, 6.0, STEEL if live else STEEL_LINE, 2.0)
	var tip := r.get_center().round() + Vector2(6 * side, 0)
	for k in 9:
		for v in [-k, k]:
			draw_rect(Rect2(tip + Vector2(-k * side - 2, v - 1), Vector2(5, 3)), IVORY if live else STEEL_LINE)


## A selector button. The chosen one is filled, bright-edged and tabbed, so it
## reads without color. The tab is drawn last, because it travels between buttons.
func _draw_choice(action: StringName, chosen: bool, ink: Color, fill: Color) -> Rect2:
	var r := face_rect(action)
	Art.fill_cut(self, r, 6, fill if chosen else PANEL_DARK)
	Art.stroke_cut(self, r, 6, ink if chosen else STEEL, 3.0 if chosen else 2.0)
	return r


func _draw_caption(text: String, row: Rect2) -> void:
	var pad := ceilf(Art.text_width(FONT, text, 11) / 2.0) + 9.0
	var middle := row.get_center().round()
	_text_in(text, row, 11, MUTED)
	draw_rect(Rect2(row.position.x, middle.y, middle.x - pad - row.position.x, 1), STEEL_LINE)
	draw_rect(Rect2(middle.x + pad, middle.y, row.end.x - middle.x - pad, 1), STEEL_LINE)


## One of four stats in two columns: name, five steps, real value.
func _draw_bar(index: int, label: String, value: String) -> void:
	var steps := _steps[index]
	var cell := floorf((_bars.size.x - 14.0) / 2.0)
	var at := _bars.position + Vector2((index % 2) * (cell + 14.0), 17.0 * floori(index / 2.0))
	_text_in(label, Rect2(at, Vector2(66, 16)), 10, MUTED, false)
	for i in 5:
		var step := Rect2(at + Vector2(66 + i * 12, 3), Vector2(10, 10))
		draw_rect(step, Color("050d18"))
		draw_rect(step.grow(-1.0), MINT if i < steps else Color("1b3346"))
		if i < steps:
			draw_rect(Rect2(step.position + Vector2(1, 1), Vector2(8, 2)), Color("cdffe6"))
	_text_in(value, Rect2(at.x + 128, at.y, cell - 128, 16), 11, IVORY, false)


# ---- MAP -------------------------------------------------------------------

const MEDALS := [
	[Progress.UNTOUCHED, "UNTOUCHED", "NO HULL HITS"],
	[Progress.FULLY_CHARGED, "FULLY CHARGED", "BOTH CELLS"],
	[Progress.STOCK_GUNS, "STOCK GUNS", "END AT RANK 1"],
]


static func _time(ticks: int) -> String:
	if ticks == 0:
		return "--:--.--"
	return "%d:%02d.%02d" % [ticks / 3600, ticks / 60 % 60, ticks % 60 * 100 / 60]


func _draw_records(frame: Rect2, y: float, loadout: String) -> void:
	var record := _progress.record_for(chapter, difficulty_index)
	var row := Rect2(frame.position.x + 12, y, frame.size.x - 24, 18)
	draw_rect(Rect2(row.position - Vector2(2, 2), Vector2(row.size.x + 4, 80)), Color("041224"))
	var line := "SESSION ONLY  /  " if session_only else ""
	line += loadout
	_text_in(line, row, Art.fit_size(FONT, line, 12, row.size.x), AMBER if session_only else IVORY)
	row.position.y += 19
	_draw_caption("BEST %s  /  CUMULATIVE GRADE %s" % [_time(record.best_ticks), ArcadeRecords.grade(record)], row)
	var w := floorf(row.size.x / 3)
	for i in MEDALS.size():
		var medal: Array = MEDALS[i]
		var earned := (int(record.medals) & int(medal[0])) != 0
		var box := Rect2(row.position.x + w * i, y + 42, w, 17)
		var name: String = ("+ " if earned else "") + medal[1]
		_text_in(name, box, Art.fit_size(FONT, name, 11, w - 4), MINT if earned else AMBER)
		box.position.y += 17
		var goal: String = "EARNED" if earned else medal[2]
		_text_in(goal, box, Art.fit_size(FONT, goal, 11, w - 4), MUTED)


func _draw_map() -> void:
	if log_open:
		_draw_log()
		return
	var frame := _menu_bounds()
	_ride()
	var story: Dictionary = LogBook.story(chapter)
	var open := is_open()
	var prev := visual_rect(&"chapter_prev")
	var title := Rect2(prev.end.x + 3.0, frame.position.y + 12.0,
		visual_rect(&"chapter_next").position.x - prev.end.x - 6.0, 22.0)
	var slide := roundf(_name_side * 10.0 * (1.0 - Motion.ease_out(Motion.unit(_name_tick, NAME_TICKS))))
	_text_in(_stage.title, Rect2(title.position + Vector2(slide, 0), title.size),
		Art.fit_size(FONT, _stage.title, 17, title.size.x), IVORY)
	_text_in("STAGE %d OF %d" % [chapter + 1, ChapterCatalog.count()], Rect2(title.position + Vector2(0, 22), Vector2(title.size.x, 14)), 10, AMBER)
	_draw_panel(_brief, 6.0, STEEL)
	var order: String = story.order if open else "NO SIGNAL YET."
	var line: String = story.need if open else "CLEAR %s TO OPEN." % LogBook.story(chapter - 1).title
	var size := Art.fit_size(FONT, line, 14, _brief.size.x - 26.0)
	size = Art.fit_size(FONT, order, size, _brief.size.x - 26.0)
	var y := _brief.get_center().y
	_text_in(order, Rect2(_brief.position.x, y - 20, _brief.size.x, 19), size, MINT if open else AMBER)
	_text_in(line, Rect2(_brief.position.x, y, _brief.size.x, 19), size, IVORY)

	var mid := frame.get_center().x
	var eta_y := visual_rect(&"launch").position.y - 29
	var arrival := _stage.boss_title + " " + _stage.sector_labels[3] if open else "SOMEONE IS OUT THERE"
	_text_in(arrival, Rect2(mid - 159, eta_y, 150, 21), Art.fit_size(FONT, arrival, 13, 148), MUTED)
	draw_rect(Rect2(mid - 2, eta_y + 9, 4, 4), STEEL)
	_text_in("FIGHT %d:%02d" % [_stage.clamps_tick / 3600, _stage.clamps_tick / 60 % 60], Rect2(mid + 13, eta_y, 144, 21), 13, AMBER)

	var row_y := visual_rect(&"launch").end.y + 20.0
	var x := frame.position.x + 18.0
	var ship := Main.FIGHTERS[selected_fighter]
	var loadout := "%s  /  %s  /  %s" % [ship.title, ship.mode_title(gun_mode),
		Main.DIFFICULTIES[difficulty_index].title]
	if open:
		_draw_records(frame, row_y - 10, loadout)
	else:
		Art.frame(self, PILOT_LOG, Vector2i(64, 64), 4, 0, Vector2.ZERO, Vector2(x, row_y))
		var width := frame.size.x - 104
		_text_in("IRI VALE  /  PILOT", Rect2(x + 74, row_y + 2, width, 17), 12, MINT, false)
		_text_in(loadout, Rect2(x + 74, row_y + 22, width, 19), Art.fit_size(FONT, loadout, 15, width), IVORY, false)
		var pilot_line: String = LogBook.story(mini(chapter, chapters_cleared)).pilot
		_text_in(pilot_line, Rect2(x + 74, row_y + 44, width, 16), Art.fit_size(FONT, pilot_line, 11, width), MUTED, false)
	_hold()

	_draw_button(&"back", "BACK", false, 14)
	_draw_arrow(&"chapter_prev", -1, chapter > 0)
	_draw_arrow(&"chapter_next", 1, chapter < ChapterCatalog.count() - 1)
	if not open:
		_draw_locked()
		return
	_draw_button(&"log", "FIELD LOG", false, 13)
	_draw_button(&"launch", "LAUNCH", true, 20)
	for i in PIN_ACTIONS.size():
		var side := 1 if i % 2 == 0 else -1
		# The tags stand still. In flight order, a marker docks on each from the rail
		# and a band of light crosses it.
		var tag := face_rect(PIN_ACTIONS[i])
		var arrive := Motion.ease_out(Motion.unit(_page_tick - 2 * i, PIN_TICKS))
		var ink: Color = LogBook.COLORS[i]
		var words := _stage.sector_names[i].split(" ")
		Art.fill_cut(self, tag, 5, Color("041224"))
		if arrive < 1.0:
			var band := roundf((tag.size.x - 26.0) * (1.0 - arrive if side == 1 else arrive))
			draw_rect(Rect2(tag.position + Vector2(5.0 + band, 1.0), Vector2(16.0, tag.size.y - 2.0)), Color(ink, 0.35))
		Art.stroke_cut(self, tag, 5, ink, 1.0)
		var marker := tag.get_center() + Vector2((tag.size.x / 2.0 + 5.0 + roundf(26.0 * (1.0 - arrive))) * side, 0)
		draw_rect(Rect2(marker - Vector2(2, 2), Vector2(5, 5)), ink)
		_text_in(_stage.sector_labels[i], Rect2(tag.position.x + 18, tag.position.y + 28,
			tag.size.x - 20, 12), 11, ink, false)
		_text_in(str(i + 1), Rect2(tag.position.x + 3, tag.position.y + 1, 14, 27), 13, ink)
		for j in 2:
			var r := Rect2(tag.position + Vector2(18, 3 + 12 * j), Vector2(tag.size.x - 20, 12))
			_text_in(words[j], r, Art.fit_size(FONT, words[j], 11, r.size.x), IVORY, false)


## A closed chapter: a barred plate where Launch would be, and a padlock on the map.
func _draw_locked() -> void:
	var r := visual_rect(&"launch")
	Art.fill_cut(self, r, 5.0, Color("0a1626"))
	Art.stroke_cut(self, r, 5.0, STEEL_LINE, 2.0)
	_text_in("LOCKED", r, 20, STEEL)
	var at := map_scope.get_center().round()
	Art.fill_cut(self, Rect2(at - Vector2(44, 46), Vector2(88, 92)), 10.0, Color(0.012, 0.04, 0.08, 0.86))
	Art.stroke_cut(self, Rect2(at - Vector2(44, 46), Vector2(88, 92)), 10.0, AMBER, 2.0)
	for bar: Rect2 in [Rect2(-15, -28, 30, 6), Rect2(-15, -28, 6, 26), Rect2(9, -28, 6, 26)]:
		draw_rect(Rect2(at + bar.position, bar.size), STEEL)
	Art.fill_cut(self, Rect2(at + Vector2(-23, -4), Vector2(46, 34)), 4.0, AMBER)
	draw_rect(Rect2(at + Vector2(-3, 6), Vector2(6, 14)), INK)


## Two short lines between the page title and Close: the stage and the difficulty.
func log_heading_rect() -> Rect2:
	var h := visual_rect(&"close")
	var left := _page.position.x + 20 + Art.text_width(FONT, "FIELD LOG", 21)
	return Rect2(left, h.get_center().y - 13.0, h.position.x - left - 6.0, 28.0)


func _draw_log() -> void:
	draw_rect(Rect2(Vector2.ZERO, visible_size).grow(20.0), Color(0, 0.02, 0.07, 0.87))
	_draw_panel(_log_box, 8.0, STEEL)
	var h := visual_rect(&"close")
	_ride()
	_text_in("FIELD LOG", Rect2(_page.position.x + 10, h.position.y, _page.size.x - 105, h.size.y), 21, IVORY, false)
	var heading := log_heading_rect()
	_text_in("STAGE %d" % (chapter + 1), Rect2(heading.position, Vector2(heading.size.x, 14)), 11, AMBER, false)
	_text_in(Main.DIFFICULTIES[difficulty_index].title, Rect2(heading.position + Vector2(0, 14), Vector2(heading.size.x, 14)), 11, AMBER, false)
	_hold()
	_draw_button(&"close", "CLOSE", false, 13)
	# Select the whole label immediately. Only the light below it travels, so
	# a partial highlight never leaves half a word dark on a dark background.
	var light: Rect2 = _marks.tab.now()
	var target: StringName = LOG_ACTIONS[log_tab]
	for action: StringName in LOG_ACTIONS:
		var tab := face_rect(action)
		var label := str(action).to_upper()
		if action == target:
			Art.fill_cut(self, tab, 5, MINT)
			_text_in(label, tab, 13, INK)
		else:
			_draw_button(action, label, false, 13)
		if light == visual_rect(target):
			continue
		var lit := light.intersection(Rect2(tab.position.x + 8, tab.end.y - 8, tab.size.x - 16, 3))
		if lit.has_area():
			draw_rect(lit, INK if action == target else MINT)
	var fresh := Motion.ease_out(Motion.unit(_content_tick, CONTENT_TICKS))
	if log_tab == 2:
		LogBook.draw_threats(self, _page, _stage, log_threat, _visual, _marks.tile.now(),
			Motion.ease_out(Motion.unit(_profile_tick, CONTENT_TICKS)), _drift)
	else:
		var sheet := _page
		sheet.position += _drift + Vector2(roundf(_content_side * 9.0 * (1.0 - fresh)), 0.0)
		LogBook.draw_page(self, sheet, _stage, log_tab, log_sector, chapters_cleared > chapter)
	if fresh < 1.0:
		draw_rect(_page.grow(4.0), Color(PANEL, 1.0 - fresh))


# ---- LOST ------------------------------------------------------------------

func _draw_lost() -> void:
	if state_ticks < lost_hold_ticks:
		return
	var panel: Rect2 = panel_rect()
	draw_rect(Rect2(Vector2.ZERO, visible_size).grow(20.0), Color(0.016, 0.04, 0.08, 0.72))
	_ride()
	_draw_panel(panel, 10.0, STEEL)
	if opening_mode:
		_text_in("OPENING CHECK", Rect2(panel.position.x, panel.position.y + 24.0, panel.size.x, 34.0), 20, IVORY)
		_text_in("0:34", Rect2(panel.position.x, panel.position.y + 60.0, panel.size.x, 24.0), 14, AMBER)
		_hold()
		_draw_button(&"retry", "RETRY", true, 20)
		return
	_draw_loss_report(panel)
	_hold()
	_draw_button(&"retry", "RETRY", true, 20)
	_draw_button(&"map", "MAP", false, 14)


## Campaign and Arcade use the same lethal hit and the same advice.
func _draw_loss_report(panel: Rect2) -> void:
	var picture := Rect2(panel.position + Vector2(16, 15), Vector2(56, 56))
	Art.fill_cut(self, picture, 5, PANEL_DARK)
	Art.stroke_cut(self, picture, 5, STEEL_LINE, 1)
	var during_boss: bool = _state.loss_at_boss
	if not LogBook.draw_loss_portrait(self, run_chapter, damage_source, during_boss, picture.grow(-2)):
		Art.frame(self, TEX_EMBLEMS, EMBLEM_FRAME, 2, 0, EMBLEM_PIVOT, picture.get_center())
	var title := Rect2(panel.position + Vector2(84, 18), Vector2(panel.size.x - 96, 28))
	_text_in("HULL LOST", title, 21, IVORY, false)
	title.position.y += 25
	var where := _time(_run_ticks).get_slice(".", 0) + "  /  " + ("BOSS" if during_boss else loss_sector)
	_text_in(where, title, Art.fit_size(FONT, where, 12, title.size.x), MINT, false)
	draw_rect(Rect2(panel.position + Vector2(16, 84), Vector2(panel.size.x - 32, 1)), STEEL_LINE)
	var tip := LogBook.loss_tip(run_chapter, damage_source)
	var line := Rect2(panel.position.x + 12, panel.position.y + 96, panel.size.x - 24, 18)
	_text_in(tip[0], line, Art.fit_size(FONT, tip[0], 15, line.size.x), AMBER)
	line.position.y += 23
	for part: String in LogBook.loss_lines(tip[1], line.size.x):
		_text_in(part, line, 13, IVORY)
		line.position.y += 17


# ---- CLEAR -----------------------------------------------------------------

## ArenaView shades the rail behind this panel, on from the end of the escape.
func _draw_clear() -> void:
	var panel: Rect2 = panel_rect()
	_ride()
	_draw_panel(panel, 10.0, Color("6f8db0"))
	var story: Dictionary = LogBook.story(run_chapter)
	var last := run_chapter + 1 >= ChapterCatalog.count()
	var w := panel.size.x
	var x := panel.position.x
	_text_in("STAGE %d CLEAR" % (run_chapter + 1), Rect2(x, panel.position.y + 12.0, w, 36.0), 24, IVORY)
	var first_y := 53 if story.clear.size() == 2 else 45
	for i in story.clear.size():
		var line: String = story.clear[i]
		_text_in(line, Rect2(x, panel.position.y + first_y + 18 * i, w, 18), Art.fit_size(FONT, line, 13, w - 24.0), MINT if i == 0 else IVORY)
	# What the clear opened, or how it all ended.
	var card := Rect2(x + 18.0, panel.position.y + 101.0, w - 36.0, 108.0)
	Art.fill_cut(self, Rect2(card.position.x, card.position.y + 3.0, card.size.x, card.size.y), 6.0, DEEP_SHADOW)
	Art.fill_cut(self, card, 6.0, Color("0b2036"))
	Art.stroke_cut(self, card, 6.0, MINT if last else Color("6f8db0"), 2.0)
	var mark := Vector2(card.position.x + 38.0, card.get_center().y - 8.0)
	var destination := ChapterCatalog.presentation(run_chapter + 1)
	if last:
		_draw_convoy_mark(mark)
	elif destination != null:
		destination.portrait(self, destination.route_icons[3], Rect2(mark - Vector2(30, 30), Vector2(60, 60)), false)
	elif run_chapter == 1:
		ChapterArt.draw(self, &"transmitter_1", mark)
	else:
		Art.frame(self, TEX_EMBLEMS, EMBLEM_FRAME, 0, 0, EMBLEM_PIVOT, mark)
	var copy_x := card.position.x + 76.0
	var copy_w := card.end.x - copy_x - 10.0
	_text_in(story.card, Rect2(copy_x, card.position.y + 13.0, copy_w, 22.0), Art.fit_size(FONT, story.card, 15, copy_w), IVORY, false)
	var pill := Rect2(copy_x - 2.0, card.position.y + 43.0, copy_w, 28.0)
	Art.fill_cut(self, pill, 4.0, Color("0f3a33"))
	Art.stroke_cut(self, pill, 4.0, MINT, 1.0)
	var pill_text: String = story.pill if last or _clear_result.get("first_clear", false) else "ROUTE OPEN"
	_text_in(pill_text, pill, Art.fit_size(FONT, pill_text, 12, pill.size.x - 14.0), MINT)
	var hook_y := 76 if story.has("follow_up") else 83
	var hook_box := Rect2(card.position.x, card.position.y + hook_y, card.size.x, 17)
	_text_in(story.hook, hook_box, Art.fit_size(FONT, story.hook, 11, card.size.x - 12.0), AMBER)
	if story.has("follow_up"):
		hook_box.position.y += 15
		_text_in(story.follow_up, hook_box, Art.fit_size(FONT, story.follow_up, 11, card.size.x - 12.0), AMBER)
	if _clear_result.get("accepted", false):
		var summary := ("NEW BEST " if _clear_result.new_best else "TIME ") + _time(_run_ticks)
		if session_only:
			summary += "  /  SESSION ONLY"
		elif not _clear_result.new_best:
			summary += "  /  BEST " + _time(_progress.record_for(run_chapter, difficulty_index).best_ticks)
		var awards := PackedStringArray()
		for medal in MEDALS:
			if int(_clear_result.new_medals) & int(medal[0]):
				awards.append(medal[1])
		var row := Rect2(x, panel.position.y + 212, w, 15)
		_text_in(summary, row, Art.fit_size(FONT, summary, 13, w - 22), IVORY)
		row.position.y += 16
		if not awards.is_empty():
			var earned := "NEW  /  " + " + ".join(awards)
			_text_in(earned, row, Art.fit_size(FONT, earned, 11, w - 20), MINT)
		else:
			var record := _progress.record_for(run_chapter, difficulty_index)
			var goal := "ALL 3 MEDALS  /  " + Main.DIFFICULTIES[difficulty_index].title
			for medal in MEDALS:
				if (int(record.medals) & int(medal[0])) == 0:
					goal = "TRY %s  /  %s" % [medal[1], medal[2]]
					break
			_text_in(goal, row, Art.fit_size(FONT, goal, 11, w - 20), MINT)
		var grade := ArcadeRecords.grade(_progress.record_for(run_chapter, difficulty_index))
		var reward := ("GRADE UP  /  " if _clear_result.get("grade_up", false) else "GRADE ") + grade
		var color: int = _clear_result.get("new_color", -1)
		if color > 0:
			reward += "  /  %s UNLOCKED" % ArcadeRecords.COLORS[color]
		row.position.y += 15
		_text_in(reward, row, Art.fit_size(FONT, reward, 12, w - 20), AMBER)
	_hold()
	if not last:
		_draw_button(&"next", "NEXT CHAPTER", true, 18)
	_draw_button(&"replay", "REPLAY", last, 20 if last else 14)
	_draw_button(&"map", "MAP", false, 14)


## Five ships in line, two lamps each: the sisters' sign for safe.
func _draw_convoy_mark(at: Vector2) -> void:
	for i in 5:
		var ship := at + Vector2(-20 + 10 * i, -10 + 6 * absi(i - 2))
		draw_rect(Rect2(ship - Vector2(4, 9), Vector2(8, 26)), INK)
		draw_rect(Rect2(ship - Vector2(3, 8), Vector2(6, 24)), Color("8fa6b8"))
		draw_rect(Rect2(ship - Vector2(3, 8), Vector2(2, 24)), Color("d8e4ea"))
		draw_rect(Rect2(ship - Vector2(1, 4), Vector2(3, 3)), MINT)
		draw_rect(Rect2(ship + Vector2(-1, 3), Vector2(3, 3)), MINT)
