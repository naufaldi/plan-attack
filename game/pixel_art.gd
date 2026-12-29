extends RefCounted
## Static 1:1 atlas frame and crisp panel helpers for the pixel-art views.
## Draws only; never loads textures, generates images or changes game state.


## Keep each source pixel square while allowing a one-screen-pixel drag at 2x/3x.
static func screen_snap(ci: CanvasItem, point: Vector2) -> Vector2:
	if point == point.round():
		return point
	var scale := ci.get_viewport().get_final_transform().get_scale()
	return (point * scale).round() / scale


## Draws one frame of a sheet at 1:1, snapped to screen pixels, with the pivot
## matched to `at`.
static func frame(ci: CanvasItem, tex: Texture2D, frame_size: Vector2i, col: int, row: int,
		pivot: Vector2, at: Vector2, modulate: Color = Color.WHITE) -> void:
	var dest := screen_snap(ci, at - pivot)
	var fsize := Vector2(frame_size)
	var src := Rect2(float(col * frame_size.x), float(row * frame_size.y), fsize.x, fsize.y)
	ci.draw_texture_rect_region(tex, Rect2(dest, fsize), src, modulate)


## Draws one frame clipped to `clip` by cropping both destination and source.
static func frame_clipped(ci: CanvasItem, tex: Texture2D, frame_size: Vector2i, col: int, row: int,
		pivot: Vector2, at: Vector2, clip: Rect2, modulate: Color = Color.WHITE) -> void:
	var dest := screen_snap(ci, at - pivot)
	var fsize := Vector2(frame_size)
	var full := Rect2(dest, fsize)
	var bounds := integer_rect(clip)
	var inter := full.intersection(bounds)
	if inter.size.x <= 0.0 or inter.size.y <= 0.0:
		return
	var src := Rect2(
		float(col * frame_size.x) + (inter.position.x - dest.x),
		float(row * frame_size.y) + (inter.position.y - dest.y),
		inter.size.x, inter.size.y)
	ci.draw_texture_rect_region(tex, inter, src, modulate)


## Draws the same frame as a flat tinted silhouette, but only where it overlaps
## the listed receiving rectangles.
static func shadow(ci: CanvasItem, tex: Texture2D, frame_size: Vector2i, col: int, row: int,
		pivot: Vector2, at: Vector2, offset: Vector2, receivers: Array[Rect2], tint: Color) -> void:
	var dest := screen_snap(ci, at - pivot + offset)
	var fsize := Vector2(frame_size)
	var full := Rect2(dest, fsize)
	for rec: Rect2 in receivers:
		var inter := full.intersection(rec)
		if inter.size.x <= 0.0 or inter.size.y <= 0.0:
			continue
		var src := Rect2(
			float(col * frame_size.x) + (inter.position.x - dest.x),
			float(row * frame_size.y) + (inter.position.y - dest.y),
			inter.size.x, inter.size.y)
		ci.draw_texture_rect_region(tex, inter, src, tint)


## Whole-pixel rectangle lying inside `rect`.
static func integer_rect(rect: Rect2) -> Rect2:
	var x0 := ceilf(rect.position.x - 0.001)
	var y0 := ceilf(rect.position.y - 0.001)
	var x1 := floorf(rect.end.x + 0.001)
	var y1 := floorf(rect.end.y + 0.001)
	if x1 <= x0 or y1 <= y0:
		return Rect2()
	return Rect2(x0, y0, x1 - x0, y1 - y0)


## Octagonal outline of a crisp panel or button with inward-cut corners.
static func cut_points(rect: Rect2, cut: float) -> PackedVector2Array:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.5)
	return PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1 - c, y0), Vector2(x1, y0 + c), Vector2(x1, y1 - c),
		Vector2(x1 - c, y1), Vector2(x0 + c, y1), Vector2(x0, y1 - c), Vector2(x0, y0 + c),
	])


static func fill_cut(ci: CanvasItem, rect: Rect2, cut: float, color: Color) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	ci.draw_colored_polygon(cut_points(rect, cut), color)


static func stroke_cut(ci: CanvasItem, rect: Rect2, cut: float, color: Color, width: float = 2.0) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := cut_points(rect, cut)
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	ci.draw_polyline(closed, color, width)


static func text_width(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Largest whole font size, at or below `preferred`, whose width fits `max_width`.
static func fit_size(font: Font, text: String, preferred: int, max_width: float, minimum: int = 8) -> int:
	var size := preferred
	while size > minimum and text_width(font, text, size) > max_width:
		size -= 1
	return size


static func text_at(ci: CanvasItem, font: Font, text: String, pos: Vector2, size: int, color: Color) -> void:
	ci.draw_string(font, Vector2(roundf(pos.x), roundf(pos.y)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Draws text vertically centred in `rect`, centred or left-aligned, on whole pixels.
static func text_in(ci: CanvasItem, font: Font, text: String, rect: Rect2, size: int, color: Color,
		centered: bool = true) -> void:
	var w := text_width(font, text, size)
	var x := rect.position.x + (rect.size.x - w) * 0.5 if centered else rect.position.x
	var baseline := rect.position.y + (rect.size.y + font.get_ascent(size) - font.get_descent(size)) * 0.5
	text_at(ci, font, text, Vector2(x, baseline), size, color)
