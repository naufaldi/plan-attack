extends RefCounted
## Pixel art at native resolution. Load only the chapter being viewed.
## A region shares its sheet's GPU texture with every other frame.

const SCRAP := {
	&"slab": Rect2(168, 508, 100, 34),
	&"hull": Rect2(428, 424, 76, 48),
	&"girder": Rect2(0, 552, 128, 28),
	&"block": Rect2(120, 508, 48, 38),
	&"shear_slab": Rect2(268, 508, 112, 32),
	&"winch": Rect2(372, 424, 56, 52),
	&"winch_hook": Rect2(128, 552, 20, 20),
	&"magpie_0": Rect2(60, 508, 60, 44),
	&"magpie_1": Rect2(0, 508, 60, 44),
	&"cutter_0": Rect2(0, 424, 72, 84),
	&"cutter_1": Rect2(436, 300, 72, 84),
	&"cutter_2": Rect2(364, 300, 72, 84),
	&"shear_body": Rect2(0, 300, 364, 124),
	&"hopper_shut": Rect2(72, 424, 116, 60),
	&"hopper_open": Rect2(188, 424, 116, 60),
	&"hopper_core": Rect2(304, 424, 68, 56),
	&"recorder": Rect2(380, 508, 36, 30),
	&"scrap_side_0": Rect2(128, 0, 64, 300),
	&"scrap_side_1": Rect2(64, 0, 64, 300),
	&"scrap_side_2": Rect2(0, 0, 64, 300),
	&"scrap_map": Rect2(192, 0, 320, 280),
}
const CROWN := {
	&"echo_0": Rect2(428, 430, 56, 52),
	&"echo_1": Rect2(372, 430, 56, 52),
	&"warden": Rect2(0, 518, 52, 48),
	&"mast_0": Rect2(82, 518, 30, 44),
	&"mast_1": Rect2(52, 518, 30, 44),
	&"choir_mast": Rect2(0, 300, 300, 130),
	&"choir_shut": Rect2(0, 430, 96, 88),
	&"choir_open": Rect2(96, 430, 96, 88),
	&"transmitter_0": Rect2(312, 430, 60, 56),
	&"transmitter_1": Rect2(252, 430, 60, 56),
	&"transmitter_2": Rect2(192, 430, 60, 56),
	&"guard": Rect2(352, 300, 72, 112),
	&"freighter": Rect2(300, 300, 52, 116),
	&"crown_side_0": Rect2(128, 0, 64, 300),
	&"crown_side_1": Rect2(64, 0, 64, 300),
	&"crown_side_2": Rect2(0, 0, 64, 300),
	&"crown_map": Rect2(192, 0, 320, 280),
}

static var _cache: Dictionary[StringName, Texture2D] = {}


static func region(sheet: Texture2D, rect: Rect2) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = sheet
	frame.region = rect
	frame.filter_clip = true
	return frame


static func unpack(sheet: Texture2D, regions: Dictionary, into: Dictionary) -> void:
	for key in regions:
		into[key] = region(sheet, regions[key])


static func texture(id: StringName) -> Texture2D:
	if not _cache.has(id):
		if SCRAP.has(id):
			unpack(load("res://art/scrap.png"), SCRAP, _cache)
		elif CROWN.has(id):
			unpack(load("res://art/crown.png"), CROWN, _cache)
		else:
			# Sky and mural layers each have a row of 360-pixel-wide frames.
			var stem := String(id).rsplit("_", true, 1)
			var sheet: Texture2D = load("res://art/%s.png" % stem[0])
			_cache[id] = region(sheet, Rect2(int(stem[1]) * 360, 0, 360, sheet.get_height()))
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


## Decode and upload the sheets before launch, including the later sectors.
static func warm(chapter: int) -> void:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		view.warm()
	elif chapter == 1 or chapter == 2:
		var stem := "scrap" if chapter == 1 else "crown"
		texture(StringName(stem + "_map"))
		for i in 4:
			texture(StringName("%s_sky_%d" % [stem, i]))
		for i in 2:
			texture(StringName("%s_mural_%d" % [stem, i]))
