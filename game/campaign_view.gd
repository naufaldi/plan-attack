extends RefCounted
## Draws what only Chapters 2 and 3 have, onto the arena view. Like that view it reads
## the Encounter and changes nothing in it.

const Art := preload("res://pixel_art.gd")
const Sprites := preload("res://campaign_art.gd")
const Motion := preload("res://motion.gd")

const INK := Color("03070f")
const MINT := Color("64f8cc")
const HOT := Color("ff7a66")
const HOT_LIGHT := Color("ffc2b0")
const GOLD := Color("ffd166")
const GOLD_DARK := Color("14263a")
const SHIELD := Color("8fd8ff")
const CABLE := Color("9fb4c0")
const DAWN_TICKS := 120
const SKY_CENTERS := [480.0, 1780.0, 3580.0, 4480.0]
const SIDE_PERIOD := 340.0
const ARRIVE_TICKS := 100
const KINDS: Array[StringName] = [&"wreck", &"winch", &"magpie", &"echo", &"warden", &"gate"]
## Where the five ships of the convoy fly, from the middle outward.
const CONVOY := [Vector2(0, 0), Vector2(-44, 76), Vector2(44, 76), Vector2(-84, 152), Vector2(84, 152)]


static func owns(enemy: Encounter.Enemy) -> bool:
	return KINDS.has(enemy.kind)


# ---- scenery -----------------------------------------------------------------

static func scenery(v: Node2D, e: Encounter, scroll: float, visible: Rect2) -> void:
	var view := ChapterCatalog.presentation(e.stage.chapter)
	if view != null:
		view.scenery(v, e, scroll, visible)
		return
	var name := "scrap" if e.stage.chapter == 1 else "crown"
	var sector := e.sector_index()
	var elapsed := e.ticks - e.stage.sector_ticks[sector]
	if sector > 0 and elapsed < DAWN_TICKS:
		_sky(v, name, sector - 1, scroll, visible, 1.0)
		_sky(v, name, sector, scroll, visible, smoothstep(0.0, float(DAWN_TICKS), float(elapsed)))
	else:
		_sky(v, name, sector, scroll, visible, 1.0)
	var y := roundf(scroll * 0.4) - 1936.0
	for i in 2:
		Sprites.draw_clipped(v, StringName("%s_mural_%d" % [name, i]), Vector2(180.0, y + 704.0 + i * 1408.0), visible, Color(1, 1, 1, 0.92))
	_sides(v, name, scroll, visible)


static func _sky(v: Node2D, name: String, sector: int, scroll: float, visible: Rect2, opacity: float) -> void:
	var top := roundf(-240.0 + (scroll - SKY_CENTERS[sector]) * 0.1)
	Sprites.draw_clipped(v, StringName("%s_sky_%d" % [name, sector]), Vector2(180.0, top + 560.0), visible, Color(1, 1, 1, opacity))


## Wreck stacks or ring walls at both edges, outside the flight area. Each piece is
## chosen by its place along the route, so none changes while it is on screen.
static func _sides(v: Node2D, name: String, scroll: float, visible: Rect2) -> void:
	var first := floori((visible.position.y - scroll - 150.0) / SIDE_PERIOD)
	var last := ceili((visible.end.y - scroll + 150.0) / SIDE_PERIOD)
	for n in range(first, last + 1):
		for side in 2:
			var at := Vector2(16.0 if side == 0 else 344.0, roundf(n * SIDE_PERIOD + side * 170.0 + scroll))
			if at.y + 150.0 < visible.position.y or at.y - 150.0 > visible.end.y:
				continue
			var kind := posmod(-n / 3 + side, 3)
			var id := StringName("%s_side_%d" % [name, kind])
			var tint := Color(0.62, 0.64, 0.70)
			if side == 0:
				Sprites.draw_clipped(v, id, at, visible, tint)
			else:
				# The same piece turned to face the lane.
				v.draw_set_transform(Vector2(at.x, 0.0), 0.0, Vector2(-1.0, 1.0))
				Sprites.draw_clipped(v, id, Vector2(0.0, at.y), Rect2(-60.0, visible.position.y, 120.0, visible.size.y), tint)
				v.draw_set_transform(Vector2.ZERO)
			v._add_receiver(Rect2(0.0 if side == 0 else 340.0, at.y - 140.0, 20.0, 280.0), visible)


# ---- enemies -----------------------------------------------------------------

static func sprite_of(enemy: Encounter.Enemy, e: Encounter) -> StringName:
	match enemy.kind:
		&"wreck":
			return &"shear_slab" if enemy.motion == &"held" and enemy.variant == &"slab" else enemy.variant
		&"magpie":
			return &"magpie_1" if posmod(enemy.move_ticks + enemy.id, 16) < 7 else &"magpie_0"
		&"echo":
			return &"echo_1" if enemy.flashing else &"echo_0"
		&"gate":
			return &"mast_1" if enemy.charging and _lamp_beat(enemy, e) else &"mast_0"
	return enemy.kind


## A gate's lamps flicker faster until the arc is live, then hold.
static func _lamp_beat(enemy: Encounter.Enemy, e: Encounter) -> bool:
	var age := e.ticks - enemy.charge_start_tick
	if e.gate_is_live(enemy):
		return true
	return age % 12 < 8 if age < e.stage.gate_warning_ticks / 2 else age % 6 < 4


static func shadow(v: Node2D, enemy: Encounter.Enemy, e: Encounter, tint: Color) -> void:
	if enemy.kind == &"gate":
		return
	var tex := Sprites.texture(sprite_of(enemy, e))
	var size := Vector2i(tex.get_size())
	Art.shadow(v, tex, size, 0, 0, Vector2(size) / 2.0, enemy.position, Vector2(8, 12), v._receivers, tint)


static func enemy(v: Node2D, body: Encounter.Enemy, e: Encounter, tint: Color) -> void:
	match body.kind:
		&"wreck":
			if body.motion == &"held" and body.variant == &"slab":
				_chains(v, body.position)
			_sparkle(v, body, e)
		&"gate":
			_gate(v, body, e)
			return
		&"magpie":
			if body.carrying:
				v._draw_cell(_held_cell(body), e.ticks)
	Sprites.draw(v, sprite_of(body, e), body.position, tint)


static func _held_cell(body: Encounter.Enemy) -> Encounter.Cell:
	var cell := Encounter.Cell.new()
	cell.position = body.position + Vector2(0, 20)
	return cell


## A loose wire spits now and then, so a wreck never looks like scenery.
static func _sparkle(v: Node2D, body: Encounter.Enemy, e: Encounter) -> void:
	var beat := posmod(e.ticks + body.id * 37, 90)
	if beat < 8:
		var at := (body.position + Vector2(-body.size.x * 0.5 + 4.0 - beat * 0.5, body.size.y * 0.2 + beat)).round()
		v.draw_rect(Rect2(at, Vector2(2, 2)), Color("ffe8b0"))
		v.draw_rect(Rect2(at + Vector2(-4, 3), Vector2(1, 2)), GOLD)


static func _gate(v: Node2D, body: Encounter.Enemy, e: Encounter) -> void:
	var masts := e.gate_masts(body)
	var y := roundf(body.position.y)
	var left := maxf(body.span.x, 0.0)
	var width := minf(body.span.y, 360.0) - left
	# The cable that carries the arc is always there. Dark, it is only a cable.
	v.draw_rect(Rect2(left, y - 2, width, 4), INK)
	v.draw_rect(Rect2(left, y - 1, width, 1), Color("7f76a6"))
	for x in range(int(left) + 14, int(left + width) - 8, 28):
		v.draw_rect(Rect2(x, y - 3, 3, 6), Color("5d5488"))
	if e.gate_is_live(body):
		v.draw_rect(Rect2(left, y - 9, width, 18), Color(HOT, 0.20))
		v.draw_rect(Rect2(left, y - 5, width, 10), INK)
		v.draw_rect(Rect2(left, y - 4, width, 8), HOT)
		v.draw_rect(Rect2(left, y - 2, width, 4), Color("ffe7ae"))
		# The arc jumps between fixed teeth, a new line every third tick.
		var beat := e.ticks / 3
		var from := Vector2(left, y)
		for x in range(int(left) + 12, int(left + width) + 12, 12):
			var to := Vector2(minf(x, left + width), y + (posmod(x * 7 + beat * 5, 13) - 6))
			v.draw_line(from, to, Color.WHITE, 2.0)
			from = to
	for i in 2:
		# A mast in the wall shows its inner half.
		var at := Vector2(clampf(masts[i].x, 6.0, 354.0), body.position.y)
		Sprites.draw(v, sprite_of(body, e), at)


## Links and lit lamps go above every body.
static func overlay(v: Node2D, e: Encounter) -> void:
	for body in e.enemies:
		match body.kind:
			&"winch":
				if body.charging:
					v._draw_charge_glow(e.enemy_muzzles(body)[0], float(e.ticks - body.charge_start_tick) / maxi(body.charge_total, 1))
				elif body.burst_left > 0:
					var load := e.enemy_by_id(body.hold_id)
					if load != null:
						_cable(v, body.position + Vector2(0, 20), load.position)
			&"echo":
				if body.flashing:
					var age := float(e.ticks - body.flash_start_tick) / maxi(e.stage.echo_flash_ticks, 1)
					v._draw_flash(e.enemy_muzzles(body)[0].round(), age)
					_rings(v, e.enemy_muzzles(body)[0], age)
			&"warden":
				var covered := e.enemy_by_id(body.hold_id) if body.hold_id >= 0 else null
				if covered != null:
					_tether(v, body, covered, e.ticks)


static func _cable(v: Node2D, from: Vector2, to: Vector2) -> void:
	v.draw_line(from.round(), to.round(), INK, 5.0)
	v.draw_line(from.round(), to.round(), CABLE, 2.0)
	Sprites.draw(v, &"winch_hook", to.round())


## Two thin arcs close in on an Echo's mouth: a sound played back.
static func _rings(v: Node2D, at: Vector2, age: float) -> void:
	for k in 2:
		var r := roundf(24.0 - 14.0 * fposmod(age * 2.0 + k * 0.5, 1.0))
		v.draw_arc(at.round(), r, -PI * 0.95, -PI * 0.05, 14, Color(HOT_LIGHT, 0.75), 2.0)


static func _tether(v: Node2D, warden: Encounter.Enemy, gun: Encounter.Enemy, ticks: int) -> void:
	var from := warden.position.round()
	var to := gun.position.round()
	v.draw_line(from, to, Color(INK, 0.8), 4.0)
	v.draw_line(from, to, Color(SHIELD, 0.8), 1.0)
	var bead := from.lerp(to, fposmod(ticks / 30.0, 1.0)).round()
	v.draw_rect(Rect2(bead - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
	var r := maxf(gun.size.x, gun.size.y) * 0.5 + 8.0
	var ring := PackedVector2Array()
	for i in 7:
		ring.append((to + Vector2.from_angle(TAU * i / 6.0) * r).round())
	v.draw_colored_polygon(ring.slice(0, 6), Color(SHIELD, 0.13))
	v.draw_polyline(ring, INK, 5.0)
	v.draw_polyline(ring, SHIELD, 2.0)


# ---- beams -------------------------------------------------------------------

## A beam's lit parts in the layers Chapter 1 uses, cut where a wreck stands.
static func beam(v: Node2D, e: Encounter, stripe: Encounter.LaneStripe) -> void:
	var half := stripe.width / 2.0
	var layers := [[half + 2.0, Color("140d12")], [half, HOT], [half - 2.0, GOLD], [half - 6.0, Color("ffe7ae")], [half * 0.4, Color("fffcef")]]
	var rects := e.stripe_rects(stripe)
	for layer in layers:
		var core := Rect2(stripe.center_x - layer[0], stripe.top - 2.0, layer[0] * 2.0, Encounter.ARENA.y)
		for lit in rects:
			var part := core.intersection(lit.grow_individual(2.0, 2.0, 2.0, 0.0) if layer[0] > half else lit)
			if part.has_area():
				v.draw_rect(part, layer[1])
	for lit in rects:
		if lit.end.y < Encounter.ARENA.y - 1.0:
			# Sparks where the light dies on the plate.
			for k in 4:
				var x := lit.position.x + lit.size.x * (k + 0.5) / 4.0
				v.draw_rect(Rect2(roundf(x), lit.end.y - 3 - (e.ticks + k * 3) % 9, 2, 3), Color.WHITE)


## Shear's practice pass: a thin work light that shows the shade and cannot hurt.
static func work_light(v: Node2D, e: Encounter, stripe: Encounter.LaneStripe) -> void:
	for lit in e.stripe_rects(stripe):
		var y := lit.position.y
		while y < lit.end.y:
			v.draw_rect(Rect2(lit.position.x + 1.0, y, 1, 6), Color(MINT, 0.55))
			v.draw_rect(Rect2(lit.end.x - 2.0, y, 1, 6), Color(MINT, 0.55))
			y += 12.0


# ---- bosses ------------------------------------------------------------------

## How far above its place the boss still is.
static func _descent(v: Node2D, e: Encounter) -> float:
	if e.phase != Encounter.Phase.CALM:
		return 0.0
	var above: float = 170.0 - v._visible_rect().position.y
	return roundf(-above * (1.0 - Motion.ease_out(Motion.unit(e.ticks - e.stage.calm_tick, ARRIVE_TICKS))))


## `fall` runs from 0 to 1 after the win.
static func boss(v: Node2D, e: Encounter, fall: float) -> void:
	var view := ChapterCatalog.presentation(e.stage.chapter)
	if view != null:
		view.boss(v, e, fall)
		return
	if e.boss is BossShear:
		_shear(v, e, e.boss, Vector2(0, _descent(v, e)), fall)
	elif e.boss is BossChoirmaster:
		_choir(v, e, e.boss, Vector2(0, _descent(v, e)), fall)


static func _chains(v: Node2D, slab: Vector2) -> void:
	for side in [-38.0, 38.0]:
		var x := roundf(slab.x + side)
		v.draw_rect(Rect2(x - 2, 60, 5, slab.y - 74), INK)
		for y in range(62, int(slab.y) - 14, 8):
			v.draw_rect(Rect2(x - 1, y, 3, 5), CABLE)


static func _meter(v: Node2D, at: Vector2, cells: int, part: float) -> void:
	var left := roundf(at.x - cells * 3.0)
	v.draw_rect(Rect2(left - 1, at.y - 1, cells * 6 + 1, 6), INK)
	for i in cells:
		v.draw_rect(Rect2(left + i * 6, at.y, 5, 4), GOLD if part * cells > i else GOLD_DARK)


static func _shear(v: Node2D, e: Encounter, shear: BossShear, drop: Vector2, fall: float) -> void:
	var stage := e.stage
	var won := fall > 0.0
	var sink := drop + Vector2(0, roundf(-40.0 * fall * fall))
	var tint := Color.WHITE.lerp(Color(0.42, 0.44, 0.52), minf(fall * 3.0, 1.0))
	Sprites.draw(v, &"shear_body", Vector2(180, 98) + sink, tint)
	var core := stage.shear_core_position + sink
	var open := shear.step == BossShear.Step.JAMMED
	if open or won:
		Sprites.draw(v, &"hopper_core", core, tint if won else v._impact_tint(-13))
		Sprites.draw(v, &"hopper_open", core, tint)
		if open and not won:
			# The block that holds the jaws apart.
			Sprites.draw(v, &"block", core + Vector2(0, 38))
	else:
		Sprites.draw(v, &"hopper_shut", core, tint)
	if shear.in_hopper():
		if not won:
			_meter(v, Vector2(180, 80) + sink, 9, float(shear.core_health) / stage.shear_core_health)
		if shear.chute_tick >= 0 and not won:
			v._draw_charge_glow(Vector2(shear.chute_x, 144), 1.0 - float(shear.chute_tick - e.ticks) / stage.hopper_chute_ticks)
		if shear.pair_lit and not won:
			for muzzle in stage.hopper_muzzles:
				v._draw_flash(muzzle.round(), float(e.ticks - shear.pair_tick) / stage.sentry_flash_ticks)
	for i in 2:
		var at := shear.arm_position(i, stage) + drop
		if shear.arm_health[i] <= 0:
			Sprites.draw(v, &"cutter_2", at + (sink - drop), tint)
			continue
		var turn := i == shear.arm and shear.step in [BossShear.Step.WARN, BossShear.Step.SWEEP]
		Sprites.draw(v, &"cutter_1" if turn else &"cutter_0", at, v._impact_tint(-11 - i))
		_meter(v, at + Vector2(0, -36), 6, float(shear.arm_health[i]) / stage.shear_arm_health)
		if turn and shear.step == BossShear.Step.WARN:
			v._draw_charge_glow(shear.arm_muzzle(i, stage), shear.progress(e))


static func _choir(v: Node2D, e: Encounter, choir: BossChoirmaster, drop: Vector2, fall: float) -> void:
	var stage := e.stage
	var won := fall > 0.0
	var middle := stage.choir_position + drop
	# The far half of the orbit goes behind the mast.
	for near in 2:
		if near == 1:
			Sprites.draw(v, &"choir_mast", middle + Vector2(0, -4))
			_choir_core(v, e, choir, middle, won)
		for i in BossChoirmaster.COUNT:
			var at := choir.transmitter_position(i, stage) + drop
			if int(at.y >= middle.y) != near:
				continue
			if choir.health[i] <= 0:
				Sprites.draw(v, &"transmitter_2", at, Color(0.7, 0.7, 0.8))
				continue
			var singing := i == choir.singer and choir.step in [BossChoirmaster.Step.CHARGE, BossChoirmaster.Step.COOL]
			Sprites.draw(v, &"transmitter_1" if singing else &"transmitter_0", at, v._impact_tint(-21 - i))
			if singing:
				_meter(v, at + Vector2(0, -28), 4, float(choir.health[i]) / stage.transmitter_health)
			if singing and choir.step == BossChoirmaster.Step.CHARGE:
				v._draw_charge_glow(choir.transmitter_muzzle(i, stage) + drop, choir.progress(e))
	_lamp(v, middle + Vector2(0, -54), choir.lamp_on(e.ticks) and not won, choir.blink_count == 2)


static func _choir_core(v: Node2D, e: Encounter, choir: BossChoirmaster, middle: Vector2, won: bool) -> void:
	var open := choir.step == BossChoirmaster.Step.OPEN or won
	Sprites.draw(v, &"choir_open" if open else &"choir_shut", middle, v._impact_tint(-24) if open and not won else Color.WHITE)
	if won:
		# The true order goes out: the crown's light turns to the color of safe.
		v.draw_circle(middle, 21.0, Color(MINT, 0.75))
		v.draw_circle(middle, 12.0, Color.WHITE)
	elif choir.in_broadcast():
		_meter(v, middle + Vector2(0, 32), 9, float(choir.core_health) / e.stage.choir_core_health)


## One solid pane for the ring, two for the opening, even in grayscale.
static func _lamp(v: Node2D, at: Vector2, lit: bool, double: bool) -> void:
	v.draw_rect(Rect2(at - Vector2(9, 8), Vector2(18, 16)), INK)
	if not lit:
		v.draw_rect(Rect2(at - Vector2(7, 6), Vector2(14, 12)), Color("35264e"))
		return
	var ink := MINT if double else HOT
	v.draw_rect(Rect2(at - Vector2(22, 3), Vector2(44, 6)), Color(ink, 0.45))
	v.draw_rect(Rect2(at - Vector2(15, 14), Vector2(30, 28)), Color(ink, 0.35))
	if double:
		v.draw_rect(Rect2(at - Vector2(16, 10), Vector2(32, 20)), INK)
		for x in [-14, 2]:
			v.draw_rect(Rect2(at + Vector2(x, -8), Vector2(12, 16)), ink)
			v.draw_rect(Rect2(at + Vector2(x + 3, -5), Vector2(6, 10)), Color.WHITE)
	else:
		v.draw_rect(Rect2(at - Vector2(11, 10), Vector2(22, 20)), INK)
		v.draw_rect(Rect2(at - Vector2(9, 8), Vector2(18, 16)), ink)
		v.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color.WHITE)


# ---- endings -----------------------------------------------------------------

## Chapter 2: Shear lets go of the flight recorder, and it drops to Iri.
static func recorder(v: Node2D, e: Encounter, ship: Vector2, tick: int) -> void:
	var t := Motion.ease_both(Motion.unit(tick - 40, 190))
	if tick < 34 or tick > 250:
		return
	var from := e.stage.shear_core_position
	var at := from.lerp(ship + Vector2(0, -20), t) + Vector2(roundf(sin(t * TAU) * 26.0), 0)
	if tick >= 230:
		var r := 8.0 + (tick - 230) * 2.0
		v.draw_arc(ship.round(), r, 0.0, TAU, 28, Color(MINT, 1.0 - (tick - 230) / 21.0), 3.0)
		return
	if tick % 24 < 12:
		v.draw_rect(Rect2(at.round() - Vector2(22, 18), Vector2(44, 36)), Color(MINT, 0.16))
	Sprites.draw(v, &"recorder", at.round())


## Chapter 3: five guard ships take their places, blink twice, and the convoy climbs
## between them. The stand-down is seen before it is read.
static func escort(v: Node2D, tick: int) -> void:
	var climb := 760.0 * Motion.ease_in(Motion.unit(tick - 300, 110))
	var lead := lerpf(720.0, -300.0, Motion.ease_both(Motion.unit(tick - 96, 290)))
	for i in CONVOY.size():
		var at: Vector2 = (Vector2(180, lead) + CONVOY[i]).round()
		for side in [-6, 6]:
			v._draw_flame(at + Vector2(side, 53), posmod((tick + i * 5 + side) / 3, 4), 2, 1.0)
		Sprites.draw(v, &"freighter", at)
		if v._signal_on(tick - 236 - i * 5):
			_cabin(v, at + Vector2(0, -40))
	for i in 5:
		var side := -1.0 if i % 2 == 0 else 1.0
		var post := Vector2(180.0 + side * 144.0, 214.0 + 92.0 * i)
		var t := Motion.ease_out(Motion.unit(tick - 40 - i * 12, 80))
		var at := Vector2(lerpf(180.0 + side * 250.0, post.x, t), post.y - climb).round()
		Sprites.draw(v, &"guard", at)
		if v._signal_on(tick - 168 - i * 3):
			for lamp in [-29, 29]:
				_cabin(v, at + Vector2(lamp, 20))
			_cabin(v, at + Vector2(0, -28))


static func _cabin(v: Node2D, at: Vector2) -> void:
	v.draw_rect(Rect2(at - Vector2(9, 8), Vector2(18, 16)), Color(MINT, 0.28))
	v.draw_rect(Rect2(at - Vector2(5, 4), Vector2(10, 8)), MINT)
	v.draw_rect(Rect2(at - Vector2(3, 2), Vector2(6, 4)), Color.WHITE)


# ---- map ---------------------------------------------------------------------

static func map(v: Node2D, chapter: int, scope: Rect2, tick: int, open: bool) -> void:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		view.map(v, scope, tick, open)
		return
	var at := scope.get_center().round()
	Sprites.draw(v, &"scrap_map" if chapter == 1 else &"crown_map", at, Color.WHITE if open else Color(0.38, 0.42, 0.52))
	if not open:
		return
	if chapter == 1:
		# Two loose hulks cross the lane, and Shear's eye sweeps.
		for i in 2:
			var x := fposmod(tick * 0.25 + i * 190.0, 380.0) - 190.0
			var hulk := (at + Vector2(x, 88 - i * 52 + sin(x * 0.02) * 8)).round()
			if absf(x) < 150.0:
				v.draw_rect(Rect2(hulk - Vector2(8, 4), Vector2(16, 8)), INK)
				v.draw_rect(Rect2(hulk - Vector2(7, 3), Vector2(14, 6)), Color("b89a74"))
				v.draw_rect(Rect2(hulk - Vector2(7, 3), Vector2(14, 1)), Color("ecd9b4"))
		v.draw_rect(Rect2(at + Vector2(-7 + roundf(5.0 * sin(tick * 0.05)), -83), Vector2(4, 4)), Color.WHITE)
	else:
		# The gates light in turn, and the crown answers with one blink.
		var turn := posmod(tick / 40, 4)
		if turn < 3:
			var y := 118 - turn * 34
			v.draw_rect(Rect2(at + Vector2(-16, y - 3), Vector2(32, 6)), HOT)
			v.draw_rect(Rect2(at + Vector2(-16, y - 1), Vector2(32, 2)), Color.WHITE)
		elif tick % 40 < 12:
			v.draw_rect(Rect2(at + Vector2(-14, -108), Vector2(28, 28)), Color(HOT, 0.35))
