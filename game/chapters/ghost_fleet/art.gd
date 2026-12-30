extends RefCounted

const Sheets = preload("res://campaign_art.gd")
const TEAL := [Color("a4ffed"), Color("33c9bd"), Color("156776")]
const WAKE := Color("66ffe0")
const INK := Color("03070f")
const REGIONS := {
	&"needle": Rect2(300, 358, 50, 44),
	&"corsair": Rect2(350, 358, 50, 44),
	&"bridge": Rect2(0, 358, 100, 76),
	&"shield": Rect2(100, 358, 100, 76),
	&"echo": Rect2(200, 358, 100, 76),
	&"cruiser": Rect2(0, 0, 140, 358),
	&"chart": Rect2(140, 0, 320, 280),
}

var ships: Dictionary[StringName, Texture2D] = {}
var skies: Array[Texture2D] = []


func warm() -> void:
	if not ships.is_empty():
		return
	Sheets.unpack(load("res://art/ghost.png"), REGIONS, ships)
	var sky: Texture2D = load("res://art/ghost_sky.png")
	for i in 4:
		skies.append(Sheets.region(sky, Rect2(i * 360, 0, 360, 960)))


func draw(v: CanvasItem, key: StringName, center: Vector2, tint := Color.WHITE) -> void:
	var tex := ships[key]
	v.draw_texture(tex, (center - tex.get_size() * 0.5).round(), tint)
