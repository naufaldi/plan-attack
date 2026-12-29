extends RefCounted
## Paint at game resolution. The fleet's retired cruisers share the command
## ship's split bow, but their windows and running lights have gone dark.

const Art = preload("res://campaign_art.gd")
const Brush = Art.Brush
const IVORY := [Color("fffce2"), Color("e4dbc6"), Color("8b8591")]
const SLATE := [Color("7899a9"), Color("2e5165"), Color("102335")]
const TEAL := [Color("a4ffed"), Color("33c9bd"), Color("156776")]
const HULK := [Color("325161"), Color("1a3144"), Color("091525")]
const KEEL := [Color("1d374c"), Color("102337"), Color("060e1d")]
const WAKE := Color("66ffe0")
const INK := Art.INK
const SKIES := [Color("071427"), Color("0c1b2b"), Color("151831"), Color("080e20")]

var ships: Dictionary[StringName, Texture2D] = {}
var skies: Array[Texture2D] = []


func warm() -> void:
	if not ships.is_empty():
		return
	ships[&"needle"] = ImageTexture.create_from_image(_raider(false))
	ships[&"corsair"] = ImageTexture.create_from_image(_raider(true))
	ships[&"bridge"] = ImageTexture.create_from_image(_admiral(true))
	ships[&"shield"] = ImageTexture.create_from_image(_admiral(false))
	ships[&"echo"] = ImageTexture.create_from_image(_echo())
	ships[&"cruiser"] = ImageTexture.create_from_image(_cruiser())
	ships[&"chart"] = ImageTexture.create_from_image(_chart())
	for sector in 4:
		skies.append(ImageTexture.create_from_image(_sky(sector)))


func draw(v: CanvasItem, key: StringName, center: Vector2, tint := Color.WHITE) -> void:
	var tex := ships[key]
	v.draw_texture(tex, (center - tex.get_size() * 0.5).round(), tint)


static func _raider(gun: bool) -> Image:
	var b := Brush.new(50, 44)
	b.panel(-9, -15, 18, 25, 4, SLATE)
	for side: int in [-1, 1]:
		var w := 21 if gun else 15
		b.plate([side * 3, -5, side * w, -17, side * w, -5, side * 7, 11], IVORY)
		b.plate([side * 6, 1, side * w, -6, side * (w - 1), 0, side * 7, 14], SLATE)
		b.line(side * (w - 3), -11, side * 9, -5, 2, TEAL[1])
		b.lamp(side * 6, -14, 2, WAKE)
		if gun:
			b.panel(side * 14 - 3, 1, 6, 13, 2, IVORY)
			b.box(side * 14 - 1, 5, 2, 10, Art.HOT)
	b.plate([-7, -7, 0, -12, 7, -7, 4, 10, 0, 19, -4, 10], IVORY)
	b.plate([-5, -5, 0, -8, 5, -5, 0, 7], SLATE)
	b.line(-3, -3, 3, -3, 2, Art.AMBER if gun else WAKE)
	b.box(-1, 6, 2, 6, TEAL[2])
	return b.inked()


static func _admiral(open: bool) -> Image:
	var b := Brush.new(100, 76)
	b.panel(-33, -19, 66, 34, 8, SLATE)
	for side: int in [-1, 1]:
		var x := 44 if open else 35
		b.plate([side * 7, -10, side * x, -30, side * (x + 2), -7, side * 28, 22, side * 10, 10], IVORY)
		b.plate([side * 18, -6, side * (x - 2), -22, side * (x - 2), -7, side * 27, 13], SLATE)
		for i in 3:
			b.line(side * (25 + i * 4), -5 - i * 3, side * (26 + i * 4), 1 - i * 3, 2, WAKE)
		b.panel(side * 19 - 6, -24, 12, 48, 4, SLATE)
		b.panel(side * 19 - 4, -19, 8, 39, 3, IVORY)
		b.lamp(side * 19, -22, 3, WAKE)
		b.box(side * 19 - 2, 10, 4, 15, TEAL[1])
	b.panel(-16, -21, 32, 48, 10, IVORY)
	b.panel(-13, -15, 26, 36, 8, SLATE)
	if open:
		b.plate([-13, 2, 0, -13, 13, 2, 0, 19], Art.GOLD)
		b.fill([-8, 2, 0, -8, 8, 2, 0, 12], Color.WHITE)
	else:
		for y in [-11, -3, 5]:
			b.panel(-11, y, 22, 8, 2, IVORY)
			b.box(-6, y + 3, 12, 2, SLATE[1])
	# The three-pronged pennant survives both shield states.
	b.box(-12, -26, 24, 5, Art.GOLD[1])
	for x in [-9, 0, 9]:
		var top := -37 if x == 0 else -34
		b.box(x - 3, top, 6, -25 - top, IVORY[0])
	return b.inked()


static func _echo() -> Image:
	var image := _admiral(false)
	for y in image.get_height():
		for x in image.get_width():
			if (y < 17 and absi(x - 50) <= 13) or y % 4 >= 2 or (y > 22 and y < 54 and absi(x - 50) < 12):
				image.set_pixel(x, y, Color.TRANSPARENT)
			elif image.get_pixel(x, y).a > 0:
				image.set_pixel(x, y, Color("469794"))
	return image


static func _cruiser() -> Image:
	var b := Brush.new(140, 358)
	b.panel(-24, -141, 48, 279, 16, KEEL)
	for s: int in [-1, 1]:
		b.plate([s * 10, -119, s * 66, -156, s * 61, -44, s * 26, 84, s * 14, 105], HULK)
		b.plate([s * 28, -104, s * 60, -135, s * 48, -32, s * 27, 38], KEEL)
		for i in 7:
			var x := s * (47 - i * 2)
			b.line(x - 6, -94 + i * 13, x + 6, -94 + i * 13, 4, HULK[1])
		b.panel(s * 26 - 11, -135, 22, 246, 7, HULK)
		b.panel(s * 26 - 8, -144, 16, 48, 5, KEEL)
		for y in [-88, -56, -24, 8, 40, 72]:
			b.panel(s * 26 - 8, y, 16, 28, 3, KEEL)
			b.box(s * 26 - 6, y + 3, 12, 13, HULK[1])
		b.plate([s * 3, 28, s * 32, 44, s * 23, 122, s * 6, 170], HULK)
		b.line(s * 20, 67, s * 11, 132, 3, KEEL[1])
	b.panel(-15, -107, 30, 186, 10, HULK)
	b.panel(-10, -93, 20, 137, 7, KEEL)
	for y in [-82, -48, -14, 20]:
		b.panel(-7, y, 14, 25, 4, HULK)
		b.rivets(-5, y + 3, 3, 4, KEEL[2])
	b.panel(-21, -14, 42, 26, 8, HULK)
	b.box(-16, -7, 32, 5, KEEL[2])
	for i in 5:
		b.line(-30 + i * 4, 29, -23 + i * 4, 44, 3, KEEL[2])
	return b.inked()


static func _sky(sector: int) -> Image:
	var b := Brush.new(360, 960)
	b.img.fill(SKIES[sector])
	var rng := RandomNumberGenerator.new()
	rng.seed = 811 + sector
	for i in 260:
		var x := rng.randi_range(-180, 180)
		var y := rng.randi_range(-480, 480)
		b.disc(x, y, 1 + i % 2, 1, HULK[0] if i % 8 == 0 else HULK[1])
	match sector:
		0:
			b.disc(-178, -42, 246, 246, Color("244452"))
			b.disc(-180, -42, 245, 245, Color("112e40"))
			b.disc(-201, -42, 250, 250, Color("0c1e32"))
		1:
			for i in 7:
				b.arc(0, -70, 60 + i * 42, 50 + i * 38, 0, 360, 3, KEEL[0])
				b.arc(0, -70, 64 + i * 42, 54 + i * 38, 15, 165, 1, HULK[0])
		2:
			for s: int in [-1, 1]:
				for y in range(-450, 460, 72):
					b.panel(s * 169 - 23, y, 46, 68, 9, HULK)
					b.panel(s * 169 - 13, y + 5, 26, 58, 6, KEEL)
					b.box(s * 149 - 2, y + 22, 4, 22, Color("427278"))
		3:
			for i in 5:
				b.arc(0, -110, 162 + i * 11, 244 + i * 14, 0, 360, 6, HULK[1])
			for s: int in [-1, 1]:
				b.line(s * 128, -480, s * 128, 480, 3, KEEL[0])
	return b.img


static func _chart() -> Image:
	var b := Brush.new(320, 280)
	for i in 4:
		b.arc(0, -15, 50 + i * 32, 49 + i * 21, 0, 360, 2, HULK[0])
	for i in 7:
		var x := (i - 3) * 42
		var y := 56 - absi(i - 3) * 26
		b.line(x, y - 82, x, y, 5, TEAL[2])
		b.line(x + 1, y - 54, x + 1, y, 2, TEAL[1])
		b.plate([x - 16, y - 8, x, y, x + 16, y - 8, x, y + 30], SLATE)
		b.plate([x - 6, y - 6, x + 6, y - 6, x, y + 32], IVORY)
		b.lamp(x, y, 2, WAKE)
	return b.img
