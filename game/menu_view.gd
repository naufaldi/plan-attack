extends Control
## Draws the menu and result screens and keeps their touch rects. Text and
## crisp chrome live here; the world behind them is drawn by arena_view.

const LogBook := preload("res://field_log.gd")
const MODE_ICONS: Texture2D = preload("res://art/gun_select.png")
const VIPER_ICONS: Texture2D = preload("res://art/viper_guns.png")
const PILOT_LOG: Texture2D = preload("res://art/logbook.png")
const LEVEL_ACTIONS: Array[StringName] = [&"easy", &"normal", &"hard"]
const MODE_ACTIONS: Array[StringName] = [&"mode_0", &"mode_1"]
const PIN_ACTIONS := [&"sector_0", &"sector_1", &"sector_2", &"sector_3"]
const LOG_ACTIONS := [&"route", &"craft", &"threats"]
const PIN_ANCHORS := [Vector2(-111, 62), Vector2(111, 19), Vector2(-111, -48), Vector2(116, -101)]

const Art := preload("res://pixel_art.gd")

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

var screen: int = 0
var selected_fighter: int = 0
var scrap_belt_revealed: bool = false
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


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)


## Called by HUD every refresh with read-only state from Main.
func update(state: Dictionary) -> void:
	# The shooting previews live in ArenaView. Static log text needs layout only
	# on a page, selection or viewport change, never for every physics tick.
	var key: Array = [
		state.screen, state.fighter_index, state.scrap_belt_revealed,
		state.state_ticks >= lost_hold_ticks, state.opening_mode, state.visible_size,
		state.area, state.min_touch, state.gun_mode, state.difficulty_index, state.log_open, state.log_tab, state.log_sector, state.log_threat,
	]
	if _layout_key == key:
		return
	_layout_key = key
	gun_mode = state.gun_mode
	difficulty_index = state.difficulty_index
	_stage = state.stage
	log_open = state.log_open
	log_tab = state.log_tab
	log_sector = state.log_sector
	log_threat = state.log_threat
	screen = int(state.screen)
	selected_fighter = int(state.fighter_index)
	scrap_belt_revealed = bool(state.scrap_belt_revealed)
	state_ticks = int(state.state_ticks)
	lost_ready = state_ticks >= lost_hold_ticks
	opening_mode = bool(state.opening_mode)
	visible_size = state.visible_size
	area = state.area
	min_touch = float(state.min_touch)
	_layout()
	queue_redraw()


func _layout() -> void:
	_visual.clear()
	_hit.clear()
	_order.clear()
	bay_rect = Rect2()
	map_scope = Rect2()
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


## Rows stack up from Continue. The bay takes whatever height is left.
func _layout_fighter() -> void:
	var frame := _menu_bounds()
	var left := frame.position.x + 12.0
	var width := frame.size.x - 24.0
	var row := maxf(ceilf(min_touch), 48.0)
	var y := frame.end.y - 14.0 - maxf(row, 52.0)
	_register(&"choose", Rect2(left + 44.0, y, width - 88.0, maxf(row, 52.0)))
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
	var top := frame.position.y + 33.0
	bay_rect = Rect2(left, top, width, y - 5.0 - top)


func _layout_map() -> void:
	var frame := _menu_bounds()
	var y := frame.position.y
	var edge := frame.position.x + 12.0
	var width := frame.size.x - 24.0
	var h := maxf(min_touch, 56.0)
	# Keep Launch above the previous Choose target so a double tap cannot launch.
	var actions_y := frame.end.y - h - 101.0
	var top := y + (124.0 if frame.size.y > 600 else 108.0)
	_brief = Rect2(edge, y + 61.0, width, top - y - 64.0)
	map_scope = Rect2(frame.position.x, top, frame.size.x, actions_y - top - 34.0)
	if log_open:
		_layout_log(frame)
		return
	_register(&"back", Rect2(edge, y + 10.0, 74.0, 42.0))
	var log_w := floorf(width * 0.32)
	_register(&"log", Rect2(edge, actions_y, log_w, h))
	_register(&"launch", Rect2(edge + log_w + 10, actions_y, width - log_w - 10, h))
	for i in PIN_ACTIONS.size():
		var pin: Vector2 = map_scope.get_center().round() + PIN_ANCHORS[i]
		var size := Vector2(84 if i < 3 else 76, 44)
		_register(PIN_ACTIONS[i], Rect2(pin - size * 0.5, size))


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
		var slots := LogBook.threat_rects(_page, min_touch)
		for action: StringName in slots:
			_register(action, slots[action])


func scrap_tag_rect() -> Rect2:
	var frame := _menu_bounds()
	return Rect2(frame.end.x - 150.0, frame.position.y + 10.0, 138.0, 42.0)


func _layout_lost() -> void:
	var panel_w: float = minf(296.0, area.size.x - 32.0)
	var panel_h: float = 222.0 if opening_mode else 256.0
	var cy: float = area.position.y + area.size.y * 0.46
	var panel := Rect2(area.position.x + (area.size.x - panel_w) / 2.0, cy - panel_h / 2.0, panel_w, panel_h)
	_hit[&"_panel"] = panel
	var retry_y: float = panel.position.y + (104.0 if opening_mode else 96.0)
	_register(&"retry", Rect2(panel.position.x + (panel_w - 220.0) / 2.0, retry_y, 220.0, 56.0))
	if not opening_mode:
		_register(&"map", Rect2(panel.position.x + (panel_w - 120.0) / 2.0, retry_y + 74.0, 120.0, 46.0))


func _layout_clear() -> void:
	var panel_w: float = minf(304.0, area.size.x - 28.0)
	var panel_h: float = 416.0
	var cy: float = area.position.y + area.size.y * 0.5
	var top: float = clampf(cy - panel_h / 2.0, area.position.y + 12.0, maxf(area.position.y + 12.0, area.end.y - panel_h - 12.0))
	var panel := Rect2(area.position.x + (area.size.x - panel_w) / 2.0, top, panel_w, panel_h)
	_hit[&"_panel"] = panel
	_register(&"replay", Rect2(panel.position.x + (panel_w - 220.0) / 2.0, panel.position.y + 254.0, 220.0, 56.0))
	_register(&"map", Rect2(panel.position.x + (panel_w - 120.0) / 2.0, panel.position.y + 328.0, 120.0, 46.0))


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


func _draw() -> void:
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
	var rect: Rect2 = _visual[action]
	var cut := 5.0
	if primary:
		Art.fill_cut(self, Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), cut, Color("8a5518"))
		Art.fill_cut(self, rect, cut, IVORY)
		Art.stroke_cut(self, rect, cut, INK, 2.0)
		draw_line(Vector2(rect.position.x + cut + 2.0, rect.position.y + 2.0),
			Vector2(rect.end.x - cut - 2.0, rect.position.y + 2.0), Color("fff9e8"), 1.0)
		draw_rect(Rect2(rect.position.x + 8.0, rect.end.y - 7.0, 12.0, 2.0), AMBER)
		draw_rect(Rect2(rect.end.x - 20.0, rect.end.y - 7.0, 12.0, 2.0), AMBER)
		var size := Art.fit_size(FONT, label, preferred_size, rect.size.x - 36.0)
		_text_in(label, rect, size, INK)
	else:
		Art.fill_cut(self, Rect2(rect.position.x, rect.position.y + 3.0, rect.size.x, rect.size.y), cut, DEEP_SHADOW)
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
	_text_in("CHOOSE YOUR FIGHTER", Rect2(frame.position.x, frame.position.y + 7.0, frame.size.x, 24.0), 18, IVORY)
	Art.stroke_cut(self, bay_rect, 8.0, MINT, 2.0)
	draw_rect(Rect2(bay_rect.position + Vector2(12, 4), Vector2(14, 3)), AMBER)
	draw_rect(Rect2(bay_rect.end - Vector2(26, 7), Vector2(14, 3)), AMBER)

	for action: StringName in [&"prev", &"next"]:
		var r := visual_rect(action)
		Art.fill_cut(self, Rect2(r.position + Vector2(0, 3), r.size), 6.0, DEEP_SHADOW)
		Art.fill_cut(self, r, 6.0, PANEL_DARK)
		Art.stroke_cut(self, r, 6.0, STEEL, 2.0)
		# A stepped arrow, drawn on the pixel grid.
		var side := -1 if action == &"prev" else 1
		var tip := r.get_center().round() + Vector2(6 * side, 0)
		for k in 9:
			for v in [-k, k]:
				draw_rect(Rect2(tip + Vector2(-k * side - 2, v - 1), Vector2(5, 3)), IVORY)
	var center := _name_row.get_center()
	_text_in(fighter.title, Rect2(_name_row.position.x, center.y - 23.0, _name_row.size.x, 24.0),
		Art.fit_size(FONT, fighter.title, 22, _name_row.size.x - 12.0), IVORY)
	_text_in(fighter.role, Rect2(_name_row.position.x, center.y + 1.0, _name_row.size.x, 13.0), 12, AMBER)
	for i in Main.FIGHTERS.size():
		var lit := i == selected_fighter
		var mark := Vector2(center.x - 26.0 + 18.0 * i, center.y + 18.0).round()
		draw_rect(Rect2(mark, Vector2(16, 4)), MINT if lit else STEEL_LINE)
		if lit:
			draw_rect(Rect2(mark + Vector2(0, -2), Vector2(16, 2)), MINT)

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
	_draw_bar(0, "HULL", fighter.max_hull, str(fighter.max_hull))
	_draw_bar(1, "SPEED", fighter.speed_rating(), "%d%%" % fighter.speed_percent)
	_draw_bar(2, "FIREPOWER", firepower, str(firepower))
	_draw_bar(3, "COVERAGE", coverage, "SLIM" if coverage < 2 else ("MID" if coverage < 4 else "WIDE"))

	var copy := _gun_copy
	_text_in(fighter.mode_tip(gun_mode), Rect2(copy.position.x, copy.position.y, copy.size.x, 16), 12, IVORY)
	_text_in(fighter.fire_line(gun_mode), Rect2(copy.position.x, copy.position.y + 15, copy.size.x, 15), 11, MUTED)
	for mode in MODE_ACTIONS.size():
		var r := _draw_choice(MODE_ACTIONS[mode], mode == gun_mode, MINT, Color("0b3437"))
		var icons := VIPER_ICONS if selected_fighter == 2 else MODE_ICONS
		Art.frame(self, icons, Vector2i(24, 24), mode + (0 if selected_fighter == 2 else selected_fighter * 2), 0,
			Vector2(12, 12), r.get_center() + Vector2(-42, 0))
		_text_in(fighter.mode_title(mode), Rect2(r.position.x + 28, r.position.y, r.size.x - 28, r.size.y), 15,
			MINT if mode == gun_mode else IVORY)
	_draw_caption(Main.DIFFICULTIES[difficulty_index].hint, _level_copy)
	for level in LEVEL_ACTIONS.size():
		var r := _draw_choice(LEVEL_ACTIONS[level], level == difficulty_index, AMBER, Color("3a2810"))
		_text_in(Main.DIFFICULTIES[level].title, r, 15, Color("ffd68c") if level == difficulty_index else IVORY)
	_draw_button(&"choose", "CONTINUE", true, 20)


## A selector button. The chosen one is filled, bright-edged and tabbed, so it
## reads without color.
func _draw_choice(action: StringName, chosen: bool, ink: Color, fill: Color) -> Rect2:
	var r := visual_rect(action)
	Art.fill_cut(self, r, 6, fill if chosen else PANEL_DARK)
	Art.stroke_cut(self, r, 6, ink if chosen else STEEL, 3.0 if chosen else 2.0)
	if chosen:
		draw_rect(Rect2(r.position.x + 10, r.end.y - 7, r.size.x - 20, 3), ink)
	return r


func _draw_caption(text: String, row: Rect2) -> void:
	var pad := ceilf(Art.text_width(FONT, text, 11) / 2.0) + 9.0
	var middle := row.get_center().round()
	_text_in(text, row, 11, MUTED)
	draw_rect(Rect2(row.position.x, middle.y, middle.x - pad - row.position.x, 1), STEEL_LINE)
	draw_rect(Rect2(middle.x + pad, middle.y, row.end.x - middle.x - pad, 1), STEEL_LINE)


## One of four stats in two columns: name, five steps, real value.
func _draw_bar(index: int, label: String, steps: int, value: String) -> void:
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

func _draw_map() -> void:
	if log_open:
		_draw_log()
		return
	var frame := _menu_bounds()
	_draw_button(&"back", "BACK", false, 14)
	var title_x := frame.position.x + 94.0
	var title_right := scrap_tag_rect().position.x - 8.0 if scrap_belt_revealed else frame.end.x - 12.0
	var title := Rect2(title_x, frame.position.y + 12.0, title_right - title_x, 40.0)
	_text_in("LAUNCH RAIL", title, Art.fit_size(FONT, "LAUNCH RAIL", 17, title.size.x), IVORY, false)
	if scrap_belt_revealed:
		_draw_scrap_belt_tag(scrap_tag_rect())
	_draw_panel(_brief, 6.0, STEEL)
	var line := "THE FLEET IS RUNNING OUT OF AIR."
	var size := Art.fit_size(FONT, line, 14, _brief.size.x - 26.0)
	var y := _brief.get_center().y
	_text_in("OPEN THE RAIL.", Rect2(_brief.position.x, y - 20, _brief.size.x, 19), size, MINT)
	_text_in(line, Rect2(_brief.position.x, y, _brief.size.x, 19), size, IVORY)

	for i in PIN_ACTIONS.size():
		var tag := visual_rect(PIN_ACTIONS[i])
		var ink: Color = LogBook.COLORS[i]
		var words := _stage.sector_names[i].split(" ")
		Art.fill_cut(self, tag, 5, Color("041224"))
		Art.stroke_cut(self, tag, 5, ink, 1.0)
		var side := 1 if i % 2 == 0 else -1
		var marker := tag.get_center() + Vector2((tag.size.x / 2.0 + 5.0) * side, 0)
		draw_rect(Rect2(marker - Vector2(2, 2), Vector2(5, 5)), ink)
		_text_in(_stage.sector_labels[i], Rect2(tag.position.x + 18, tag.position.y + 28,
			tag.size.x - 20, 12), 11, ink, false)
		_text_in(str(i + 1), Rect2(tag.position.x + 3, tag.position.y + 1, 14, 27), 13, ink)
		for j in 2:
			var r := Rect2(tag.position + Vector2(18, 3 + 12 * j), Vector2(tag.size.x - 20, 12))
			_text_in(words[j], r, Art.fit_size(FONT, words[j], 11, r.size.x), IVORY, false)

	var mid := frame.get_center().x
	var eta_y := visual_rect(&"launch").position.y - 29
	_text_in("DEADBOLT " + _stage.sector_labels[3], Rect2(mid - 157, eta_y, 144, 21), 13, MUTED)
	draw_rect(Rect2(mid - 2, eta_y + 9, 4, 4), STEEL)
	_text_in("FIGHT %d:%02d" % [_stage.clamps_tick / 3600, _stage.clamps_tick / 60 % 60], Rect2(mid + 13, eta_y, 144, 21), 13, AMBER)
	_draw_button(&"log", "FIELD LOG", false, 13)
	_draw_button(&"launch", "LAUNCH", true, 20)

	var row_y := visual_rect(&"launch").end.y + 20.0
	var x := frame.position.x + 18.0
	Art.frame(self, PILOT_LOG, Vector2i(64, 64), 4, 0, Vector2.ZERO, Vector2(x, row_y))
	var ship := Main.FIGHTERS[selected_fighter]
	var loadout := "%s  /  %s  /  %s" % [ship.title, ship.mode_title(gun_mode),
		Main.DIFFICULTIES[difficulty_index].title]
	var width := frame.size.x - 104
	_text_in("IRI VALE  /  PILOT", Rect2(x + 74, row_y + 2, width, 17), 12, MINT, false)
	_text_in(loadout, Rect2(x + 74, row_y + 22, width, 19), Art.fit_size(FONT, loadout, 15, width), IVORY, false)
	_text_in("MY SISTER NELL IS ON SABLE-4.", Rect2(x + 74, row_y + 44, width, 16), 11, MUTED, false)


func _draw_log() -> void:
	draw_rect(Rect2(Vector2.ZERO, visible_size), Color(0, 0.02, 0.07, 0.87))
	_draw_panel(_log_box, 8.0, STEEL)
	var h := visual_rect(&"close")
	_text_in("FIELD LOG", Rect2(_page.position.x + 10, h.position.y, _page.size.x - 105, h.size.y), 21, IVORY, false)
	var heading := _page.position.x + 20 + Art.text_width(FONT, "FIELD LOG", 21)
	_text_in(Main.DIFFICULTIES[difficulty_index].title, Rect2(heading, h.position.y + 3, h.position.x - heading, h.size.y),
		12, AMBER, false)
	_draw_button(&"close", "CLOSE", false, 13)
	for i in LOG_ACTIONS.size():
		var action: StringName = LOG_ACTIONS[i]
		var label := str(action).to_upper()
		if log_tab != i:
			_draw_button(action, label, false, 13)
		else:
			var rect := visual_rect(action)
			Art.fill_cut(self, rect, 5, MINT)
			_text_in(label, rect, 13, INK)
	if log_tab == 2:
		LogBook.draw_threats(self, _page, _stage, log_threat, _visual)
	else:
		LogBook.draw_page(self, _page, _stage, log_tab, log_sector, scrap_belt_revealed)


func _draw_scrap_belt_tag(rect: Rect2) -> void:
	Art.fill_cut(self, Rect2(rect.position.x, rect.position.y + 3.0, rect.size.x, rect.size.y), 6.0, DEEP_SHADOW)
	Art.fill_cut(self, rect, 6.0, Color("0b1f33"))
	Art.stroke_cut(self, rect, 6.0, STEEL, 2.0)
	# Small ringed violet planet: the next destination. Not a button.
	Art.frame(self, TEX_EMBLEMS, EMBLEM_FRAME, 1, 0, EMBLEM_PIVOT, Vector2(rect.position.x + 20.0, rect.get_center().y))
	_text_in("SCRAP BELT", Rect2(rect.position.x + 38.0, rect.position.y + 5.0, rect.size.x - 42.0, 15.0), 11, IVORY, false)
	_text_in("NOT AVAILABLE YET", Rect2(rect.position.x + 38.0, rect.position.y + 22.0, rect.size.x - 42.0, 13.0), 8, AMBER, false)


# ---- LOST ------------------------------------------------------------------

func _draw_lost() -> void:
	if state_ticks < lost_hold_ticks:
		return
	var panel: Rect2 = panel_rect()
	draw_rect(Rect2(Vector2.ZERO, visible_size), Color(0.016, 0.04, 0.08, 0.72))
	_draw_panel(panel, 10.0, STEEL)
	var cx: float = panel.get_center().x
	if opening_mode:
		_text_in("OPENING CHECK", Rect2(panel.position.x, panel.position.y + 24.0, panel.size.x, 34.0), 20, IVORY)
		_text_in("0:34", Rect2(panel.position.x, panel.position.y + 60.0, panel.size.x, 24.0), 14, AMBER)
		_draw_button(&"retry", "RETRY", true, 20)
		return
	# Broken core emblem above the title.
	Art.frame(self, TEX_EMBLEMS, EMBLEM_FRAME, 2, 0, EMBLEM_PIVOT, Vector2(cx, panel.position.y + 34.0))
	_text_in("HULL LOST", Rect2(panel.position.x, panel.position.y + 62.0, panel.size.x, 30.0), 22, IVORY)
	_draw_button(&"retry", "RETRY", true, 20)
	_draw_button(&"map", "MAP", false, 14)


# ---- CLEAR -----------------------------------------------------------------

func _draw_clear() -> void:
	var panel: Rect2 = panel_rect()
	draw_rect(Rect2(Vector2.ZERO, visible_size), Color(0.016, 0.04, 0.08, 0.62))
	_draw_panel(panel, 10.0, Color("6f8db0"))
	_text_in("STAGE 1 CLEAR", Rect2(panel.position.x, panel.position.y + 20.0, panel.size.x, 36.0), 24, IVORY)
	# Scrap Belt reveal card (R40): marked NOT AVAILABLE YET and no Launch button.
	var w := panel.size.x
	_text_in("TWO BLINKS FROM SABLE-4.", Rect2(panel.position.x, panel.position.y + 63, w, 18), 13, MINT)
	_text_in("NELL IS SAFE. IRI BLINKS BACK.", Rect2(panel.position.x, panel.position.y + 84, w, 18), 12, IVORY)
	var card := Rect2(panel.position.x + 18.0, panel.position.y + 119.0, w - 36.0, 112.0)
	Art.fill_cut(self, Rect2(card.position.x, card.position.y + 3.0, card.size.x, card.size.y), 6.0, DEEP_SHADOW)
	Art.fill_cut(self, card, 6.0, Color("0b2036"))
	Art.stroke_cut(self, card, 6.0, Color("6f8db0"), 2.0)
	# Destination mark: ringed violet planet.
	Art.frame(self, TEX_EMBLEMS, EMBLEM_FRAME, 0, 0, EMBLEM_PIVOT, Vector2(card.position.x + 38.0, card.get_center().y))
	_text_in("SCRAP BELT", Rect2(card.position.x + 76.0, card.position.y + 16.0, card.size.x - 86.0, 22.0), 15, IVORY, false)
	var pill := Rect2(card.position.x + 74.0, card.position.y + 48.0, 148.0, 28.0)
	Art.fill_cut(self, pill, 4.0, Color("2c200d"))
	Art.stroke_cut(self, pill, 4.0, AMBER, 1.0)
	var pill_size := Art.fit_size(FONT, "NOT AVAILABLE YET", 10, pill.size.x - 14.0)
	_text_in("NOT AVAILABLE YET", pill, pill_size, AMBER)
	_text_in("SIGNAL FOUND. CHECK FIELD LOG.", Rect2(card.position.x, card.position.y + 83, card.size.x, 20), 11, MINT)
	_draw_button(&"replay", "REPLAY", true, 20)
	_draw_button(&"map", "MAP", false, 14)
