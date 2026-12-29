extends RefCounted
## Baked once at map warm-up. Drawing units are source pixels.
const Brush = preload("res://campaign_art.gd").Brush
const INK := Color("040612")
const PEARL := [Color("fff3d1"), Color("ccc1b4"), Color("766281")]
const STEEL := [Color("9e9fc7"), Color("50497d"), Color("251e47")]
const SLATE := [Color("504567"), Color("262341"), Color("110f22")]
const BRASS := [Color("ffe699"), Color("f0904b"), Color("893848")]
const FIRE := Color("ff6355")
const LIGHT := Color("fff7cc")
const ICE := Color("63fbe3")


static func eclipse() -> Image:
	var b := Brush.new(360, 310)
	# A lensed back rim rises above the disk. The near rim crosses its face.
	var bands := [Color("181533"), Color("2d1e4b"), Color("532451"), Color("873956"),
		Color("cc4c52"), Color("fa834c"), Color("ffd680"), LIGHT]
	for i in 8:
		var r := 69 + (7 - i) * (8 - i)
		b.disc(0, 0, r, r, bands[i])
	for i in 58:
		var a := i * 137.5
		var r := 72 + posmod(i * 17, 58)
		b.arc(0, 0, r, r, a, a + 7 + i % 23, 1, bands[maxi(1, 6 - (r - 72) / 10)])
	b.disc(0, 0, 68, 68, INK)
	b.arc(0, 0, 64, 64, 190, 313, 1, bands[4])
	for i in 7:
		b.arc(0, -2, 74 + i * 3, 76 + i * 2, 182, 354, 2, bands[6 - i])
	for i in 45:
		var r := 79 + i * 2
		var ry := 9 + i * 0.44
		var heat := maxi(1, 7 - absi(i - 14) / 4)
		b.arc(0, 0, r, ry, 0, 180, 2, bands[heat])
		b.arc(0, 0, r, ry, 180, 180 + 15 + i / 2, 1, bands[heat])
		b.arc(0, 0, r, ry, 342 - i / 2, 360, 1, bands[heat])
	for i in 42:
		var a := posmod(i * 61, 160)
		b.arc(0, 0, 85 + i * 2, 10 + i * 0.44, a, a + 16, 1, bands[3 + i % 5])
	# Shear the complete disk so the diagonal stays crisp at 1:1.
	var tilted := Image.create(360, 310, false, Image.FORMAT_RGBA8)
	for x in 360:
		tilted.blit_rect(b.img, Rect2i(x, 0, 1, 310), Vector2i(x, roundi((180 - x) * 0.21)))
	return tilted


static func bridge() -> Image:
	var b := Brush.new(270, 112)
	for side: int in [-1, 1]:
		b.plate([side * 18, -31, side * 84, -46, side * 123, -26,
			side * 110, 22, side * 72, 34, side * 20, 14], STEEL)
		b.plate([side * 32, -22, side * 74, -40, side * 66, -14, side * 33, 8], PEARL)
		b.plate([side * 93, -31, side * 127, -44, side * 117, 13,
			side * 97, 32, side * 83, -12], BRASS)
		b.plate([side * 114, -26, side * 131, -36, side * 122, 22, side * 114, 36], PEARL)
		b.line(side * 44, -4, side * 96, 9, 14, INK)
		for j in 6:
			var x := side * (43 + j * 7)
			b.line(x, -9 + j * 2, x - side * 3, 1 + j * 2, 4, BRASS[j % 2])
			b.line(x, 6 + j * 2, x + side * 4, 12 + j * 2, 2, STEEL[0])
		for j in 3:
			b.panel(side * 82 - 6, -38 + j * 8, 12, 6, 2, SLATE)
			b.box(side * 82 - 4, -36 + j * 8, 7, 2, FIRE)
		b.lamp(side * 118, -28, 2, LIGHT)
		b.panel(side * 98 - 22, -5, 44, 49, 11, SLATE)
		b.disc(side * 98, 20, 17, 17, INK)
		b.hazard(side * 98 - 9, 15, 18, 10)
	b.panel(-38, -43, 76, 88, 22, STEEL)
	b.panel(-33, -37, 66, 74, 18, BRASS)
	b.disc(0, 0, 31, 31, INK)
	for i in 8:
		b.arc(0, 0, 26, 26, i * 45, i * 45 + 38, 7, STEEL[1])
		b.arc(0, 0, 29, 29, i * 45, i * 45 + 32, 2, PEARL[0])
	for side: int in [-1, 1]:
		b.plate([0, -22, 21 * side, -12, 21 * side, 14, 0, 22], SLATE)
		b.line(side * 15, -8, side * 15, 8, 2, FIRE)
	b.hazard(-11, -4, 22, 8)
	b.panel(-12, 30, 24, 12, 4, SLATE)
	return b.inked()


static func socket() -> Image:
	# The broken rim leaves a dark void where the bright diamond used to be.
	var b := Brush.new(48, 48)
	b.disc(0, 0, 20, 20, INK)
	for angle in [8, 108, 202, 286]:
		b.arc(0, 0, 18, 18, angle, angle + 49, 4, STEEL[1])
		b.arc(0, 0, 18, 18, angle, angle + 12, 4, STEEL[0])
	return b.inked()


static func rotor(heart: bool) -> Image:
	var b := Brush.new(58, 58)
	var r := 24 if heart else 20
	b.disc(0, 0, r, r, INK)
	for i in 4:
		b.arc(0, 0, r - 2, r - 2, i * 90 + 5, i * 90 + 85, 4, PEARL[0])
		b.arc(0, 0, r - 6, r - 6, i * 90 + 12, i * 90 + 78, 3, BRASS[1])
	if heart:
		b.disc(0, 0, 13, 13, FIRE)
		b.disc(0, 0, 10, 10, LIGHT)
		b.disc(0, 0, 7, 7, INK)
		b.line(-16, 4, 16, -4, 3, LIGHT)
	else:
		b.plate([0, -12, 10, 0, 0, 12, -10, 0], BRASS)
		b.fill([0, -7, 6, 0, 0, 7, -6, 0], LIGHT)
	return b.inked()


static func auger() -> Image:
	var b := Brush.new(34, 40)
	for side: int in [-1, 1]:
		b.plate([side * 14, -15, side * 12, 3, side * 4, 10, 0, -4], BRASS)
		b.line(side * 12, -9, side * 9, 1, 2, PEARL[0])
	b.plate([0, -16, 7, -6, 0, 17, -7, -6], STEEL)
	b.fill([-4, 2, 4, 2, 0, 16], PEARL[0])
	b.lamp(0, -5, 3, FIRE)
	return b.inked()


static func escort() -> Image:
	var b := Brush.new(54, 66)
	for side: int in [-1, 1]:
		b.plate([side * 6, -14, side * 23, 12, side * 21, 21, 0, 12], STEEL)
		b.panel(side * 14 - 4, -2, 8, 27, 3, PEARL)
		b.box(side * 14 - 3, 16, 6, 4, STEEL[1])
		b.lamp(side * 14, 9, 2, ICE)
	b.plate([0, -29, 9, -7, 6, 20, -6, 20, -9, -7], PEARL)
	b.panel(-5, -12, 10, 15, 4, SLATE)
	b.box(-3, -10, 6, 5, ICE)
	b.panel(-4, 6, 8, 12, 2, BRASS)
	return b.inked()


static func shard() -> Image:
	var b := Brush.new(62, 156)
	b.plate([-24, -69, 6, -52, 22, 24, 5, 70, -18, 45], SLATE)
	b.plate([-19, -73, 4, -48, 15, -4, 4, 4], STEEL)
	b.plate([-10, 7, 13, -2, 16, 23, 0, 58], STEEL)
	for j in 5:
		b.line(-16 + j * 3, -55 + j * 10, -4 + j * 3, -43 + j * 10, 3, SLATE[2])
	b.hazard(-7, 14, 18, 6)
	b.lamp(5, -11, 2, BRASS[1])
	return b.inked()


static func well() -> Image:
	var b := Brush.new(258, 258)
	for i in 16:
		b.arc(0, 0, 127, 127, i * 22.5, i * 22.5 + 11, 1, Color("595789"))
		b.arc(0, 0, 87, 87, i * 22.5, i * 22.5 + 5, 1, Color("514276"))
	b.disc(0, 0, 24, 24, SLATE[1])
	b.disc(0, 0, 18, 18, INK)
	b.arc(0, 0, 18, 18, 0, 360, 2, STEEL[0])
	for i in 3:
		b.arc(0, 0, 26, 26, i * 120, i * 120 + 80, 2, STEEL[0])
	return b.img
