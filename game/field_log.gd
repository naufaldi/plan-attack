extends RefCounted
## Illustrated pages for the optional map log. No run state is changed here.

const Art := preload("res://pixel_art.gd")
const FONT: Font = preload("res://art/orbit_relay.ttf")
const PORTRAITS: Texture2D = preload("res://art/logbook.png")
const FIGHTERS: Texture2D = preload("res://art/fighters.png")
const VIPER: Texture2D = preload("res://art/viper.png")
const DRONES: Texture2D = preload("res://art/variants.png")
const IVORY := Color("ffeed0")
const TEXT := Color("cedde6")
const MINT := Color("64f8cc")
const AMBER := Color("ffc56d")
const LINE := Color("284657")
const COLORS := [MINT, AMBER, Color("d4aaff"), Color("ff9379")]
const ROUTE := [
	"FIVE SHIPS NEED AIR. NELL BLINKS A CABIN LIGHT TWICE ON SABLE-4. IRI LIFTS OFF.",
	"THE AIR PUMPS FALL SILENT. SKIFFS DIVERT THEIR POWER TO THE RAIL GUNS.",
	"THE EVAC ORDER LOST ITS SEAL. DIRECTIVE 4 NOW MARKS ALL FIVE SHIPS HOSTILE.",
	"DEADBOLT HAS NO CREW TO REASON WITH. AT 2:00 ITS GUNS GO LIVE.",
	"THE SORTER SHEAR FOUND A SIGNED COPY. SOMEONE CUT THE SEAL BY HAND.",
]
const CREW := [
	["IRI VALE", "IRI AND HER SISTER NELL FIXED THE BERTH LIGHTS. TWO BLINKS WERE THEIR CODE FOR SAFE."],
	["MK-IV GUN CORE", "ONE CORE STILL WORKS. IRI BOLTS IT INTO YOUR SHIP. THE OTHER TWO RIDE DARK UNDER SABLE-4."],
	["LATCH", "FIVE HULL, SLOW TO DODGE. SPEAR FIRES STRAIGHT. SLUG LEANS TOWARD A TARGET AND PUNCHES ON INTO THE NEXT."],
	["RAIL SWEEPER", "FOUR HULL. BUILT TO CLEAR DEBRIS OFF THE TRACKS. TWIN FIRES BOTH BARRELS TOGETHER. RAPID ALTERNATES THEM."],
	["VIPER", "THREE HULL, FASTEST OF ALL. IT RACED MEDICINE BETWEEN SHIPS. BURST FIRES FOUR AND RESTS. SPREAD FANS THREE."],
]

const FIRST_THREAT := &"foe_scout"
const THREAT_COLS := 5
const SHIPS: Texture2D = preload("res://art/enemies.png")
const TOWERS: Texture2D = preload("res://art/towers.png")
const ORE: Texture2D = preload("res://art/asteroids.png")
const MARKS: Texture2D = preload("res://art/boss_marks.png")
const CLAMPS: Texture2D = preload("res://art/clamps.png")
const DRIVE: Texture2D = preload("res://art/drive.png")
const PANEL := Color("071427")
const ALERT := Color("ff9477")
const PAPER := Color("102639")
const GRID := Color("0c2032")

## The same key routes a tap, selects the portrait and looks up the profile.
## HP names refer to the stage resource used by the active map.
const THREATS := {
	&"foe_scout": {
		"name": "SCOUT", "source": "RAM", "role": "SPOTTER",
		"hp": &"scout_health", "sheet": SHIPS, "frame": Vector2i(0, 0),
		"story": "THIS DRONE ONCE COUNTED SHIPS AT BERTH NINE.",
		"attack": "DIVES OR CROSSES THE RAIL IN A STRAIGHT LINE.",
		"counter": "FIRE AHEAD OF IT. ONE SLUG TAKES IT OUT.",
	},
	&"foe_weaver": {
		"name": "WEAVER", "source": "RAM", "role": "DECOY",
		"hp": &"scout_health", "sheet": DRONES, "frame": Vector2i(1, 0),
		"story": "A LOOSE STABILIZER KEEPS ITS OLD SURVEY LENS SWINGING.",
		"attack": "SWINGS FROM SIDE TO SIDE AS IT DIVES.",
		"counter": "HOLD THE MIDDLE OF ITS ARC. LET IT CROSS YOUR FIRE.",
	},
	&"foe_bulwark": {
		"name": "BULWARK", "source": "RAM", "role": "SHIELD",
		"hp": &"bulwark_health", "sheet": DRONES, "frame": Vector2i(0, 1),
		"story": "THE YARD CREW PLATED A TUG TO SHIELD THE CONVOY.",
		"attack": "DRIFTS DOWN SLOWLY AND SHIELDS THE GUN BEHIND IT.",
		"counter": "BREAK IT, OR SHOOT PAST ITS EDGE AT THE GUN BEHIND.",
	},
	&"foe_skiff": {
		"name": "SUPPLY SKIFF", "source": "RAM", "role": "COURIER",
		"hp": &"skiff_health", "sheet": SHIPS, "frame": Vector2i(0, 3),
		"story": "IT CARRIES POWER STOLEN FROM THE CONVOY AIR PUMPS.",
		"attack": "CROSSES FROM THE LEFT WITH A GUN CELL ON BOARD.",
		"counter": "LEAD THE SKIFF. CATCH THE CELL WHEN IT LIGHTS UP.",
	},
	&"foe_escort": {
		"name": "ESCORT SKIFF", "source": "RAM", "role": "COURIER",
		"hp": &"skiff_health", "sheet": DRONES, "frame": Vector2i(0, 4),
		"story": "THE GATE SCANS ITS CARGO TWICE BEFORE LETTING IT PASS.",
		"attack": "STOPS FOR A SCAN, THEN DIVES WITH THE SECOND CELL.",
		"counter": "LINE UP EARLY. BREAK IT WHILE IT HANGS STILL.",
	},
	&"foe_sentry": {
		"name": "SENTRY", "source": "SHOT", "role": "PICKET",
		"hp": &"sentry_health", "sheet": SHIPS, "frame": Vector2i(0, 1),
		"story": "ITS RANGEFINDER ONCE GUIDED FREIGHTERS INTO PORT.",
		"attack": "ONE BARREL GLOWS AND LOCKS A SHOT ON YOUR POSITION.",
		"counter": "MOVE AFTER THE FLASH. THE SHOT CANNOT TURN.",
	},
	&"foe_twin": {
		"name": "TWIN ARC", "source": "SHOT", "role": "PICKET",
		"hp": &"twin_sentry_health", "sheet": DRONES, "frame": Vector2i(0, 2),
		"story": "TWO SALVAGE LASERS SHARE A SINGLE RANGEFINDER.",
		"attack": "FIRST PAIR CLOSES ON YOU. THE NEXT PAIR OPENS WIDE.",
		"counter": "TAKE ONE SHORT STEP AFTER EACH FLASH.",
	},
	&"foe_battery": {
		"name": "BATTERY", "source": "BEAM", "role": "BEAM GUN",
		"hp": &"battery_health", "sheet": SHIPS, "frame": Vector2i(0, 2),
		"story": "DEADBOLT FEEDS THIS GUN FROM THE RAIL CAPACITORS.",
		"attack": "ITS BARREL CHARGES, THEN FIRES STRAIGHT DOWN.",
		"counter": "LEAVE THE BARREL LINE. RETURN AFTER THE BEAM FADES.",
	},
	&"foe_carriage": {
		"name": "CARRIAGE", "source": "BEAM", "role": "RAIL GUN",
		"hp": &"battery_health", "sheet": DRONES, "frame": Vector2i(0, 3),
		"story": "THE GUN RIDES A MOTOR ONCE USED TO MOVE CARGO.",
		"attack": "SLIDES SIDEWAYS AND STOPS BEFORE EACH BEAM.",
		"counter": "WATCH WHERE IT STOPS. DODGE TO THE OPEN SIDE.",
	},
	&"foe_turret": {
		"name": "RAIL TURRET", "source": "SHOT", "role": "MOUNT",
		"hp": &"rail_turret_health", "sheet": TOWERS, "frame": Vector2i(16, 0),
		"story": "A THREE-BORE MINING RIG IS BOLTED TO THE TRACK.",
		"attack": "LOCKS ON, THEN FIRES THREE BARRELS IN A SWEEP.",
		"counter": "LEAVE THE CENTER LINE. WAIT FOR THE LAST BARREL.",
	},
	&"foe_siege": {
		"name": "SIEGE TOWER", "source": "SHELL", "role": "HEAVY MOUNT",
		"hp": &"siege_health", "sheet": TOWERS, "frame": Vector2i(10, 1),
		"story": "ITS BORE USED TO PUNCH HOLES IN THE SCRAP BELT.",
		"attack": "FIRES A HEAVY SHELL. CONTACT STILL COSTS ONE HULL.",
		"counter": "DODGE WHEN THE BORE GLOWS. THE SHELL FLIES STRAIGHT.",
	},
	&"foe_small": {
		"name": "SMALL ASTEROID", "source": "RAM", "role": "DEBRIS",
		"hp": &"small_asteroid_health", "sheet": ORE, "frame": Vector2i(12, 0),
		"story": "A CHIP OF IRON ORE KNOCKED LOOSE BY THE RAIL GUNS.",
		"attack": "DRIFTS DIAGONALLY. CONTACT COSTS A HULL POINT.",
		"counter": "CLEAR IT WITH ONE SLUG OR PASS BEHIND IT.",
	},
	&"foe_large": {
		"name": "LARGE ASTEROID", "source": "RAM", "role": "DEBRIS",
		"hp": &"large_asteroid_health", "sheet": ORE, "frame": Vector2i(3, 1),
		"story": "HOT SEAMS RUN THROUGH THIS CHUNK OF THE SCRAP BELT.",
		"attack": "CRACKS UNDER FIRE. BREAKS INTO TWO SMALLER ROCKS.",
		"counter": "SHOOT EARLY. WATCH BOTH FRAGMENTS DRIFT APART.",
	},
	&"foe_clamp": {
		"name": "DEADBOLT CLAMP", "source": "BEAM", "role": "BOSS 1",
		"hp": &"clamp_health", "sheet": MARKS, "frame": Vector2i(0, 0),
		"story": "TWO JAWS HOLD THE FIVE SHIPS ON THE LAUNCH RAIL.",
		"attack": "THE JAWS TAKE TURNS FIRING STRAIGHT DOWN.",
		"counter": "FOCUS ON ONE JAW. MOVE WHEN ITS BARREL GLOWS.",
	},
	&"foe_drive": {
		"name": "DEADBOLT DRIVE", "source": "SHOT", "role": "BOSS 1",
		"hp": &"drive_health", "sheet": MARKS, "frame": Vector2i(1, 0),
		"story": "IRI NEEDS ONE GAP IN THE BLOCKADE TO GET NELL OUT.",
		"attack": "THE SHUTTERS LIGHT UP BEFORE EACH WALL OF SHOTS.",
		"counter": "SLIP THROUGH THE GAP. FIRE AT THE OPEN CORE.",
	},
}


static func draw_page(canvas: Control, bounds: Rect2, stage: LaunchRail,
		tab: int, selected: int, cleared: bool) -> void:
	# Draw at the original pixel size. Leave room for the extra recorder after rescue.
	var count := CREW.size() if tab == 1 else (5 if cleared else 4)
	var step := floorf(bounds.size.y / count)
	for i in count:
		var row := Rect2(bounds.position + Vector2(0, i * step), Vector2(bounds.size.x, step))
		var focus := tab == 0 and i == selected
		var ink: Color = COLORS[i] if tab == 0 and i < 4 else AMBER
		if focus:
			Art.fill_cut(canvas, row.grow(-1.0), 6, Color("103047"))
			canvas.draw_rect(Rect2(row.position.x, row.position.y + 7, 3, row.size.y - 14), ink)
		elif i > 0 and (tab != 0 or i != selected + 1):
			canvas.draw_rect(Rect2(row.position, Vector2(row.size.x, 1)), LINE)
		var image_x := 41.0 if tab != 1 or i < 2 else 53.0
		var image_center := Vector2(row.position.x + image_x, roundf(row.get_center().y))
		var text_x := row.position.x + image_x * 2
		var label := ""
		var body := ""
		var stamp := ""
		match tab:
			0:
				Art.frame(canvas, PORTRAITS, Vector2i(64, 64), i if i < 4 else 5, 0, Vector2(32, 32), image_center)
				label = stage.sector_names[i] if i < 4 else "SCRAP BELT"
				body = ROUTE[i]
				stamp = stage.sector_labels[i] if i < 4 else "LOCKED"
			1:
				label = CREW[i][0]
				body = CREW[i][1]
				if i < 2:
					Art.frame(canvas, PORTRAITS, Vector2i(64, 64), 4 if i == 0 else 6, 0,
						Vector2(32, 32), image_center)
					if i == 0:
						stamp = "PILOT"
						ink = MINT
				else:
					Art.frame_clipped(canvas, VIPER if i == 4 else FIGHTERS, Vector2i(112, 96), 2, 5 if i == 3 else 1,
						Vector2(56, 44), image_center, row)
		var copy := Rect2(text_x, row.position.y + 4, row.end.x - text_x - 6, step - 8)
		_draw_entry(canvas, copy, label, body, stamp, ink)


static func _draw_entry(canvas: Control, box: Rect2, title: String, body: String, stamp: String, ink: Color) -> void:
	var stamp_w := Art.text_width(FONT, stamp, 11) + 6.0 if not stamp.is_empty() else 0.0
	var size := Art.fit_size(FONT, title, 14, box.size.x - stamp_w)
	var text_size := 13
	var lines := PackedStringArray()
	while text_size >= 9:
		lines = _wrap(body, text_size, box.size.x)
		if 20 + lines.size() * (text_size + 2) <= box.size.y or text_size == 9:
			break
		text_size -= 1
	var total := 20 + lines.size() * (text_size + 2)
	var y := roundf(box.get_center().y - total / 2.0)
	Art.text_in(canvas, FONT, title, Rect2(box.position.x, y, box.size.x - stamp_w, 16), size, ink, false)
	if stamp_w > 0:
		Art.text_in(canvas, FONT, stamp, Rect2(box.end.x - stamp_w, y, stamp_w, 16), 11, IVORY)
	y += 20.0
	for line in lines:
		Art.text_in(canvas, FONT, line, Rect2(box.position.x, y, box.size.x, text_size + 2), text_size, TEXT, false)
		y += text_size + 2


static func _wrap(text: String, size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var current := ""
	for word in text.split(" "):
		var next := word if current.is_empty() else current + " " + word
		if not current.is_empty() and Art.text_width(FONT, next, size) > width:
			lines.append(current)
			current = word
		else:
			current = next
	lines.append(current)
	return lines


## Keep the targets edge-to-edge, with the outlines inset. At larger font
## densities a fourth row uses the extra space on tall handsets.
static func threat_rects(bounds: Rect2, min_touch: float) -> Dictionary:
	var cols := clampi(int(bounds.size.x / maxf(min_touch, 1)), 1, THREAT_COLS)
	var rows := ceili(float(THREATS.size()) / cols)
	var pitch := floorf(bounds.size.x / cols)
	var height := maxf(ceilf(min_touch), minf(66.0, floorf(bounds.size.y * 0.405 / rows)))
	height = maxf(height, 59.0)
	var origin := bounds.position + Vector2(floorf((bounds.size.x - cols * pitch) * 0.5), 0)
	var rects := {}
	var i := 0
	for action: StringName in THREATS:
		var offset := Vector2((i % cols) * pitch, floori(float(i) / cols) * height)
		rects[action] = Rect2(origin + offset, Vector2(pitch, height))
		i += 1
	return rects


static func threat_stats(stage: LaunchRail, action: StringName) -> Vector2i:
	var damage := stage.heavy_shell_damage if action == &"foe_siege" else LaunchRail.STANDARD_DAMAGE
	return Vector2i(int(stage.get(THREATS[action].hp)), damage)


## A turret that turns its sweep around needs a different answer.
static func threat_counter(stage: LaunchRail, action: StringName) -> String:
	if action == &"foe_turret" and stage.rail_turret_alternates:
		return "SEE WHICH SIDE FIRES FIRST. THE NEXT SWEEP TURNS BACK."
	return THREATS[action].counter


static func _portrait(canvas: Control, action: StringName, box: Rect2, detailed: bool) -> void:
	var pos := box.get_center().round()
	if detailed and action == &"foe_clamp":
		Art.frame_clipped(canvas, CLAMPS, Vector2i(120, 96), 3, 0, Vector2(60, 48), pos, box)
	elif detailed and action == &"foe_drive":
		Art.frame_clipped(canvas, DRIVE, Vector2i(96, 96), 1, 0, Vector2(48, 48), pos, box)
	else:
		var data: Dictionary = THREATS[action]
		var frame: Vector2i = data.frame
		Art.frame_clipped(canvas, data.sheet, Vector2i(64, 64), frame.x, frame.y,
			Vector2(32, 32), pos, box)


## `ring` is the slot the selection mark is passing over, and `fresh` runs to 1 as
## a newly picked profile comes up. `drift` moves the profile only, never a slot.
static func draw_threats(canvas: Control, page: Rect2, stage: LaunchRail, selected: StringName,
		slots: Dictionary, ring: Rect2, fresh: float, drift: Vector2) -> void:
	var bottom := page.position.y
	var ordinal := 0
	var number := 0
	for action: StringName in THREATS:
		ordinal += 1
		var slot: Rect2 = slots[action]
		bottom = maxf(bottom, slot.end.y)
		var tile := slot.grow(-1)
		var lit := action == selected
		if lit:
			number = ordinal
		Art.fill_cut(canvas, tile, 4, Color("174237") if lit else GRID)
		_portrait(canvas, action, tile.grow(-1), false)
		if not lit:
			Art.stroke_cut(canvas, tile.grow(-1), 4, LINE, 1)
	var mark := ring.grow(-1)
	Art.stroke_cut(canvas, mark.grow(-1), 4, MINT, 2)
	canvas.draw_rect(Rect2(mark.get_center().x - 7.0, mark.end.y - 4, 14, 3), MINT)
	var panel := Rect2(page.position + Vector2(2, bottom + 9 - page.position.y) + drift, Vector2(page.size.x - 4, page.end.y - bottom - 9))
	_draw_profile(canvas, panel, stage, selected, number)
	if fresh < 1.0:
		canvas.draw_rect(panel, Color(PANEL, 0.8 * (1.0 - fresh)))


static func _draw_profile(canvas: Control, box: Rect2, stage: LaunchRail, action: StringName,
		number: int) -> void:
	var entry: Dictionary = THREATS[action]
	var stats := threat_stats(stage, action)
	var damage_color := ALERT if stats.y >= 2 else AMBER
	var top := box.position.y
	var x := box.position.x
	var width := box.size.x
	var header := clampf(floorf(box.size.y * 0.36), 76, 104)
	var portrait := Rect2(x, top, header, header)
	Art.fill_cut(canvas, portrait, 7, PAPER)
	# Crosshairs on the specimen plate stay outside the live playfield.
	for i in range(1, 4):
		var d := floorf(header * i * 0.25)
		canvas.draw_rect(Rect2(x + d, top + 4, 1, header - 8), Color("1a3646"))
		canvas.draw_rect(Rect2(x + 4, top + d, header - 8, 1), Color("1a3646"))
	_portrait(canvas, action, portrait, true)
	var right := x + header + 10
	var space := box.end.x - right
	var label := "%02d/%02d  %s" % [number, THREATS.size(), entry.role]
	Art.text_in(canvas, FONT, label, Rect2(right, top + 2, space, 16), 11, MINT, false)
	Art.text_in(canvas, FONT, entry.name, Rect2(right, top + 17, space, header - 49),
		Art.fit_size(FONT, entry.name, 19, space), IVORY, false)
	var hp_width := floorf(space * 0.42)
	var hp_box := Rect2(right, top + header - 28, hp_width, 26)
	var dmg_box := Rect2(right + hp_width + 5, hp_box.position.y, space - hp_width - 5, 26)
	Art.fill_cut(canvas, hp_box, 4, Color("123c3b"))
	Art.fill_cut(canvas, dmg_box, 4, Color("46252a") if stats.y >= 2 else Color("322b27"))
	Art.text_in(canvas, FONT, "%d HP" % stats.x, hp_box, 12, MINT)
	var hit := "%d DMG/%s" % [stats.y, entry.source]
	Art.text_in(canvas, FONT, hit, dmg_box, Art.fit_size(FONT, hit, 12, dmg_box.size.x - 6), damage_color)
	var rows_top := top + header + 4.0
	var story_h := floorf((box.end.y - rows_top) * 0.27)
	var tactic_h := floorf((box.end.y - rows_top - story_h) * 0.5)
	_draw_copy(canvas, Rect2(x + 1, rows_top, width - 2, story_h), entry.story, TEXT)
	var y := rows_top + story_h
	for cue in ["PATTERN", "COUNTER"]:
		var is_attack: bool = cue == "PATTERN"
		canvas.draw_rect(Rect2(x, y, width, 1), LINE)
		Art.text_in(canvas, FONT, cue, Rect2(x, y, 76, tactic_h), 11, damage_color if is_attack else MINT, false)
		_draw_copy(canvas, Rect2(x + 77, y, width - 78, tactic_h),
			entry.attack if is_attack else threat_counter(stage, action), IVORY)
		y += tactic_h


static func _draw_copy(canvas: Control, box: Rect2, copy: String, ink: Color) -> void:
	var size := 13
	var lines := _wrap(copy, size, box.size.x)
	while size > 10 and lines.size() * (size + 2) > box.size.y - 2:
		size -= 1
		lines = _wrap(copy, size, box.size.x)
	var y := roundf(box.get_center().y - lines.size() * (size + 2) / 2.0)
	for line in lines:
		Art.text_in(canvas, FONT, line, Rect2(box.position.x, y, box.size.x, size + 2), size, ink, false)
		y += size + 2
