extends RefCounted

const Sheets = preload("res://campaign_art.gd")
const INK := Color("050e19")
const DEEP := Color("0d2732")
const COPPER := [Color("ffdc8d"), Color("cb6432"), Color("692c2a")]
const BRASS := [Color("fff6bf"), Color("ffa53e"), Color("a94226")]
const PATINA := [Color("79c7bf"), Color("246171"), Color("112c3c")]
const WHITE := Color("fff7ce")
const LIGHT := Color("80fff2")
const REGIONS := {
	&"lamp": Rect2(252, 660, 86, 78),
	&"heliostat": Rect2(0, 660, 252, 132),
	&"cinder": Rect2(248, 792, 36, 40),
	&"shade": Rect2(230, 854, 112, 20),
	&"track": Rect2(0, 854, 230, 30),
	&"map": Rect2(0, 360, 320, 300),
	&"sun": Rect2(0, 0, 360, 360),
	10: Rect2(338, 660, 62, 62),
	11: Rect2(400, 660, 62, 62),
	12: Rect2(0, 792, 62, 62),
	13: Rect2(62, 792, 62, 62),
	14: Rect2(124, 792, 62, 62),
	15: Rect2(186, 792, 62, 62),
}

var textures := {}


func warm() -> void:
	if not textures.is_empty():
		return
	Sheets.unpack(load("res://art/solar.png"), REGIONS, textures)
	var rack: Texture2D = load("res://art/solar_rack.png")
	for i in 4:
		textures[i] = Sheets.region(rack, Rect2(i * 360, 0, 360, 240))


func draw(v: CanvasItem, key: Variant, at: Vector2, tint := Color.WHITE) -> void:
	var tex: Texture2D = textures[key]
	v.draw_texture(tex, (at - tex.get_size() * 0.5).round(), tint)
