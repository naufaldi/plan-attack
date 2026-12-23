class_name Encounter
extends RefCounted
## All rules and run state. Never touches nodes, input, sound or wall-clock time.
## Every tick resolves in the order set by docs/trd.md T7.

enum Outcome { RUNNING, WON, LOST }
enum Phase { APPROACH, CALM, CLAMPS, TILT, DRIVE }
enum DriveStep { NONE, WARNING, WALL, PARTING, OPEN }

const ARENA := Vector2(360, 640)
const TICKS_PER_SECOND := 60
const FULL_HULL := 3
const IMMUNITY_TICKS := 60
const LEFT_LANES: Array[int] = [0, 1, 2]
const RIGHT_LANES: Array[int] = [2, 3, 4]


class Enemy:
	var id: int = 0
	var kind: StringName = &"scout"
	var motion: StringName = &"drop"
	var position: Vector2 = Vector2.ZERO
	var size: Vector2 = Vector2.ZERO
	var health: int = 0
	var max_health: int = 0
	var entry_tick: int = 0
	var leave_tick: int = -1
	var move_ticks: int = 0
	var hover_ticks: int = 0
	var hover_target: Vector2 = Vector2.ZERO
	var move_start: Vector2 = Vector2.ZERO
	var destroyed: bool = false
	var flashes: PackedInt32Array = PackedInt32Array()
	var next_flash: int = 0
	var flashing: bool = false
	var flash_start_tick: int = 0
	var lock_direction: Vector2 = Vector2.DOWN
	var lock_target: Vector2 = Vector2.ZERO
	var warnings: PackedInt32Array = PackedInt32Array()
	var next_warning: int = 0
	var side_mode: StringName = &"left"
	var alternate_side: int = -1


class FriendlyShot:
	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var damage: int = 0
	var volley: int = 0
	var slot: int = 0
	var group: int = 0
	var offset_x: float = 0.0
	var diagonal: bool = false


class EnemyShot:
	var position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO
	var radius: float = 5.0
	var passing: bool = false
	var kind: StringName = &"sentry"


class Cell:
	var position: Vector2 = Vector2.ZERO
	var born_tick: int = 0


class LaneStripe:
	var lane: int = 0
	var center_x: float = 180.0
	var top: float = 0.0
	var start_tick: int = 0
	var source: StringName = &"battery"
	var owner_id: int = -1
	var harmful: bool = true


var stage: LaunchRail
var fighter: Fighter
var ticks: int = 0
var outcome: Outcome = Outcome.RUNNING
var phase: Phase = Phase.APPROACH
var ship: Vector2
var hull: int = FULL_HULL
var immune_ticks: int = 0
var rank: int = 1
var enemies: Array[Enemy] = []
var friendly_shots: Array[FriendlyShot] = []
var enemy_shots: Array[EnemyShot] = []
var cells: Array[Cell] = []
var stripes: Array[LaneStripe] = []
## Everything that happened during the latest step. Cleared when the next one starts.
var events: Array[Dictionary] = []
var next_enemy_id: int = 1
var next_volley: int = 1
var next_spawn: int = 0

## Deadbolt, phase 1 (clamps) and phase 2 (drive).
var clamp_health: PackedInt32Array = PackedInt32Array()
## -1 while both clamps hold; 0 after the left breaks; 1 after the right breaks.
var broken_clamp: int = -1
var tilt_end_tick: int = 0
var next_clamp: int = 0
var next_clamp_warning_tick: int = 0
var drive_health: int = 0
var drive_step: DriveStep = DriveStep.NONE
var drive_step_start_tick: int = 0
var drive_phase_end_tick: int = 0
var drive_gap_index: int = 0
var drive_gap_center: float = 0.0
var drive_openings: int = 0

var _spawn_queue: Array[Dictionary] = []


func _init(launch_rail: LaunchRail = null, chosen_fighter: Fighter = null) -> void:
	stage = launch_rail if launch_rail != null else LaunchRail.new()
	fighter = chosen_fighter if chosen_fighter != null else load("res://fighters/latch.tres") as Fighter
	ship = stage.start
	clamp_health = PackedInt32Array([stage.clamp_health, stage.clamp_health])
	drive_health = stage.drive_health
	_spawn_queue.clear()
	for i in stage.spawns.size():
		var copy: Dictionary = stage.spawns[i].duplicate()
		copy["_order"] = i
		_spawn_queue.append(copy)
	_spawn_queue.sort_custom(_spawn_before)
	# 0:00 entries are present before the first tick.
	while next_spawn < _spawn_queue.size() and int(_spawn_queue[next_spawn].get("tick", 0)) <= 0:
		_spawn(_spawn_queue[next_spawn])
		next_spawn += 1


static func _spawn_before(a: Dictionary, b: Dictionary) -> bool:
	var ta: int = int(a.get("tick", 0))
	var tb: int = int(b.get("tick", 0))
	if ta != tb:
		return ta < tb
	return int(a.get("_order", 0)) < int(b.get("_order", 0))


## Advances one tick in TRD T7 order. Drag is in arena units for this tick.
func step(drag: Vector2) -> void:
	if outcome != Outcome.RUNNING:
		return
	events.clear()

	# 1. Advance the clock, change phase if due and spawn what is due.
	ticks += 1
	_advance_phase_and_spawns()
	_schedule_attacks()

	# 2. Move the fighter by the drag and clamp it to the flight area.
	ship = Vector2(
		clampf(ship.x + drag.x, stage.flight_area.position.x, stage.flight_area.end.x),
		clampf(ship.y + drag.y, stage.flight_area.position.y, stage.flight_area.end.y))

	# 3. Fire if due, using the fighter's pattern at the current rank.
	if (ticks - 1) % stage.fire_interval == 0:
		_fire_volley()

	# 4. Move everything and advance attack timers.
	_move_shots()
	_move_enemies()
	_advance_attack_timers()

	# 5 and 6. Overlaps from the final positions: targets first, then one hull point.
	_resolve_friendly_hits()
	_resolve_ship_hits()
	_finish_target_phase_changes()

	# 7. Destroyed skiffs drop, batteries cancel, sentries cancel.
	_resolve_destroyed_enemies()

	# 8. Collected cells are removed and raise the rank for the next shot.
	_resolve_cells()

	# 9. Decide the outcome.
	_decide_outcome()

	# 10. Remove anything that has left the arena.
	_remove_departed()


# ---- steps 1 and 3 ---------------------------------------------------------

func _advance_phase_and_spawns() -> void:
	while next_spawn < _spawn_queue.size() and int(_spawn_queue[next_spawn].get("tick", 0)) <= ticks:
		_spawn(_spawn_queue[next_spawn])
		next_spawn += 1
	if phase == Phase.APPROACH and ticks >= stage.calm_tick:
		_enter_calm()
	if phase == Phase.CALM and ticks >= stage.clamps_tick:
		_enter_clamps()
	if phase == Phase.TILT and ticks >= tilt_end_tick:
		_enter_drive()
	if phase == Phase.CALM:
		_schedule_calm_previews()
	if phase == Phase.CLAMPS:
		_schedule_clamp_warning()
	elif phase == Phase.DRIVE:
		_advance_drive_step()


func _spawn(entry: Dictionary) -> void:
	var enemy := Enemy.new()
	enemy.id = next_enemy_id
	next_enemy_id += 1
	enemy.kind = entry.get("kind", &"scout")
	enemy.motion = entry.get("move", &"drop")
	enemy.entry_tick = int(entry.get("tick", 0))
	enemy.leave_tick = int(entry.get("leave_tick", -1))
	match enemy.kind:
		&"scout":
			enemy.size = stage.scout_size
			enemy.health = stage.scout_health
		&"sentry":
			enemy.size = stage.sentry_size
			enemy.health = stage.sentry_health
			var flashes: PackedInt32Array = entry.get("flashes", PackedInt32Array())
			enemy.flashes = flashes
		&"battery":
			enemy.size = stage.battery_size
			enemy.health = stage.battery_health
			var warnings: PackedInt32Array = entry.get("warnings", PackedInt32Array())
			enemy.warnings = warnings
			enemy.side_mode = entry.get("strike_side", &"left")
		&"skiff":
			enemy.size = stage.skiff_size
			enemy.health = stage.skiff_health
		_:
			enemy.size = Vector2(28, 28)
			enemy.health = 1
	enemy.max_health = enemy.health
	var x: float = float(entry.get("x", 180.0))
	var y: float = float(entry.get("y", 0.0))
	match enemy.motion:
		&"hover":
			enemy.hover_ticks = stage.hover_ticks
			enemy.move_start = Vector2(x, 0.0)
			enemy.hover_target = Vector2(x, y)
			enemy.position = enemy.hover_target if enemy.hover_ticks <= 0 else enemy.move_start
		&"drop":
			enemy.move_start = Vector2(x, 0.0)
			enemy.position = enemy.move_start
		&"cross_left":
			enemy.move_start = Vector2(stage.cross_x_min, 0.0)
			enemy.position = enemy.move_start
		&"cross_right":
			enemy.move_start = Vector2(stage.cross_x_max, 0.0)
			enemy.position = enemy.move_start
		&"skiff_cross":
			enemy.move_start = Vector2(x, y)
			enemy.position = enemy.move_start
		&"skiff_down":
			enemy.move_start = Vector2(x, y)
			enemy.position = enemy.move_start
		_:
			enemy.move_start = Vector2(x, y)
			enemy.position = enemy.move_start
	enemies.append(enemy)
	events.append({
		"type": &"enemy_entered", "enemy_id": enemy.id, "kind": enemy.kind, "move": enemy.motion,
		"tick": ticks, "x": enemy.position.x, "y": enemy.position.y,
	})


func _enter_calm() -> void:
	phase = Phase.CALM
	enemies.clear()
	friendly_shots.clear()
	enemy_shots.clear()
	cells.clear()
	stripes.clear()
	events.append({"type": &"calm_started", "tick": ticks})


func _enter_clamps() -> void:
	phase = Phase.CLAMPS
	stripes.clear()
	next_clamp = 0
	next_clamp_warning_tick = ticks
	events.append({"type": &"clamps_started", "tick": ticks})


func _schedule_clamp_warning() -> void:
	if ticks == next_clamp_warning_tick and not _clamp_stripe_active():
		_start_clamp_warning(next_clamp)
		next_clamp = 1 - next_clamp
		next_clamp_warning_tick = ticks + stage.stripe_warning_ticks + stage.stripe_strike_ticks + stage.clamp_rest_ticks


func _clamp_stripe_active() -> bool:
	for stripe in stripes:
		if stripe.source == &"clamp":
			return true
	return false


func _start_clamp_warning(clamp_index: int) -> void:
	var top: float = stage.clamp_positions[clamp_index].y + stage.clamp_size.y / 2.0
	# Left clamp uses lanes 1-3 (side 0), right clamp uses lanes 3-5 (side 1).
	_start_stripe(&"clamp", clamp_index, clamp_index, top, true)


func _enter_drive() -> void:
	phase = Phase.DRIVE
	drive_gap_index = 0
	drive_step = DriveStep.WARNING
	drive_step_start_tick = ticks
	drive_phase_end_tick = ticks + stage.drive_warning_ticks
	drive_gap_center = stage.drive_gap_centers[0]
	events.append({
		"type": &"drive_warning", "gap_center": drive_gap_center, "gap_width": stage.drive_gap_width,
		"wall_index": drive_gap_index,
	})


## Progresses the DRIVE sub-phases: warning, wall, parting, open.
func _advance_drive_step() -> void:
	match drive_step:
		DriveStep.WARNING:
			if ticks >= drive_phase_end_tick:
				_spawn_drive_wall()
				drive_step = DriveStep.WALL
				drive_step_start_tick = ticks
				events.append({"type": &"drive_wall", "wall_index": drive_gap_index, "gap_center": drive_gap_center})
		DriveStep.WALL:
			if enemy_shots.is_empty():
				drive_step = DriveStep.PARTING
				drive_step_start_tick = ticks
				drive_phase_end_tick = ticks + stage.drive_parting_ticks
				events.append({"type": &"drive_parting"})
		DriveStep.PARTING:
			if ticks >= drive_phase_end_tick:
				drive_step = DriveStep.OPEN
				drive_step_start_tick = ticks
				drive_phase_end_tick = ticks + stage.drive_open_ticks
				drive_openings += 1
				events.append({"type": &"drive_open", "openings": drive_openings})
		DriveStep.OPEN:
			if ticks >= drive_phase_end_tick:
				drive_gap_index += 1
				drive_step = DriveStep.WARNING
				drive_step_start_tick = ticks
				drive_phase_end_tick = ticks + stage.drive_warning_ticks
				drive_gap_center = stage.drive_gap_centers[drive_gap_index % stage.drive_gap_centers.size()]
				events.append({
					"type": &"drive_warning", "gap_center": drive_gap_center, "gap_width": stage.drive_gap_width,
					"wall_index": drive_gap_index,
				})
		_:
			pass


## Wall shots fall from y 150 with an 80-unit gap. Shots too close to the gap
## zone (gap half-width + ship hit radius + shot radius) are left out so the
## whole marked gap is safe for the ship's center.
func _spawn_drive_wall() -> void:
	var exclusion: float = stage.drive_gap_width / 2.0 + stage.hit_radius + stage.enemy_shot_radius
	var x: float = stage.wall_first_x
	while x <= stage.wall_last_x:
		if absf(x - drive_gap_center) >= exclusion:
			var shot := EnemyShot.new()
			shot.position = Vector2(x, stage.drive_wall_start_y)
			shot.velocity = Vector2(0.0, stage.drive_wall_speed)
			shot.radius = stage.enemy_shot_radius
			shot.kind = &"wall"
			enemy_shots.append(shot)
		x += stage.wall_shot_spacing


func _schedule_calm_previews() -> void:
	for i in stage.calm_preview_offsets.size():
		if ticks == stage.calm_tick + int(stage.calm_preview_offsets[i]):
			var clamp_index: int = mini(i, stage.clamp_positions.size() - 1)
			var side: int = clamp_index % 2
			_start_stripe(&"preview", clamp_index, side, stage.clamp_positions[clamp_index].y + stage.clamp_size.y / 2.0, false)


## Schedules sentry flashes and battery warnings that start on this tick.
func _schedule_attacks() -> void:
	for enemy in enemies:
		if enemy.destroyed:
			continue
		if enemy.kind == &"sentry":
			if not enemy.flashing and enemy.next_flash < enemy.flashes.size() and ticks >= enemy.flashes[enemy.next_flash]:
				enemy.flashing = true
				enemy.flash_start_tick = ticks
				enemy.lock_target = ship
				var delta: Vector2 = ship - enemy.position
				enemy.lock_direction = delta.normalized() if delta.length_squared() > 0.0001 else Vector2.DOWN
				enemy.next_flash += 1
				events.append({
					"type": &"sentry_flash", "enemy_id": enemy.id, "at": enemy.position,
					"target": enemy.lock_target, "fires_tick": ticks + stage.sentry_flash_ticks,
				})
		elif enemy.kind == &"battery":
			if enemy.next_warning < enemy.warnings.size() and ticks >= enemy.warnings[enemy.next_warning]:
				_start_battery_warning(enemy)


func _start_battery_warning(enemy: Enemy) -> void:
	var side: int = 0
	match enemy.side_mode:
		&"left":
			side = 0
		&"right":
			side = 1
		_:
			if enemy.alternate_side < 0:
				enemy.alternate_side = 0 if ship.x < ARENA.x / 2.0 else 1
			side = enemy.alternate_side
			enemy.alternate_side = 1 - side
	enemy.next_warning += 1
	_start_stripe(&"battery", enemy.id, side, enemy.position.y + enemy.size.y / 2.0, true)


func _start_stripe(source: StringName, owner_id: int, side: int, top: float, harmful: bool) -> void:
	var lanes: Array[int] = LEFT_LANES if side == 0 else RIGHT_LANES
	var best_lane: int = lanes[0]
	var best_dist: float = INF
	for lane: int in lanes:
		var distance: float = absf(ship.x - stage.lane_centers[lane])
		if distance < best_dist:
			best_dist = distance
			best_lane = lane
	var stripe := LaneStripe.new()
	stripe.lane = best_lane
	stripe.center_x = stage.lane_centers[best_lane]
	stripe.top = top
	stripe.start_tick = ticks
	stripe.source = source
	stripe.owner_id = owner_id
	stripe.harmful = harmful
	stripes.append(stripe)
	events.append({
		"type": &"stripe_warning", "lane": best_lane, "center_x": stripe.center_x, "top": top,
		"source": source, "owner_id": owner_id, "harmful": harmful,
		"strike_tick": ticks + stage.stripe_warning_ticks,
	})


func _fire_volley() -> void:
	var volley: int = next_volley
	next_volley += 1
	var slot: int = 0
	for v: Vector3 in fighter.forward_shots(rank):
		var shot := FriendlyShot.new()
		shot.position = ship + Vector2(v.x, 0.0)
		shot.velocity = Vector2(0.0, -stage.friendly_shot_speed)
		shot.damage = int(roundf(v.y))
		shot.group = int(roundf(v.z))
		shot.volley = volley
		shot.slot = slot
		shot.offset_x = v.x
		shot.diagonal = false
		friendly_shots.append(shot)
		slot += 1
	if rank >= 2:
		var angle: float = deg_to_rad(stage.diagonal_angle_deg)
		var directions: Array[Vector2] = [Vector2(-sin(angle), -cos(angle)), Vector2(sin(angle), -cos(angle))]
		var offsets: Array[float] = [-stage.diagonal_offset, stage.diagonal_offset]
		for i in 2:
			var shot := FriendlyShot.new()
			shot.position = ship + Vector2(offsets[i], 0.0)
			shot.velocity = directions[i] * stage.friendly_shot_speed
			shot.damage = stage.diagonal_damage
			shot.group = -1 - i
			shot.volley = volley
			shot.slot = slot
			shot.offset_x = offsets[i]
			shot.diagonal = true
			friendly_shots.append(shot)
			slot += 1
	events.append({"type": &"volley_fired", "volley": volley, "rank": rank, "count": slot})


# ---- step 4 ----------------------------------------------------------------

func _move_shots() -> void:
	for shot in friendly_shots:
		shot.position += shot.velocity / TICKS_PER_SECOND
	for shot in enemy_shots:
		shot.position += shot.velocity / TICKS_PER_SECOND
	for cell in cells:
		cell.position.y += stage.cell_fall_speed / TICKS_PER_SECOND


func _move_enemies() -> void:
	for enemy in enemies:
		if enemy.destroyed:
			continue
		enemy.move_ticks += 1
		var m: float = float(enemy.move_ticks)
		match enemy.motion:
			&"drop":
				enemy.position = Vector2(enemy.move_start.x, m * stage.scout_drop_speed / TICKS_PER_SECOND)
			&"cross_left":
				enemy.position = Vector2(
					stage.cross_x_min + m * stage.scout_cross_speed / TICKS_PER_SECOND,
					m * stage.scout_descend_speed / TICKS_PER_SECOND)
			&"cross_right":
				enemy.position = Vector2(
					stage.cross_x_max - m * stage.scout_cross_speed / TICKS_PER_SECOND,
					m * stage.scout_descend_speed / TICKS_PER_SECOND)
			&"hover":
				if enemy.hover_ticks > 0:
					var fraction: float = minf(m / float(enemy.hover_ticks), 1.0)
					enemy.position = Vector2(enemy.move_start.x, enemy.hover_target.y * fraction)
				else:
					enemy.position = enemy.hover_target
			&"skiff_cross":
				enemy.position = Vector2(
					enemy.move_start.x + m * stage.skiff_cross_speed / TICKS_PER_SECOND,
					enemy.move_start.y)
			&"skiff_down":
				enemy.position = Vector2(
					enemy.move_start.x,
					enemy.move_start.y + m * stage.skiff_down_speed / TICKS_PER_SECOND)
			_:
				pass


func _advance_attack_timers() -> void:
	for enemy in enemies:
		if enemy.destroyed:
			continue
		if enemy.kind == &"sentry" and enemy.flashing and ticks >= enemy.flash_start_tick + stage.sentry_flash_ticks:
			enemy.flashing = false
			var shot := EnemyShot.new()
			shot.position = enemy.position
			shot.velocity = enemy.lock_direction * stage.sentry_shot_speed
			shot.radius = stage.enemy_shot_radius
			shot.kind = &"sentry"
			enemy_shots.append(shot)
			events.append({"type": &"sentry_fired", "enemy_id": enemy.id, "at": enemy.position})
	for stripe in stripes:
		if ticks == stripe.start_tick + stage.stripe_warning_ticks:
			events.append({
				"type": &"stripe_strike", "lane": stripe.lane, "center_x": stripe.center_x,
				"top": stripe.top, "source": stripe.source, "owner_id": stripe.owner_id, "harmful": stripe.harmful,
			})


# ---- steps 5 and 6 ---------------------------------------------------------

func _enemy_hittable(enemy: Enemy) -> bool:
	if enemy.destroyed:
		return false
	return (enemy.position.x > 0.0 and enemy.position.x < ARENA.x
		and enemy.position.y > 0.0 and enemy.position.y < ARENA.y)


func _resolve_friendly_hits() -> void:
	if friendly_shots.is_empty():
		return
	var candidates: Array[Dictionary] = []
	for enemy in enemies:
		if _enemy_hittable(enemy):
			candidates.append({"target": &"enemy", "enemy": enemy, "id": enemy.id, "pos": enemy.position, "size": enemy.size})
	# Boss targets are filled in by the boss phase (step 5).
	_collect_boss_targets(candidates)
	if candidates.is_empty():
		return
	var hits: Array[Dictionary] = []
	var remaining: Array[FriendlyShot] = []
	for shot in friendly_shots:
		var best: Dictionary = {}
		for candidate in candidates:
			var half: Vector2 = Vector2(candidate.size) / 2.0
			var pos: Vector2 = candidate.pos
			if absf(shot.position.x - pos.x) <= half.x and absf(shot.position.y - pos.y) <= half.y:
				if best.is_empty() or pos.y > best.pos.y:
					best = candidate
		if best.is_empty():
			remaining.append(shot)
		else:
			hits.append({"shot": shot, "candidate": best})
	if hits.is_empty():
		return
	var totals: Dictionary = {}
	for hit: Dictionary in hits:
		var shot: FriendlyShot = hit.shot
		var candidate: Dictionary = hit.candidate
		events.append({
			"type": &"shot_hit", "target": candidate.target, "target_id": candidate.id,
			"enemy_id": candidate.id if candidate.target == &"enemy" else 0,
			"volley": shot.volley, "slot": shot.slot, "group": shot.group,
			"damage": shot.damage, "at": shot.position, "offset_x": shot.offset_x, "diagonal": shot.diagonal,
		})
		var key: int = candidate.id
		if not totals.has(key):
			totals[key] = {"candidate": candidate, "damage": 0}
		totals[key].damage += shot.damage
	friendly_shots = remaining
	for key: int in totals:
		var entry: Dictionary = totals[key]
		var candidate: Dictionary = entry.candidate
		if candidate.target == &"enemy":
			var enemy: Enemy = candidate.enemy
			enemy.health = maxi(enemy.health - int(entry.damage), 0)
			if enemy.health == 0:
				enemy.destroyed = true
		else:
			_damage_boss_target(candidate.target, int(entry.damage))


func _collect_boss_targets(candidates: Array[Dictionary]) -> void:
	if phase == Phase.CLAMPS:
		for i in 2:
			if clamp_health[i] > 0:
				candidates.append({
					"target": &"clamp_left" if i == 0 else &"clamp_right",
					"id": -1 - i, "pos": stage.clamp_positions[i], "size": stage.clamp_size,
				})
	elif phase == Phase.DRIVE and drive_step == DriveStep.OPEN and drive_health > 0:
		candidates.append({
			"target": &"drive", "id": -3, "pos": stage.drive_position, "size": stage.drive_size,
		})


func _damage_boss_target(target: StringName, damage: int) -> void:
	match target:
		&"clamp_left":
			clamp_health[0] = maxi(clamp_health[0] - damage, 0)
		&"clamp_right":
			clamp_health[1] = maxi(clamp_health[1] - damage, 0)
		&"drive":
			drive_health = maxi(drive_health - damage, 0)
		_:
			pass


func _finish_target_phase_changes() -> void:
	if phase == Phase.CLAMPS and (clamp_health[0] <= 0 or clamp_health[1] <= 0):
		# Both clamps at zero on one tick: the left counts as broken.
		_begin_tilt(0 if clamp_health[0] <= 0 else 1)


func _begin_tilt(clamp_index: int) -> void:
	phase = Phase.TILT
	broken_clamp = clamp_index
	tilt_end_tick = ticks + stage.tilt_ticks
	stripes.clear()
	friendly_shots.clear()
	enemy_shots.clear()
	events.append({
		"type": &"clamp_broken", "clamp": clamp_index,
		"at": stage.clamp_positions[clamp_index], "tick": ticks,
	})


func _stripe_is_striking(stripe: LaneStripe) -> bool:
	var age: int = ticks - stripe.start_tick
	return age >= stage.stripe_warning_ticks and age < stage.stripe_warning_ticks + stage.stripe_strike_ticks


func _ship_in_stripe(stripe: LaneStripe) -> bool:
	return absf(ship.x - stripe.center_x) <= stage.lane_width / 2.0 and ship.y >= stripe.top and ship.y <= ARENA.y


func _resolve_ship_hits() -> void:
	var hit_cause: StringName = &""
	var hit_at: Vector2 = ship
	var hit_stripe: LaneStripe
	var kept: Array[EnemyShot] = []
	for shot in enemy_shots:
		var overlaps: bool = not shot.passing and shot.position.distance_to(ship) < stage.hit_radius + shot.radius
		if overlaps and immune_ticks > 0:
			shot.passing = true
			kept.append(shot)
		elif overlaps:
			if hit_cause == &"":
				hit_cause = shot.kind
				hit_at = shot.position
		else:
			kept.append(shot)
	enemy_shots = kept
	if immune_ticks == 0 and hit_cause == &"":
		for stripe in stripes:
			if stripe.harmful and _stripe_is_striking(stripe) and _ship_in_stripe(stripe):
				hit_cause = &"stripe"
				hit_stripe = stripe
				break
	if immune_ticks > 0:
		immune_ticks -= 1
	elif hit_cause != &"":
		hull -= 1
		immune_ticks = IMMUNITY_TICKS
		var hit := {"type": &"hull_hit", "hull": hull, "cause": hit_cause, "at": hit_at}
		# R17: the battery or clamp may also break this tick. Keep the lane
		# that hit the ship for the loss frame while still cancelling the attack.
		if hull == 0 and hit_stripe != null:
			hit["lethal_stripe"] = hit_stripe
		events.append(hit)


# ---- steps 7, 8, 9 ---------------------------------------------------------

func _resolve_destroyed_enemies() -> void:
	if enemies.is_empty():
		return
	var kept: Array[Enemy] = []
	for enemy in enemies:
		if not enemy.destroyed:
			kept.append(enemy)
			continue
		if enemy.kind == &"skiff":
			var cell := Cell.new()
			cell.born_tick = ticks
			cell.position = Vector2(
				clampf(enemy.position.x, stage.flight_area.position.x, stage.flight_area.end.x),
				enemy.position.y)
			cells.append(cell)
			events.append({"type": &"cell_dropped", "position": cell.position, "enemy_id": enemy.id})
		elif enemy.kind == &"battery":
			var remaining: Array[LaneStripe] = []
			for stripe in stripes:
				if not (stripe.source == &"battery" and stripe.owner_id == enemy.id):
					remaining.append(stripe)
			stripes = remaining
		elif enemy.kind == &"sentry":
			enemy.flashing = false
		events.append({
			"type": &"enemy_destroyed", "kind": enemy.kind, "enemy_id": enemy.id,
			"at": enemy.position, "drops_cell": enemy.kind == &"skiff",
		})
	enemies = kept


func _resolve_cells() -> void:
	if cells.is_empty():
		return
	var kept: Array[Cell] = []
	for cell in cells:
		var ready: bool = ticks - cell.born_tick >= stage.cell_collect_delay
		if ready and cell.position.distance_to(ship) <= stage.cell_collect_radius:
			rank = mini(rank + 1, 3)
			events.append({"type": &"cell_collected", "rank": rank, "position": cell.position})
		else:
			kept.append(cell)
	cells = kept


func _decide_outcome() -> void:
	# A destroyed drive wins even on the tick the last hull point goes.
	if phase == Phase.DRIVE and drive_health <= 0:
		outcome = Outcome.WON
		friendly_shots.clear()
		enemy_shots.clear()
		stripes.clear()
		events.append({"type": &"drive_broken", "tick": ticks, "at": stage.drive_position})
	elif hull <= 0:
		hull = 0
		outcome = Outcome.LOST
		events.append({"type": &"lost", "tick": ticks})


# ---- step 10 ---------------------------------------------------------------

func _remove_departed() -> void:
	var kept_enemies: Array[Enemy] = []
	for enemy in enemies:
		if not _enemy_left(enemy):
			kept_enemies.append(enemy)
	enemies = kept_enemies

	var kept_stripes: Array[LaneStripe] = []
	for stripe in stripes:
		if ticks - stripe.start_tick < stage.stripe_warning_ticks + stage.stripe_strike_ticks:
			kept_stripes.append(stripe)
	stripes = kept_stripes

	if not friendly_shots.is_empty():
		var kept_friendly: Array[FriendlyShot] = []
		for shot in friendly_shots:
			if shot.position.y >= 0.0 and shot.position.y < ARENA.y and shot.position.x >= 0.0 and shot.position.x < ARENA.x:
				kept_friendly.append(shot)
		friendly_shots = kept_friendly

	if not enemy_shots.is_empty():
		var kept_enemy: Array[EnemyShot] = []
		for shot in enemy_shots:
			var r: float = shot.radius
			var p: Vector2 = shot.position
			if p.x >= -r and p.x < ARENA.x + r and p.y >= -r and p.y < ARENA.y + r:
				kept_enemy.append(shot)
		enemy_shots = kept_enemy

	if not cells.is_empty():
		var kept_cells: Array[Cell] = []
		for cell in cells:
			if cell.position.y < ARENA.y:
				kept_cells.append(cell)
		cells = kept_cells


func _enemy_left(enemy: Enemy) -> bool:
	match enemy.motion:
		&"hover":
			return enemy.leave_tick >= 0 and ticks >= enemy.leave_tick
		&"skiff_cross":
			return enemy.position.x >= ARENA.x + stage.skiff_size.x / 2.0
		&"skiff_down":
			return enemy.position.y >= ARENA.y + stage.skiff_size.y / 2.0
		&"drop":
			return enemy.position.y >= ARENA.y
		&"cross_left", &"cross_right":
			return enemy.position.y >= ARENA.y or enemy.position.x <= 0.0 or enemy.position.x >= ARENA.x
		_:
			return false
