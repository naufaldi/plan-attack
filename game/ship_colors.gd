class_name ShipColors
extends RefCounted
## Two enamel finishes for the original hulls. Only opaque armor and trim
## change. Leave the black keyline, lamps, cockpit, guns and glass alone.

const Art := preload("res://pixel_art.gd")
const HULLS := preload("res://art/fighters.png")
const DART := preload("res://art/viper.png")
const BAY := preload("res://art/hero_craft.png")
const ROW := {&"latch": 0, &"sweeper": 1, &"viper": 2}

# Stock, Ember (oxide, vermilion and gold), Aurora (indigo, ice and mint).
const ENAMEL := [
	["8c7565", "842738", "22518a"],
	["bd9f82", "d33b32", "268db2"],
	["e6cfae", "ff6933", "41e4d2"],
	["ffeed0", "ffdb86", "cefff1"],
	["2b4656", "583141", "343365"],
	["486273", "9f4640", "5854a1"],
	["8e3429", "ac4823", "593c98"],
	["c64528", "f7ad3a", "9767dc"],
	["f17836", "fff18f", "e1adff"],
	["482058", "842738", "40387e"],
	["803282", "d33b32", "5854a1"],
	["d748d8", "f7ad3a", "9767dc"],
	["ff84f3", "fff18f", "e1adff"],
]

static var _sheets: Dictionary = {}


## The stock hangar never needs to scan or upload the cosmetic variants.
## Prepare just the requested sheet and share its scan between both finishes.
static func _prepare(source: Texture2D) -> void:
	var palette: Dictionary[int, Vector2i] = {}
	for ramp in ENAMEL:
		palette[_pixel(ramp[0])] = Vector2i(_pixel(ramp[1]), _pixel(ramp[2]))
	var image := source.get_image()
	if image == null:
		return
	if image.get_format() != Image.FORMAT_RGBA8:
		image = image.duplicate()
		image.convert(Image.FORMAT_RGBA8)
	var ember := image.get_data().to_int32_array()
	var aurora := ember.duplicate()
	for i in ember.size():
		var pixel := ember[i]
		if palette.has(pixel):
			var pair := palette[pixel]
			ember[i] = pair.x
			aurora[i] = pair.y
	_sheets[source] = [source, _texture(source, ember), _texture(source, aurora)]


static func _texture(source: Texture2D, pixels: PackedInt32Array) -> ImageTexture:
	var image := Image.create_from_data(source.get_width(), source.get_height(), false,
			Image.FORMAT_RGBA8, pixels.to_byte_array())
	return ImageTexture.create_from_image(image)


## Match the signed words of the RGBA8 buffer, including its alpha byte.
static func _pixel(hex: String) -> int:
	return PackedByteArray([Color(hex).r8, Color(hex).g8, Color(hex).b8, 255]).decode_s32(0)


static func sheet(source: Texture2D, id: int) -> Texture2D:
	if id < 1 or id > 2:
		return source
	if not _sheets.has(source):
		_prepare(source)
		if not _sheets.has(source):
			return source
	return _sheets[source][id]


## Choose authored frames at their native resolution, even in a small card.
static func preview(menu: CanvasItem, at: Vector2, fighter: Fighter, id: int, scale_factor: float = 2.0) -> void:
	var row: int = ROW.get(fighter.shape, 0)
	if scale_factor >= 2.0:
		Art.frame(menu, sheet(BAY, id), Vector2i(224, 192), 2, row, Vector2(112, 88), at)
	else:
		var source := DART if row == 2 else HULLS
		Art.frame(menu, sheet(source, id), Vector2i(112, 96), 2, 5 if row == 1 else 1, Vector2(56, 44), at)
