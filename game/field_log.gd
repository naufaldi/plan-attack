extends RefCounted
## Illustrated pages for the optional map log. No run state is changed here.

const Art := preload("res://pixel_art.gd")
const FONT: Font = preload("res://art/orbit_relay.ttf")
const PORTRAITS: Texture2D = preload("res://art/logbook.png")
const FIGHTERS: Texture2D = preload("res://art/fighters.png")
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
	["MK-IV GUN CORE", "ONE CORE STILL WORKS. IRI BOLTS IT INTO YOUR SHIP. THE OTHER RIDES DARK UNDER SABLE-4."],
	["LATCH", "SPEAR FIRES STRAIGHT. SLUG AIMS A LITTLE TO EITHER SIDE AND DROPS A SCOUT IN ONE HIT. LINE UP FOR DEADBOLT."],
	["RAIL SWEEPER", "BUILT TO CLEAR THE TWIN TRACKS OF DEBRIS. TWIN FIRES BOTH BARRELS TOGETHER. RAPID ALTERNATES THEM."],
]
const THREATS := [
	["SCOUT / WEAVER", "UNARMED SPOTTERS. THEIR HULLS HURT ON CONTACT AND SOAK SHOTS AIMED AT THE GUNS."],
	["BULWARK", "A SALVAGE TUG WITH ITS HOOKS CUT OFF. ITS PLOW IS ARMOR AND ITS HULL HURTS ON CONTACT."],
	["SENTRY / TWIN ARC", "THEIR HULLS HURT ON CONTACT. ONE GUN LIGHT IS ONE SHOT. TWO MAKE A FORK. MOVE AS THEY LIGHT UP."],
	["BATTERY / CARRIAGE", "ITS HULL HURTS ON CONTACT. IT GLOWS, THEN FIRES A BEAM DOWN ONE LANE. THE CARRIAGE BRAKES BEFORE FIRING."],
	["ESCORT SKIFF", "ITS HULL HURTS ON CONTACT. WATCH THE COURIER PAUSE, BREAK IT AND CATCH THE CELL TO UPGRADE YOUR GUN."],
]


static func draw_page(canvas: Control, bounds: Rect2, stage: LaunchRail,
		tab: int, selected: int, cleared: bool) -> void:
	# Draw at the original pixel size. Leave room for the extra recorder after rescue.
	var count := 4 if tab == 1 or (tab == 0 and not cleared) else 5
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
					Art.frame_clipped(canvas, FIGHTERS, Vector2i(112, 96), 2, 1 if i == 2 else 5,
						Vector2(56, 44), image_center, row)
			2:
				Art.frame(canvas, DRONES, Vector2i(64, 64), 1 if i == 0 else 0, i, Vector2(32, 32), image_center)
				label = THREATS[i][0]
				body = THREATS[i][1]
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
