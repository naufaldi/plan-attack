class_name Encounter
extends RefCounted
## All rules and run state. Never touches nodes, input or wall-clock time.

enum Outcome { RUNNING, LOST }

const ARENA := Vector2(360, 640)
const TICKS_PER_SECOND := 60
const FULL_HULL := 3
const IMMUNITY_TICKS := 60
const FORWARD_DAMAGE := 2


class EnemyShot:
	var position: Vector2
	var velocity: Vector2
	## Met the ship during immunity, so it can no longer hit.
	var passing := false


var stage: LaunchRail
var ticks: int = 0
var outcome := Outcome.RUNNING
var ship: Vector2
var hull := FULL_HULL
var immune_ticks := 0
var target_health: int
var friendly_shots: Array[Vector2] = []
var enemy_shots: Array[EnemyShot] = []


func _init(launch_rail := LaunchRail.new()) -> void:
	stage = launch_rail
	ship = stage.start
	target_health = stage.target_health


## Advances one tick in the order set by TRD T7.
func step(drag: Vector2) -> void:
	if outcome != Outcome.RUNNING:
		return
	ticks += 1
	ship = (ship + drag).clamp(stage.flight_area.position, stage.flight_area.end)
	if (ticks - 1) % stage.fire_interval == 0:
		friendly_shots.append(ship)
	_move_shots()
	if target_health > 0:
		for due in stage.enemy_shot_ticks.count(ticks):
			_fire_at_ship()

	var ship_hit := _resolve_overlaps()
	if immune_ticks > 0:
		immune_ticks -= 1
	elif ship_hit:
		hull -= 1
		immune_ticks = IMMUNITY_TICKS
	if hull == 0:
		outcome = Outcome.LOST

	friendly_shots = friendly_shots.filter(func(shot: Vector2) -> bool: return shot.y >= 0)
	var visible := Rect2(Vector2.ZERO, ARENA).grow(stage.enemy_shot_radius)
	enemy_shots = enemy_shots.filter(func(shot: EnemyShot) -> bool: return visible.has_point(shot.position))


func _move_shots() -> void:
	for i in friendly_shots.size():
		friendly_shots[i].y -= stage.friendly_shot_speed / TICKS_PER_SECOND
	for shot in enemy_shots:
		shot.position += shot.velocity / TICKS_PER_SECOND


func _fire_at_ship() -> void:
	var shot := EnemyShot.new()
	shot.position = stage.target_position
	shot.velocity = stage.target_position.direction_to(ship) * stage.enemy_shot_speed
	enemy_shots.append(shot)


## Damages the target, removes shots that hit, and returns whether the ship was hit.
## A shot that meets an immune ship passes through, even if immunity ends on the way.
func _resolve_overlaps() -> bool:
	if target_health > 0:
		var flying: Array[Vector2] = []
		for shot in friendly_shots:
			var offset := (shot - stage.target_position).abs()
			if offset.x <= stage.target_size.x / 2 and offset.y <= stage.target_size.y / 2:
				target_health = maxi(target_health - FORWARD_DAMAGE, 0)
			else:
				flying.append(shot)
		friendly_shots = flying

	var reach := stage.hit_radius + stage.enemy_shot_radius
	var flying_on: Array[EnemyShot] = []
	for shot in enemy_shots:
		var overlaps := shot.position.distance_to(ship) < reach
		if overlaps and immune_ticks > 0:
			shot.passing = true
		if shot.passing or not overlaps:
			flying_on.append(shot)
	var ship_hit := flying_on.size() < enemy_shots.size()
	enemy_shots = flying_on
	return ship_hit
