extends ChapterView

const Art = preload("art.gd")
const Atlas = preload("res://pixel_art.gd")
const Ships = preload("res://art/enemies.png")
const Anchor = preload("boss.gd")
const SKY := [Color("090f24"), Color("180f28"), Color("160e20"), Color("09091c")]
const SUN := [Vector2(264, 208), Vector2(105, 214), Vector2(194, 244), Vector2(180, 193)]
const SCALE := [0.64, 0.93, 1.25, 1.72]
const DIRECTIONS := [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]

var textures: Dictionary[StringName, Texture2D] = {}


func _init() -> void:
	story = {
		"title": "EVENT HORIZON", "order": "BREAK BOTH ARMS. THEN THE CORE.",
		"need": "WELLS BEND YOUR DRAG AND ALL SHOTS.",
		"pilot": "NELL, KEEP THE BERTH LIGHTS ON.",
		"clear": ["THE LOST ESCORTS BLINK TWICE.", "IRI GUIDES THE LAST ONE IN.",
			"NELL IS WAITING ON THE DOCK."],
		"card": "LIGHTS OUT", "pill": "CAMPAIGN CLEAR",
		"hook": "FOR THE FIRST TIME IN YEARS,", "follow_up": "THE SISTERS WALK HOME TOGETHER.",
	}
	routes = [
		"THE ESCORTS ARE CAUGHT IN THE LAST BEND OF THE ROUTE. THE ARROWS SHOW THE PULL.",
		"TWO WELLS BEND EVERY SHOT. RELEASE YOUR DRAG TO HOLD YOUR POSITION.",
		"THE ROUTE IS TEARING APART. WATCH THE WELLS CROSS AND CORRECT YOUR AIM.",
		"THE ANCHOR REVERSES THE PULL. BREAK THE TWO BRIGHT STABILIZERS, THEN THE CORE.",
		"NELL COUNTS THE ESCORTS INTO PORT. AT THE LAST TWO BLINKS SHE SWITCHES OFF THE BEACON.",
	]
	route_icons = [&"foe_auger", &"foe_well", &"foe_stabilizer", &"foe_anchor", &"escort"]
	roster = {
		&"foe_auger": {
			"name": "AUGER", "role": "INTERCEPTOR", "source": "RAM", "hp": &"auger_health",
			"story": "A ROUTE PROBE WITH A CUTTING TIP FOR ICE.",
			"attack": "SWINGS IN AND OUT AS IT DIVES. THE TIP CAN RAM YOU.",
			"counter": "CROSS BEHIND ITS TAIL OR FIRE INTO THE TURN.",
		},
		&"foe_sentry": {
			"name": "SENTRY", "role": "PICKET", "source": "SHOT", "hp": &"sentry_health",
			"story": "THE LAST GUNS STILL TIED TO THE ROUTE.",
			"attack": "LOCKS ON WHEN IT FLASHES. WELLS BEND THE SHOT.",
			"counter": "MOVE AFTER THE FLASH. WATCH THE CURVE.",
		},
		&"foe_skiff": {
			"name": "SUPPLY SKIFF", "role": "COURIER", "source": "RAM", "hp": &"skiff_health",
			"story": "THE ESCORTS LET THEIR SPARE CELLS GO.",
			"attack": "DESCENDS ALONG ONE EDGE WITH A CELL ON BOARD.",
			"counter": "LINE UP EARLY. CATCH THE CELL WHEN IT LIGHTS.",
		},
		&"foe_well": {
			"name": "GRAVITY WELL", "role": "FIELD", "source": "PULL", "solid": true, "damage": 0,
			"story": "THE ROUTE HAS FOLDED IN ON ITSELF.",
			"attack": "BENDS SHOTS AND ACTIVE DRAGS ALONG THE ARROWS.",
			"counter": "LIFT TO STOP. THE WELL ITSELF CANNOT HURT YOU.",
		},
		&"foe_stabilizer": {
			"name": "STABILIZER", "role": "GUARD", "source": "ARM", "hp": &"stabilizer_health", "damage": 0,
			"story": "TWIN LOCKS HOLD THE MOUTH OF THE ROUTE SHUT.",
			"attack": "EACH ARM KEEPS THE CORE SEALED WHILE IT SHINES.",
			"counter": "AIM AT EACH DIAMOND UNTIL ITS LIGHT GOES OUT.",
		},
		&"foe_anchor": {
			"name": "THE ANCHOR", "role": "BOSS", "source": "SHOT", "hp": &"anchor_health",
			"story": "THE LAST THING BETWEEN THE ESCORTS AND HOME.",
			"attack": "LOCKS THREE SHOTS, THEN REVERSES BOTH WELLS.",
			"counter": "DODGE THE FAN. AFTER BOTH ARMS FALL, HIT THE EYE.",
		},
	}
	tips = {
		&"auger": ["AUGER", "SLIP PAST THE SIDE OF ITS DIVE."],
		&"sentry": ["SENTRY", "DODGE AFTER THE FLASH. WATCH THE CURVE."],
		&"anchor_pulse": ["THE ANCHOR", "SLIP BETWEEN THE THREE CURVING SHOTS."],
	}


func warm() -> void:
	if not textures.is_empty():
		return
	textures[&"eclipse"] = ImageTexture.create_from_image(Art.eclipse())
	textures[&"bridge"] = ImageTexture.create_from_image(Art.bridge())
	textures[&"socket"] = ImageTexture.create_from_image(Art.socket())
	textures[&"foe_stabilizer"] = ImageTexture.create_from_image(Art.rotor(false))
	textures[&"foe_anchor"] = ImageTexture.create_from_image(Art.rotor(true))
	textures[&"foe_auger"] = ImageTexture.create_from_image(Art.auger())
	textures[&"foe_well"] = ImageTexture.create_from_image(Art.well())
	textures[&"escort"] = ImageTexture.create_from_image(Art.escort())
	textures[&"shard"] = ImageTexture.create_from_image(Art.shard())


func _sprite(v: CanvasItem, key: StringName, at: Vector2, tint := Color.WHITE, scale := 1.0) -> void:
	var tex := textures[key]
	var size := (tex.get_size() * scale).round()
	v.draw_texture_rect(tex, Rect2((at - size / 2).round(), size), false, tint)


func map(v: Node2D, scope: Rect2, tick: int, open: bool) -> void:
	warm()
	var at := scope.get_center().round()
	var tint := Color.WHITE if open else Color("65718d")
	_sprite(v, &"eclipse", at + Vector2(0, -38), tint, 0.82)
	for i in 6:
		var w := 12 + i * 10
		var y := i * (10 + i * 2)
		for side: int in [-1, 1]:
			var pos := at + Vector2(side * w, y)
			_sprite(v, &"shard", pos, tint, 0.10 + i * 0.05)
			if open and posmod(tick / 10, 6) == 5 - i:
				v.draw_rect(Rect2(pos - Vector2(2, 2), Vector2(4, 4)), Art.ICE)
	_sprite(v, &"bridge", at + Vector2(0, -38), tint, 0.42)
	_sprite(v, &"escort", at + Vector2(0, 85), tint, 0.80)


func scenery(v: Node2D, e: Encounter, scroll: float, visible: Rect2) -> void:
	var sector := e.sector_index()
	var prev := maxi(0, sector - 1)
	var fade := smoothstep(0, 120, e.ticks - e.stage.sector_ticks[sector])
	v.draw_rect(visible, SKY[prev].lerp(SKY[sector], fade))
	var sun: Vector2 = SUN[prev].lerp(SUN[sector], fade)
	var size := lerpf(SCALE[prev], SCALE[sector], fade)
	_sprite(v, &"eclipse", sun, Color(0.63, 0.54, 0.64), size)
	for i in 80:
		var x := posmod(i * 137 + i * i, 360)
		var y := visible.position.y + fposmod(i * 83 + scroll * (0.1 + 0.04 * (i % 3)), visible.size.y)
		v.draw_rect(Rect2(x, roundf(y), 1, 1 + i % 3), Color("696084"))
	# Pairs of fractured roadbeds narrow toward the lens in Tidal Path.
	if sector == 2 or prev == 2:
		var alpha := fade if sector == 2 else 1.0 - fade
		for i in 11:
			var depth := fposmod(scroll * 0.0014 + i / 11.0, 1.0)
			var vanishing := Vector2(180 + sin(depth * TAU + scroll * 0.01) * 32, 200 + 600 * depth)
			for side: int in [-1, 1]:
				var point := vanishing + Vector2(side * (36 + 110 * depth), 0)
				_sprite(v, &"shard", point, Color(0.42, 0.38, 0.56, alpha * 0.7), depth * 0.5)
	# The guide towers fracture and spread as the ship approaches the throat.
	for side: int in [-1, 1]:
		for i in 7:
			var y := visible.position.y - 80 + fposmod(i * 170 + scroll + side * 64, 1190)
			var wobble := sin(i * 7 + side + scroll * 0.004) * (4 + 4 * sector)
			var x := 180 + side * (167 + wobble)
			_sprite(v, &"shard", Vector2(x, y), Color("797496"), 0.9 - 0.08 * sector)
	for center in e.rules.wells:
		_sprite(v, &"foe_well", center)
		_arrows(v, center, e.rules.polarity, e.ticks)


func _arrows(v: Node2D, center: Vector2, polarity: int, tick: int) -> void:
	var distance := 58 - polarity * (tick % 48 - 24)
	for axis: Vector2 in DIRECTIONS:
		var tip := (center + axis * distance).round()
		var tail := tip + axis * polarity * 6
		for side: int in [-1, 1]:
			var wing := tail + axis.orthogonal() * side * 6
			v.draw_line(tip, wing, Art.INK, 5)
			v.draw_line(tip, wing, Art.ICE if polarity > 0 else Art.LIGHT, 3)


func owns(body: Encounter.Enemy) -> bool:
	return body.kind == &"auger"


func enemy(v: Node2D, body: Encounter.Enemy, _e: Encounter, tint: Color) -> void:
	_sprite(v, &"foe_auger", body.position, tint)


func overlay(v: Node2D, e: Encounter) -> void:
	if e.boss == null or e.boss.defeated:
		return
	if e.phase == Encounter.Phase.CALM and e.ticks - e.stage.calm_tick >= 120:
		for center in [Vector2(128, 348), Vector2(232, 348)]:
			_arrows(v, center, e.boss.polarity, e.ticks)
	if e.boss.charging:
		var muzzle := Anchor.MUZZLE
		# Separate the three lit breeches even at the narrowest spread.
		for aim: Vector2 in e.boss.directions:
			v.draw_line(muzzle - aim * 20, muzzle, Art.INK, 6)
			# A short sight only shows the launch angle. The wells bend the
			# round further out, so don't promise a straight path downfield.
			v.draw_line(muzzle + aim * 15, muzzle + aim * 34, Art.INK, 6)
		for aim: Vector2 in e.boss.directions:
			v.draw_line(muzzle - aim * 19, muzzle, Art.LIGHT, 3)
			v.draw_line(muzzle + aim * 16, muzzle + aim * 33, Art.LIGHT, 2)
		var charge: float = 1.0 - float(e.stage.cycle_ticks - 1 - e.boss.age) / e.stage.lock_ticks
		var radius := 3 + roundi(charge * 3)
		v.draw_rect(Rect2(muzzle - Vector2.ONE * (radius + 2), Vector2.ONE * (radius + 2) * 2), Art.INK)
		v.draw_rect(Rect2(muzzle - Vector2.ONE * radius, Vector2.ONE * radius * 2), Art.LIGHT)


func boss(v: Node2D, e: Encounter, fall: float) -> void:
	if e.boss == null or fall >= 0.28:
		return
	var offset := Vector2(0, -200 * (1 - smoothstep(0, 100, e.ticks - e.stage.calm_tick)))
	offset.y += roundf(fall * 280)
	_sprite(v, &"bridge", Anchor.CORE + offset, Color(1, 1, 1, 1.0 - fall / 0.28))
	for i in 2:
		if e.boss.health[i] == 0:
			_sprite(v, &"socket", Anchor.ARMS[i] + offset, Color(1, 1, 1, 1.0 - fall / 0.28))
	for part in e.boss.targets(e):
		var heart: bool = part.target == &"heart"
		var key := &"foe_anchor" if heart else &"foe_stabilizer"
		var hp: int = e.boss.core_health if heart else e.boss.health[-part.id - 1]
		var total: int = e.stage.anchor_health if heart else e.stage.stabilizer_health
		_sprite(v, key, part.pos)
		var bar: Vector2 = part.pos + Vector2(-21, -33 if heart else 27)
		v.draw_rect(Rect2(bar - Vector2.ONE, Vector2(44, 6)), Art.INK)
		v.draw_rect(Rect2(bar, Vector2(42, 4)), Art.STEEL[2])
		v.draw_rect(Rect2(bar, Vector2(ceilf(42.0 * hp / total), 4)), Art.ICE)


func victory(v: Node2D, _e: Encounter, ship: Vector2, tick: int) -> void:
	# They break free, flash the sisters' code, then climb through the open route.
	var join := smoothstep(35, 145, tick)
	var lift := smoothstep(222, 354, tick)
	for side: int in [-1, 1]:
		var berth := Vector2(clampf(ship.x, 100, 260) + side * 72, ship.y - 94)
		var pos := Vector2(180 + side * 238, 660).lerp(berth, join)
		pos.y -= lift * 820
		for jet in [-14, 14]:
			v.draw_rect(Rect2(pos.x + jet - 2, pos.y + 24, 4, 9 + tick % 5 + lift * 25), Art.ICE)
		_sprite(v, &"escort", pos)
		if (tick >= 147 and tick < 159) or (tick >= 169 and tick < 181):
			v.draw_rect(Rect2(pos - Vector2(4, 13), Vector2(8, 8)), Color.WHITE)


func portrait(canvas: Control, action: StringName, box: Rect2, detailed: bool) -> void:
	warm()
	var pos := box.get_center().round()
	if action in [&"foe_sentry", &"foe_skiff"]:
		Atlas.frame_clipped(canvas, Ships, Vector2i(64, 64), 0, 1 if action == &"foe_sentry" else 3,
			Vector2(32, 32), pos, box)
	else:
		var size := minf(box.size.x, box.size.y)
		var scale := minf(1.0, size / 58.0)
		if action == &"foe_well":
			# Crop to the eye. The full field spans several log tiles.
			Atlas.frame_clipped(canvas, textures[action], Vector2i(258, 258), 0, 0,
				Vector2(129, 129), pos, box)
			return
		elif detailed and action == &"foe_auger":
			scale = 1.6
		_sprite(canvas, action, pos, Color.WHITE, scale)
