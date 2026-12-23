extends Node2D
## Plain shapes in arena coordinates. Scenery covers the whole screen, so a
## taller phone shows more of it around the same arena.

const FIGHTER := Vector2(180, 520)
const CENTER_RADIUS := 8.0

const SCENERY := Color("1d2638")
const SKY := Color("0e1522")
const RAIL := Color("34435c")
const EDGE := Color("5c7196")
const HULL := Color("b9c6d8")
const CENTER := Color("fff3c4")


func _draw() -> void:
	var screen := Rect2(-position, get_viewport_rect().size)
	var arena := Rect2(Vector2.ZERO, Encounter.ARENA)
	draw_rect(screen, SCENERY)
	draw_rect(arena, SKY)

	for x: float in [150.0, 206.0]:
		draw_rect(Rect2(x, screen.position.y, 4, screen.size.y), RAIL)
	for y in range(snappedi(int(screen.position.y), 40) - 40, int(screen.end.y), 40):
		draw_rect(Rect2(142, y, 76, 3), RAIL)

	for y: float in [0.0, Encounter.ARENA.y - 1]:
		draw_rect(Rect2(0, y, Encounter.ARENA.x, 1), EDGE)

	draw_colored_polygon(PackedVector2Array([
		FIGHTER + Vector2(0, -28), FIGHTER + Vector2(28, 28), FIGHTER + Vector2(-28, 28),
	]), HULL)
	draw_circle(FIGHTER, CENTER_RADIUS, CENTER)
