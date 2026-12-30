extends ChapterView

const Art = preload("art.gd")
const Pixel = preload("res://pixel_art.gd")
const SHIPS: Texture2D = preload("res://art/enemies.png")
const Heliostat = preload("boss.gd")
const DIM := Color("344357")
const SHADE := Color("04111de6")

var _art := Art.new()


func _init() -> void:
	story = {
		"title": "SOLAR FURNACE", "order": "FOLLOW THE SHADOW.",
		"need": "FIRE AT THE CORE AFTER EACH FLARE.",
		"pilot": "ALL FIVE HOME. NO ESCORTS.",
		"clear": ["THE FURNACE COOLS. NELL FINDS A LOG.", "THE ESCORTS CROSSED HERE AT DAWN."],
		"card": "GHOST FLEET", "pill": "NOW OPEN", "hook": "IRI HEARS THEIR CALL SIGNS.",
		"follow_up": "HER SCOPE SHOWS EMPTY SPACE.",
	}
	routes = [
		"ALL FIVE SHIPS MADE PORT. THE GUARDS THAT BROUGHT THEM HOME NEVER CAME BACK TO DOCK.",
		"THE MIRRORS TURN SUNLIGHT INTO FUEL. THEIR SHIELDS STILL CAST A MOVING SHADOW.",
		"NELL FINDS A FRESH WELD ON THE ARC. AN ESCORT CREW FIXED IT FROM THE OUTSIDE.",
		"HELIOSTAT CANNOT STOP CHARGING. AFTER EVERY FLARE IT OPENS ITS CORE TO COOL.",
		"NELL READS THE LAST ENTRY. THE ESCORTS FLEW ON TOGETHER. IRI FOLLOWS THEIR SIGNAL.",
	]
	route_icons = [&"foe_sun_lamp", &"shade", &"foe_cinder", &"foe_heliostat", &"foe_skiff"]
	roster = {
		&"foe_sun_lamp": {
			"name": "SUN LAMP", "source": "FLARE", "role": "EMITTER", "solid": true,
			"story": "THE DOCK LAMPS MELT SCRAP FOR THE FOUNDRY.",
			"attack": "THE RING FILLS. LIGHT BURNS BOTH SIDES.",
			"counter": "KEEP YOUR WHOLE HULL IN THE MOVING SHADE.",
		},
		&"foe_cinder": {
			"name": "CINDER", "source": "RAM", "role": "DREDGE", "hp": &"scout_health",
			"story": "A PAIR OF CLAWS ONCE SKIMMED SLAG OFF THE MELT.",
			"attack": "DIVES, BANKS OR CROSSES IN PAIRS.",
			"counter": "LINE UP EARLY OR SLIP BESIDE THE CLAWS.",
		},
		&"foe_skiff": {
			"name": "SUPPLY SKIFF", "source": "RAM", "role": "COURIER", "hp": &"skiff_health",
			"story": "IT FERRIES CHARGED CELLS FROM THE MIRRORS.",
			"attack": "DROPS ALONG THE EDGE BETWEEN FLARES.",
			"counter": "SHOOT UP THE SIDE. CATCH THE LIT CELL.",
		},
		&"foe_heliostat": {
			"name": "HELIOSTAT", "source": "FLARE", "role": "REGULATOR", "hp": &"core_health",
			"story": "A BROKEN REGULATOR KEEPS THE FURNACE HOT.",
			"attack": "THE SHIELDS SWING ACROSS WITH EVERY FLARE.",
			"counter": "FOLLOW THE SHADE. FIRE INTO THE OPEN DIAMOND.",
		},
	}
	tips = {
		&"solar_flare": ["SOLAR FLARE", "STAY INSIDE THE MOVING SHADOW."],
		&"cinder": ["CINDER", "SLIP SIDEWAYS BEFORE IT DIVES PAST."],
	}


func warm() -> void:
	_art.warm()


func portrait(canvas: Control, action: StringName, box: Rect2, detailed: bool) -> void:
	warm()
	var at := box.get_center().round()
	if action == &"foe_skiff":
		Pixel.frame_clipped(canvas, SHIPS, Vector2i(64, 64), 0, 3, Vector2(32, 32), at, box)
		return
	var key := &"lamp"
	if action == &"shade":
		key = &"shade"
	elif action == &"foe_cinder":
		key = &"cinder"
	elif action == &"foe_heliostat":
		key = &"heliostat"
	var tex: Texture2D = _art.textures[key]
	var scale_factor := minf((box.size.x - 4) / tex.get_width(), (box.size.y - 4) / tex.get_height())
	var size := (tex.get_size() * minf(scale_factor, 2.0 if detailed else 1.0)).round()
	canvas.draw_texture_rect(tex, Rect2((at - size * 0.5).round(), size), false)
	if key == &"heliostat":
		_diamond(canvas, at, size.x * 0.1)
	elif key == &"lamp":
		var width := roundf(size.x * 0.43)
		canvas.draw_texture_rect(_art.textures[10], Rect2(at - Vector2.ONE * width / 2, Vector2.ONE * width), false)


func map(v: Node2D, scope: Rect2, tick: int, open: bool) -> void:
	warm()
	var at := scope.get_center().round()
	var tint := Color.WHITE if open else Color("56617a")
	_art.draw(v, &"map", at, tint)
	_art.draw(v, &"lamp", at + Vector2(0, -74), tint)
	_art.draw(v, 10 + (tick / 6) % 6 if open else 10, at + Vector2(0, -74), tint)
	if open:
		for i in 5:
			var y := 130 - (tick / 2 + i * 8) % 170
			v.draw_rect(Rect2(at + Vector2(-2, y), Vector2(4, 4)), Art.LIGHT)


func scenery(v: Node2D, e: Encounter, scroll: float, visible: Rect2) -> void:
	warm()
	var sector := e.sector_index()
	var sun := Vector2([30, 274, 80, 180][sector], 240 + 58 * sin(scroll * 0.002))
	_art.draw(v, &"sun", sun, Color("804b40"))
	if sector == 3:
		# Eclipse. The chamber iris leaves just a rim of sunlight.
		v.draw_circle(sun.round(), 114, Art.DEEP)
	for i in 46:
		var x := (i * 137 + 51) % 360
		var y := visible.position.y + fposmod(i * 83 + scroll * 0.19, visible.size.y)
		v.draw_rect(Rect2(x, roundf(y), 2, 2 + i % 4), Art.COPPER[2])
	var top := floorf((visible.position.y - scroll) / 240.0) * 240 + scroll
	while top < visible.end.y:
		_art.draw(v, sector, Vector2(180, top + 120), Color("b4c7cb"))
		if sector == 2:
			for x in [19, 341]:
				_art.draw(v, 10 + (e.ticks / 6) % 6, Vector2(x, top + 120), DIM)
		top += 240
	if e.rules.charging or e.rules.live:
		_projection(v, e, visible.end.y)


## The shield casts its actual moving shadow on the deck. Only the lamp
## signals the charge. Falling sparks and bright edges start at discharge.
func _projection(v: Node2D, e: Encounter, bottom: float) -> void:
	var width: float = e.stage.shade_width
	var left := roundf(e.rules.shade_x - width * 0.5)
	var right := left + width
	var y := _blade_y(e)
	if e.rules.charging:
		v.draw_rect(Rect2(0, y, 360, bottom - y), Color("ffc76a70"))
	v.draw_rect(Rect2(left, y, width, bottom - y), SHADE)
	if e.rules.live:
		for area in [Rect2(0, y, left, bottom - y), Rect2(right, y, 360 - right, bottom - y)]:
			v.draw_rect(area, Color("eb602251"))
			for x in range(int(area.position.x) + 3, int(area.end.x) - 2, 10):
				var top := y + fposmod(x * 47 + x * x + e.ticks * 7, bottom - y)
				v.draw_rect(Rect2(x, top, 2, 36 + x % 59), Color("ffbb6380"))
		for x in [left, right - 3]:
			v.draw_rect(Rect2(x, y, 3, bottom - y), Art.WHITE)


func _blade_y(e: Encounter) -> float:
	return roundf(177 + 10 * cos(e.rules.angle))


func owns(body: Encounter.Enemy) -> bool:
	return body.kind in [&"sun_lamp", &"cinder"]


func enemy(v: Node2D, body: Encounter.Enemy, e: Encounter, tint: Color) -> void:
	if body.kind == &"cinder":
		_art.draw(v, &"cinder", body.position + Vector2(5, 7), Color("03081299"))
		_art.draw(v, &"cinder", body.position, tint)
	else:
		_art.draw(v, &"lamp", body.position, tint)
		_art.draw(v, 10 + (e.ticks / 4) % 6, body.position)


func overlay(v: Node2D, e: Encounter) -> void:
	if not e.rules.charging and not e.rules.live:
		return
	var at := Heliostat.CORE if e.boss != null else Vector2(180, 112)
	var blade := Vector2(roundf(e.rules.shade_x), _blade_y(e))
	var width: float = e.stage.shade_width
	_art.draw(v, &"track", Vector2(180, 177))
	v.draw_texture_rect(_art.textures[&"shade"], Rect2(blade - Vector2(width / 2, 10), Vector2(width, 20)), false)
	if e.rules.sweep != Heliostat.Rules.Sweep.STANDARD:
		# Hinge marks point along the live return, even during windup.
		var deep: bool = e.rules.sweep == Heliostat.Rules.Sweep.DEEP
		for side in [-1, 1]:
			var hinge := blade + Vector2(side * (width / 2 - 19), 0)
			_hinge(v, hinge, e.rules.return_direction, deep)
	# Twelve segments fill locally around the lamp. Even without color
	# the black empty sockets close up into one bright ring.
	for i in 12:
		var p := (at + Vector2.UP.rotated(i * TAU / 12) * 32).round()
		v.draw_rect(Rect2(p - Vector2.ONE * 5, Vector2.ONE * 10), Art.INK)
		v.draw_rect(Rect2(p - Vector2.ONE * 3, Vector2.ONE * 6), Art.WHITE if i < e.rules.charge * 12 else Art.PATINA[1])
	var r := roundf(4 + 14 * e.rules.charge)
	# Closed aperture is a horizontal slit, never the exposed diamond.
	v.draw_rect(Rect2(at - Vector2(r, 6), Vector2(r * 2, 12)), Art.INK)
	v.draw_rect(Rect2(at - Vector2(r, 4), Vector2(r * 2, 8)), Art.BRASS[1])
	v.draw_rect(Rect2(at - Vector2(r, 2), Vector2(r * 2, 4)), Art.WHITE)


func _hinge(v: Node2D, at: Vector2, direction: int, deep: bool) -> void:
	v.draw_rect(Rect2(at - Vector2(13, 8), Vector2(26, 16)), Art.INK)
	for i in (2 if deep else 1):
		var x := at.x + (i * 10 - 5 if deep else 0)
		for row in range(-2, 3):
			v.draw_rect(Rect2(x + direction * (2 - abs(row) * 2) - 2, at.y + row * 2 - 1, 4, 2), Art.WHITE)


func _diamond(v: CanvasItem, at: Vector2, r: float, color := Art.LIGHT) -> void:
	for i in range(-int(r), int(r) + 1):
		var half := r - absf(i)
		v.draw_rect(Rect2(at.x - half, at.y + i, half * 2 + 1, 1), color if half < r * 0.65 else Art.WHITE)


func boss(v: Node2D, e: Encounter, fall: float) -> void:
	if e.boss == null:
		return
	var drop := 0.0
	if e.phase == Encounter.Phase.CALM:
		drop = -260 * (1 - smoothstep(0, 120, e.ticks - e.stage.calm_tick))
	var at := Heliostat.CORE + Vector2(0, roundf(drop - 290 * fall))
	_art.draw(v, &"heliostat", at, Color.WHITE.lerp(DIM, fall))
	if e.boss.exposed and not e.boss.defeated:
		_diamond(v, at, 26)
		for side in [-1, 1]:
			_art.draw(v, 10 + (e.ticks / 6) % 6, at + Vector2(side * 72, 0))
		var hp: float = float(e.boss.core_health) / e.stage.core_health
		v.draw_rect(Rect2(at + Vector2(-41, 47), Vector2(82, 8)), Art.INK)
		v.draw_rect(Rect2(at + Vector2(-39, 49), Vector2(roundf(78 * hp), 4)), Art.LIGHT)
	elif not e.boss.defeated:
		_art.draw(v, 10 + (e.ticks / 3) % 6, at)


func victory(v: Node2D, _e: Encounter, ship: Vector2, tick: int) -> void:
	# Two stray transponder echoes lead Iri out through the cooling fins.
	for side in [-1, 1]:
		var at := ship + Vector2(side * 58, -32 - tick * 1.2)
		for j in 3:
			var w := 12 - j * 4
			v.draw_rect(Rect2(at.x - w * 0.5, at.y + j * 9, w, 4), Art.LIGHT)
		if tick % 90 < 30:
			v.draw_arc(at, tick % 90 + 6, 0, TAU, 24, Art.WHITE, 2)
