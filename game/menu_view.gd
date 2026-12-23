extends Control
## Draws the menu and result screens and keeps their touch rects. Text and
## chrome live here; the world behind them is drawn by arena_view.

const LATCH_FIGHTER: Fighter = preload("res://fighters/latch.tres")
const SWEEPER_FIGHTER: Fighter = preload("res://fighters/rail_sweeper.tres")
const IVORY := Color("fff3c4")
const INK := Color("0a111e")
const PANEL := Color("0c1626")
const PANEL_EDGE := Color("3a516e")
const MUTED := Color("b9c6d8")
const AMBER := Color("ffcf7a")
const MINT := Color("8ff0d0")
const VIOLET := Color("b892ff")
const DIM_TEXT := Color("d7deea")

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
	map_scope = Rect2(area.position.x, top, 360.0, bottom - top)


func scrap_tag_rect() -> Rect2:
	return Rect2(area.end.x - 12.0 - 130.0, area.position.y + 14.0, 130.0, 42.0)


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
	var font: Font = ThemeDB.fallback_font
	match screen:
		0:
			_draw_fighter(font)
		1:
			_draw_map(font)
		5:
			_draw_lost(font)
		6:
			_draw_clear(font)


func _font_baseline(rect: Rect2, size: int) -> float:
	var font: Font = ThemeDB.fallback_font
	return rect.position.y + (rect.size.y + font.get_ascent(size) - font.get_descent(size)) * 0.5


# ---- drawing helpers -------------------------------------------------------

func _panel_box(rect: Rect2, fill: Color, border: Color, radius: float = 10.0, border_width: int = 2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	draw_style_box(box, rect)


func _label_center(font: Font, text: String, cx: float, baseline: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(cx - 180.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, 360.0, size, color)


func _label_in(font: Font, text: String, rect: Rect2, size: int, color: Color) -> void:
	var baseline: float = _font_baseline(rect, size)
	draw_string(font, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, color)


func _label_left(font: Font, text: String, x: float, baseline: float, size: int, color: Color) -> void:
	draw_string(font, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _draw_button(font: Font, action: StringName, label: String, primary: bool, font_size: int = 20) -> void:
	var rect: Rect2 = _visual[action]
	if primary:
		_panel_box(Rect2(rect.position.x, rect.position.y + 4.0, rect.size.x, rect.size.y), Color("8f7c4c"), Color("5a4d2c"), 11.0, 2)
		_panel_box(rect, IVORY, Color("fffbe6"), 11.0, 2)
		_label_in(font, label, rect, font_size, INK)
	else:
		_panel_box(rect, Color("0e1a2c"), Color("b9c6d8"), 10.0, 2)
		_label_in(font, label, rect, font_size, IVORY)


# ---- FIGHTER ---------------------------------------------------------------

func _draw_fighter(font: Font) -> void:
	for i in 2:
		var card: Rect2 = card_rects[i]
		var selected: bool = i == selected_fighter
		# Outer frame only; arena_view paints the card fill and live preview.
		var frame := card
		var border: Color = IVORY if selected else Color("334a68")
		_panel_box(frame, Color(0, 0, 0, 0), border, 14.0, 3 if selected else 2)
		if selected:
			# Corner ticks on the chosen frame.
			var c := Color("ffcf7a")
			draw_line(frame.position + Vector2(14, 2), frame.position + Vector2(40, 2), c, 3.0)
			draw_line(frame.position + Vector2(2, 14), frame.position + Vector2(2, 40), c, 3.0)
			draw_line(Vector2(frame.end.x - 40, frame.position.y + 2), Vector2(frame.end.x - 14, frame.position.y + 2), c, 3.0)
			draw_line(Vector2(frame.end.x - 2, frame.position.y + 14), Vector2(frame.end.x - 2, frame.position.y + 40), c, 3.0)
		var fighter: Fighter = LATCH_FIGHTER if i == 0 else SWEEPER_FIGHTER
		var name_rect := Rect2(card.position.x, card.position.y + 6.0, card.size.x, 34.0)
		_label_in(font, fighter.title, name_rect, 19, IVORY if selected else DIM_TEXT)
		# Selected tag under the name.
		if selected:
			_label_in(font, "SELECTED", Rect2(card.position.x, card.position.y + 32.0, card.size.x, 14.0), 10, AMBER)
		# R37 line comes from the Fighter resource; split at its sentence break
		# for the narrow card so the preview can never disagree with the fight.
		var lines: Array[String] = []
		var cut: int = fighter.line.find(". ")
		if cut >= 0:
			lines = [fighter.line.substr(0, cut + 1), fighter.line.substr(cut + 2)]
		else:
			lines = [fighter.line]
		var line_y: float = card.end.y - 76.0
		for line_i in lines.size():
			_label_in(font, lines[line_i], Rect2(card.position.x + 4.0, line_y + float(line_i) * 24.0, card.size.x - 8.0, 20.0),
				13, IVORY if selected else Color("c6d0de"))
	_draw_button(font, &"choose", "CHOOSE", true)


# ---- MAP -------------------------------------------------------------------

func _draw_map(font: Font) -> void:
	# Top row: Back, title, and (after a clear) the Scrap Belt tag.
	_draw_button(font, &"back", "BACK", false, 15)
	_label_left(font, "LAUNCH RAIL", area.position.x + 98.0, area.position.y + 42.0, 18, IVORY)
	if scrap_belt_revealed:
		_draw_scrap_belt_tag(font, scrap_tag_rect())
	_panel_box(Rect2(area.position.x + 14.0, area.position.y + 64.0, area.size.x - 28.0, 60.0),
		Color(0.035, 0.055, 0.095, 0.9), Color(0.2, 0.29, 0.42, 0.9), 10.0, 2)
	_label_center(font, "OPEN THE RAIL.", area.get_center().x, area.position.y + 87.0, 15, IVORY)
	_label_center(font, "THE FLEET IS RUNNING OUT OF AIR.", area.get_center().x, area.position.y + 109.0, 15, IVORY)
	_draw_button(font, &"launch", "LAUNCH", true)


func _draw_scrap_belt_tag(font: Font, rect: Rect2) -> void:
	_panel_box(rect, Color(0.06, 0.10, 0.15, 0.94), Color("6f8db0"), 8.0, 2)
	# Small ringed planet: the next destination. Not a button.
	draw_circle(Vector2(rect.position.x + 16.0, rect.get_center().y), 6.0, Color("b892ff"))
	draw_arc(Vector2(rect.position.x + 16.0, rect.get_center().y), 10.0, -0.5, 3.6, 12, Color("e7d9ff"), 2.0)
	draw_string(font, Vector2(rect.position.x + 30.0, rect.position.y + 19.0), "SCRAP BELT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, IVORY)
	draw_string(font, Vector2(rect.position.x + 30.0, rect.position.y + 33.0), "NOT AVAILABLE YET",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 9, AMBER)


# ---- LOST ------------------------------------------------------------------

func _draw_lost(font: Font) -> void:
	if state_ticks < lost_hold_ticks:
		return
	var panel: Rect2 = panel_rect()
	draw_rect(Rect2(Vector2.ZERO, visible_size), Color(0.02, 0.03, 0.055, 0.62))
	_panel_box(panel, Color("0c1626"), Color("3a516e"), 16.0, 2)
	if opening_mode:
		_label_in(font, "OPENING CHECK", Rect2(panel.position.x, panel.position.y + 24.0, panel.size.x, 34.0), 22, IVORY)
		_label_in(font, "0:34", Rect2(panel.position.x, panel.position.y + 62.0, panel.size.x, 22.0), 14, AMBER)
		_draw_button(font, &"retry", "RETRY", true)
		return
	# Small impact mark above the title.
	var cx: float = panel.get_center().x
	draw_circle(Vector2(cx, panel.position.y + 44.0), 12.0, Color("ff7a66"))
	draw_circle(Vector2(cx, panel.position.y + 44.0), 6.0, Color("ffe9b8"))
	draw_line(Vector2(cx - 18, panel.position.y + 44.0), Vector2(cx - 25, panel.position.y + 44.0), Color("ffb38a"), 3.0)
	draw_line(Vector2(cx + 18, panel.position.y + 44.0), Vector2(cx + 25, panel.position.y + 44.0), Color("ffb38a"), 3.0)
	_label_in(font, "HULL LOST", Rect2(panel.position.x, panel.position.y + 62.0, panel.size.x, 28.0), 24, IVORY)
	_draw_button(font, &"retry", "RETRY", true)
	_draw_button(font, &"map", "MAP", false, 16)


# ---- CLEAR -----------------------------------------------------------------

func _draw_clear(font: Font) -> void:
	var panel: Rect2 = panel_rect()
	draw_rect(Rect2(Vector2.ZERO, visible_size), Color(0.02, 0.03, 0.055, 0.5))
	_panel_box(panel, Color("0c1626"), Color("6f8db0"), 16.0, 2)
	_label_in(font, "STAGE 1 CLEAR", Rect2(panel.position.x, panel.position.y + 26.0, panel.size.x, 36.0), 26, IVORY)
	# Scrap Belt reveal card (R40): marked NOT AVAILABLE YET and no Launch button.
	var card := Rect2(panel.position.x + 22.0, panel.position.y + 78.0, panel.size.x - 44.0, 100.0)
	_panel_box(card, Color("12223a"), Color("7b9cc4"), 12.0, 2)
	# Destination mark: ringed violet planet.
	var mark := Vector2(card.position.x + 42.0, card.get_center().y)
	draw_circle(mark, 17.0, VIOLET)
	draw_circle(mark + Vector2(-5, -5), 5.0, Color("e7d9ff"))
	draw_arc(mark, 24.0, -0.55, 3.65, 20, Color("e7d9ff"), 2.5)
	draw_string(font, Vector2(card.position.x + 78.0, card.position.y + 42.0), "SCRAP BELT",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 20, IVORY)
	var pill := Rect2(card.position.x + 78.0, card.position.y + 54.0, 142.0, 26.0)
	_panel_box(pill, Color("3a2f18"), AMBER, 7.0, 1)
	_label_in(font, "NOT AVAILABLE YET", pill, 11, AMBER)
	_draw_button(font, &"replay", "REPLAY", true)
	_draw_button(font, &"map", "MAP", false, 16)
