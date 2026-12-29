extends RefCounted
## Pixel art for Chapters 2 and 3, painted in code the first time it is needed and
## kept as textures. Every drawing is 1:1 with its pivot in the middle. A lit upper
## edge, a dark lower edge and an ink outline match the sheets in art/.

const INK := Color("03070f")
const MINT := Color("64f8cc")
const AMBER := Color("f6a938")
const HOT := Color("ff7a66")
const GLASS := Color("0b1a28")
## Material: lit edge, face, shade.
const STEEL := [Color("b4c6ce"), Color("5d7686"), Color("2b3e4e")]
const DARK := [Color("6d8494"), Color("30475a"), Color("16283a")]
const RUST := [Color("e0a878"), Color("8f553a"), Color("4b2a26")]
const SAND := [Color("d9c6a2"), Color("8b775c"), Color("463b34")]
const SAFETY := [Color("ffe694"), Color("dd9c2a"), Color("7a4a18")]
const VIOLET := [Color("e0d6f6"), Color("8676b4"), Color("41366a")]
const NIGHT := [Color("8f86c0"), Color("463c74"), Color("211a42")]
const GOLD := [Color("fff0bc"), Color("e2b355"), Color("805820")]

static var _cache: Dictionary[StringName, Texture2D] = {}


static func texture(id: StringName) -> Texture2D:
	if not _cache.has(id):
		_cache[id] = ImageTexture.create_from_image(paint(id))
	return _cache[id]


static func draw(ci: CanvasItem, id: StringName, at: Vector2, tint := Color.WHITE) -> void:
	var tex := texture(id)
	var scale := ci.get_viewport().get_final_transform().get_scale() if at != at.round() else Vector2.ONE
	ci.draw_texture(tex, ((at - (tex.get_size() / 2.0).floor()) * scale).round() / scale, tint)


static func draw_clipped(ci: CanvasItem, id: StringName, at: Vector2, clip: Rect2, tint := Color.WHITE) -> void:
	var tex := texture(id)
	var full := Rect2((at - tex.get_size() / 2.0).floor(), tex.get_size())
	var part := full.intersection(clip.abs())
	if part.has_area():
		ci.draw_texture_rect_region(tex, part, Rect2(part.position - full.position, part.size), tint)


## Paints a chapter's sprites before its first launch, so nothing hitches in flight.
static func warm(chapter: int) -> void:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		view.warm()
		return
	if chapter != 1 and chapter != 2:
		return
	for id: StringName in (SCRAP_SPRITES if chapter == 1 else CROWN_SPRITES):
		texture(id)


const SCRAP_SPRITES: Array[StringName] = [
	&"slab", &"hull", &"girder", &"block", &"shear_slab", &"winch", &"winch_hook", &"magpie_0", &"magpie_1",
	&"cutter_0", &"cutter_1", &"cutter_2", &"shear_body", &"hopper_shut", &"hopper_open", &"hopper_core", &"recorder",
	&"scrap_side_0", &"scrap_side_1", &"scrap_side_2",
]
const CROWN_SPRITES: Array[StringName] = [
	&"echo_0", &"echo_1", &"warden", &"mast_0", &"mast_1", &"choir_mast", &"choir_shut", &"choir_open",
	&"transmitter_0", &"transmitter_1", &"transmitter_2", &"guard", &"freighter",
	&"crown_side_0", &"crown_side_1", &"crown_side_2",
]


## An image with the few strokes these drawings need. Points count from its middle.
class Brush:
	var img: Image
	var mid: Vector2

	func _init(w: int, h: int) -> void:
		img = Image.create(w, h, false, Image.FORMAT_RGBA8)
		mid = Vector2(w / 2, h / 2)

	func box(x: float, y: float, w: float, h: float, c: Color) -> void:
		img.fill_rect(Rect2i(Vector2i((mid + Vector2(x, y)).round()), Vector2i(roundi(w), roundi(h))), c)

	## Left and right end of a convex shape on one pixel row.
	func _span(points: PackedVector2Array, y: float) -> Vector2:
		var out := Vector2(INF, -INF)
		for i in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				var x := lerpf(a.x, b.x, (y - a.y) / (b.y - a.y))
				out = Vector2(minf(out.x, x), maxf(out.y, x))
		return out

	func fill(coords: Array, c: Color) -> void:
		var points := _points(coords)
		for y in range(_top(points), _bottom(points)):
			var s := _span(points, y + 0.5)
			if s.y > s.x:
				img.fill_rect(Rect2i(roundi(s.x), y, maxi(roundi(s.y) - roundi(s.x), 1), 1), c)

	## A convex plate: lit along its top and left, dark along its foot and right.
	func plate(coords: Array, m: Array) -> void:
		var points := _points(coords)
		var top := _top(points)
		var bottom := _bottom(points)
		for y in range(top, bottom):
			var s := _span(points, y + 0.5)
			if s.y <= s.x:
				continue
			var x0 := roundi(s.x)
			var x1 := maxi(roundi(s.y), x0 + 1)
			img.fill_rect(Rect2i(x0, y, x1 - x0, 1), m[1])
			_edge(points, y, x0, x1, 2, m[2])
			_edge(points, y, x0, x1, -1, m[0])
			img.fill_rect(Rect2i(x1 - 1, y, 1, 1), m[2])
			img.fill_rect(Rect2i(x0, y, 1, 1), m[0])

	## Paints the part of a row that has no plate `step` rows further on.
	func _edge(points: PackedVector2Array, y: int, x0: int, x1: int, step: int, c: Color) -> void:
		var s := _span(points, y + step + 0.5)
		if s.y <= s.x:
			img.fill_rect(Rect2i(x0, y, x1 - x0, 1), c)
			return
		if roundi(s.x) > x0:
			img.fill_rect(Rect2i(x0, y, mini(roundi(s.x), x1) - x0, 1), c)
		if roundi(s.y) < x1:
			img.fill_rect(Rect2i(maxi(roundi(s.y), x0), y, x1 - maxi(roundi(s.y), x0), 1), c)

	func _points(coords: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			out.append(mid + Vector2(coords[i], coords[i + 1]))
		return out

	func _top(points: PackedVector2Array) -> int:
		var y := INF
		for p in points:
			y = minf(y, p.y)
		return maxi(floori(y), 0)

	func _bottom(points: PackedVector2Array) -> int:
		var y := -INF
		for p in points:
			y = maxf(y, p.y)
		return mini(ceili(y), img.get_height())

	## A box with cut corners.
	func panel(x: float, y: float, w: float, h: float, cut: float, m: Array) -> void:
		plate([x + cut, y, x + w - cut, y, x + w, y + cut, x + w, y + h - cut, x + w - cut, y + h, x + cut, y + h, x, y + h - cut, x, y + cut], m)

	func disc(x: float, y: float, rx: float, ry: float, c: Color) -> void:
		for row in range(floori(mid.y + y - ry), ceili(mid.y + y + ry)):
			var dy := (row + 0.5 - mid.y - y) / ry
			if absf(dy) < 1.0:
				var half := rx * sqrt(1.0 - dy * dy)
				img.fill_rect(Rect2i(roundi(mid.x + x - half), row, maxi(roundi(half * 2.0), 1), 1), c)

	func ball(x: float, y: float, r: float, m: Array) -> void:
		disc(x, y, r, r, m[2])
		disc(x - r * 0.08, y - r * 0.12, r * 0.88, r * 0.86, m[1])
		disc(x - r * 0.32, y - r * 0.38, r * 0.34, r * 0.28, m[0])

	func line(ax: float, ay: float, bx: float, by: float, w: float, c: Color) -> void:
		var steps := ceili(maxf(absf(bx - ax), absf(by - ay)))
		for i in steps + 1:
			var p := Vector2(ax, ay).lerp(Vector2(bx, by), float(i) / maxi(steps, 1))
			box(p.x - w / 2.0, p.y - w / 2.0, w, w, c)

	## An ellipse drawn as a band. From and to are degrees, 0 to the right, 90 down.
	func arc(x: float, y: float, rx: float, ry: float, from: float, to: float, w: float, c: Color) -> void:
		var steps := ceili(maxf(rx, ry) * absf(to - from) / 57.0)
		for i in steps + 1:
			var a := deg_to_rad(lerpf(from, to, float(i) / maxi(steps, 1)))
			box(x + cos(a) * rx - w / 2.0, y + sin(a) * ry - w / 2.0, w, w, c)

	func rivets(x: float, y: float, dx: float, count: int, c: Color) -> void:
		for i in count:
			box(x + dx * i, y, 2, 2, c)

	## Yellow and black safety stripes in a box.
	func hazard(x: float, y: float, w: int, h: int) -> void:
		for row in h:
			for col in range(0, w):
				if (col + row) % 12 < 6:
					box(x + col, y + row, 1, 1, SAFETY[1] if row < h - 1 else SAFETY[2])
				else:
					box(x + col, y + row, 1, 1, INK)

	func lamp(x: float, y: float, r: float, c: Color) -> void:
		box(x - r - 1, y - r - 1, r * 2 + 2, r * 2 + 2, INK)
		box(x - r, y - r, r * 2, r * 2, c)
		box(x - r, y - r, r, r, c.lightened(0.5))

	## One pixel of ink around everything painted so far.
	func inked() -> Image:
		var size := img.get_size()
		var whole := Rect2i(Vector2i.ZERO, size)
		var ink := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		ink.fill(INK)
		var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			out.blit_rect_mask(ink, img, whole, step)
		out.blit_rect_mask(img, img, whole, Vector2i.ZERO)
		return out


static func paint(id: StringName) -> Image:
	match id:
		&"slab":
			return _slab()
		&"hull":
			return _hull()
		&"girder":
			return _girder()
		&"block":
			return _block()
		&"shear_slab":
			return _shear_slab()
		&"winch":
			return _winch()
		&"winch_hook":
			return _winch_hook()
		&"magpie_0", &"magpie_1":
			return _magpie(id == &"magpie_1")
		&"cutter_0", &"cutter_1", &"cutter_2":
			return _cutter(int(String(id).right(1)))
		&"shear_body":
			return _shear_body()
		&"hopper_shut", &"hopper_open":
			return _hopper(id == &"hopper_open")
		&"hopper_core":
			return _hopper_core()
		&"recorder":
			return _recorder()
		&"echo_0", &"echo_1":
			return _echo(id == &"echo_1")
		&"warden":
			return _warden()
		&"mast_0", &"mast_1":
			return _mast(id == &"mast_1")
		&"choir_mast":
			return _choir_mast()
		&"choir_shut", &"choir_open":
			return _choir_core(id == &"choir_open")
		&"transmitter_0", &"transmitter_1", &"transmitter_2":
			return _transmitter(int(String(id).right(1)))
		&"guard":
			return _guard()
		&"freighter":
			return _freighter()
		&"scrap_side_0", &"scrap_side_1", &"scrap_side_2":
			return _scrap_side(int(String(id).right(1)))
		&"crown_side_0", &"crown_side_1", &"crown_side_2":
			return _crown_side(int(String(id).right(1)))
		&"scrap_map":
			return _scrap_map()
		&"crown_map":
			return _crown_map()
	var name := String(id)
	var n := int(name.right(1))
	if name.begins_with("scrap_sky"):
		return _scrap_sky(n)
	if name.begins_with("crown_sky"):
		return _crown_sky(n)
	if name.begins_with("scrap_mural"):
		return _scrap_mural(n)
	if name.begins_with("crown_mural"):
		return _crown_mural(n)
	return Image.create(2, 2, false, Image.FORMAT_RGBA8)


# ---- Scrap Belt --------------------------------------------------------------

static func _slab() -> Image:
	var b := Brush.new(100, 34)
	b.plate([-48, -9, -42, -15, 44, -15, 48, -11, 48, 8, 41, 15, -38, 15, -48, 7], SAND)
	b.box(-40, -12, 80, 2, SAND[0])
	b.plate([-44, -4, -18, -4, -18, 11, -36, 11, -44, 5], RUST)
	b.plate([2, -7, 30, -7, 30, 4, 2, 4], DARK)
	for i in 4:
		b.box(5 + i * 6, -4, 4, 5, GLASS)
	b.line(-14, -14, -11, 14, 1, INK)
	b.line(33, -14, 36, 14, 1, INK)
	b.box(-8, 8, 38, 3, SAND[2])
	b.rivets(-38, -9, 9, 3, SAND[0])
	b.rivets(-6, 6, 9, 4, SAND[0])
	b.box(40, -6, 5, 9, RUST[1])
	return b.inked()


static func _hull() -> Image:
	var b := Brush.new(76, 48)
	b.plate([-36, -6, -26, -22, 24, -22, 36, -10, 36, 12, 26, 22, -28, 22, -36, 12], SAND)
	b.plate([-30, -3, -23, -15, -4, -15, -4, 15, -24, 15, -30, 9], DARK)
	for i in 3:
		b.box(-24 + i * 7, -13, 3, 27, STEEL[1])
		b.box(-24 + i * 7, -13, 1, 27, STEEL[0])
	b.disc(13, -5, 9, 9, SAND[2])
	b.disc(13, -5, 7, 7, GLASS)
	b.box(9, -10, 4, 2, STEEL[0])
	b.plate([2, 8, 30, 8, 25, 18, 2, 18], RUST)
	b.rivets(4, 10, 7, 4, RUST[0])
	b.line(24, -20, 31, 4, 1, INK)
	return b.inked()


static func _girder() -> Image:
	var b := Brush.new(128, 28)
	for i in 6:
		var x := -58 + i * 20
		b.line(x, 8, x + 9, -8, 3, STEEL[2])
		b.line(x + 9, -8, x + 18, 8, 3, STEEL[1])
	b.plate([-62, -12, 58, -12, 62, -5, -60, -5], STEEL)
	b.plate([-60, 5, 62, 5, 58, 12, -62, 12], STEEL)
	b.panel(-62, -12, 10, 24, 2, RUST)
	b.panel(18, -12, 12, 24, 2, RUST)
	b.panel(52, -12, 10, 24, 2, RUST)
	b.rivets(-46, -10, 14, 5, STEEL[0])
	return b.inked()


static func _block() -> Image:
	var b := Brush.new(48, 38)
	b.panel(-22, -17, 44, 34, 3, RUST)
	b.plate([-18, -13, -4, -13, -2, -2, -18, 0], STEEL)
	b.plate([2, -13, 18, -11, 18, 2, 4, 0], SAND)
	b.plate([-17, 4, 2, 3, 0, 13, -17, 13], SAND)
	b.plate([6, 5, 18, 5, 18, 13, 5, 13], DARK)
	b.hazard(-3, -17, 6, 34)
	b.box(-22, -2, 44, 3, INK)
	b.box(-22, -2, 44, 1, STEEL[0])
	return b.inked()


static func _shear_slab() -> Image:
	var b := Brush.new(112, 32)
	b.plate([-54, -14, 54, -14, 54, 9, 48, 14, -48, 14, -54, 9], STEEL)
	b.hazard(-50, 5, 100, 6)
	b.box(-50, -10, 100, 2, STEEL[0])
	b.panel(-38, -8, 20, 11, 2, DARK)
	b.panel(18, -8, 20, 11, 2, DARK)
	b.panel(-9, -14, 18, 17, 3, SAFETY)
	b.box(-4, -9, 8, 6, INK)
	b.rivets(-48, -7, 6, 2, STEEL[0])
	b.rivets(42, -7, 6, 2, STEEL[0])
	return b.inked()


static func _winch() -> Image:
	var b := Brush.new(56, 52)
	b.plate([-24, -8, -14, -14, -10, -2, -20, 4], SAFETY)
	b.plate([24, -8, 14, -14, 10, -2, 20, 4], SAFETY)
	b.panel(-15, -20, 30, 18, 5, STEEL)
	b.box(-9, -16, 18, 4, GLASS)
	b.box(-7, -15, 5, 2, HOT)
	b.panel(-19, -3, 38, 18, 4, DARK)
	# The drum, wound with cable.
	b.panel(-12, -1, 24, 15, 3, SAFETY)
	for i in 5:
		b.box(-10 + i * 4, 0, 2, 13, SAFETY[2])
	b.box(-3, 3, 7, 7, INK)
	b.hazard(-19, 15, 8, 5)
	b.hazard(11, 15, 8, 5)
	b.plate([-4, 14, 4, 14, 6, 20, 0, 24, -6, 20], STEEL)
	return b.inked()


static func _winch_hook() -> Image:
	var b := Brush.new(20, 20)
	b.arc(0, 0, 6, 6, -90, 170, 3, SAFETY[1])
	b.box(-2, -9, 4, 6, STEEL[0])
	return b.inked()


## Wings up or down, and claws that fit a cell.
static func _magpie(down: bool) -> Image:
	var b := Brush.new(60, 44)
	var tip := 10 if down else -14
	for s in [-1, 1]:
		b.plate(_mirror([4, -7, 15, -6, 26, tip, 22, tip + 7, 6, 6], s), DARK)
		b.plate(_mirror([15, -5, 26, tip, 24, tip + 5, 14, 3], s), [Color.WHITE, Color("c9d5dc"), Color("7b8d99")])
	b.plate([-7, -12, 7, -12, 9, 2, 4, 12, -4, 12, -9, 2], DARK)
	b.plate([-4, 1, 4, 1, 2, 11, -2, 11], [Color.WHITE, Color("d6e0e6"), Color("8798a4")])
	b.plate([-4, 12, 4, 12, 0, 19], SAFETY)
	b.lamp(-4, -5, 2, HOT)
	b.lamp(4, -5, 2, HOT)
	b.line(-8, 8, -11, 15, 2, SAFETY[1])
	b.line(8, 8, 11, 15, 2, SAFETY[1])
	return b.inked()


## Mirrors coordinates across the middle, keeping the winding irrelevant.
static func _mirror(coords: Array, side: int) -> Array:
	var out := []
	for i in coords.size():
		out.append(coords[i] * side if i % 2 == 0 else coords[i])
	return out


## Shear's cutter head: 0 cold, 1 lit, 2 torn off.
static func _cutter(state: int) -> Image:
	var b := Brush.new(72, 84)
	if state == 2:
		b.panel(-16, -38, 32, 20, 4, DARK)
		b.plate([-18, -18, 12, -20, 18, -8, 4, -2, -4, -10, -16, -4], RUST)
		b.line(-6, -4, -9, 10, 2, STEEL[2])
		b.line(7, -6, 11, 6, 2, RUST[1])
		b.box(-3, -14, 6, 4, HOT)
		return b.inked()
	b.panel(-12, -40, 24, 16, 3, DARK)
	b.panel(-26, -28, 52, 32, 6, SAFETY)
	b.hazard(-22, -4, 44, 6)
	b.panel(-18, -23, 36, 15, 3, DARK)
	# Two blades meet over the muzzle.
	b.plate([-26, 2, -8, 2, -3, 25, -8, 32, -22, 14], STEEL)
	b.plate([26, 2, 8, 2, 3, 25, 8, 32, 22, 14], STEEL)
	b.line(-20, 8, -9, 27, 2, STEEL[0])
	b.line(20, 8, 9, 27, 2, STEEL[0])
	b.box(-4, 2, 8, 24, INK)
	b.box(-2, 3, 4, 22, HOT if state == 1 else Color("5a2c2c"))
	if state == 1:
		b.box(-1, 5, 2, 18, Color("fff0d8"))
	return b.inked()


## The sorting ship: a bridge across the arena with a gun pod at each side.
static func _shear_body() -> Image:
	var b := Brush.new(364, 124)
	# Middle of this drawing is y 98 in the arena.
	b.panel(-178, -46, 356, 20, 4, DARK)
	b.box(-174, -40, 348, 3, STEEL[1])
	b.hazard(-172, -32, 344, 4)
	for i in 12:
		b.box(-166 + i * 30, -44, 3, 16, STEEL[2])
	b.plate([-74, -56, 74, -56, 88, -30, 84, 34, 62, 50, -62, 50, -84, 34, -88, -30], RUST)
	b.line(-58, -22, -58, 44, 1, RUST[2])
	b.line(58, -22, 58, 44, 1, RUST[2])
	b.box(-34, 42, 68, 2, RUST[2])
	b.plate([-28, 38, 28, 38, 24, 48, -24, 48], SAND)
	b.rivets(-66, -26, 10, 14, RUST[0])
	b.plate([-60, -50, 60, -50, 70, -34, -70, -34], SAND)
	for i in 7:
		b.box(-44 + i * 13, -46, 9, 6, GLASS)
		b.box(-44 + i * 13, -46, 9, 1, AMBER)
	b.panel(-80, -24, 18, 54, 4, STEEL)
	b.panel(62, -24, 18, 54, 4, STEEL)
	for i in 4:
		b.box(-76, -18 + i * 12, 10, 5, DARK[2])
		b.box(66, -18 + i * 12, 10, 5, DARK[2])
	# Chutes over the two scrap columns.
	for x in [-52, 52]:
		b.panel(x - 20, 26, 40, 24, 3, DARK)
		b.box(x - 16, 38, 32, 11, INK)
		b.hazard(x - 17, 28, 34, 5)
	for s in [-1, 1]:
		b.plate(_mirror([84, -8, 118, -4, 120, 16, 112, 24, 98, 24, 84, 18], s), STEEL)
		b.panel(106 * s - 8, 14, 16, 18, 2, DARK)
		b.box(106 * s - 4, 24, 8, 8, INK)
		b.lamp(94 * s, 6, 2, HOT)
	return b.inked()


## The hopper's jaws over the core, shut or forced apart by a jam.
static func _hopper(open: bool) -> Image:
	var b := Brush.new(116, 60)
	var gap := 32 if open else 1
	for s in [-1, 1]:
		b.plate(_mirror([gap, -24, gap + 20, -24, gap + 23, -14, gap + 23, 16, gap + 17, 24, gap, 24], s), SAFETY)
		b.plate(_mirror([gap + 5, -18, gap + 16, -18, gap + 16, 6, gap + 5, 6], s), DARK)
		for i in 5:
			b.plate(_mirror([gap - 1, -21 + i * 9, gap + 5, -20 + i * 9, gap - 1, -14 + i * 9], s), [Color.WHITE, STEEL[0], STEEL[1]])
	return b.inked()


static func _hopper_core() -> Image:
	var b := Brush.new(68, 56)
	b.panel(-30, -24, 60, 48, 6, DARK)
	b.disc(0, 0, 20, 20, INK)
	b.disc(0, 0, 18, 18, Color("7c2b2a"))
	b.disc(0, 0, 13, 13, HOT)
	b.disc(-1, -2, 8, 8, Color("ffd9a8"))
	b.disc(-2, -3, 4, 4, Color.WHITE)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		b.line(cos(a) * 14, sin(a) * 14, cos(a) * 24, sin(a) * 20, 3, STEEL[1])
	return b.inked()


## The flight recorder with the signed order inside.
static func _recorder() -> Image:
	var b := Brush.new(36, 30)
	b.panel(-15, -11, 30, 22, 4, SAFETY)
	b.panel(-10, -7, 20, 12, 2, DARK)
	b.box(-7, -4, 14, 2, MINT)
	b.box(-7, 0, 9, 2, MINT)
	b.box(-3, -14, 6, 4, STEEL[1])
	b.lamp(10, 7, 2, MINT)
	return b.inked()


## Wreck stacks along the wall. Drawn for the left; the view mirrors it.
static func _scrap_side(kind: int) -> Image:
	var b := Brush.new(64, 300)
	if kind == 0:
		b.plate([-32, -140, 2, -128, 10, -40, -4, 30, -32, 40], DARK)
		for i in 7:
			b.arc(-34, -130 + i * 25, 38 - absi(i - 3) * 3, 9, -80, 80, 4, SAND[2])
			b.arc(-34, -131 + i * 25, 38 - absi(i - 3) * 3, 9, -80, 80, 2, SAND[1])
		b.plate([-32, 60, -4, 66, 2, 130, -32, 142], RUST)
		b.box(-26, 78, 14, 8, INK)
		b.box(-26, 96, 18, 8, INK)
	elif kind == 1:
		for i in 4:
			var y := -136 + i * 70
			b.panel(-36, y, 34 + (i % 2) * 8, 58, 4, RUST if i % 2 == 0 else SAND)
			b.box(-30, y + 10, 20, 3, INK)
			b.box(-30, y + 18, 26, 3, INK)
			b.box(-30, y + 40, 12, 10, DARK[1])
		b.line(-6, -140, -2, 140, 3, DARK[1])
	else:
		b.panel(-34, -146, 22, 292, 3, DARK)
		for i in 7:
			b.line(-12, -130 + i * 42, 14, -110 + i * 42, 4, STEEL[2])
			b.line(14, -110 + i * 42, -12, -96 + i * 42, 4, DARK[1])
		b.panel(4, -146, 8, 292, 2, STEEL)
		b.hazard(-32, -20, 18, 40)
	var out := b.inked()
	return out


# ---- Relay Crown -------------------------------------------------------------

## An open horn on a bell-shaped body. The second frame has its mouth lit.
static func _echo(lit: bool) -> Image:
	var b := Brush.new(56, 52)
	for s in [-1, 1]:
		b.plate(_mirror([6, -14, 22, -18, 25, -6, 14, 2], s), NIGHT)
		b.box(23 * s - 1, -16, 2, 8, GOLD[1])
	b.plate([-9, -20, 9, -20, 13, -6, 18, 10, 14, 18, -14, 18, -18, 10, -13, -6], VIOLET)
	b.plate([-6, -15, 6, -15, 8, -7, -8, -7], NIGHT)
	b.disc(0, 9, 14, 9, INK)
	b.disc(0, 9, 12, 7, Color("6a2f58"))
	b.disc(0, 9, 8, 5, HOT if lit else Color("2c1c3c"))
	b.disc(0, 9, 4, 3, Color("fff0e0") if lit else Color("8c4a68"))
	b.box(-7, -3, 14, 2, GOLD[1])
	return b.inked()


## A six-sided plate around one steady eye. It carries no gun.
static func _warden() -> Image:
	var b := Brush.new(52, 48)
	for s in [-1, 1]:
		b.plate(_mirror([12, -20, 18, -16, 22, 0, 18, 16, 12, 20, 15, 0], s), GOLD)
	b.plate([-9, -16, 9, -16, 16, 0, 9, 16, -9, 16, -16, 0], VIOLET)
	b.plate([-6, -10, 6, -10, 10, 0, 6, 10, -6, 10, -10, 0], NIGHT)
	b.disc(0, 0, 6, 6, Color("8fd8ff"))
	b.disc(-1, -1, 3, 3, Color.WHITE)
	return b.inked()


## A gate mast. The lamp is dark, or lit for a warning and a live arc.
static func _mast(lit: bool) -> Image:
	var b := Brush.new(30, 44)
	b.panel(-9, 4, 18, 14, 3, NIGHT)
	b.plate([-6, -12, 6, -12, 8, 8, -8, 8], VIOLET)
	for i in 3:
		b.box(-9, -9 + i * 6, 18, 3, GOLD[1])
		b.box(-9, -9 + i * 6, 18, 1, GOLD[0])
	b.disc(0, -14, 6, 6, INK)
	b.disc(0, -14, 5, 5, HOT if lit else Color("4a3050"))
	if lit:
		b.disc(-1, -15, 3, 3, Color("fff2dc"))
	return b.inked()


## The crown behind Choirmaster: a mast, five spires and a ring of dead windows.
static func _choir_mast() -> Image:
	var b := Brush.new(300, 130)
	b.arc(0, 26, 138, 40, 180, 360, 9, NIGHT[2])
	b.arc(0, 24, 138, 40, 180, 360, 5, NIGHT[1])
	b.arc(0, 22, 138, 40, 184, 356, 1, NIGHT[0])
	for i in 5:
		var x := -104 + i * 52
		var h := 30 + (2 - absi(i - 2)) * 10
		var foot := 16 - (2 - absi(i - 2)) * 15
		b.plate([x - 4, foot - h, x + 4, foot - h, x + 9, foot + 8, x - 9, foot + 8], VIOLET if i != 2 else GOLD)
		b.box(x - 2, foot - h + 8, 4, 12, INK)
		b.box(x - 1, foot - h + 9, 2, 5, GOLD[1])
	b.plate([-26, -20, 26, -20, 38, 30, 20, 58, -20, 58, -38, 30], NIGHT)
	b.plate([-20, -14, 20, -14, 26, 8, -26, 8], VIOLET)
	for s in [-1, 1]:
		b.line(34 * s, 24, 96 * s, 10, 5, NIGHT[2])
		b.line(34 * s, 22, 96 * s, 8, 3, NIGHT[1])
	return b.inked()


## Four petals. Shut they cover the core; open they lie back around it.
static func _choir_core(open: bool) -> Image:
	var b := Brush.new(96, 88)
	if open:
		for s in [-1, 1]:
			b.plate(_mirror([20, -12, 40, -30, 44, -8, 28, 8], s), VIOLET)
			b.plate(_mirror([18, 14, 34, 14, 38, 34, 16, 28], s), VIOLET)
			b.line(26 * s, -10, 38 * s, -22, 2, GOLD[1])
		b.disc(0, 0, 28, 24, INK)
		b.disc(0, 0, 26, 22, NIGHT[1])
		b.disc(0, 0, 20, 17, HOT)
		b.disc(0, -1, 14, 12, Color("ffd9a8"))
		b.disc(-1, -2, 7, 6, Color.WHITE)
	else:
		b.disc(0, 0, 28, 24, NIGHT[2])
		b.plate([-27, -4, -14, -23, 0, -25, 0, 0, -20, 4], VIOLET)
		b.plate([27, -4, 14, -23, 0, -25, 0, 0, 20, 4], VIOLET)
		b.plate([-26, 2, 0, 0, 0, 25, -14, 22], NIGHT)
		b.plate([26, 2, 0, 0, 0, 25, 14, 22], NIGHT)
		b.disc(0, 0, 6, 6, GOLD[2])
		b.disc(0, 0, 4, 4, GOLD[1])
	return b.inked()


## A transmitter bell: 0 resting, 1 singing, 2 broken.
static func _transmitter(state: int) -> Image:
	var b := Brush.new(60, 56)
	if state == 2:
		b.plate([-14, -14, 6, -17, 12, -4, 2, 4, -6, -2, -15, 5], NIGHT)
		b.line(0, 2, 5, 14, 2, GOLD[2])
		b.box(-5, -9, 5, 3, HOT)
		return b.inked()
	b.box(-3, -23, 6, 8, GOLD[1])
	for s in [-1, 1]:
		b.plate(_mirror([12, -14, 21, -10, 21, 8, 14, 12], s), GOLD)
	b.plate([-9, -18, 9, -18, 14, -4, 18, 14, 12, 19, -12, 19, -18, 14, -14, -4], VIOLET if state == 1 else NIGHT)
	b.box(-9, -8, 18, 2, GOLD[1])
	b.disc(0, 7, 11, 9, INK)
	b.disc(0, 7, 9, 7, HOT if state == 1 else Color("33244a"))
	if state == 1:
		b.disc(0, 6, 5, 4, Color("fff2dc"))
	else:
		b.box(-6, 6, 12, 2, NIGHT[1])
	return b.inked()


## A network guard ship, seen from above with its bow up. Its lamps are drawn live.
static func _guard() -> Image:
	var b := Brush.new(72, 112)
	for s in [-1, 1]:
		b.plate(_mirror([10, 0, 30, 18, 32, 40, 12, 34], s), NIGHT)
		b.box(29 * s - 1, 16, 3, 22, GOLD[1])
	b.plate([-6, -52, 6, -52, 16, -18, 17, 34, 10, 48, -10, 48, -17, 34, -16, -18], VIOLET)
	b.plate([-5, -34, 5, -34, 8, -12, -8, -12], [Color("8fd8ff"), GLASS, GLASS])
	b.box(-11, 2, 22, 3, GOLD[1])
	b.box(-9, 10, 18, 18, NIGHT[1])
	b.box(-7, 48, 5, 4, STEEL[1])
	b.box(2, 48, 5, 4, STEEL[1])
	return b.inked()


## One of the five evacuation ships.
static func _freighter() -> Image:
	var b := Brush.new(52, 116)
	b.plate([-6, -54, 6, -54, 15, -40, 16, 40, 10, 50, -10, 50, -16, 40, -15, -40], STEEL)
	b.panel(-22, -18, 8, 44, 2, SAND)
	b.panel(14, -18, 8, 44, 2, SAND)
	b.plate([-6, -46, 6, -46, 9, -34, -9, -34], [MINT, GLASS, GLASS])
	for i in 4:
		b.panel(-11, -26 + i * 17, 22, 14, 2, SAFETY if i == 1 else DARK)
	b.box(-9, 50, 6, 4, AMBER)
	b.box(3, 50, 6, 4, AMBER)
	return b.inked()


## Pieces of the ring's inner wall.
static func _crown_side(kind: int) -> Image:
	var b := Brush.new(64, 300)
	b.panel(-36, -148, 20, 296, 3, NIGHT)
	if kind == 0:
		for i in 5:
			b.plate([-18, -138 + i * 58, 10, -126 + i * 58, 16, -110 + i * 58, -18, -98 + i * 58], NIGHT)
			b.box(-10, -118 + i * 58, 18, 3, GOLD[2])
	elif kind == 1:
		b.arc(-34, 0, 56, 140, -88, 88, 8, NIGHT[2])
		b.arc(-34, 0, 54, 138, -88, 88, 4, NIGHT[1])
		b.arc(-34, 0, 53, 137, -88, 88, 1, NIGHT[0])
		for i in 7:
			b.line(-20, -108 + i * 36, 2 + 16 * (1.0 - absf(i - 3) / 3.0), -108 + i * 36, 3, NIGHT[1])
	else:
		for i in 3:
			b.plate([-18, -140 + i * 100, 4, -128 + i * 100, 8, -70 + i * 100, -18, -58 + i * 100], VIOLET)
			for k in 4:
				b.box(-12, -120 + i * 100 + k * 12, 12, 5, INK)
				b.box(-12, -120 + i * 100 + k * 12, 12, 1, GOLD[2])
	return b.inked()


# ---- skies, murals and maps ---------------------------------------------------

## Repeatable numbers, 0 to 1. The same drawing every time.
static func _noise(i: int, salt: int) -> float:
	return fposmod(sin(i * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


## Color bands with a checkered row between them.
static func _bands(img: Image, colors: Array) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var steps := 24
	for i in steps:
		var t := float(i) / (steps - 1) * (colors.size() - 1)
		var k := mini(int(t), colors.size() - 2)
		var c: Color = (colors[k] as Color).lerp(colors[k + 1], t - k)
		var top := h * i / steps
		img.fill_rect(Rect2i(0, top, w, h / steps + 1), c)
		if i > 0:
			for x in range(0, w, 4):
				img.fill_rect(Rect2i(x, top - 2, 2, 2), c)
				img.fill_rect(Rect2i(x + 2, top - 6, 2, 2), c)


static func _stars(img: Image, count: int, salt: int, tint: Color) -> void:
	for i in count:
		var at := Vector2i(int(_noise(i, salt) * img.get_width()), int(_noise(i, salt + 1) * img.get_height()))
		var c := Color(tint, 1.0).lerp(Color("0a1020"), 0.2 + 0.7 * _noise(i, salt + 2))
		img.fill_rect(Rect2i(at, Vector2i.ONE * (2 if i % 11 == 0 else 1)), c)


## Rust-colored space, a pale sun and a belt of dead ships that thickens by sector.
static func _scrap_sky(sector: int) -> Image:
	var b := Brush.new(360, 1120)
	var skies := [
		[Color("150f1c"), Color("2a1a22"), Color("1b1420")], [Color("1b1420"), Color("38221f"), Color("1f1719")],
		[Color("13161c"), Color("202a2a"), Color("151a1c")], [Color("200f12"), Color("401a16"), Color("1d0e12")],
	]
	_bands(b.img, skies[sector])
	_stars(b.img, 130, 3 + sector, Color("d9c6a2"))
	# Middle of the view while the sector is flown.
	match sector:
		0:
			b.disc(84, -40, 92, 92, Color("38242a"))
			b.disc(80, -46, 84, 84, Color("4d3030"))
			b.disc(66, -62, 58, 54, Color("633f38"))
			for i in 5:
				b.disc(60 + i * 9, -96 + i * 26, 46 - i * 4, 3, Color("50322f"))
			for i in 3:
				b.arc(80, -40, 150 - i * 12, 34 - i * 4, 0, 180, 3, [Color("6b4a3c"), Color("50362f"), Color("3d2a28")][i])
		1:
			for i in 46:
				var x := _noise(i, 40) * 380.0 - 190.0
				var y := x * 0.42 + (_noise(i, 41) - 0.5) * 120.0
				var r := 2.0 + _noise(i, 42) * 9.0
				b.disc(x, y, r * 1.5, r, Color("4a322b"))
				b.disc(x - 1, y - 1, r * 1.1, r * 0.6, Color("614236"))
		2:
			for i in 5:
				b.arc(0, -10, 40 + i * 34, 28 + i * 30, 0, 360, 2, Color("2c3d3c").lerp(Color("1a2425"), i / 5.0))
			b.disc(0, -10, 24, 20, Color("33494a"))
			b.disc(-4, -14, 13, 10, Color("49686a"))
		3:
			b.disc(0, 40, 170, 120, Color("4a1f18"))
			b.disc(0, 54, 140, 96, Color("632a1c"))
			b.disc(0, 70, 104, 68, Color("7f3a20"))
			for i in 9:
				b.fill([-180 + i * 44, 130, -168 + i * 44, 20 - 34 * (i % 3), -150 + i * 44, 20 - 34 * (i % 3), -140 + i * 44, 130], Color("26110f"))
	return b.img


## Violet space around one enormous ring, seen closer in every sector.
static func _crown_sky(sector: int) -> Image:
	var b := Brush.new(360, 1120)
	var skies := [
		[Color("0a0d24"), Color("191a44"), Color("0d1029")], [Color("0d1029"), Color("231c50"), Color("110f2c")],
		[Color("0a1430"), Color("123050"), Color("0b1430")], [Color("150c2e"), Color("38205c"), Color("160d30")],
	]
	_bands(b.img, skies[sector])
	_stars(b.img, 170, 23 + sector, Color("d9e2ff"))
	var far := Color("2c2a62")
	var near := Color("443c84")
	match sector:
		0:
			for i in 4:
				b.arc(0, 260, 300 - i * 9, 330 - i * 9, 180, 360, 5, near.lerp(far, i / 4.0))
			for i in 9:
				var a := deg_to_rad(200 + i * 17.5)
				b.line(cos(a) * 262, 260 + sin(a) * 292, cos(a) * 300, 260 + sin(a) * 330, 5, near)
			b.disc(-70, 90, 44, 44, Color("35306c"))
			b.disc(-78, 80, 30, 28, Color("4c458e"))
		1:
			for i in 7:
				var x := -168 + i * 56
				b.fill([x - 14, 150, x - 6, -70 - 30 * (i % 2), x + 6, -70 - 30 * (i % 2), x + 14, 150], far)
				b.fill([x - 8, 150, x - 3, -60 - 30 * (i % 2), x + 1, -60 - 30 * (i % 2), x + 2, 150], near)
				b.disc(x, -78 - 30 * (i % 2), 8, 8, Color("6a5aa8"))
		2:
			for i in 5:
				b.arc(0, 0, 60 + i * 30, 60 + i * 30, 0, 360, 4, Color("25527a").lerp(Color("14304e"), i / 5.0))
			for i in 12:
				var a := TAU * i / 12.0
				b.line(cos(a) * 60, sin(a) * 60, cos(a) * 180, sin(a) * 180, 2, Color("1b3f60"))
			b.disc(0, 0, 34, 34, Color("3a7698"))
			b.disc(-6, -8, 20, 18, Color("62a4bd"))
		3:
			b.fill([-60, 180, -20, -170, 20, -170, 60, 180], Color("2c1c50"))
			b.fill([-34, 180, -12, -160, 0, -160, 6, 180], Color("4b3280"))
			for i in 6:
				var a := deg_to_rad(-160 + i * 28)
				b.line(0, -170, cos(a) * 250, -170 + sin(a) * 190, 3, Color("5a3f92"))
			b.disc(0, -176, 26, 26, Color("7a5ab4"))
			b.disc(-4, -182, 15, 14, Color("b192d8"))
	return b.img


## Two halves of one drawing that passes the camera once. The end is drawn first,
## at the top, because the view flies up into it.
static func _scrap_mural(half: int) -> Image:
	var b := Brush.new(360, 1408)
	var face := Color("33282b")
	var lit := Color("4c3a38")
	var hole := Color("150f14")
	for i in 9:
		var y := -640 + i * 156
		var side := -1 if (i + half) % 2 == 0 else 1
		var deep := 60 + 60 * _noise(i, 7 + half)
		if half == 0:
			# Close to Shear: conveyor frames and hanging claws.
			b.box(-180, y, 360, 10, face)
			b.box(-180, y, 360, 2, lit)
			for k in 5:
				b.box(-166 + k * 82, y + 10, 5, 70, face)
			var x := side * (40 + deep * 0.5)
			b.box(x - 2, y + 10, 4, 34, lit)
			b.fill(_shift([-20, 0, 20, 0, 26, 30, 16, 50, 10, 24, -10, 24, -16, 50, -26, 30], x, y + 44), face)
		else:
			# Split freighters, ribs showing.
			b.fill(_shift(_mirror([190, -60, 190 - deep, -50, 172 - deep, 0, 186 - deep, 56, 190, 66], side), 0, y), face)
			b.fill(_shift(_mirror([190, -60, 190 - deep, -50, 186 - deep, -42, 190, -52], side), 0, y), lit)
			for k in 4:
				b.box(side * (178 - deep + 18 * (k + 1)) - 4, y - 28 + (k % 2) * 8, 9, 42, hole)
			b.box(side * 120 - 40, y + 74, 34, 5, face)
	return b.img


static func _crown_mural(half: int) -> Image:
	var b := Brush.new(360, 1408)
	var face := Color("231f4e")
	var lit := Color("3b357a")
	var glow := Color("7a6ab8")
	for i in 7:
		var y := -620 + i * 200
		if half == 0:
			# Inside the crown: aerials that lean over the way.
			for s in [-1, 1]:
				b.fill(_mirror([186, y - 70, 96, y - 20, 90, y - 8, 186, y + 10], s), face)
				b.line(186 * s, y - 70, 94 * s, y - 18, 2, lit)
				b.box(92 * s - 5, y - 24, 10, 16, lit)
				b.box(92 * s - 2, y - 20, 4, 6, glow)
		else:
			# Decks of the ring sweep past, one curve at a time.
			b.arc(0, y + 190, 330, 200, 200, 340, 16, face)
			b.arc(0, y + 182, 330, 200, 200, 340, 3, lit)
			for k in 9:
				var a := deg_to_rad(208 + k * 15.5)
				b.box(cos(a) * 330 - 3, y + 190 + sin(a) * 200 - 3, 6, 6, glow if k % 3 == i % 3 else lit)
	return b.img


static func _shift(coords: Array, x: float, y: float) -> Array:
	var out := []
	for i in coords.size():
		out.append(coords[i] + (x if i % 2 == 0 else y))
	return out


## The belt from the outside: a dusty planet, two lanes of wrecks, and Shear on top.
static func _scrap_map() -> Image:
	var b := Brush.new(320, 280)
	b.disc(10, 60, 112, 112, Color("2a1a1e"))
	b.disc(8, 56, 106, 106, Color("4a2e2b"))
	b.disc(-12, 34, 76, 70, Color("6a4437"))
	b.disc(-30, 14, 40, 34, Color("8a5c45"))
	for i in 5:
		b.disc(4 + i * 6, 6 + i * 26, 84 - i * 8, 4, Color("55352f"))
	for lane in 2:
		for i in 58:
			var a := deg_to_rad(8 + i * 6.2)
			var spread := 1.0 + 0.07 * (_noise(i, lane) - 0.5)
			var at := Vector2(cos(a) * (142 - lane * 26) * spread, 6 + sin(a) * (92 - lane * 24) * spread)
			var r := 2.0 + 4.0 * _noise(i, 5 + lane)
			if at.y < 20 and absf(at.x) < 96:
				continue
			b.plate([at.x - r - 2, at.y, at.x - 1, at.y - r, at.x + r + 2, at.y - 1, at.x + 2, at.y + r], SAND if i % 3 else STEEL)
	# The route winds through the gaps.
	var way := [Vector2(-6, 128), Vector2(-40, 84), Vector2(36, 40), Vector2(-34, -10), Vector2(8, -62)]
	for i in 4:
		var from: Vector2 = way[i]
		var to: Vector2 = way[i + 1]
		var dots := int(from.distance_to(to) / 9.0)
		for k in dots:
			var p := from.lerp(to, float(k) / dots)
			b.box(p.x - 2, p.y - 2, 5, 5, INK)
			b.box(p.x - 1, p.y - 1, 3, 3, MINT)
	# Shear.
	b.plate([-52, -112, 52, -112, 64, -94, 46, -76, -46, -76, -64, -94], RUST)
	b.hazard(-50, -92, 100, 5)
	b.plate([-60, -92, -44, -92, -46, -70, -54, -60], STEEL)
	b.plate([60, -92, 44, -92, 46, -70, 54, -60], STEEL)
	b.box(-12, -86, 24, 10, INK)
	b.box(-8, -84, 16, 6, HOT)
	for i in 5:
		b.box(-30 + i * 13, -107, 8, 5, AMBER)
	return b.inked()


## The crown from above: three rings, one mast, and gates across the only way in.
static func _crown_map() -> Image:
	var b := Brush.new(320, 280)
	for i in 3:
		var r := 146.0 - i * 40.0
		b.arc(0, 4, r, r * 0.84, 0, 360, 13, NIGHT[2])
		b.arc(0, 2, r, r * 0.84, 0, 360, 9, NIGHT[1])
		b.arc(0, -1, r, r * 0.84, 180, 360, 2, NIGHT[0])
		for k in 24:
			var a := TAU * k / 24.0
			b.box(cos(a) * r - 1, 2 + sin(a) * r * 0.84 - 1, 3, 3, GOLD[1] if k % 4 == 0 else VIOLET[1])
	for i in 3:
		var y := 118 - i * 34
		b.box(-20, y - 7, 40, 14, Color("0b0f28"))
		for s in [-1, 1]:
			b.panel(20 * s - 4, y - 8, 8, 16, 2, GOLD)
		b.box(-15, y - 1, 30, 2, HOT)
	for i in 9:
		var y := 132 - i * 13
		if i % 3 != 1:
			b.box(-1, y, 3, 5, MINT)
	b.plate([-7, -96, 7, -96, 22, 6, 12, 22, -12, 22, -22, 6], VIOLET)
	b.plate([-3, -86, 3, -86, 9, -2, -9, -2], NIGHT)
	for i in 5:
		var a := deg_to_rad(-162 + i * 36)
		b.line(0, -92, cos(a) * 42, -92 + sin(a) * 34, 3, GOLD[1])
		b.lamp(cos(a) * 42, -92 + sin(a) * 34, 3, VIOLET[0])
	b.disc(0, -94, 11, 11, INK)
	b.disc(0, -94, 9, 9, HOT)
	b.disc(-2, -96, 4, 4, Color.WHITE)
	return b.inked()
