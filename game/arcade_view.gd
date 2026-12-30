extends RefCounted
## Draw through Menu so the visible face, pressure feedback and hit area share
## one source of truth. Main owns navigation and all changes to these records.

const Art := preload("res://pixel_art.gd")
const LogBook := preload("res://field_log.gd")
const GUIDE := [
	["START", "Pick a fighter, gun and difficulty.", "Select Choose, then Launch."],
	["MOVE", "Use the arrow keys or drag.", "Dodge beams and enemy ships."],
	["ATTACK", "Guns fire automatically.", "Space stops or restarts fire.", "Collect cells to power up."],
	["MENUS", "Arrows move. Enter selects.", "Esc goes back or pauses.", "P also pauses or resumes."],
]
const HUB := [&"daily", &"endless", &"colors", &"playtest"]
const PAINT := [&"color_0", &"color_1", &"color_2"]
const TITLES := {
	&"hub": "ARCADE", &"daily": "DAILY", &"endless": "ENDLESS",
	&"colors": "COLORS", &"playtest": "PLAYTEST", &"notes": "FLIGHT NOTES",
}
const ACCENTS := [Color("ffb854"), Color("64f8cc"), Color("cfabff"), Color("97ceff")]


static func layout(m: Control, s: Dictionary) -> void:
	var frame: Rect2 = m._menu_bounds().grow(-12)
	var mid := frame.get_center().round()
	var h := maxf(56, ceilf(s.min_touch))
	var bottom := frame.end.y - h - 4
	var x := frame.position.x
	var w := frame.size.x
	var half := floorf((w - 10) / 2)
	if s.arcade_page == &"guide":
		m._register(&"motion", Rect2(x, bottom - h - 12, w, h))
		m._register(&"back", Rect2(x, bottom, w, h))
		return
	if s.paused:
		if s.confirming_end:
			# Both actions clear the original Resume and End Run footprints.
			m._register(&"cancel", Rect2(mid.x - 140, bottom, 132, h))
			m._register(&"confirm_end", Rect2(mid.x + 8, bottom, 132, h))
		else:
			m._register(&"end_run", Rect2(mid.x - 80, mid.y + 54, 160, h))
		return
	if s.screen == Main.Screen.LOST or s.screen == Main.Screen.CLEAR:
		var first := &"retry" if s.screen == Main.Screen.LOST else &"replay"
		# Return sits in the hub's empty footer, outside all four destinations.
		var panel := Rect2(mid.x - 154, bottom - 346, 308, 350 + h)
		m._hit[&"_panel"] = panel
		m._register(first, Rect2(mid.x - 110, bottom - h - 14, 220, h))
		m._register(&"arcade", Rect2(mid.x - 70, bottom, 140, h))
		return
	if s.arcade_page != &"erase":
		m._register(&"back", Rect2(x, frame.position.y, 82, h))
	match s.arcade_page:
		&"hub":
			var top := frame.position.y + h + 26
			var row := floorf((bottom - top - 48) / 4)
			for i in HUB.size():
				m._register(HUB[i], Rect2(x, top + i * (row + 12), w, row))
		&"daily", &"endless":
			m._register(&"start_run", Rect2(x, bottom, w, h))
		&"colors":
			var third := floorf((w - 20) / 3)
			for i in PAINT.size():
				m._register(PAINT[i], Rect2(x + (third + 10) * i, bottom - h - 52, third, h))
			if ArcadeRecords.unlocked(s.color_index, s.progress) and s.color_index != s.active_color:
				m._register(&"equip", Rect2(x, bottom, w, h))
		&"playtest":
			m._register(&"toggle_notes", Rect2(x, bottom, w, h))
			var actions := frame.position.y + h + 24
			m._register(&"view_notes", Rect2(x, actions, half, h))
			m._register(&"erase_notes", Rect2(x + half + 10, actions, half, h))
		&"notes":
			if s.note_index > 0:
				m._register(&"older", Rect2(x, bottom, half, h))
			if s.note_index + 1 < s.notes.rows.size():
				m._register(&"newer", Rect2(x + half + 10, bottom, half, h))
		&"erase":
			m._register(&"cancel", Rect2(x, mid.y + 12, half, h))
			m._register(&"confirm_erase", Rect2(x + half + 10, mid.y + 12, half, h))


static func _line(m: Control, box: Rect2, y: float, label: String, size: int, ink: Color) -> void:
	var row := Rect2(box.position.x + 6, y - size * 0.5 - 2, box.size.x - 12, size + 4)
	m._text_in(label, row, Art.fit_size(m.FONT, label, size, row.size.x), ink)


static func paint(m: Control, s: Dictionary) -> void:
	var frame: Rect2 = m._menu_bounds().grow(-12)
	var mid := frame.get_center().round()
	if s.paused:
		if s.confirming_end:
			var top: float = m.visual_rect(&"cancel").position.y
			var destination := "ARCADE" if m._challenge() else "MAP"
			# Even over a bright ship or beam, keep the decision easy to read.
			m._draw_panel(Rect2(mid.x - 140, top - 156, 280, 134), 8, m.STEEL)
			_line(m, frame, top - 120, "END RUN?", 23, m.IVORY)
			_line(m, frame, top - 79, "RETURN TO " + destination, 15, m.MUTED)
			_line(m, frame, top - 49, "NO REWARDS OR NEW BEST.", 14, m.AMBER)
			m._draw_button(&"cancel", "CANCEL", true, 16)
			m._draw_button(&"confirm_end", "END RUN", false, 16)
		else:
			_line(m, frame, mid.y - 72, "PAUSED", 22, m.IVORY)
			m._draw_button(&"end_run", "END RUN", false, 16)
		return
	if s.screen == Main.Screen.LAUNCH:
		if s.lap > 1:
			var card := Rect2(mid.x - 130, mid.y - 54, 260, 108)
			m._draw_panel(card, 8, m.MINT)
			_line(m, card, mid.y - 24, "LAP %d" % s.lap, 24, m.IVORY)
			_line(m, card, mid.y + 5, "HULL %d  /  GUN 1" % s.hull, 15, m.MINT)
			_line(m, card, mid.y + 30, "HARD  /  " + s.run_spec.pattern_name(s.lap), 13, m.AMBER)
		return
	if s.screen == Main.Screen.LOST or s.screen == Main.Screen.CLEAR:
		_result(m, s)
		return
	m.draw_rect(Rect2(Vector2.ZERO, s.visible_size).grow(32), Color("040e1d"))
	if s.arcade_page == &"guide":
		_guide(m, s, frame)
		return
	if s.arcade_page == &"erase":
		_line(m, frame, mid.y - 100, "CLEAR NOTES?", 23, m.IVORY)
		_line(m, frame, mid.y - 60, "STOP RECORDING AND ERASE", 14, m.MUTED)
		_line(m, frame, mid.y - 36, "ALL ATTEMPTS AND TOTALS.", 14, m.AMBER)
		m._draw_button(&"cancel", "CANCEL", true, 16)
		m._draw_button(&"confirm_erase", "CLEAR", false, 16)
		return
	var back: Rect2 = m.visual_rect(&"back")
	m._draw_button(&"back", "BACK", false, 14)
	var heading := Rect2(back.end.x + 6, back.position.y, frame.size.x - 88, back.size.y)
	var warning: bool = s.arcade_session_only and s.arcade_page not in [&"playtest", &"notes"]
	_line(m, heading, heading.get_center().y - (10 if warning else 0), TITLES[s.arcade_page], 23, m.IVORY)
	if warning:
		_line(m, heading, heading.get_center().y + 13, "ARCADE SAVE  /  SESSION ONLY", 11, m.AMBER)
	var body := frame.grow_side(SIDE_TOP, -back.size.y - 12)
	match s.arcade_page:
		&"hub":
			_hub(m, s, body)
		&"daily", &"endless":
			_flight(m, s, body)
		&"colors":
			_colors(m, s, body)
		&"playtest":
			_playtest(m, s, body)
		&"notes":
			_notes(m, s, body)


static func _distance(laps: int, step: int) -> String:
	if laps < 0:
		return "NO RUN YET"
	var label := "%d LAP" % laps if laps == 1 else "%d LAPS" % laps
	if step > 0:
		label += "  +  BOSS" if step == 5 else "  +  SECTOR %d" % step
	return label


static func _hub(m: Control, s: Dictionary, body: Rect2) -> void:
	var status := [
		RunSpec.date_label(s.today.day) + " UTC",
		_distance(s.records.laps, s.records.step),
		ArcadeRecords.COLORS[s.active_color] + " EQUIPPED",
		"RECORDING" if s.notes.enabled else "NOTES OFF",
	]
	for i in HUB.size():
		var r: Rect2 = m.face_rect(HUB[i])
		var c := r.get_center().round()
		var ink: Color = ACCENTS[i]
		Art.fill_cut(m, r, 7, m.PANEL_DARK)
		Art.stroke_cut(m, r, 7, Color("5e8095"), 2)
		_badge(m, Vector2(r.position.x + 45, c.y), i, ink)
		var text := Rect2(r.position.x + 89, c.y - 26, r.size.x - 122, 27)
		m._text_in(TITLES[HUB[i]], text, 19, ink, false)
		text.position.y += 26
		m._text_in(status[i], text, Art.fit_size(m.FONT, status[i], 12, text.size.x), m.IVORY, false)
		for n in range(-2, 3):
			m.draw_rect(Rect2(r.end.x - 17 - abs(n) * 3, c.y + n * 3, 5, 3), m.IVORY)
	_line(m, body, body.end.y - 32, "ONLY CAMPAIGN UNLOCKS CHAPTERS.", 12, m.MUTED)


# Original 3-unit sprites. Daybreak, a looping flight path, a paint fan and a log.
const GLYPHS := [
	[".......x.......", "...x.......x...", "......ooo......", ".x..ooooooo..x.", "....oowwwoo....", "...oowwwwwoo...", "xx.oowwwwwoo.xx", "...............", ".xxxxxxxxxxxxx.", "....ooooooo....", "......ooo......"],
	["...............", "...........w...", "..xxx.....xxx..", ".xx.xx...xx.xx.", "xx...xx.xx...xx", "xo....xwx....ox", "oo...ox.xo...oo", ".oo.oo...oo.oo.", "..ooo.....ooo..", "...w...........", "..............."],
	["...xxxx........", "...xwwx..ooo...", "...xwwx.owwo...", "...xxxxowwo....", "...xwwxooo.xxx.", "...xwwxo.xxxwx.", "...xxxxxxxwwxx.", "...xwwxxwwxxx..", "...xwwxxxxx....", "...xxxxxx......", "..............."],
	["....xxxxxxx....", "..xxwwwwwwwxx..", "..x.xxxxxxx.x..", "..x.........x..", "..x.owwwwww.x..", "..x.........x..", "..x.owwww...x..", "..x.........x..", "..x.owwwww..x..", "..x.........x..", "..xxxxxxxxxxx.."],
]


static func _badge(m: Control, at: Vector2, index: int, ink: Color) -> void:
	var pixels: Array = GLYPHS[index]
	for y in pixels.size():
		for x in pixels[y].length():
			var bit: String = pixels[y][x]
			if bit != ".":
				var color: Color = m.IVORY if bit == "w" else (Color("ff8466") if bit == "o" else ink)
				m.draw_rect(Rect2(at.x + (x - 7) * 3, at.y + (y - 5) * 3, 3, 3), color)


# Draw a striped sunrise or crossing orbital tracks behind the actual loadout.
# On short screens the display compresses before the actions or text do.
static func _showcase(m: Control, box: Rect2, ship: Fighter, id: int, page: StringName) -> void:
	var c := box.get_center().round()
	var daily := page == &"daily"
	var colors := page == &"colors"
	var radius := minf(84, floorf(box.size.y / 2) - 6)
	for i in 38:
		var x := posmod(i * 83, int(box.size.x - 8))
		var y := posmod(i * i * 17, int(box.size.y - 8))
		m.draw_rect(Rect2(box.position + Vector2(x + 4, y + 4), Vector2(2, 2)), m.STEEL)
	if daily:
		for y in range(-int(radius), int(radius), 4):
			var extent := floorf(sqrt(maxf(0, radius * radius - y * y)) / 4) * 4
			var ink := Color("ffc060").lerp(Color("943052"), (y + radius) / (radius * 2))
			m.draw_rect(Rect2(c.x - extent, c.y + y, extent * 2, 4 if y < 0 else 2), ink)
	else:
		for side in [-1, 1]:
			var ink := Color("365572") if colors else (Color("42c8b5") if side == 1 else Color("856ac2"))
			var path := PackedVector2Array()
			for i in 97:
				var angle := i * TAU / 96
				var offset := Vector2(125 * cos(angle), radius * (0.36 * sin(angle) + side * 0.51 * cos(angle)))
				path.append(c + (offset / 2).round() * 2)
			m.draw_polyline(path, ink, 2)
			var mark := path[8 if side == 1 else 56]
			m.draw_rect(Rect2(mark - Vector2(4, 4), Vector2(8, 8)), ink)
			m.draw_rect(Rect2(mark - Vector2(2, 2), Vector2(4, 4)), m.IVORY)
	ShipColors.preview(m, c, ship, id, 2.0 if box.size.y >= 158 else 1.5)


static func _flight(m: Control, s: Dictionary, body: Rect2) -> void:
	var daily: bool = s.arcade_page == &"daily"
	var spec: RunSpec = s.today if daily else RunSpec.endless(s.fighter_index, s.gun_mode)
	var ship := Main.FIGHTERS[spec.fighter_index]
	var launch: Rect2 = m.visual_rect(&"start_run")
	var y := launch.position.y
	var title := RunSpec.date_label(spec.day) + " UTC" if daily else "SURVIVE LAUNCH RAIL"
	_line(m, body, body.position.y + 14, title, 15, m.AMBER if daily else m.MINT)
	var sky := Rect2(body.position.x, body.position.y + 34, body.size.x, y - body.position.y - 245)
	_showcase(m, sky, ship, s.active_color, s.arcade_page)
	_line(m, body, y - 192, ship.title + "  /  " + ship.mode_title(spec.gun), 17, m.IVORY)
	var rules := [
		"NORMAL LAUNCH RAIL  /  " + spec.pattern_name(),
		"TIGHT FANS. WEAVE THROUGH THE GAPS." if spec.pattern == 0 else "WIDE FANS. WATCH THE OUTER GAPS.",
		"REPLAY KEEPS THIS DATE AND LOADOUT.",
	] if daily else [
		"NORMAL FIRST. HARD FROM LAP 2.",
		"PATTERNS ALTERNATE. KEEP YOUR HULL.",
		"GUN AND CELLS RESET EACH LAP.",
	]
	for i in rules.size():
		_line(m, body, y - 156 + 23 * i, rules[i], 13, m.MUTED)
	var best := _distance(s.records.laps, s.records.step)
	if daily:
		var ticks: int = s.records.daily_best(spec.day)
		best = m._time(ticks) if ticks > 0 else "NO CLEAR YET"
	var metric := "FASTEST TODAY" if daily else "BEST  /  LAPS THEN SECTOR"
	m._draw_caption(metric, Rect2(body.position.x, y - 77, body.size.x, 18))
	_line(m, body, y - 35, best, 18, m.MINT)
	m._draw_button(&"start_run", "LAUNCH", true, 20)


static func _colors(m: Control, s: Dictionary, body: Rect2) -> void:
	var ship := Main.FIGHTERS[s.fighter_index]
	var id: int = s.color_index
	var first: Rect2 = m.visual_rect(PAINT[0])
	_line(m, body, body.position.y + 18, ship.title, 18, m.IVORY)
	var sky := Rect2(body.position.x, body.position.y + 38, body.size.x, first.position.y - body.position.y - 76)
	_showcase(m, sky, ship, id, &"colors")
	_line(m, body, first.position.y - 22, "ACCENT ONLY  /  SAME STATS", 12, m.MUTED)
	for i in PAINT.size():
		var box: Rect2 = m._draw_choice(PAINT[i], i == id, m.MINT, Color("0b3437"))
		var ink := Color(ShipColors.ENAMEL[2][i])
		var c := box.get_center().round()
		m.draw_rect(Rect2(c.x - 15, c.y - 19, 30, 5), ink)
		_line(m, box, c.y, ArcadeRecords.COLORS[i], 14, m.IVORY)
		var tag := "OWNED" if ArcadeRecords.unlocked(i, s.progress) else "LOCKED"
		_line(m, box, c.y + 16, "ON SHIP" if i == s.active_color else tag, 10, m.MINT if i == s.active_color else m.MUTED)
	var ready: bool = m.visual_rect(&"equip").has_area()
	var hint := "CLEAR CHAPTER %d TO UNLOCK" % ArcadeRecords.REQUIRED_CHAPTERS[id]
	if ready:
		m._draw_button(&"equip", "EQUIP " + ArcadeRecords.COLORS[id], true, 17)
	elif id == s.active_color:
		hint = ArcadeRecords.COLORS[id] + " EQUIPPED"
	if not ready:
		_line(m, body, body.end.y - 51, hint, 16, m.MINT if id == s.active_color else m.AMBER)


static func _playtest(m: Control, s: Dictionary, body: Rect2) -> void:
	var notes: SessionNotes = s.notes
	var view: Rect2 = m.visual_rect(&"view_notes")
	var c := roundf((view.end.y + m.visual_rect(&"toggle_notes").position.y) / 2)
	_badge(m, Vector2(body.get_center().x, c - 132), 3, ACCENTS[3])
	_line(m, body, c - 91, "RECORDING" if notes.enabled else "NOTES OFF", 20, m.MINT if notes.enabled else m.IVORY)
	var lines := [
		"TRACK LOADOUT, ROUTE, TIME, RESULT,",
		"DEATH ZONE, CAUSE AND NEXT CHOICE.",
		"KEEP TOTALS AND THE LAST 20 RUNS.",
		"ANONYMOUS. NOTHING LEAVES THE GAME.",
		"STOP KEEPS NOTES. EXIT ERASES THEM.",
	]
	for i in lines.size():
		_line(m, body, c - 48 + 24 * i, lines[i], 13, m.MUTED)
	_line(m, body, c + 110, "NO ATTEMPTS" if notes.rows.is_empty() else "%d ATTEMPTS IN VIEW" % notes.rows.size(), 13, m.AMBER)
	m._draw_button(&"view_notes", "VIEW NOTES", false, 14)
	m._draw_button(&"erase_notes", "CLEAR", false, 14)
	m._draw_button(&"toggle_notes", "STOP" if notes.enabled else "START", true, 18)


static func _notes(m: Control, s: Dictionary, body: Rect2) -> void:
	var notes: SessionNotes = s.notes
	var counts := notes.totals
	var y := body.position.y + 12
	m._draw_caption("SESSION TOTALS", Rect2(body.position.x, y - 9, body.size.x, 18))
	var lines := [
		"LOST %d   CLEAR %d   QUIT %d" % [counts.lost, counts.clear, counts.quit],
		"RETRY %d   REPLAY %d" % [counts.retry, counts.replay],
		"MAP OR NEXT %d   ARCADE %d" % [counts.map, counts.arcade],
	]
	for i in lines.size():
		_line(m, body, y + 28 + 23 * i, lines[i], 14, m.IVORY)
	if notes.rows.is_empty():
		_line(m, body, body.get_center().y, "NO ATTEMPTS", 17, m.MUTED)
		return
	var index := clampi(s.note_index, 0, notes.rows.size() - 1)
	var row: Dictionary = notes.rows[index]
	var count: int = counts.lost + counts.clear + counts.quit
	var page := "ATTEMPT %d OF %d" % [count - notes.rows.size() + index + 1, count]
	if count > notes.rows.size():
		page += "  /  LAST 20"
	m._draw_caption(page, Rect2(body.position.x, y + 103, body.size.x, 18))
	var ship := Main.FIGHTERS[row.fighter_index]
	var mode := String(row.mode).to_upper()
	var route := "LAP %d" % row.lap if row.mode == &"endless" else "STAGE %d" % (row.chapter + 1)
	var step := "BOSS" if row.step == 5 else "SECTOR %d" % row.step
	var elapsed: String = m._time(row.ticks) if row.ticks else "0:00.00"
	var next := "-" if row.followup == &"" else String(row.followup).to_upper()
	if row.followup == &"map":
		next = "MAP OR NEXT"
	var details := [
		mode + "  /  " + route,
		ship.title + "  /  " + ship.mode_title(row.gun),
		Main.DIFFICULTIES[row.level].title + "  /  GUN %d" % row.rank,
		step + "  /  " + elapsed,
		String(row.outcome).to_upper() + "  /  " + next,
	]
	if row.outcome == &"lost":
		var cause: String = LogBook.loss_tip(row.chapter, row.cause)[0] if row.cause != &"" else "UNKNOWN"
		details.append(cause + "  /  " + row.zone)
	var gap := minf(38, floorf((body.size.y - 232) / 6))
	for i in details.size():
		_line(m, body, y + 149 + gap * i, details[i], 16 if i == 0 else 14, m.MINT if i == 0 else (m.AMBER if i >= 4 else m.IVORY))
	for key in [&"older", &"newer"]:
		if m.visual_rect(key).has_area():
			m._draw_button(key, String(key).to_upper(), false, 15)


static func _result(m: Control, s: Dictionary) -> void:
	var lost: bool = s.screen == Main.Screen.LOST
	if lost and not m.lost_ready:
		return
	var spec: RunSpec = s.run_spec
	var daily := spec.mode == &"daily"
	var result: Dictionary = s.clear_result
	var card: Rect2 = m.panel_rect()
	var y := card.position.y
	if lost:
		m.draw_rect(Rect2(Vector2.ZERO, s.visible_size).grow(20), Color(0.016, 0.04, 0.08, 0.72))
	m._draw_panel(card, 9, m.STEEL if lost else m.MINT)
	var subtitle := "DAILY  /  " + RunSpec.date_label(spec.day) + " UTC" if daily else "ENDLESS"
	_line(m, card, y + 25, subtitle, 13, m.MINT)
	_line(m, card, y + 57, "HULL LOST" if lost else "RAIL CLEAR", 23, m.IVORY)
	if lost:
		var tip := LogBook.loss_tip(spec.chapter, s.damage_source)
		_line(m, card, y + 91, tip[0], 15, m.AMBER)
		var line_y := y + 115
		for part: String in LogBook._wrap(tip[1], 13, card.size.x - 28):
			_line(m, card, line_y, part, 13, m.IVORY)
			line_y += 17
	else:
		_badge(m, Vector2(card.get_center().x, y + 110), 0, ACCENTS[0])
	var best := _distance(s.records.laps, s.records.step)
	if daily:
		var ticks: int = s.records.daily_best(spec.day)
		best = m._time(ticks) if ticks > 0 else "NO CLEAR YET"
		if not lost:
			_line(m, card, y + 164, "TIME  " + m._time(s.run_ticks), 19, m.IVORY)
	else:
		_line(m, card, y + 164, _distance(result.laps, result.step), 17, m.IVORY)
	var prefix := "NEW BEST" if result.get("new_best", false) else "BEST"
	_line(m, card, y + 194, prefix + "  /  " + best, 14, m.MINT)
	if s.arcade_session_only:
		_line(m, card, y + 220, "ARCADE SAVE  /  SESSION ONLY", 11, m.AMBER)
	elif not daily:
		_line(m, card, y + 220, "RETRY STARTS AT LAP 1", 11, m.MUTED)
	if lost:
		m._draw_button(&"retry", "RETRY", true, 20)
	else:
		m._draw_button(&"replay", "REPLAY", true, 20)
	m._draw_button(&"arcade", "ARCADE", false, 15)


static func _guide(m: Control, s: Dictionary, frame: Rect2) -> void:
	_line(m, frame, frame.position.y + 21, "HOW TO PLAY", 23, m.IVORY)
	var y := frame.position.y + 46
	var available: float = m.visual_rect(&"motion").position.y - y - 10
	var step := floorf(available / 16)
	for group in GUIDE:
		var box := Rect2(frame.position.x, y, frame.size.x, group.size() * step + 6)
		m._draw_panel(box, 6, m.STEEL_LINE)
		for i in group.size():
			_line(m, box, y + 3 + (i + 0.5) * step, group[i].to_upper(), 15, m.MINT if i == 0 else m.IVORY)
		y += (group.size() + 0.5) * step
	var motion := "REDUCED" if s.reduced_motion else "FULL"
	m._draw_button(&"motion", "MENU MOTION  /  " + motion, false, 15)
	m._draw_button(&"back", "BACK TO HANGAR", true, 17)
