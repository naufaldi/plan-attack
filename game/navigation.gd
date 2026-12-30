extends Control
## Keyboard focus for the custom-painted controls. Use the same foreground
## actions and positions as touch, including the separate Resume button.

const Arcade := preload("res://arcade_view.gd")
const LogBook := preload("res://field_log.gd")
const LABELS := {
	&"guide": "How to play", &"prev": "Previous fighter", &"next": "Next fighter",
	&"chapter_prev": "Previous chapter", &"chapter_next": "Next chapter",
	&"log": "Field log", &"start_run": "Launch", &"confirm_end": "Confirm end run",
	&"confirm_erase": "Confirm clear notes", &"erase_notes": "Clear notes",
}

var current: StringName = &""
var _keyboard := false
var _page: Array = []
var _log_return: StringName = &""
var _actions: Array[StringName] = []
var _rects: Dictionary[StringName, Rect2] = {}
var _labels: Dictionary[StringName, String] = {}
var _context := ""
var _web: JavaScriptObject


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if OS.has_feature("web"):
		_web = JavaScriptBridge.get_interface("breakOrbitPage")
		_keyboard = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_ACCESSIBILITY_UPDATE:
		AccessibilityServer.update_set_live(get_accessibility_element(), AccessibilityServer.LIVE_POLITE)


func use_pointer() -> void:
	_keyboard = false
	queue_redraw()


func use_keyboard() -> void:
	_keyboard = true
	queue_redraw()


func sync(main: Main, menu: Control, resume: Rect2) -> void:
	var page := [main.screen, main.arcade_page, main.log_open, main.paused, main.confirming_end]
	_rects.clear()
	_labels.clear()
	if main.paused and not main.confirming_end:
		_rects[&"resume"] = resume
	if main.screen != Main.Screen.LOST or menu.lost_ready:
		for action: StringName in menu._order:
			if action == &"launch" and not menu.is_open():
				continue
			if action == &"chapter_prev" and main.chapter_index == 0:
				continue
			if action == &"chapter_next" and main.chapter_index == ChapterCatalog.count() - 1:
				continue
			_rects[action] = menu.visual_rect(action)
	_actions.assign(_rects.keys())
	_actions.sort_custom(_reading_order)
	for action in _actions:
		_labels[action] = _label(action, main)
	if page != _page or not _rects.has(current):
		if main.log_open:
			_log_return = current
		current = _default_action()
		if not main.log_open:
			if _rects.has(_log_return):
				current = _log_return
			_log_return = &""
	_page = page
	queue_redraw()
	if main.hud_active() and not main.paused:
		announce_flight(main)
	else:
		var description := _description(main)
		var changed := description != _context
		_context = description
		_announce_focus(changed)


func _default_action() -> StringName:
	for primary in [&"cancel", &"resume", &"choose", &"launch", &"start_run",
			&"retry", &"replay", &"close", &"daily", &"back"]:
		if _rects.has(primary):
			return primary
	return _actions.front() if not _actions.is_empty() else &""


func _reading_order(a: StringName, b: StringName) -> bool:
	var first := _rects[a].get_center()
	var second := _rects[b].get_center()
	return first.x < second.x if first.y == second.y else first.y < second.y


func move(key: Key) -> void:
	if _actions.is_empty():
		return
	# Left/right traverse every item, including staggered map pins. Up/down
	# jump to the nearest column in the next row, wrapping at the edges.
	var step := 1 if key in [KEY_RIGHT, KEY_DOWN] else -1
	var index := _actions.find(current)
	var target := _actions[posmod(index + step, _actions.size())]
	if key in [KEY_UP, KEY_DOWN]:
		var origin := _rects[current].get_center()
		var distance := INF
		var row := INF
		for i in range(1, _actions.size()):
			var other := _actions[posmod(index + step * i, _actions.size())]
			var center := _rects[other].get_center()
			if center.y == origin.y:
				continue
			if row != INF and center.y != row:
				break
			row = center.y
			if absf(center.x - origin.x) < distance:
				distance = absf(center.x - origin.x)
				target = other
	current = target
	queue_redraw()
	_announce_focus()


func _draw() -> void:
	if _keyboard and _rects.has(current):
		var rect := _rects[current]
		draw_rect(rect, Color.BLACK, false, 6)
		draw_rect(rect, Color.WHITE, false, 3)


func _label(action: StringName, main: Main) -> String:
	var name_text := String(action)
	if action in [&"mode_0", &"mode_1"]:
		var mode := int(name_text.right(1))
		return main._chosen_fighter().mode_title(mode) + " gun" + (", selected" if main.gun_mode == mode else "")
	if action in [&"easy", &"normal", &"hard"]:
		return name_text.capitalize() + (", selected" if action == Main.DIFFICULTIES[main.difficulty_index].id else "")
	if action == &"back" and main.arcade_page == &"guide":
		return "Back to hangar"
	if action == &"next" and main.screen == Main.Screen.CLEAR:
		return "Next chapter"
	if action == &"motion":
		return "Menu motion, reduced" if main.reduced_motion else "Menu motion, full"
	if action == &"toggle_notes":
		return "Stop recording" if main.notes.enabled else "Start recording"
	if name_text.begins_with("sector_"):
		return main.briefing().sector_names[int(name_text.right(1))]
	if name_text.begins_with("color_"):
		return ArcadeRecords.COLORS[int(name_text.right(1))]
	if main.log_open and LogBook.roster(main.chapter_index).has(action):
		return LogBook.roster(main.chapter_index)[action].name
	return LABELS.get(action, name_text.capitalize())


func _description(main: Main) -> String:
	if main.paused:
		return "End run without rewards?" if main.confirming_end else "Paused."
	if main.arcade_page == &"guide":
		var lines := PackedStringArray(["How to play."])
		for group in Arcade.GUIDE:
			lines.append_array(group.slice(1))
		return " ".join(lines)
	if main.arcade_page == &"erase":
		return "Stop recording and clear all notes?"
	if main.arcade_page == &"playtest":
		return "Playtest. Record the last 20 attempts on this device until exit. " + ("Recording." if main.notes.enabled else "Off.")
	if main.arcade_page == &"notes":
		if main.notes.rows.is_empty():
			return "Flight notes. No attempts."
		var row: Dictionary = main.notes.rows[main.note_index]
		return "Attempt %d of %d. %s, %s. %s." % [main.note_index + 1, main.notes.rows.size(),
			row.mode, Main.FIGHTERS[row.fighter_index].title, row.outcome]
	if main.arcade_page == &"colors":
		var id := main.color_index
		var state := "Equipped" if id == main.active_color else "Available"
		if not ArcadeRecords.unlocked(id, main.progress):
			state = "Locked"
		return "Colors. %s. %s." % [ArcadeRecords.COLORS[id], state]
	if main.arcade_page != &"":
		return Arcade.TITLES.get(main.arcade_page, "Arcade") + "."
	match main.screen:
		Main.Screen.FIGHTER:
			var craft := main._chosen_fighter()
			return "Hangar. %s, %s, %s." % [craft.title, craft.mode_title(main.gun_mode), Main.DIFFICULTIES[main.difficulty_index].title]
		Main.Screen.MAP:
			if main.log_open:
				return _log_description(main)
			return main.briefing().title + ("." if main.is_open(main.chapter_index) else ". Locked.")
		Main.Screen.LOST:
			if main.encounter == null:
				return "Flight lost."
			var tip := LogBook.loss_tip(main.run_chapter, main.encounter.last_damage_source)
			return "Flight lost. %s. %s" % tip
		Main.Screen.CLEAR:
			if main.encounter == null:
				return "Flight clear."
			return "Flight clear. Hull %d. Gun %d." % [main.encounter.hull, main.encounter.rank]
	return ""


func _log_description(main: Main) -> String:
	if main.log_tab == 2:
		var foe: Dictionary = LogBook.roster(main.chapter_index)[main.log_threat]
		return "%s. %s %s" % [foe.name, foe.attack, LogBook.threat_counter(main.briefing(), main.log_threat)]
	var lines := PackedStringArray()
	if main.log_tab == 1:
		for entry in LogBook.CREW:
			lines.append("%s. %s" % [entry[0], entry[1]])
	else:
		var routes := LogBook.routes(main.chapter_index)
		for index in 4:
			lines.append("%s. %s" % [main.briefing().sector_names[index], routes[index]])
	return " ".join(lines)


func announce_flight(main: Main) -> void:
	_context = ""
	var phase: String = Main.Screen.keys()[main.screen].capitalize()
	var gun := "Gun %d" % main.encounter.rank if main.firing else "Fire off. Space to restart"
	_announce("%s. Hull %d. %s." % [phase, main.encounter.hull, gun])


func _announce_focus(include_context := false) -> void:
	var message := _context if include_context else ""
	if current != &"":
		message += " %s button." % _labels[current]
	_announce(message.strip_edges())


func _announce(message: String) -> void:
	if accessibility_name == message:
		return
	accessibility_name = message
	if _web != null:
		_web.announce(message)
