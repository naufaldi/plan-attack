extends ChapterView

const Art = preload("art.gd")
const Rules = preload("rules.gd")
const Admiral = preload("boss.gd")
const SHEET: Texture2D = preload("res://art/enemies.png")
const AMBER := Color("ffca65")
const LIGHT := Color("fff7da")

var art := Art.new()


func _init() -> void:
	story = {
		"title": "GHOST FLEET", "order": "DODGE WHEN THE WAKES TURN SOLID.",
		"need": "HIT THE FLAGSHIP WITH THREE PRONGS.",
		"pilot": "PAST THE FURNACE, OUR ESCORTS WENT QUIET.",
		"clear": ["NELL HEARS TWO BLINKS IN THE STATIC.", "THE ESCORTS ARE ALIVE.", "THE ANCHOR HAS THEM IN ITS GRIP."],
		"card": "EVENT HORIZON", "pill": "NOW OPEN",
		"hook": "IRI FOLLOWS THE SIGNAL IN.",
	}
	routes = [
		"THE FURNACE IS BEHIND US. THE ESCORTS LEFT A WAKE AMONG SHIPS RETIRED YEARS AGO.",
		"THESE WAKES TURN INTO RAIDERS. ONCE A HULL APPEARS, IT CANNOT CHANGE COURSE.",
		"NELL PICKS OUT A FAMILIAR RHYTHM UNDER THE FLEET'S JAMMING SIGNAL.",
		"TWO COPIES HAVE HOLLOW BRIDGES. LOOK FOR THREE PRONGS. FIRE WHEN THE DIAMOND SHOWS.",
		"THE JAMMER FALLS SILENT. TWO BLINKS COME BACK FROM THE ANCHOR'S GRAVITY WELL.",
	]
	roster = {
		&"foe_needle": {
			"name": "NEEDLE", "role": "RAIDER", "source": "RAM", "hp": &"needle_health",
			"sprite": &"needle", "story": "A BOARDING CRAFT HIDES IN THE OLD FLEET'S WAKE.",
			"attack": "SHOWS ITS HULL, LOCKS YOUR POSITION AND DIVES.",
			"counter": "STEP OFF THE DOTTED LINE WHEN THE HULL APPEARS.",
		},
		&"foe_corsair": {
			"name": "CORSAIR", "role": "AMBUSH", "source": "SHOT/RAM", "hp": &"corsair_health",
			"sprite": &"corsair", "story": "TWIN FINS STEADY A DART GUN UNDER THE BOW.",
			"attack": "FIRES ONE DART AND DIVES ALONG THE SAME LINE.",
			"counter": "DODGE ON REVEAL. LET BOTH DART AND HULL PASS.",
		},
		&"foe_scout": {
			"name": "SCOUT", "role": "SCREEN", "source": "RAM", "hp": &"scout_health",
			"frame": 0, "story": "THE LAST PATROL STILL GUARDS THE EMPTY DOCKS.",
			"attack": "DROPS STRAIGHT DOWN A FLANK OR THE MIDDLE.",
			"counter": "CLEAR A LANE BEFORE THE NEXT RAIDER DIVES.",
		},
		&"foe_skiff": {
			"name": "SUPPLY SKIFF", "role": "COURIER", "source": "RAM", "hp": &"skiff_health",
			"frame": 3, "story": "TWO SKIFFS STILL RUN POWER TO THE FLAGSHIP.",
			"attack": "DESCENDS ON THE LEFT, THEN A SECOND ON THE RIGHT.",
			"counter": "LINE UP EARLY. CATCH THE CELL WHEN IT LIGHTS.",
		},
		&"foe_admiral": {
			"name": "PALE ADMIRAL", "role": "COMMAND", "source": "SHOT", "hp": &"admiral_health",
			"sprite": &"bridge", "story": "ITS FALSE SIGNALS DROWN OUT THE MISSING ESCORTS.",
			"attack": "CASTS TWO HOLLOW COPIES AND FIRES A THREE-WAY FAN.",
			"counter": "DODGE THE FAN. AIM UNDER THE THREE PRONGS WHEN THE DIAMOND SHOWS.",
		},
	}
	tips = {
		&"needle": ["NEEDLE", "MOVE OFF THE LINE ON REVEAL."],
		&"corsair": ["CORSAIR", "DODGE THE DART AND THE DIVE."],
		&"pale_admiral": ["PALE ADMIRAL", "MOVE PAST THE OUTER DART."],
	}


func warm() -> void:
	art.warm()


func map(v: Node2D, scope: Rect2, tick: int, open: bool) -> void:
	var at := scope.get_center().round()
	var tint := Color.WHITE if open else Color("606579")
	art.draw(v, &"chart", at, tint)
	art.draw(v, &"bridge", at + Vector2(0, -51), tint)
	if open:
		var y := posmod(tick, 70) - 42
		for s: int in [-1, 1]:
			v.draw_rect(Rect2(at + Vector2(84 * s - 2, y - 31), Vector2(4, 10)), Art.WAKE)


func scenery(v: Node2D, e: Encounter, scroll: float, visible: Rect2) -> void:
	var sector := e.sector_index()
	var fade := smoothstep(0, 54, e.ticks - e.stage.sector_ticks[sector])
	var top := visible.get_center().y - 480
	var pos := Vector2(0, top + sin(scroll * 0.001) * 48).round()
	if sector > 0 and fade < 1.0:
		v.draw_texture(art.skies[sector - 1], pos)
	v.draw_texture(art.skies[sector], pos, Color(1, 1, 1, fade if sector else 1.0))
	# Stagger the derelicts in depth, keeping their silhouettes behind
	# the much brighter live ships. The final command berth has no traffic.
	for i in 4:
		var x := [35, 307, 118, 251][i] as int
		var y := fposmod(scroll * 0.54 + i * 362, 1448) - 400
		var alpha := 0.52 if i > 1 else 0.85
		if sector == 3:
			alpha *= 1.0 - fade
		if y > visible.position.y - 180 and y < visible.end.y + 180 and alpha > 0:
			art.draw(v, &"cruiser", Vector2(x, y), Color(1, 1, 1, alpha))


func owns(body: Encounter.Enemy) -> bool:
	return body.kind == &"needle" or body.kind == &"corsair"


func enemy(v: Node2D, body: Encounter.Enemy, _e: Encounter, tint: Color) -> void:
	var at := body.position.round()
	var age := body.move_ticks
	var dir := Vector2.DOWN if age < Rules.REVEAL or body.flashing else body.lock_direction
	for s: int in [-1, 1]:
		for i in 8:
			var p := at - dir * (12 + i * 6 + age % 6) + Vector2(s * (6 + i), 0)
			v.draw_rect(Rect2(p.round(), Vector2(2, 5)), Color(Art.WAKE, 0.8 - i * 0.09))
	if age < Rules.REVEAL:
		# Broken, oppositely shifting scan lines. No solid plate before lock.
		for i in range(-5, 6):
			var w := 19 - absi(i) * 2
			var offset := roundi(6 * sin(age * 0.21 + i * 1.6))
			var p := at + Vector2(offset - w, i * 3)
			v.draw_rect(Rect2(p, Vector2(2 * w, 1)), Art.TEAL[2])
			v.draw_rect(Rect2(p, Vector2(5, 2)), Art.WAKE)
			v.draw_rect(Rect2(p + Vector2(2 * w - 5, 0), Vector2(5, 2)), Art.WAKE)
	else:
		art.draw(v, body.kind, at, tint)


func overlay(v: Node2D, e: Encounter) -> void:
	for body in e.enemies:
		if owns(body) and body.flashing:
			var progress: float = float(e.ticks - body.flash_start_tick) / e.stage.reveal_ticks
			_lock(v, body.position, body.lock_direction, progress)
			_charge(v, body.position + Vector2(0, -28), progress)
			var p := body.position + body.lock_direction * 20
			v.draw_rect(Rect2(p.round() - Vector2(3, 3), Vector2(6, 6)), LIGHT)


static func _lock(v: Node2D, origin: Vector2, dir: Vector2, progress: float) -> void:
	for i in range(32, 640, 18):
		var p := (origin + dir * i).round()
		if not Rect2(0, 72, 360, 568).has_point(p):
			break
		var q := (p + dir * 6).round()
		v.draw_line(p, q, Art.INK, 4)
		v.draw_line(p, q, LIGHT if progress > 0.72 else AMBER, 2)


static func _charge(v: Node2D, pos: Vector2, progress: float) -> void:
	var half := 25 - roundi(clampf(progress, 0, 1) * 23)
	v.draw_rect(Rect2(pos.x - 25, pos.y, 50, 4), Art.INK)
	v.draw_rect(Rect2(pos.x - half, pos.y + 1, half * 2, 2), AMBER)


func boss(v: Node2D, e: Encounter, fall: float) -> void:
	var admiral: Admiral = e.boss
	if admiral == null:
		return
	var descent := 0.0
	if e.phase == Encounter.Phase.CALM:
		descent = -190 * (1.0 - smoothstep(0, 56, e.ticks - e.stage.calm_tick))
	var at := admiral.core_position(e.stage) + Vector2(0, descent + fall * 96)
	for i in Admiral.BERTHS.size():
		if i != admiral.slot:
			var shift := sin(e.ticks * 0.16 + i) * 3
			art.draw(v, &"echo", Admiral.BERTHS[i] + Vector2(shift, descent), Color(1, 1, 1, 1.0 - fall))
	art.draw(v, &"bridge" if admiral.exposed else &"shield", at, Color(1, 1, 1, 1.0 - fall))
	if admiral.defeated:
		return
	if admiral.warning:
		var progress: float = float(admiral.age - Admiral.SCAN) / e.stage.reveal_ticks
		_charge(v, at + Vector2(0, -44), progress)
		for side in range(-1, 2):
			_lock(v, at, admiral.aim.rotated(side * Admiral.SPREAD), progress)
	if admiral.exposed:
		for side in [-1, 1]:
			var edge := at + Vector2(34 * side, 24)
			v.draw_line(edge, edge + Vector2(-side * 9, 0), LIGHT, 3)
			v.draw_line(edge, edge + Vector2(0, -8), LIGHT, 3)
	v.draw_rect(Rect2(at + Vector2(-34, 34), Vector2(68, 7)), Art.INK)
	var width := ceili(64.0 * admiral.health / admiral.maximum)
	v.draw_rect(Rect2(at + Vector2(-32, 36), Vector2(width, 3)), Art.WAKE)


func victory(v: Node2D, e: Encounter, ship: Vector2, tick: int) -> void:
	var origin := e.boss.core_position(e.stage)
	for i in 2:
		var f := clampf((tick - i * 18) / 48.0, 0, 1)
		if f > 0 and f < 1:
			var p := origin.lerp(ship, f).round()
			v.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Art.TEAL[2])
			v.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), LIGHT)
		if tick - i * 18 >= 48 and tick - i * 18 < 60:
			v.draw_arc(ship, 32, 0, TAU, 24, Art.WAKE, 2)


func portrait(canvas: Control, action: StringName, box: Rect2, detailed: bool) -> void:
	var data: Dictionary = roster[action]
	var tex := art.ships[data.sprite] if data.has("sprite") else SHEET
	var src := Rect2(Vector2.ZERO, tex.get_size()) if data.has("sprite") else Rect2(0, data.frame * 64, 64, 64)
	var scale := minf(2.0 if detailed else 1.0, minf(box.size.x / src.size.x, box.size.y / src.size.y))
	var size := (src.size * scale).floor()
	canvas.draw_texture_rect_region(tex, Rect2((box.get_center() - size * 0.5).round(), size), src)
