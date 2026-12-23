extends Control
## Draws the menu and result screens and keeps their touch rects. Text and
## crisp chrome live here; the world behind them is drawn by arena_view.

const Art := preload("res://pixel_art.gd")

const LATCH_FIGHTER: Fighter = preload("res://fighters/latch.tres")
const SWEEPER_FIGHTER: Fighter = preload("res://fighters/rail_sweeper.tres")
const FONT: Font = preload("res://art/orbit_relay.ttf")
const TEX_HANGAR: Texture2D = preload("res://art/hangar.png")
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

var card_rects: Array[Rect2] = []
var preview_rects: Array[Rect2] = []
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
	card_rects.clear()
	preview_rects.clear()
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


func _layout_fighter() -> void:
	var gap: float = 10.0
	var margin: float = 12.0
	var card_w: float = (area.size.x - margin * 2.0 - gap) / 2.0
	var choose_h: float = 56.0
	var choose_w: float = minf(228.0, area.size.x - 48.0)
	var choose_y: float = area.end.y - 44.0 - choose_h
	_register(&"choose", Rect2(area.position.x + (area.size.x - choose_w) / 2.0, choose_y, choose_w, choose_h))
	var avail_top: float = area.position.y + 48.0
	var avail_bottom: float = choose_y - 30.0
	var card_h: float = minf(464.0, avail_bottom - avail_top)
	var cards_top: float = avail_top + maxf((avail_bottom - avail_top - card_h) * 0.5, 0.0)
	for i in 2:
		var r := Rect2(area.position.x + margin + float(i) * (card_w + gap), cards_top, card_w, card_h)
		card_rects.append(r)
		preview_rects.append(Rect2(r.position.x + 8.0, r.position.y + 46.0, r.size.x - 16.0, r.size.y - 134.0))
		_register(&"card_0" if i == 0 else &"card_1", r)


func _layout_map() -> void:
	# Back sits at the top-left and Launch stays above the fighter screen's
	# Choose spot, so a double tap never lands on a second action.
	_register(&"back", Rect2(area.position.x + 12.0, area.position.y + 15.0, 78.0, 40.0))
	var launch_h: float = 56.0
	var launch_y: float = area.end.y - 168.0
	var launch_w: float = minf(228.0, area.size.x - 48.0)
	_register(&"launch", Rect2(area.position.x + (area.size.x - launch_w) / 2.0, launch_y, launch_w, launch_h))
	var top: float = area.position.y + 132.0
	var bottom: float = launch_y - 12.0
	if bottom - top < 160.0:
		bottom = top + 160.0
	map_scope = Rect2(area.position.x, top, area.size.x, bottom - top)


func scrap_tag_rect() -> Rect2:
	return Rect2(area.end.x - 12.0 - 138.0, area.position.y + 14.0, 138.0, 42.0)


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
	var panel_h: float = 364.0
	var cy: float = area.position.y + area.size.y * 0.5
	var top: float = clampf(cy - panel_h / 2.0, area.position.y + 12.0, maxf(area.position.y + 12.0, area.end.y - panel_h - 12.0))
	var panel := Rect2(area.position.x + (area.size.x - panel_w) / 2.0, top, panel_w, panel_h)
	_hit[&"_panel"] = panel
	_register(&"replay", Rect2(panel.position.x + (panel_w - 220.0) / 2.0, panel.position.y + 200.0, 220.0, 56.0))
	_register(&"map", Rect2(panel.position.x + (panel_w - 120.0) / 2.0, panel.position.y + 272.0, 120.0, 46.0))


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
	for i in 2:
		var card: Rect2 = card_rects[i]
		var selected: bool = i == selected_fighter
		var fighter: Fighter = LATCH_FIGHTER if i == 0 else SWEEPER_FIGHTER
		# Hangar window bay sits in the top margin directly above its card.
		var hx: float = roundf(card.position.x + (card.size.x - 160.0) * 0.5)
		var hy: float = card.position.y - 40.0
		Art.frame(self, TEX_HANGAR, Vector2i(160, 40), 0 if selected else 1, 0, Vector2.ZERO, Vector2(hx, hy))
		# Crisp card frame: mint when selected, steel otherwise, with amber tabs.
		Art.stroke_cut(self, card, 8.0, MINT if selected else STEEL, 3.0 if selected else 2.0)
		if selected:
			draw_rect(Rect2(card.position.x + 11.0, card.position.y + 4.0, 14.0, 3.0), AMBER)
			draw_rect(Rect2(card.end.x - 25.0, card.end.y - 7.0, 14.0, 3.0), AMBER)
		if preview_rects.size() > i:
			var pv: Rect2 = preview_rects[i]
			Art.stroke_cut(self, pv, 5.0, Color("356179") if selected else STEEL_LINE, 1.0)
		var name_rect := Rect2(card.position.x + 6.0, card.position.y + 7.0, card.size.x - 12.0, 22.0)
		var name_size := Art.fit_size(FONT, fighter.title, 18, name_rect.size.x)
		_text_in(fighter.title, name_rect, name_size, IVORY if selected else MUTED)
		if selected:
			_text_in("SELECTED", Rect2(card.position.x, card.position.y + 31.0, card.size.x, 12.0), 10, AMBER)
		# R37 line comes from the Fighter resource; split at its sentence break
		# for the narrow card so the preview can never disagree with the fight.
		var lines: Array[String] = []
		var cut: int = fighter.line.find(". ")
		if cut >= 0:
			lines = [fighter.line.substr(0, cut + 1), fighter.line.substr(cut + 2)]
		else:
			lines = [fighter.line]
		for line_i in lines.size():
			var line_rect := Rect2(card.position.x + 6.0, card.end.y - 68.0 + float(line_i) * 18.0, card.size.x - 12.0, 16.0)
			var line_size := Art.fit_size(FONT, lines[line_i], 13, line_rect.size.x)
			_text_in(lines[line_i], line_rect, line_size, IVORY if selected else MUTED)
	_draw_button(&"choose", "CHOOSE", true, 20)


# ---- MAP -------------------------------------------------------------------

func _draw_map() -> void:
	# Top row: Back, title, and (after a clear) the Scrap Belt tag.
	_draw_button(&"back", "BACK", false, 14)
	var title_x: float = area.position.x + 98.0
	var title_right: float = area.end.x - 12.0
	if scrap_belt_revealed:
		title_right = scrap_tag_rect().position.x - 8.0
	var title_rect := Rect2(title_x, area.position.y + 15.0, maxf(title_right - title_x, 60.0), 40.0)
	var title_size := Art.fit_size(FONT, "LAUNCH RAIL", 15, title_rect.size.x)
	_text_in("LAUNCH RAIL", title_rect, title_size, IVORY, false)
	if scrap_belt_revealed:
		_draw_scrap_belt_tag(scrap_tag_rect())
	var brief := Rect2(area.position.x + 14.0, area.position.y + 64.0, area.size.x - 28.0, 60.0)
	_draw_panel(brief, 6.0, STEEL)
	var line1 := "OPEN THE RAIL."
	var line2 := "THE FLEET IS RUNNING OUT OF AIR."
	var max_w: float = brief.size.x - 30.0
	var brief_size: int = mini(Art.fit_size(FONT, line1, 14, max_w), Art.fit_size(FONT, line2, 14, max_w))
	_text_in(line1, Rect2(brief.position.x + 10.0, brief.position.y + 8.0, brief.size.x - 20.0, 20.0), brief_size, IVORY)
	_text_in(line2, Rect2(brief.position.x + 10.0, brief.position.y + 31.0, brief.size.x - 20.0, 20.0), brief_size, IVORY)
	_draw_button(&"launch", "LAUNCH", true, 20)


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
	var card := Rect2(panel.position.x + 18.0, panel.position.y + 76.0, panel.size.x - 36.0, 96.0)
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
	_draw_button(&"replay", "REPLAY", true, 20)
	_draw_button(&"map", "MAP", false, 14)
