extends RefCounted
## Paint once using the campaign's pixel brush. Copper edges face the
## furnace, oxidized plates face space. All sprites pivot at the center.

const Painter = preload("res://campaign_art.gd")
const Brush = Painter.Brush
const INK := Color("050e19")
const DEEP := Color("0d2732")
const COPPER := [Color("ffdc8d"), Color("cb6432"), Color("692c2a")]
const BRASS := [Color("fff6bf"), Color("ffa53e"), Color("a94226")]
const PATINA := [Color("79c7bf"), Color("246171"), Color("112c3c")]
const SHALE := [Color("365c64"), Color("173742"), Color("091c2b")]
const WHITE := Color("fff7ce")
const LIGHT := Color("80fff2")

var textures := {}


func warm() -> void:
	if not textures.is_empty():
		return
	_store(&"lamp", _engine(false))
	_store(&"heliostat", _engine(true))
	_store(&"cinder", _cinder())
	_store(&"shade", _shade())
	_store(&"track", _track())
	_store(&"map", _map())
	_store(&"sun", _sun())
	for sector in 4:
		_store(sector, _rack(sector))
	for i in 6:
		_store(10 + i, _wheel(i))


func _store(key: Variant, b: Brush) -> void:
	textures[key] = ImageTexture.create_from_image(b.img)


func draw(v: CanvasItem, key: Variant, at: Vector2, tint := Color.WHITE) -> void:
	var tex: Texture2D = textures[key]
	v.draw_texture(tex, (at - tex.get_size() * 0.5).round(), tint)


func _engine(large: bool) -> Brush:
	var b := Brush.new(252, 132) if large else Brush.new(86, 78)
	if large:
		# Six tiled reflector wings and a split counterweight.
		b.arc(0, 0, 88, 52, 0, 360, 11, INK)
		b.arc(0, 0, 88, 52, 0, 360, 6, COPPER[2])
		for s in [-1, 1]:
			for row in [-1, 0, 1]:
				var y: int = row * 32
				var tip: int = (120 - 18 * absi(row)) * s
				b.line(s * 24, 0, tip, y, 16, INK)
				b.line(s * 24, -2, tip, y, 10, PATINA[1])
				b.plate([s * 52, y - 11, tip, y - 21, tip - 4 * s, y + 3,
					s * 59, y + 14], COPPER)
				for j in 4:
					var x: int = s * (60 + j * (12 - 4 * absi(row)))
					b.line(x, y - 8 - 2 * j, x + s * 4, y + 9 - 2 * j, 5, COPPER[2])
					b.line(x, y - 8 - 2 * j, x + s * 4, y + 4 - 2 * j, 3, BRASS[1])
				b.ball(tip - s * 6, y - 12, 4, BRASS)
			b.panel(s * 49 - 10, -47, 20, 94, 7, PATINA)
			for j in 6:
				b.box(s * 49 - 5, -32 + j * 12, 10, 7, INK)
				b.box(s * 49 - 4, -31 + j * 12, 8, 2, COPPER[0])
	var r := 44 if large else 31
	b.disc(0, 2, r + 4, r + 4, INK)
	for i in 12:
		var a := TAU * i / 12
		b.arc(0, 0, r - 2, r - 2, i * 30 + 2, i * 30 + 28, 9, COPPER[1])
		b.arc(0, -1, r + 1, r + 1, i * 30 + 3, i * 30 + 26, 2, COPPER[0])
		b.ball(cos(a) * r, sin(a) * r, 3, PATINA)
	b.disc(0, 0, r - 6, r - 6, INK)
	b.disc(0, 0, r - 9, r - 9, PATINA[1])
	b.disc(0, 0, r - 12, r - 12, DEEP)
	return b


func _wheel(frame: int) -> Brush:
	var b := Brush.new(62, 62)
	for i in 8:
		var a := i * 45.0 + frame * 7.5
		var n := Vector2.RIGHT.rotated(deg_to_rad(a))
		b.arc(0, 0, 23, 23, a, a + 30, 6, COPPER[1])
		b.arc(0, 0, 25, 25, a, a + 30, 2, BRASS[0])
		b.line(n.x * 9, n.y * 9, n.x * 28, n.y * 28, 4, BRASS[2])
		b.line(n.x * 12, n.y * 12, n.x * 27, n.y * 27, 2, BRASS[1])
	b.ball(0, 0, 14, COPPER)
	b.disc(0, 0, 10, 10, INK)
	b.ball(0, 0, 7, PATINA)
	return b


func _track() -> Brush:
	var b := Brush.new(230, 30)
	b.arc(0, 0, 108, 10, 0, 360, 6, INK)
	b.arc(0, 0, 108, 10, 0, 360, 3, PATINA[1])
	for i in 24:
		b.arc(0, 0, 108, 10, i * 15, i * 15 + 7, 1, PATINA[0])
	return b


func _shade() -> Brush:
	var b := Brush.new(112, 20)
	b.panel(-56, -9, 112, 18, 7, SHALE)
	for s in [-1, 1]:
		b.plate([s * 55, -7, s * 49, 6, s * 4, 9, s * 9, -4], PATINA)
		for j in 5:
			b.line(s * (12 + j * 8), -2, s * (9 + j * 8), 4, 3, INK)
		b.line(s * 49, 5, s * 5, 8, 2, LIGHT)
	b.plate([-9, -5, 9, -5, 0, 8], BRASS)
	return b


func _cinder() -> Brush:
	var b := Brush.new(36, 40)
	b.fill([0, -15, 16, -10, 14, 8, 0, 18, -14, 8, -16, -10], INK)
	for s in [-1, 1]:
		b.plate([s * 4, -9, s * 16, -14, s * 13, 6, s * 6, 11], COPPER)
		b.line(s * 11, -6, s * 10, 2, 2, BRASS[0])
	b.plate([0, -16, 8, 1, 0, 16, -8, 1], BRASS)
	b.disc(0, 1, 6, 6, INK)
	b.box(-4, 0, 8, 3, WHITE)
	return b


func _sun() -> Brush:
	var b := Brush.new(360, 360)
	for i in 8:
		b.disc(0, 0, 178 - i * 7, 178 - i * 7, Color("ec642b", 0.03 * (i + 1)))
	b.disc(0, 0, 125, 125, COPPER[0])
	b.disc(0, 0, 121, 121, COPPER[1])
	for i in 120:
		var y := i * 2 - 119
		var w := sqrt(121 * 121 - y * y)
		var x := sin(i * 0.21) * w * 0.3
		b.box(-w, y, w + x, 2, BRASS[1] if i % 5 else COPPER[1])
		b.box(x, y, (w - x) * (0.4 + 0.3 * cos(i * 0.4)), 2, BRASS[2])
	for i in 10:
		b.arc(0, 0, 127 + i % 3, 127, i * 36, i * 36 + 26, 2, BRASS[1])
	return b


func _rack(sector: int) -> Brush:
	var b := Brush.new(360, 240)
	for s in [-1, 1]:
		var x: int = 161 * s
		b.box(x - 16, -120, 32, 240, INK)
		b.box(x - 9, -120, 18, 240, SHALE[1])
		b.box(x - 4, -120, 8, 240, COPPER[2])
		b.box(x - 1, -120, 2, 240, COPPER[1])
		for i in 6:
			var y := i * 40 - 120
			b.panel(x - 14, y, 28, 12, 3, SHALE)
			b.rivets(x - 9, y + 4, 8, 3, PATINA[1])
		match sector:
			0: # Loading bays, guide lights and folded cranes.
				b.panel(x - s * 22 - 16, -64, 32, 124, 7, SHALE)
				for j in 7:
					b.box(x - s * 22 - 10, j * 15 - 52, 20, 10, INK)
					b.box(x - s * 22 - 9, j * 15 - 51, 4, 3, COPPER[1])
				b.line(x, 46, s * 93, 92, 12, SHALE[1])
				b.line(x, 44, s * 93, 90, 2, PATINA[1])
			1: # Mirror bank.
				for j in 5:
					var y := j * 42 - 94
					b.plate([s * 166, y - 16, s * 100, y + 6, s * 112, y + 26, s * 172, y + 9], SHALE)
					for k in 4:
						b.line(s * (115 + k * 12), y + 6 - k * 4, s * (121 + k * 12), y + 19 - k * 4, 5, COPPER[2])
			2: # Counter-rotating arcs.
				for r in [63, 77, 93]:
					b.arc(x, 0, r, r, 0, 360, 9, SHALE[1])
					b.arc(x, 0, r, r, 0, 360, 2, PATINA[1])
				for j in 10:
					var a := j * TAU / 10
					b.line(x, 0, x + cos(a) * 90, sin(a) * 90, 5, SHALE[1])
			3: # Water-cooled fins around the chamber.
				for j in 10:
					var y := j * 24 - 118
					var w := 32 + 28 * sin(j * PI / 10)
					b.panel(x - s * w * 0.5 - w * 0.5, y, w, 18, 4, SHALE)
					b.box(x - s * (w - 7) - 3, y + 5, 6, 7, COPPER[1])
	return b


func _map() -> Brush:
	var b := Brush.new(320, 300)
	b.disc(0, -74, 73, 73, COPPER[2])
	b.disc(0, -74, 66, 66, BRASS[1])
	for i in 12:
		b.box(-52, -118 + i * 9, 104, i % 4 + 2, COPPER[1])
	for s in [-1, 1]:
		b.line(s * 18, -92, s * 66, 142, 10, SHALE[1])
		b.line(s * 18, -92, s * 66, 142, 2, PATINA[0])
		for j in 4:
			var x: int = s * (64 + j * 5)
			var y := 22 + j * 14
			b.plate([x, y, x + s * 54, y - 18, x + s * 47, y - 5, x, y + 9], COPPER)
		b.panel(s * 88 - 32, 90, 64, 48, 8, PATINA)
		for j in 3:
			b.panel(s * 88 - 26 + j * 18, 96, 14, 34, 3, SHALE)
			b.rivets(s * 88 - 24 + j * 18, 100, 4, 3, BRASS[0])
	b.arc(0, -14, 126, 33, 0, 360, 10, INK)
	b.arc(0, -14, 126, 33, 0, 360, 5, PATINA[1])
	b.arc(0, -16, 126, 33, 0, 360, 2, PATINA[0])
	return b
