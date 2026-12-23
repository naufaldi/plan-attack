extends Node2D
## Plain shapes in arena coordinates. Scenery covers the whole screen, so a
## taller phone shows more of it around the same arena.

const SCENERY := Color("1d2638")
const SKY := Color("0e1522")
const RAIL := Color("34435c")
const EDGE := Color("5c7196")
const HULL := Color("b9c6d8")
const CENTER := Color("fff3c4")
const TARGET := Color("8a6f86")
const FRIENDLY_SHOT := Color("8fd6e8")
const ENEMY_SHOT := Color("ffb38a")
const OUTLINE := Color("05080e")

var encounter: Encounter


func _draw() -> void:
	_draw_scenery()
	if encounter.target_health > 0:
		var size := encounter.stage.target_size
		var box := Rect2(encounter.stage.target_position - size / 2, size)
		draw_rect(box, TARGET)
		draw_rect(box.grow(-1), HULL, false, 2)
	for shot in encounter.friendly_shots:
		draw_rect(Rect2(shot - Vector2(1, 6), Vector2(2, 12)), FRIENDLY_SHOT)
	_draw_ship()
	for shot in encounter.enemy_shots:
		draw_circle(shot.position, encounter.stage.enemy_shot_radius + 2, OUTLINE)
		draw_circle(shot.position, encounter.stage.enemy_shot_radius, ENEMY_SHOT)


func _draw_scenery() -> void:
	var screen := Rect2(-position, get_viewport_rect().size)
	draw_rect(screen, SCENERY)
	draw_rect(Rect2(Vector2.ZERO, Encounter.ARENA), SKY)

	for x: float in [150.0, 206.0]:
		draw_rect(Rect2(x, screen.position.y, 4, screen.size.y), RAIL)
	for y in range(snappedi(int(screen.position.y), 40) - 40, int(screen.end.y), 40):
		draw_rect(Rect2(142, y, 76, 3), RAIL)

	for y: float in [0.0, Encounter.ARENA.y - 1]:
		draw_rect(Rect2(0, y, Encounter.ARENA.x, 1), EDGE)


## While immune the hull is hollow inside a ring, so it reads without color or blinking.
func _draw_ship() -> void:
	var ship := encounter.ship
	var hull := PackedVector2Array([
		ship + Vector2(0, -28), ship + Vector2(28, 28), ship + Vector2(-28, 28),
	])
	if encounter.immune_ticks > 0:
		hull.append(hull[0])
		draw_polyline(hull, HULL, 2)
		draw_arc(ship, 38, 0, TAU, 48, CENTER, 2)
	else:
		draw_colored_polygon(hull, HULL)
	draw_circle(ship, encounter.stage.hit_radius + 2, OUTLINE)
	draw_circle(ship, encounter.stage.hit_radius, CENTER)
