class_name Encounter
extends RefCounted
## All rules and run state. Never touches nodes, input, sound or wall-clock time.
## Every tick resolves in the order set by docs/trd.md T7.

enum Outcome { RUNNING, WON, LOST }
## BOSS is the whole fight after Chapter 1. Their boss object keeps its own steps.
enum Phase { APPROACH, CALM, CLAMPS, TILT, DRIVE, BOSS }
enum DriveStep { NONE, WARNING, WALL, PARTING, OPEN }

const ARENA := Vector2(360, 640)
const TICKS_PER_SECOND := 60
const IMMUNITY_TICKS := 60
const MAX_LAUNCH_ANGLE := deg_to_rad(8.0)


class Enemy:
	var id: int = 0
	var kind: StringName = &"scout"
	var variant: StringName = &""
	var motion: StringName = &"drop"
	var position: Vector2 = Vector2.ZERO
	var prev_position: Vector2 = Vector2.ZERO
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
	var lock_directions: PackedVector2Array = PackedVector2Array()
	var lock_target: Vector2 = Vector2.ZERO
	var warnings: PackedInt32Array = PackedInt32Array()
	var next_warning: int = 0
	var rail_xs: PackedFloat32Array = PackedFloat32Array()
	var rail_lock_until: int = -1
	var pause_start_m: int = -1
	var in_body_contact: bool = false
	## Locked base aim in radians relative to straight down, positive to the right.
	## Valid for towers while charging/firing (and recorded on sentry lock).
	var aim_angle: float = 0.0
	var charging: bool = false
	var charge_start_tick: int = 0
	var charge_total: int = 0
	## True while this sweep runs from the center out to the arena's side.
	var sweep_reversed: bool = false
	## Rounds a tower still has to fire, and the tick its next one is due.
	var burst_left: int = 0
	var burst_tick: int = 0
	## Asteroid or wreck drift in units per second.
	var drift: Vector2 = Vector2.ZERO
	## The wreck a Winch holds, or the gun a Warden covers. -1 when neither.
	var hold_id: int = -1
	## Left and right end of a relay gate's arc.
	var span: Vector2 = Vector2.ZERO
	## A Magpie with a cell on board.
	var carrying: bool = false
	## A practice prop that stops shots but never hurts.
	var harmless: bool = false


class Projectile:
	var position: Vector2 = Vector2.ZERO
	var prev_position: Vector2 = Vector2.ZERO
	var velocity: Vector2 = Vector2.ZERO


class FriendlyShot extends Projectile:
	var damage: int = 0
	var volley: int = 0
	var slot: int = 0
	var group: int = 0
	var offset_x: float = 0.0
	var diagonal: bool = false
	## Light targets this round can still pass through, and the ones it already hit.
	var pierce_left: int = 0
	var struck := PackedInt32Array()


class EnemyShot extends Projectile:
	var radius: float = 5.0
	var passing: bool = false
	var kind: StringName = &"sentry"
	## The gun can be gone by the time its round reaches the fighter.
	var emitter_variant: StringName = &""
	var damage: int = LaunchRail.STANDARD_DAMAGE


class Cell:
	var position: Vector2 = Vector2.ZERO
	var born_tick: int = 0


class LaneStripe:
	var center_x: float = 180.0
	var top: float = 0.0
	var width: float = 40.0
	var start_tick: int = 0
	var source: StringName = &"battery"
	var emitter_variant: StringName = &""
	var owner_id: int = -1
	var harmful: bool = true
	var immune_marked: bool = false
	## Set when a beam keeps its own time instead of the stage's stripe timing.
	var warning_ticks: int = -1
	var strike_ticks: int = -1
	## Where a moving beam stood a tick ago.
	var prev_center_x: float = 180.0


var rules: ChapterRules
var last_damage_source: StringName = &""
var stage: LaunchRail
var fighter: Fighter
var gun_mode: int = 0
var ticks: int = 0
var outcome: Outcome = Outcome.RUNNING
var phase: Phase = Phase.APPROACH
var ship: Vector2
var prev_ship: Vector2
var hull: int = 0
var max_hull: int = 0
var immune_ticks: int = 0
var rank: int = 1
var forward_parity: int = 0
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

## Chapter boss. Null in Chapter 1 and before the boss arrives.
var boss: BossFight = null
## What an Echo repeats: the last aimed volley, with the gun that fired it.
var last_volley: Dictionary = {}

var _spawn_queue: Array[Dictionary] = []


func _init(launch_rail: LaunchRail = null, chosen_fighter: Fighter = null, chosen_mode: int = 0) -> void:
	stage = launch_rail if launch_rail != null else LaunchRail.new()
	rules = stage.make_rules()
	fighter = chosen_fighter if chosen_fighter != null else load("res://fighters/rail_sweeper.tres") as Fighter
	gun_mode = clampi(chosen_mode, 0, 1)
	max_hull = maxi(fighter.max_hull, 1)
	hull = max_hull
	ship = stage.start
	prev_ship = ship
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


## Top speed in units a tick. It only limits a fast swipe (T25).
func speed_limit() -> float:
	return stage.top_speed * fighter.speed_percent / 100.0 / TICKS_PER_SECOND


## Advances one tick in TRD T7 order. Drag is in arena units for this tick.
func step(drag: Vector2, firing := true) -> void:
	if outcome != Outcome.RUNNING:
		return
	events.clear()

	# 1. Advance the clock, change phase if due and spawn what is due.
	ticks += 1
	_emit_sector_event()
	_advance_phase_and_spawns()
	_schedule_attacks()
	if rules != null:
		rules.plan(self)

	# 2. Record the start point, move the fighter by the drag and clamp it to the flight
	# area. Movement past the craft's top speed is dropped, never saved for later.
	prev_ship = ship
	if rules != null and drag != Vector2.ZERO:
		drag = rules.ship_delta(self, drag)
	var move := drag.limit_length(speed_limit())
	ship = Vector2(
		clampf(ship.x + move.x, stage.flight_area.position.x, stage.flight_area.end.x),
		clampf(ship.y + move.y, stage.flight_area.position.y, stage.flight_area.end.y))

	# 3. Fire if due. Forward fire uses the mode's interval and burst. Diagonals keep the
	# shared 12-tick cycle from rank 2, independent of the forward cadence.
	var burst_index := fighter.burst_round(gun_mode, ticks - 1)
	var forward_due: bool = burst_index >= 0
	var diagonal_due: bool = rank >= 2 and stage.fire_interval > 0 \
		and (ticks - 1) % stage.fire_interval == 0
	if firing and (forward_due or diagonal_due):
		_fire_volley(burst_index, diagonal_due)

	# 4. Record start points, move everything and advance attack timers.
	_move_shots()
	_move_enemies()
	_advance_attack_timers()
	if boss != null:
		boss.move(self)
	if rules != null:
		rules.move(self)
	_resolve_cover()

	# 5 and 6. Resolve friendly hits first, then sweep the hull past surviving threats.
	_resolve_friendly_hits()
	_resolve_ship_hits()
	_finish_target_phase_changes()

	# 7. Resolve drops, cancelled attacks and asteroid fragments.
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
		if stage.boss == &"deadbolt":
			_enter_clamps()
		else:
			_enter_boss()
	if phase == Phase.TILT and ticks >= tilt_end_tick:
		_enter_drive()
	if boss != null:
		boss.plan(self)
	elif phase == Phase.CALM:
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
	enemy.variant = entry.get("variant", &"")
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
		&"skiff":
			enemy.size = stage.skiff_size
			enemy.health = stage.skiff_health
		&"turret":
			if enemy.variant == &"siege_tower":
				enemy.size = stage.siege_size
				enemy.health = stage.siege_health
			else:
				enemy.size = stage.rail_turret_size
				enemy.health = stage.rail_turret_health
			enemy.warnings = entry.get("warnings", PackedInt32Array())
		&"asteroid":
			if enemy.variant == &"large":
				enemy.size = stage.large_asteroid_size
				enemy.health = stage.large_asteroid_health
			else:
				enemy.variant = &"small"
				enemy.size = stage.small_asteroid_size
				enemy.health = stage.small_asteroid_health
		&"wreck":
			if enemy.variant == &"":
				enemy.variant = &"slab"
			enemy.size = stage.wreck_sizes[enemy.variant]
			enemy.health = 1
		&"winch":
			enemy.size = stage.winch_size
			enemy.health = stage.winch_health
			enemy.warnings = entry.get("warnings", PackedInt32Array())
		&"magpie":
			enemy.size = stage.magpie_size
			enemy.health = stage.magpie_health
		&"echo":
			enemy.size = stage.echo_size
			enemy.health = stage.echo_health
			enemy.flashes = entry.get("flashes", PackedInt32Array())
		&"warden":
			enemy.size = stage.warden_size
			enemy.health = stage.warden_health
		&"gate":
			enemy.size = stage.gate_mast_size
			enemy.health = 1
			enemy.warnings = entry.get("warnings", PackedInt32Array())
			enemy.span = entry.get("span", Vector2(0.0, ARENA.x))
		_:
			enemy.size = Vector2(28, 28)
			enemy.health = 1
	match enemy.variant:
		&"bulwark":
			enemy.size = stage.bulwark_size
			enemy.health = stage.bulwark_health
		&"twin_sentry":
			enemy.health = stage.twin_sentry_health
		&"carriage_battery":
			var rail_xs: PackedFloat32Array = entry.get("rail_xs", PackedFloat32Array())
			enemy.rail_xs = rail_xs
		_:
			pass
	if rules != null:
		rules.configure_enemy(self, enemy, entry)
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
			if enemy.variant == &"escort":
				var speed: float = stage.skiff_down_speed / TICKS_PER_SECOND
				if speed > 0.0 and stage.escort_pause_y > y:
					enemy.pause_start_m = int(ceil((stage.escort_pause_y - y) / speed))
		&"rail_anchor":
			enemy.move_start = Vector2(x, y)
			enemy.position = enemy.move_start
		&"drift":
			enemy.drift = Vector2(float(entry.get("vx", 0.0)), float(entry.get("vy", 0.0)))
			enemy.move_start = Vector2(x, y)
			enemy.position = enemy.move_start
		&"wreck":
			enemy.drift = Vector2(float(entry.get("vx", 0.0)), float(entry.get("vy", 0.0)))
			enemy.move_start = Vector2(x, -enemy.size.y / 2.0)
			enemy.position = enemy.move_start
		&"magpie":
			enemy.move_start = Vector2(x, 0.0)
			enemy.hover_target = Vector2(x, y)
			enemy.position = enemy.move_start
		_:
			enemy.move_start = Vector2(x, y)
			enemy.position = enemy.move_start
	enemy.prev_position = enemy.position
	enemies.append(enemy)
	events.append({
		"type": &"enemy_entered", "enemy_id": enemy.id, "kind": enemy.kind, "variant": enemy.variant,
		"move": enemy.motion, "tick": ticks, "x": enemy.position.x, "y": enemy.position.y,
	})


## Route sector (T20). Debug boss routes start directly in Clamp Head.
func sector_index() -> int:
	var count: int = stage.sector_ticks.size()
	if count == 0:
		return 0
	if stage.calm_tick <= 0:
		return count - 1
	var index: int = 0
	for i in range(1, count):
		if ticks >= stage.sector_ticks[i]:
			index = i
	return mini(index, count - 1)


func _emit_sector_event() -> void:
	if stage.calm_tick <= 0:
		return
	for i in range(1, stage.sector_ticks.size()):
		if ticks == stage.sector_ticks[i]:
			var sector_name: String = stage.sector_names[i] if i < stage.sector_names.size() else ""
			events.append({"type": &"sector_entered", "sector": i, "name": sector_name, "tick": ticks})


func _enter_calm() -> void:
	phase = Phase.CALM
	if rules != null:
		rules.clear(self)
	enemies.clear()
	friendly_shots.clear()
	enemy_shots.clear()
	cells.clear()
	stripes.clear()
	events.append({"type": &"calm_started", "tick": ticks})
	_bring_boss()


## Chapter bosses arrive with the calm, so they can show their signal first.
func _bring_boss() -> void:
	if boss != null:
		return
	boss = stage.make_boss()


func _enter_boss() -> void:
	phase = Phase.BOSS
	if rules != null:
		rules.clear(self)
	stripes.clear()
	enemies.clear()
	enemy_shots.clear()
	_bring_boss()
	boss.begin(self)
	events.append({"type": &"boss_started", "boss": stage.boss, "tick": ticks})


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
	_start_stripe(&"clamp", clamp_index, clamp_muzzle(clamp_index), stage.clamp_beam_width, true)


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
## whole opening is safe for the ship's center.
func _spawn_drive_wall() -> void:
	var exclusion: float = stage.drive_gap_width / 2.0 + stage.hit_radius + stage.enemy_shot_radius
	var x: float = stage.wall_first_x
	while x <= stage.wall_last_x:
		if absf(x - drive_gap_center) >= exclusion:
			var shot := EnemyShot.new()
			shot.position = Vector2(x, stage.drive_wall_start_y)
			shot.prev_position = shot.position
			shot.velocity = Vector2(0.0, stage.drive_wall_speed)
			shot.radius = stage.enemy_shot_radius
			shot.kind = &"wall"
			enemy_shots.append(shot)
		x += stage.wall_shot_spacing


func _schedule_calm_previews() -> void:
	for i in stage.calm_preview_offsets.size():
		if ticks == stage.calm_tick + int(stage.calm_preview_offsets[i]):
			var clamp_index: int = mini(i, stage.clamp_positions.size() - 1)
			_start_stripe(&"preview", clamp_index, clamp_muzzle(clamp_index), stage.clamp_beam_width, false)


func sentry_muzzle(enemy: Enemy, barrel: int) -> Vector2:
	var twin := enemy.variant == &"twin_sentry"
	return enemy.position + (stage.twin_muzzle_offsets[barrel] if twin else stage.sentry_muzzle_offset)


## Single source of origin for an enemy's attack muzzles. Empty for enemies
## that never fire (scouts, skiffs, asteroids). Battery muzzles come from the
## seat of the housing; tower muzzles rotate their barrel offsets by -aim_angle
## and round to pixels, then add the tower's current moving position.
func enemy_muzzles(enemy: Enemy) -> PackedVector2Array:
	var out := PackedVector2Array()
	match enemy.kind:
		&"sentry":
			for i in (stage.twin_muzzle_offsets.size() if enemy.variant == &"twin_sentry" else 1):
				out.append(sentry_muzzle(enemy, i))
		&"battery":
			out.append(enemy.position + Vector2(0.0, enemy.size.y / 2.0))
		&"turret":
			var offsets: PackedVector2Array = stage.siege_barrel_offsets \
				if enemy.variant == &"siege_tower" else stage.rail_turret_barrel_offsets
			for offset: Vector2 in offsets:
				out.append(enemy.position + offset.rotated(-enemy.aim_angle).round())
		&"echo":
			out.append(enemy.position + Vector2(0.0, enemy.size.y / 2.0 + 2.0))
		&"winch":
			# The spool. It fires nothing, but its lamp is the warning.
			out.append(enemy.position + Vector2(0.0, 6.0))
		_:
			pass
	return out


## Barrels of a tower that are lit and still have to fire, next one first.
## A sweep runs from the arena's side toward its center, or back out when the
## difficulty alternates its turrets.
func unfired_barrels(enemy: Enemy) -> PackedInt32Array:
	var out := PackedInt32Array()
	var count: int = enemy.lock_directions.size()
	var left: int = count if enemy.charging else enemy.burst_left
	var from_right: bool = (enemy.position.x > ARENA.x / 2.0) != enemy.sweep_reversed
	for index in range(count - left, count):
		out.append(count - 1 - index if from_right else index)
	return out


## Single source of origin for a Deadbolt clamp beam or local preview.
func clamp_muzzle(index: int) -> Vector2:
	var at: Vector2 = stage.clamp_positions[clampi(index, 0, stage.clamp_positions.size() - 1)]
	return at + Vector2(0.0, stage.clamp_size.y / 2.0)


## Aim from the same bearings for acquisition and fire. A queued spread
## pivots around the hull, while a pinch tracks each socket separately.
func _sentry_bearing(enemy: Enemy, muzzle: Vector2, barrel: int) -> Vector2:
	var delta := ship - muzzle
	if enemy.variant != &"twin_sentry":
		return delta.normalized() if delta.length_squared() > 0.0001 else Vector2.DOWN
	var spread := enemy.next_flash % 2 == 1
	if spread:
		delta = ship - enemy.position
	var limit := deg_to_rad(stage.twin_aim_limit_deg)
	var angle := clampf(atan2(delta.x, delta.y), -limit, limit) if delta.length_squared() > 0.0001 else 0.0
	if spread:
		angle += deg_to_rad(stage.twin_spread_deg) * (-1.0 if barrel == 0 else 1.0)
	return Vector2(sin(angle), cos(angle))


## Read-only pose for the renderer. Hold the exact lock through the kick,
## then ease toward the next volley without changing the fired round.
func sentry_pose(enemy: Enemy, muzzle: Vector2, barrel: int) -> Vector2:
	var age := ticks - enemy.flash_start_tick - stage.sentry_flash_ticks
	if barrel < enemy.lock_directions.size() and (enemy.flashing or age < 20):
		var locked := enemy.lock_directions[barrel]
		if enemy.flashing or age <= 6:
			return locked
		return locked.slerp(_sentry_bearing(enemy, muzzle, barrel), smoothstep(6.0, 20.0, age))
	return _sentry_bearing(enemy, muzzle, barrel)


func _turret_directions(enemy: Enemy) -> PackedVector2Array:
	if enemy.variant == &"siege_tower":
		return PackedVector2Array([Vector2(sin(enemy.aim_angle), cos(enemy.aim_angle))])
	var out := PackedVector2Array()
	var spread: float = deg_to_rad(stage.rail_turret_spread_deg)
	for k in [-1.0, 0.0, 1.0]:
		var a: float = enemy.aim_angle + spread * k
		out.append(Vector2(sin(a), cos(a)))
	return out


func _turret_charge_ticks(enemy: Enemy) -> int:
	return stage.siege_charge_ticks if enemy.variant == &"siege_tower" else stage.rail_turret_charge_ticks


## Angles are measured from straight down, positive to the right.
func _turret_bearing(enemy: Enemy) -> float:
	var delta := ship - enemy.position
	if delta.length_squared() <= 0.0001:
		return 0.0
	var limit := stage.siege_aim_limit_deg if enemy.variant == &"siege_tower" else stage.rail_turret_aim_limit_deg
	var increment := maxf(stage.turret_aim_snap_deg, 0.01)
	var angle := snappedf(rad_to_deg(atan2(delta.x, delta.y)), increment)
	return deg_to_rad(clampf(angle, -limit, limit))


## Schedules sentry flashes, battery warnings and tower charges on this tick.
func _schedule_attacks() -> void:
	for enemy in enemies:
		if enemy.destroyed:
			continue
		match enemy.kind:
			&"winch":
				_plan_winch(enemy)
				continue
			&"echo":
				_plan_echo(enemy)
				continue
			&"warden":
				_plan_warden(enemy)
				continue
			&"gate":
				_plan_gate(enemy)
				continue
		if enemy.kind == &"sentry":
			if not enemy.flashing and enemy.next_flash < enemy.flashes.size() and ticks >= enemy.flashes[enemy.next_flash]:
				enemy.flashing = true
				enemy.flash_start_tick = ticks
				enemy.lock_target = ship
				var muzzles: PackedVector2Array = enemy_muzzles(enemy)
				var twin: bool = enemy.variant == &"twin_sentry"
				enemy.lock_directions = PackedVector2Array()
				for i in muzzles.size():
					enemy.lock_directions.append(_sentry_bearing(enemy, muzzles[i], i))
				if twin:
					var delta_pos := ship - enemy.position
					var limit := deg_to_rad(stage.twin_aim_limit_deg)
					enemy.aim_angle = clampf(atan2(delta_pos.x, delta_pos.y), -limit, limit)
					enemy.lock_direction = Vector2(sin(enemy.aim_angle), cos(enemy.aim_angle))
				else:
					enemy.lock_direction = enemy.lock_directions[0]
					enemy.aim_angle = atan2(enemy.lock_direction.x, enemy.lock_direction.y)
				enemy.next_flash += 1
				events.append({
					"type": &"sentry_flash", "enemy_id": enemy.id,
					"at": muzzles[0] if not muzzles.is_empty() else enemy.position,
					"muzzles": muzzles, "target": enemy.lock_target,
					"fires_tick": ticks + stage.sentry_flash_ticks,
					"variant": enemy.variant, "twin": twin,
					"directions": enemy.lock_directions.duplicate(),
				})
		elif enemy.kind == &"battery":
			if enemy.next_warning < enemy.warnings.size() and ticks >= enemy.warnings[enemy.next_warning]:
				_start_battery_warning(enemy)
		elif enemy.kind == &"turret":
			# The head stays locked until the last round of a sweep is out.
			if enemy.charging or enemy.burst_left > 0 or enemy.next_warning >= enemy.warnings.size():
				continue
			var until_charge: int = enemy.warnings[enemy.next_warning] - ticks
			if until_charge > 0:
				# Turn the head one sprite at a time before locking. Once the
				# lamps come on, the player can move without being tracked.
				if until_charge <= 36 and until_charge % 2 == 0:
					enemy.aim_angle = move_toward(enemy.aim_angle, _turret_bearing(enemy),
						deg_to_rad(stage.turret_aim_snap_deg))
				continue
			enemy.aim_angle = _turret_bearing(enemy)
			enemy.lock_direction = Vector2(sin(enemy.aim_angle), cos(enemy.aim_angle))
			enemy.lock_directions = _turret_directions(enemy)
			enemy.sweep_reversed = stage.rail_turret_alternates and enemy.next_warning % 2 == 1
			enemy.lock_target = ship
			enemy.charging = true
			enemy.charge_start_tick = ticks
			enemy.charge_total = _turret_charge_ticks(enemy)
			enemy.next_warning += 1


## A Winch lights its spool for the nearest wreck that is still above the fighter.
## With nothing to hold it stays dark, so a lit spool always means a pull.
func _plan_winch(enemy: Enemy) -> void:
	if enemy.charging or enemy.burst_left > 0 or enemy.next_warning >= enemy.warnings.size() \
			or ticks < enemy.warnings[enemy.next_warning]:
		return
	enemy.next_warning += 1
	var best: Enemy = null
	for wreck in enemies:
		if wreck.kind != &"wreck" or wreck.position.y < 30.0 or wreck.position.y > 400.0:
			continue
		if absf(wreck.position.x - enemy.position.x) < 24.0:
			continue
		if best == null or wreck.position.distance_squared_to(enemy.position) < best.position.distance_squared_to(enemy.position):
			best = wreck
	if best == null:
		return
	enemy.hold_id = best.id
	enemy.charging = true
	enemy.charge_start_tick = ticks
	enemy.charge_total = stage.winch_charge_ticks
	events.append({
		"type": &"winch_charge", "enemy_id": enemy.id, "target_id": best.id,
		"at": enemy_muzzles(enemy)[0], "muzzles": enemy_muzzles(enemy), "fires_tick": ticks + enemy.charge_total,
		"charge_ticks": enemy.charge_total + stage.winch_pull_ticks,
	})


func enemy_by_id(id: int) -> Enemy:
	for enemy in enemies:
		if enemy.id == id and not enemy.destroyed:
			return enemy
	return null


## Drags the wreck toward the Winch. It lets go early rather than close a row.
func _pull_wreck(enemy: Enemy) -> void:
	enemy.burst_left -= 1
	var wreck := enemy_by_id(enemy.hold_id)
	if wreck == null:
		enemy.burst_left = 0
	else:
		var half := wreck.size.x / 2.0
		var goal := clampf(enemy.position.x, half, ARENA.x - half)
		var x := move_toward(wreck.position.x, goal, stage.winch_pull_speed / TICKS_PER_SECOND)
		if x == wreck.position.x or not _row_stays_open(wreck, x):
			enemy.burst_left = 0
		else:
			wreck.position.x = x
	if enemy.burst_left == 0:
		enemy.hold_id = -1


func _row_stays_open(wreck: Enemy, x: float) -> bool:
	for other in enemies:
		if other == wreck or other.kind != &"wreck" or absf(other.position.y - wreck.position.y) > 90.0:
			continue
		var gap := absf(other.position.x - x) - (other.size.x + wreck.size.x) / 2.0
		if gap < stage.wreck_gap and absf(other.position.x - x) < absf(other.position.x - wreck.position.x):
			return false
	return true


## An Echo aims at the spot the last gun aimed for. A destroyed gun can't be echoed.
func _plan_echo(enemy: Enemy) -> void:
	if enemy.flashing or enemy.next_flash >= enemy.flashes.size() or ticks < enemy.flashes[enemy.next_flash]:
		return
	enemy.next_flash += 1
	if last_volley.is_empty() or enemy_by_id(last_volley.source_id) == null:
		events.append({"type": &"echo_silent", "enemy_id": enemy.id, "at": enemy.position})
		return
	var muzzle := enemy_muzzles(enemy)[0]
	enemy.lock_target = last_volley.target
	var aim: Vector2 = enemy.lock_target - muzzle
	enemy.aim_angle = atan2(aim.x, maxf(aim.y, 1.0))
	enemy.lock_direction = Vector2(sin(enemy.aim_angle), cos(enemy.aim_angle))
	enemy.lock_directions = PackedVector2Array()
	var count: int = last_volley.count
	for i in count:
		var angle: float = enemy.aim_angle + deg_to_rad(stage.echo_fan_deg) * (i - (count - 1) / 2.0)
		enemy.lock_directions.append(Vector2(sin(angle), cos(angle)))
	enemy.flashing = true
	enemy.flash_start_tick = ticks
	events.append({
		"type": &"echo_flash", "enemy_id": enemy.id, "source_id": last_volley.source_id, "at": muzzle,
		"muzzles": PackedVector2Array([muzzle]), "target": enemy.lock_target,
		"fires_tick": ticks + stage.echo_flash_ticks, "directions": enemy.lock_directions.duplicate(),
	})


func _note_volley(enemy: Enemy, target: Vector2, count: int) -> void:
	last_volley = {"source_id": enemy.id, "target": target, "count": count}


## A Warden covers the nearest gun and moves on when that gun is gone.
func _plan_warden(enemy: Enemy) -> void:
	if enemy.hold_id >= 0 and enemy_by_id(enemy.hold_id) != null:
		return
	enemy.hold_id = -1
	var best: Enemy = null
	for gun in enemies:
		if gun.destroyed or not is_armed(gun) or is_shielded(gun) or not _enemy_hittable(gun):
			continue
		if best == null or gun.position.distance_squared_to(enemy.position) < best.position.distance_squared_to(enemy.position):
			best = gun
	if best != null and _enemy_hittable(enemy):
		enemy.hold_id = best.id
		events.append({"type": &"warden_linked", "enemy_id": enemy.id, "target_id": best.id, "at": best.position})


func is_shielded(enemy: Enemy) -> bool:
	for warden in enemies:
		if warden.kind == &"warden" and warden.hold_id == enemy.id and not warden.destroyed:
			return true
	return false


## The Winch and the Echo count toward the two armed enemies of T16.
static func is_armed(enemy: Enemy) -> bool:
	return enemy.kind in [&"sentry", &"battery", &"turret", &"echo", &"winch"]


## Wrecks and gate masts. Nothing destroys them.
static func is_solid(enemy: Enemy) -> bool:
	return enemy.kind == &"wreck" or enemy.kind == &"gate"


func _plan_gate(enemy: Enemy) -> void:
	if enemy.next_warning < enemy.warnings.size() and ticks >= enemy.warnings[enemy.next_warning]:
		enemy.next_warning += 1
		enemy.charging = true
		enemy.charge_start_tick = ticks
		enemy.charge_total = stage.gate_warning_ticks
		events.append({
			"type": &"gate_warning", "enemy_id": enemy.id, "at": gate_masts(enemy)[0],
			"muzzles": gate_masts(enemy), "live_tick": ticks + stage.gate_warning_ticks,
			"charge_ticks": stage.gate_warning_ticks + stage.gate_live_ticks,
		})


## Both ends of a gate's arc.
func gate_masts(enemy: Enemy) -> PackedVector2Array:
	return PackedVector2Array([Vector2(enemy.span.x, enemy.position.y), Vector2(enemy.span.y, enemy.position.y)])


func gate_is_live(enemy: Enemy) -> bool:
	var age := ticks - enemy.charge_start_tick - stage.gate_warning_ticks
	return enemy.charging and age >= 0 and age < stage.gate_live_ticks


func _start_battery_warning(enemy: Enemy) -> void:
	var muzzles: PackedVector2Array = enemy_muzzles(enemy)
	var muzzle: Vector2 = muzzles[0] if not muzzles.is_empty() else enemy.position
	if enemy.variant == &"carriage_battery":
		# Freeze the carriage on its warning tick through the whole strike.
		enemy.rail_lock_until = ticks + stage.stripe_warning_ticks + stage.stripe_strike_ticks
	enemy.next_warning += 1
	_start_stripe(&"battery", enemy.id, muzzle, stage.battery_beam_width, true, enemy.variant)


## Locked aim directions of a flashing sentry. Empty when it is not flashing.
## A twin-arc sentry holds both directions until it fires (T21).
func sentry_aim_directions(enemy: Enemy) -> PackedVector2Array:
	if enemy.kind == &"sentry" and enemy.flashing:
		return enemy.lock_directions
	return PackedVector2Array()


func _start_stripe(source: StringName, owner_id: int, muzzle: Vector2, width: float, harmful: bool,
		emitter_variant: StringName = &"") -> void:
	var stripe := LaneStripe.new()
	stripe.center_x = muzzle.x
	stripe.top = muzzle.y
	stripe.width = width
	stripe.prev_center_x = muzzle.x
	stripe.start_tick = ticks
	stripe.source = source
	stripe.emitter_variant = emitter_variant
	stripe.owner_id = owner_id
	stripe.harmful = harmful
	stripes.append(stripe)
	events.append({
		"type": &"stripe_warning", "center_x": stripe.center_x, "top": stripe.top,
		"width": stripe.width, "source": source, "owner_id": owner_id, "harmful": harmful,
		"strike_tick": ticks + stage.stripe_warning_ticks,
	})


## Shared with the hangar. ZERO means the target is outside the firing cone.
static func assisted_direction(dx: float, distance: float, half_width: float, reach: float) -> Vector2:
	if reach <= 0.0 or distance <= 0.0 or absf(dx) > reach:
		return Vector2.ZERO
	if absf(dx) > distance * tan(MAX_LAUNCH_ANGLE) + half_width:
		return Vector2.ZERO
	return Vector2.UP.rotated(clampf(atan2(dx, distance), -MAX_LAUNCH_ANGLE, MAX_LAUNCH_ANGLE))


## Choose one direction for the whole volley. Once released a round never
## tracks a target and must physically reach the normal hit box.
func _forward_velocity() -> Vector2:
	var speed := stage.friendly_shot_speed
	var width := fighter.aim_width(gun_mode)
	if width <= 0.0 or speed <= 0.0 or phase != Phase.APPROACH:
		return Vector2.UP * speed
	var closest := INF
	var direction := Vector2.UP
	for enemy in enemies:
		var distance := ship.y - enemy.position.y
		if distance <= 0.0 or not _targetable(enemy):
			continue
		var dx := enemy.position.x - ship.x
		# Lead a straight crossing. Weavers can still evade by changing course.
		match enemy.motion:
			&"cross_left", &"cross_right":
				var side := 1.0 if enemy.motion == &"cross_left" else -1.0
				var flight := distance / (speed + stage.scout_descend_speed)
				dx += side * stage.scout_cross_speed * flight
				distance = flight * speed
			&"skiff_cross":
				dx += stage.skiff_cross_speed * distance / speed
		if distance >= closest:
			continue
		var aim := assisted_direction(dx, distance, enemy.size.x * 0.5, width)
		if aim != Vector2.ZERO:
			closest = distance
			direction = aim
	return direction * speed


func _fire_volley(burst_index: int, diagonal_due: bool) -> void:
	var forward_due := burst_index >= 0
	var volley: int = next_volley
	next_volley += 1
	var slot: int = 0
	var forward_offsets := PackedFloat32Array()
	var diagonal_offsets := PackedFloat32Array()
	if forward_due:
		var velocity := _forward_velocity()
		var angles := fighter.forward_angles(rank, gun_mode)
		for v: Vector3 in fighter.forward_shots(rank, gun_mode, forward_parity):
			var shot := FriendlyShot.new()
			shot.position = ship + Vector2(v.x, 0.0)
			shot.velocity = velocity if angles.is_empty() else velocity.rotated(deg_to_rad(angles[slot]))
			shot.pierce_left = fighter.pierce_count(gun_mode)
			shot.damage = int(roundf(v.y))
			shot.group = int(roundf(v.z))
			shot.volley = volley
			shot.slot = slot
			shot.offset_x = v.x
			shot.diagonal = false
			friendly_shots.append(shot)
			forward_offsets.append(v.x)
			slot += 1
		if fighter.alternates_forward(gun_mode):
			forward_parity = 1 - forward_parity
	if diagonal_due:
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
			diagonal_offsets.append(offsets[i])
			slot += 1
	var all_offsets := PackedFloat32Array()
	all_offsets.append_array(forward_offsets)
	all_offsets.append_array(diagonal_offsets)
	events.append({
		"type": &"volley_fired", "volley": volley, "rank": rank, "count": slot,
		"mode": gun_mode, "style": fighter.mode_id(gun_mode),
		"forward": forward_due, "diagonal": diagonal_due, "burst_index": maxi(burst_index, 0),
		"forward_offsets": forward_offsets, "diagonal_offsets": diagonal_offsets,
		"offsets": all_offsets,
	})


# ---- step 4 ----------------------------------------------------------------

func _move_shots() -> void:
	for shot in friendly_shots:
		shot.prev_position = shot.position
		if rules != null:
			rules.move_shot(self, shot, true)
		shot.position += shot.velocity / TICKS_PER_SECOND
	for shot in enemy_shots:
		shot.prev_position = shot.position
		if rules != null:
			rules.move_shot(self, shot, false)
		shot.position += shot.velocity / TICKS_PER_SECOND
	for cell in cells:
		cell.position.y += stage.cell_fall_speed / TICKS_PER_SECOND


## One mirrored flight path, sampled at 60 Hz. The two turns meet with
## zero lateral speed. The nose drops through the second turn under thrust.
static func flank_at(start_x: float, age: float) -> Vector2:
	var x := minf(start_x, ARENA.x - start_x)
	var inside := x + 16.0
	x = lerpf(x, 38.0, smoothstep(0.0, 60.0, age))
	x = lerpf(x, inside, smoothstep(60.0, 142.0, age))
	x = lerpf(x, -32.0, smoothstep(142.0, 214.0, age))
	var burn := clampf(age - 70.0, 0.0, 80.0)
	var y := 2.0 * age + burn * burn / 60.0 + maxf(age - 150.0, 0.0) * (8.0 / 3.0)
	return Vector2(x if start_x < ARENA.x * 0.5 else ARENA.x - x, y)


func _move_enemies() -> void:
	for enemy in enemies:
		if enemy.destroyed:
			continue
		enemy.prev_position = enemy.position
		enemy.move_ticks += 1
		var m: float = float(enemy.move_ticks)
		match enemy.motion:
			&"flank":
				enemy.position = flank_at(enemy.move_start.x, m)
			&"drop":
				if enemy.variant == &"weaver":
					var sway: float = 0.0
					if stage.weaver_period_ticks > 0:
						sway = stage.weaver_amplitude * sin(TAU * m / float(stage.weaver_period_ticks))
					enemy.position = Vector2(enemy.move_start.x + sway, m * stage.scout_drop_speed / TICKS_PER_SECOND)
				elif enemy.variant == &"bulwark":
					enemy.position = Vector2(enemy.move_start.x, m * stage.bulwark_speed / TICKS_PER_SECOND)
				else:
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
				var y_pos: float = enemy.hover_target.y
				if enemy.hover_ticks > 0 and m <= float(enemy.hover_ticks):
					var fraction: float = m / float(enemy.hover_ticks)
					if enemy.kind == &"sentry":
						# Ease into the descent and brake to zero at the hover tick.
						fraction = smoothstep(0.0, 1.0, fraction)
					y_pos = enemy.hover_target.y * fraction
				var x_pos: float = enemy.move_start.x
				if enemy.variant == &"carriage_battery" and not enemy.rail_xs.is_empty():
					x_pos = enemy.position.x
					if enemy.rail_lock_until < 0 or ticks >= enemy.rail_lock_until:
						var target_index: int = mini(enemy.next_warning, enemy.rail_xs.size() - 1)
						var target_x: float = enemy.rail_xs[target_index]
						if stage.carriage_speed > 0.0:
							x_pos = move_toward(x_pos, target_x, stage.carriage_speed / TICKS_PER_SECOND)
						else:
							x_pos = target_x
				enemy.position = Vector2(x_pos, y_pos)
			&"skiff_cross":
				enemy.position = Vector2(
					enemy.move_start.x + m * stage.skiff_cross_speed / TICKS_PER_SECOND,
					enemy.move_start.y)
			&"skiff_down":
				var speed: float = stage.skiff_down_speed / TICKS_PER_SECOND
				var y_pos: float = enemy.move_start.y + m * speed
				if enemy.variant == &"escort" and enemy.pause_start_m >= 0:
					var hold_m: int = enemy.pause_start_m
					if enemy.move_ticks <= hold_m:
						y_pos = enemy.move_start.y + m * speed
					elif enemy.move_ticks <= hold_m + stage.escort_pause_ticks:
						y_pos = enemy.move_start.y + float(hold_m) * speed
					else:
						y_pos = enemy.move_start.y + float(hold_m) * speed \
							+ float(enemy.move_ticks - hold_m - stage.escort_pause_ticks) * speed
				enemy.position = Vector2(enemy.move_start.x, y_pos)
			&"rail_anchor":
				enemy.position = Vector2(
					enemy.move_start.x,
					enemy.move_start.y + m * stage.rail_speed / TICKS_PER_SECOND)
			&"drift":
				enemy.position = enemy.move_start + enemy.drift * (m / TICKS_PER_SECOND)
			&"wreck":
				# Step by step, because a Winch can drag it off its course.
				enemy.position += enemy.drift / TICKS_PER_SECOND
				enemy.position.x = clampf(enemy.position.x, enemy.size.x / 2.0, ARENA.x - enemy.size.x / 2.0)
			&"gate":
				enemy.position = enemy.move_start + Vector2(0.0, m * stage.gate_speed / TICKS_PER_SECOND)
			&"magpie":
				_move_magpie(enemy)
			_:
				pass


## Waits for a loose cell, chases it, then climbs away with it.
func _move_magpie(enemy: Enemy) -> void:
	if enemy.carrying or (enemy.leave_tick >= 0 and ticks >= enemy.leave_tick):
		enemy.position.y -= stage.magpie_climb_speed / TICKS_PER_SECOND
		return
	var goal := enemy.hover_target
	var speed := stage.magpie_speed * 0.5
	for cell in cells:
		if cell.position.y < stage.magpie_floor_y:
			goal = cell.position + Vector2(0.0, stage.cell_fall_speed / TICKS_PER_SECOND)
			speed = stage.magpie_speed
			break
	enemy.position = enemy.position.move_toward(goal, speed / TICKS_PER_SECOND)


func _advance_attack_timers() -> void:
	for enemy in enemies:
		if enemy.destroyed:
			continue
		if enemy.kind == &"sentry" and enemy.flashing and ticks >= enemy.flash_start_tick + stage.sentry_flash_ticks:
			enemy.flashing = false
			var muzzles: PackedVector2Array = enemy_muzzles(enemy)
			var dirs: PackedVector2Array = enemy.lock_directions
			if dirs.is_empty():
				dirs = PackedVector2Array([enemy.lock_direction])
			_note_volley(enemy, enemy.lock_target, dirs.size())
			for i in dirs.size():
				var muzzle: Vector2 = muzzles[mini(i, muzzles.size() - 1)] if not muzzles.is_empty() else enemy.position
				var shot := EnemyShot.new()
				shot.position = muzzle
				shot.prev_position = muzzle
				shot.velocity = dirs[i] * stage.sentry_shot_speed
				shot.radius = stage.enemy_shot_radius
				shot.kind = &"sentry"
				shot.emitter_variant = enemy.variant
				enemy_shots.append(shot)
			events.append({
				"type": &"sentry_fired", "enemy_id": enemy.id,
				"at": muzzles[0] if not muzzles.is_empty() else enemy.position,
				"muzzles": muzzles, "variant": enemy.variant,
				"directions": dirs.duplicate(), "count": dirs.size(),
			})
		elif enemy.kind == &"echo" and enemy.flashing and ticks >= enemy.flash_start_tick + stage.echo_flash_ticks:
			enemy.flashing = false
			var muzzle := enemy_muzzles(enemy)[0]
			for direction in enemy.lock_directions:
				var shot := EnemyShot.new()
				shot.position = muzzle
				shot.prev_position = muzzle
				shot.velocity = direction * stage.sentry_shot_speed
				shot.radius = stage.enemy_shot_radius
				shot.kind = &"echo"
				enemy_shots.append(shot)
			events.append({
				"type": &"echo_fired", "enemy_id": enemy.id, "at": muzzle, "muzzles": PackedVector2Array([muzzle]),
				"directions": enemy.lock_directions.duplicate(), "count": enemy.lock_directions.size(),
			})
		elif enemy.kind == &"winch":
			if enemy.charging and ticks >= enemy.charge_start_tick + enemy.charge_total:
				enemy.charging = false
				enemy.burst_left = stage.winch_pull_ticks
				events.append({"type": &"winch_pull", "enemy_id": enemy.id, "target_id": enemy.hold_id, "at": enemy.position})
			if enemy.burst_left > 0:
				_pull_wreck(enemy)
		elif enemy.kind == &"gate" and enemy.charging:
			var age := ticks - enemy.charge_start_tick - stage.gate_warning_ticks
			if age == 0:
				events.append({"type": &"gate_live", "enemy_id": enemy.id, "at": gate_masts(enemy)[0]})
			elif age >= stage.gate_live_ticks:
				enemy.charging = false
		elif enemy.kind == &"turret":
			if enemy.charging and ticks == enemy.charge_start_tick:
				var charge_muzzles: PackedVector2Array = enemy_muzzles(enemy)
				events.append({
					"type": &"turret_charge", "enemy_id": enemy.id,
					"kind": enemy.kind, "variant": enemy.variant,
					"at": charge_muzzles[0] if not charge_muzzles.is_empty() else enemy.position,
					"muzzles": charge_muzzles, "directions": enemy.lock_directions.duplicate(),
					"fires_tick": ticks + enemy.charge_total, "charge_ticks": enemy.charge_total,
				})
			if enemy.charging and ticks >= enemy.charge_start_tick + enemy.charge_total:
				enemy.charging = false
				enemy.burst_left = enemy.lock_directions.size()
				enemy.burst_tick = ticks
			if enemy.burst_left > 0 and ticks >= enemy.burst_tick:
				_release_tower_round(enemy)
	for stripe in stripes:
		if ticks == stripe.start_tick + stripe_warning(stripe):
			events.append({
				"type": &"stripe_strike", "center_x": stripe.center_x, "top": stripe.top,
				"width": stripe.width, "source": stripe.source, "owner_id": stripe.owner_id,
				"harmful": stripe.harmful,
			})


## Fires the next lit barrel from where its muzzle is now, along the locked aim.
func _release_tower_round(enemy: Enemy) -> void:
	var siege: bool = enemy.variant == &"siege_tower"
	var barrel: int = unfired_barrels(enemy)[0]
	var direction: Vector2 = enemy.lock_directions[barrel]
	var shot := EnemyShot.new()
	shot.position = enemy_muzzles(enemy)[barrel]
	shot.prev_position = shot.position
	shot.velocity = direction * (stage.siege_shot_speed if siege else stage.rail_turret_shot_speed)
	shot.radius = stage.heavy_shell_radius if siege else stage.enemy_shot_radius
	shot.kind = &"heavy_shell" if siege else &"turret"
	shot.damage = stage.heavy_shell_damage if siege else LaunchRail.STANDARD_DAMAGE
	enemy_shots.append(shot)
	if enemy.burst_left == enemy.lock_directions.size():
		_note_volley(enemy, enemy.lock_target, enemy.burst_left)
	events.append({
		"type": &"turret_fired", "enemy_id": enemy.id,
		"kind": enemy.kind, "variant": enemy.variant, "at": shot.position,
		"muzzles": PackedVector2Array([shot.position]), "directions": PackedVector2Array([direction]),
		"count": 1, "damage": shot.damage,
		"index": enemy.lock_directions.size() - enemy.burst_left, "barrel": barrel,
	})
	enemy.burst_left -= 1
	enemy.burst_tick = ticks + stage.rail_turret_burst_gap_ticks


# ---- steps 5 and 6 ---------------------------------------------------------

func _targetable(enemy: Enemy) -> bool:
	return _enemy_hittable(enemy) and not is_solid(enemy) and (rules == null or rules.can_hit_enemy(self, enemy))


func _enemy_hittable(enemy: Enemy) -> bool:
	if enemy.destroyed:
		return false
	return (enemy.position.x > 0.0 and enemy.position.x < ARENA.x
		and enemy.position.y > 0.0 and enemy.position.y < ARENA.y)


## Plated hulls stop a piercing round. Deadbolt's parts always do.
func _is_armored(enemy: Enemy) -> bool:
	return enemy.kind == &"turret" or enemy.variant == &"bulwark"


## Shots stop at the first wreck, block or gate mast on their path this tick. This
## runs before any hit, so cover works on the tick it starts to matter.
func _resolve_cover() -> void:
	var covers: Array[Enemy] = []
	for enemy in enemies:
		if is_solid(enemy) and not enemy.destroyed:
			covers.append(enemy)
	if covers.is_empty():
		return
	var open_friendly: Array[FriendlyShot] = []
	for shot in friendly_shots:
		var cover := _cover_on_path(covers, shot.prev_position, shot.position)
		if cover == null:
			open_friendly.append(shot)
			continue
		if boss != null:
			boss.push_block(cover, shot.damage)
		events.append({"type": &"shot_blocked", "friendly": true, "target_id": cover.id,
			"at": Vector2(shot.position.x, minf(shot.position.y, cover.position.y + cover.size.y / 2.0))})
	friendly_shots = open_friendly
	var open_enemy: Array[EnemyShot] = []
	for shot in enemy_shots:
		var cover := _cover_on_path(covers, shot.prev_position, shot.position)
		if cover == null:
			open_enemy.append(shot)
		else:
			events.append({"type": &"shot_blocked", "friendly": false, "target_id": cover.id, "at": shot.position})
	enemy_shots = open_enemy


func _cover_on_path(covers: Array[Enemy], from: Vector2, to: Vector2) -> Enemy:
	var best: Enemy = null
	for cover in covers:
		var half := cover.size / 2.0
		if _segment_intersects_rect(from, to, cover.position - half, cover.position + half) \
				and (best == null or cover.position.distance_squared_to(from) < best.position.distance_squared_to(from)):
			best = cover
	return best


## Compute each box and its motion once. Resolve ties in target order, then
## apply hits in shot order so a volley still lands against one snapshot.
func _check_target(hits: Dictionary[FriendlyShot, Dictionary], pos: Vector2, size: Vector2,
		motion: Vector2, id: int, target: StringName, body: Enemy = null) -> void:
	var half := size * 0.5
	var low := pos - half
	var high := pos + half
	for shot in friendly_shots:
		var end := shot.position
		if absf(end.y - pos.y) > half.y or absf(end.x - pos.x) > half.x:
			if rules == null or not _segment_intersects_rect(shot.prev_position + motion, end, low, high):
				continue
		if shot.struck.has(id) or (hits.has(shot) and hits[shot].pos.y >= pos.y):
			continue
		hits[shot] = {"target": target, "id": id, "pos": pos, "enemy": body}


func _resolve_friendly_hits() -> void:
	if friendly_shots.is_empty():
		return
	var hits: Dictionary[FriendlyShot, Dictionary] = {}
	for enemy in enemies:
		if _targetable(enemy):
			_check_target(hits, enemy.position, enemy.size, enemy.position - enemy.prev_position, enemy.id, &"enemy", enemy)
	if phase in [Phase.CLAMPS, Phase.DRIVE, Phase.BOSS]:
		var parts: Array[Dictionary] = []
		_collect_boss_targets(parts)
		for part in parts:
			var pos: Vector2 = part.pos
			_check_target(hits, pos, part.size, pos - Vector2(part.get("prev_pos", pos)), part.id, part.target)
	if hits.is_empty():
		return
	var remaining: Array[FriendlyShot] = []
	var totals: Dictionary = {}
	for shot in friendly_shots:
		if not hits.has(shot):
			remaining.append(shot)
			continue
		var candidate := hits[shot]
		if shot.pierce_left > 0 and candidate.target == &"enemy" and not _is_armored(candidate.enemy):
			shot.pierce_left -= 1
			shot.struck.append(candidate.id)
			remaining.append(shot)
		if candidate.target == &"enemy" and is_shielded(candidate.enemy):
			events.append({"type": &"shield_block", "target_id": candidate.id, "at": shot.position})
			continue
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
	elif phase == Phase.BOSS:
		candidates.append_array(boss.targets(self))


func _damage_boss_target(target: StringName, damage: int) -> void:
	match target:
		&"clamp_left":
			clamp_health[0] = maxi(clamp_health[0] - damage, 0)
		&"clamp_right":
			clamp_health[1] = maxi(clamp_health[1] - damage, 0)
		&"drive":
			drive_health = maxi(drive_health - damage, 0)
		_:
			if boss != null:
				boss.hurt(target, damage, self)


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
	return age >= stripe_warning(stripe) and age < stripe_life(stripe)


func stripe_warning(stripe: LaneStripe) -> int:
	return stripe.warning_ticks if stripe.warning_ticks >= 0 else stage.stripe_warning_ticks


## Ticks from a beam's first lamp to its last light.
func stripe_life(stripe: LaneStripe) -> int:
	return stripe_warning(stripe) + (stripe.strike_ticks if stripe.strike_ticks >= 0 else stage.stripe_strike_ticks)


## The lit parts of a beam. A wreck under the muzzle cuts the light that would pass
## through it. Drawing and collision both read this, so a shadow is what it looks like.
func stripe_rects(stripe: LaneStripe) -> Array[Rect2]:
	var left := stripe.center_x - stripe.width * 0.5
	var right := stripe.center_x + stripe.width * 0.5
	var edges: Array[float] = [left, right]
	var covers: Array[Rect2] = []
	for enemy in enemies:
		if not is_solid(enemy):
			continue
		var body := Rect2(enemy.position - enemy.size / 2.0, enemy.size)
		if body.end.x <= left or body.position.x >= right or body.end.y <= stripe.top:
			continue
		covers.append(body)
		for x: float in [body.position.x, body.end.x]:
			if x > left and x < right:
				edges.append(x)
	var out: Array[Rect2] = []
	edges.sort()
	for i in edges.size() - 1:
		var middle := (edges[i] + edges[i + 1]) / 2.0
		var bottom := ARENA.y
		for body in covers:
			if middle > body.position.x and middle < body.end.x:
				bottom = minf(bottom, maxf(body.position.y, stripe.top))
		if edges[i + 1] > edges[i] and bottom > stripe.top:
			out.append(Rect2(edges[i], stripe.top, edges[i + 1] - edges[i], bottom - stripe.top))
	return out


## Sweeping the core against a beam extended by the nose offset is equivalent
## to sweeping the full capsule. Test the path, including the beam's corners.
func _ship_swept_in_stripe(stripe: LaneStripe) -> bool:
	# A moving beam meets the ship halfway.
	var from := prev_ship + Vector2(stripe.center_x - stripe.prev_center_x, 0.0)
	for lit in stripe_rects(stripe):
		if _segment_rect_dist_sq(from, ship, lit.position, lit.end + Vector2(0.0, stage.nose_offset)) \
				< stage.hit_radius * stage.hit_radius:
			return true
	return false


## The live arc of a gate against the ship's whole path this tick.
func _ship_swept_in_gate(enemy: Enemy) -> bool:
	var start := Vector2(enemy.span.x, -stage.gate_arc_half)
	var end := Vector2(enemy.span.y, stage.gate_arc_half + stage.nose_offset)
	return _segment_rect_dist_sq(prev_ship - Vector2(0.0, enemy.prev_position.y), ship - Vector2(0.0, enemy.position.y),
		start, end) < stage.hit_radius * stage.hit_radius


## Relative shot path against the ship's fixed hull capsule.
func _shot_hits_ship(shot: EnemyShot) -> bool:
	var a: Vector2 = shot.prev_position - prev_ship
	var b: Vector2 = shot.position - ship
	var reach: float = stage.hit_radius + shot.radius
	if not _near_rect(a, b, Vector2(0, -stage.nose_offset), Vector2.ZERO, reach):
		return false
	return _segment_segment_dist_sq(a, b, Vector2.ZERO, Vector2(0.0, -stage.nose_offset)) < reach * reach


## Use one relative path for the sweep and the end-of-tick contact latch.
## Bodies far from the capsule need neither of the exact distance tests.
func _body_touches(enemy: Enemy) -> bool:
	var a := enemy.prev_position - prev_ship
	var b := enemy.position - ship
	var half := enemy.size * 0.5
	var low := Vector2(-half.x, -stage.nose_offset - half.y)
	var radius := stage.hit_radius
	if not _near_rect(a, b, low, half, radius):
		enemy.in_body_contact = false
		return false
	var already_touching := enemy.in_body_contact
	enemy.in_body_contact = _point_rect_dist_sq(b, low, half) < radius * radius
	return not already_touching and (enemy.in_body_contact or _segment_rect_dist_sq(a, b, low, half) < radius * radius)


func _body_contact_point(enemy: Enemy) -> Vector2:
	var half: Vector2 = enemy.size * 0.5
	var axis_y: float = clampf(enemy.position.y, ship.y - stage.nose_offset, ship.y)
	return Vector2(
		clampf(ship.x, enemy.position.x - half.x, enemy.position.x + half.x),
		clampf(axis_y, enemy.position.y - half.y, enemy.position.y + half.y))


func _resolve_ship_hits() -> void:
	var hit_cause: StringName = &""
	var hit_at: Vector2 = ship
	var hit_stripe: LaneStripe = null
	var hit_enemy: Enemy = null
	var hit_shot: EnemyShot = null
	var hit_damage: int = 0
	var was_immune: bool = immune_ticks > 0

	var kept: Array[EnemyShot] = []
	for shot in enemy_shots:
		if shot.passing:
			kept.append(shot)
			continue
		if not _shot_hits_ship(shot):
			kept.append(shot)
		elif was_immune:
			shot.passing = true
			kept.append(shot)
			events.append({"type": &"immune_block", "cause": shot.kind, "at": shot.position})
		else:
			var shot_damage: int = clampi(shot.damage, 1, 2)
			if shot_damage > hit_damage:
				hit_damage = shot_damage
				hit_cause = shot.kind
				hit_at = shot.position
				hit_shot = shot
				hit_enemy = null
				hit_stripe = null
	enemy_shots = kept

	for enemy in enemies:
		if not _enemy_hittable(enemy) or enemy.harmless or (rules != null and not rules.can_contact(self, enemy)):
			enemy.in_body_contact = false
			continue
		if _body_touches(enemy):
			var point: Vector2 = _body_contact_point(enemy)
			if was_immune:
				events.append({"type": &"immune_block", "cause": &"body", "at": point})
			elif hit_damage < LaunchRail.STANDARD_DAMAGE:
				hit_damage = LaunchRail.STANDARD_DAMAGE
				hit_cause = &"body"
				hit_at = point
				hit_enemy = enemy
				hit_shot = null
				hit_stripe = null

	var overlapping_stripes: Array[LaneStripe] = []
	for stripe in stripes:
		if not stripe.harmful or not _stripe_is_striking(stripe):
			continue
		if not _ship_swept_in_stripe(stripe):
			continue
		overlapping_stripes.append(stripe)
		var half := stripe.width * 0.5
		var contact := Vector2(clampf(ship.x, stripe.center_x - half, stripe.center_x + half),
			maxf(ship.y, stripe.top))
		if was_immune:
			if not stripe.immune_marked:
				stripe.immune_marked = true
				events.append({"type": &"immune_block", "cause": &"stripe", "at": contact})
		elif hit_damage < LaunchRail.STANDARD_DAMAGE:
			# A beam ties at damage 1 with shots and bodies; earlier hazards win.
			hit_damage = LaunchRail.STANDARD_DAMAGE
			hit_cause = &"stripe"
			hit_at = contact
			hit_stripe = stripe
			hit_shot = null
			hit_enemy = null
	for enemy in enemies:
		if enemy.kind != &"gate" or not gate_is_live(enemy) or not _ship_swept_in_gate(enemy):
			continue
		var contact := Vector2(clampf(ship.x, enemy.span.x, enemy.span.y),
			clampf(enemy.position.y, ship.y - stage.nose_offset, ship.y))
		if was_immune:
			if ticks % 12 == 0:
				events.append({"type": &"immune_block", "cause": &"gate", "at": contact})
		elif hit_damage < LaunchRail.STANDARD_DAMAGE:
			hit_damage = LaunchRail.STANDARD_DAMAGE
			hit_cause = &"gate"
			hit_at = contact
			hit_shot = null
			hit_enemy = null
			hit_stripe = null
	if rules != null and not was_immune and hit_damage == 0:
		hit_cause = rules.hazard_hit(self)
		if hit_cause != &"":
			hit_damage = LaunchRail.STANDARD_DAMAGE
	# Do not suggest a block the tick after this same strike dealt damage.
	if not was_immune and hit_damage > 0:
		for stripe in overlapping_stripes:
			stripe.immune_marked = true

	if was_immune:
		immune_ticks -= 1
	elif hit_damage > 0:
		last_damage_source = hit_cause
		if hit_enemy != null:
			last_damage_source = hit_enemy.variant if hit_enemy.variant != &"" else hit_enemy.kind
		elif hit_shot != null and hit_shot.emitter_variant != &"":
			last_damage_source = hit_shot.emitter_variant
		elif hit_stripe != null:
			last_damage_source = hit_stripe.emitter_variant if hit_stripe.emitter_variant != &"" else hit_stripe.source
		hull = maxi(hull - clampi(hit_damage, 1, 2), 0)
		immune_ticks = stage.immunity_ticks
		var hit := {"type": &"hull_hit", "hull": hull, "cause": hit_cause, "at": hit_at, "damage": hit_damage}
		if hit_cause == &"body" and hit_enemy != null:
			hit["enemy_id"] = hit_enemy.id
		if hull == 0 and hit_stripe != null:
			hit["lethal_stripe"] = hit_stripe
		if hull == 0 and hit_shot != null:
			hit["lethal_shot"] = hit_shot
		events.append(hit)


# ---- relative swept distance helpers --------------------------------------

static func _orientation(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)


static func _on_segment(a: Vector2, b: Vector2, p: Vector2) -> bool:
	return p.x >= minf(a.x, b.x) - 0.000001 and p.x <= maxf(a.x, b.x) + 0.000001 \
		and p.y >= minf(a.y, b.y) - 0.000001 and p.y <= maxf(a.y, b.y) + 0.000001


static func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var o1: float = _orientation(a, b, c)
	var o2: float = _orientation(a, b, d)
	var o3: float = _orientation(c, d, a)
	var o4: float = _orientation(c, d, b)
	if ((o1 > 0.000001 and o2 < -0.000001) or (o1 < -0.000001 and o2 > 0.000001)) \
			and ((o3 > 0.000001 and o4 < -0.000001) or (o3 < -0.000001 and o4 > 0.000001)):
		return true
	if absf(o1) <= 0.000001 and _on_segment(a, b, c):
		return true
	if absf(o2) <= 0.000001 and _on_segment(a, b, d):
		return true
	if absf(o3) <= 0.000001 and _on_segment(c, d, a):
		return true
	return absf(o4) <= 0.000001 and _on_segment(c, d, b)


static func _point_segment_dist_sq(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var length_sq: float = ab.length_squared()
	if length_sq <= 0.000001:
		return p.distance_squared_to(a)
	var t: float = clampf((p - a).dot(ab) / length_sq, 0.0, 1.0)
	return p.distance_squared_to(a + ab * t)


static func _segment_segment_dist_sq(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if _segments_intersect(a, b, c, d):
		return 0.0
	var best: float = _point_segment_dist_sq(a, c, d)
	best = minf(best, _point_segment_dist_sq(b, c, d))
	best = minf(best, _point_segment_dist_sq(c, a, b))
	return minf(best, _point_segment_dist_sq(d, a, b))


static func _point_rect_dist_sq(p: Vector2, rmin: Vector2, rmax: Vector2) -> float:
	var dx: float = maxf(maxf(rmin.x - p.x, p.x - rmax.x), 0.0)
	var dy: float = maxf(maxf(rmin.y - p.y, p.y - rmax.y), 0.0)
	return dx * dx + dy * dy


## The segment's bounds must come within the radius on both axes. The
## narrow phase below still decides tangencies and rounded corner hits.
static func _near_rect(a: Vector2, b: Vector2, low: Vector2, high: Vector2, radius: float) -> bool:
	return maxf(a.y, b.y) >= low.y - radius and minf(a.y, b.y) <= high.y + radius \
		and maxf(a.x, b.x) >= low.x - radius and minf(a.x, b.x) <= high.x + radius


static func _segment_intersects_rect(a: Vector2, b: Vector2, low: Vector2, high: Vector2) -> bool:
	# Separating axes for a segment and a box: x, y and the segment normal.
	# Inclusive comparisons let a shot hit a corner or run exactly along an edge.
	if maxf(a.y, b.y) < low.y or minf(a.y, b.y) > high.y or maxf(a.x, b.x) < low.x or minf(a.x, b.x) > high.x:
		return false
	var nx := a.y - b.y
	var ny := b.x - a.x
	var center := nx * (low.x + high.x - 2.0 * a.x) + ny * (low.y + high.y - 2.0 * a.y)
	return absf(center) <= absf(nx) * (high.x - low.x) + absf(ny) * (high.y - low.y) + 0.000002


static func _segment_rect_dist_sq(a: Vector2, b: Vector2, rmin: Vector2, rmax: Vector2) -> float:
	if _segment_intersects_rect(a, b, rmin, rmax):
		return 0.0
	var best: float = _point_rect_dist_sq(a, rmin, rmax)
	best = minf(best, _point_rect_dist_sq(b, rmin, rmax))
	best = minf(best, _point_segment_dist_sq(Vector2(rmin.x, rmin.y), a, b))
	best = minf(best, _point_segment_dist_sq(Vector2(rmax.x, rmin.y), a, b))
	best = minf(best, _point_segment_dist_sq(Vector2(rmax.x, rmax.y), a, b))
	return minf(best, _point_segment_dist_sq(Vector2(rmin.x, rmax.y), a, b))


# ---- steps 7, 8, 9 ---------------------------------------------------------

func _resolve_destroyed_enemies() -> void:
	if enemies.is_empty():
		return
	var kept: Array[Enemy] = []
	for enemy in enemies:
		if not enemy.destroyed:
			kept.append(enemy)
			continue
		if enemy.kind == &"skiff" or (enemy.kind == &"magpie" and enemy.carrying):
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
		elif enemy.kind == &"sentry" or enemy.kind == &"echo":
			enemy.flashing = false
			enemy.lock_directions = PackedVector2Array()
		elif enemy.kind == &"turret":
			enemy.charging = false
			enemy.burst_left = 0
			enemy.lock_directions = PackedVector2Array()
		events.append({
			"type": &"enemy_destroyed", "kind": enemy.kind, "variant": enemy.variant,
			"enemy_id": enemy.id, "at": enemy.position, "drops_cell": enemy.kind == &"skiff" or enemy.carrying,
		})
		if enemy.kind == &"asteroid" and enemy.variant == &"large":
			var ids := PackedInt32Array()
			var positions := PackedVector2Array()
			var velocities := PackedVector2Array()
			for side: float in [-1.0, 1.0]:
				var frag := Enemy.new()
				frag.id = next_enemy_id
				next_enemy_id += 1
				frag.kind = &"asteroid"
				frag.variant = &"small"
				frag.motion = &"drift"
				frag.size = stage.small_asteroid_size
				frag.health = stage.small_asteroid_health
				frag.max_health = frag.health
				frag.entry_tick = ticks
				frag.move_ticks = 0
				var fx: float = clampf(enemy.position.x + side * stage.asteroid_split_dx,
					stage.asteroid_split_x_min, stage.asteroid_split_x_max)
				frag.position = Vector2(fx, enemy.position.y)
				frag.prev_position = frag.position
				frag.move_start = frag.position
				frag.drift = Vector2(
					enemy.drift.x + side * stage.asteroid_split_dvx,
					maxf(enemy.drift.y + stage.asteroid_split_dvy_add, stage.asteroid_split_min_vy))
				kept.append(frag)
				ids.append(frag.id)
				positions.append(frag.position)
				velocities.append(frag.drift)
			events.append({
				"type": &"asteroid_split", "enemy_id": enemy.id, "at": enemy.position,
				"spawned": ids, "positions": positions, "velocities": velocities,
				"kind": &"asteroid", "variant": &"small",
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
		elif ready and _magpie_takes(cell):
			pass
		else:
			kept.append(cell)
	cells = kept


func _magpie_takes(cell: Cell) -> bool:
	for enemy in enemies:
		if enemy.kind == &"magpie" and not enemy.carrying \
				and enemy.position.distance_to(cell.position) <= stage.magpie_grab_radius:
			enemy.carrying = true
			events.append({"type": &"cell_stolen", "enemy_id": enemy.id, "position": cell.position})
			return true
	return false


func _decide_outcome() -> void:
	# A destroyed drive wins even on the tick the last hull point goes.
	if phase == Phase.DRIVE and drive_health <= 0:
		outcome = Outcome.WON
		friendly_shots.clear()
		enemy_shots.clear()
		stripes.clear()
		events.append({"type": &"drive_broken", "tick": ticks, "at": stage.drive_position})
	elif phase == Phase.BOSS and boss.defeated:
		outcome = Outcome.WON
		if rules != null:
			rules.clear(self)
		friendly_shots.clear()
		enemy_shots.clear()
		stripes.clear()
		enemies.clear()
		events.append({"type": &"boss_broken", "boss": stage.boss, "tick": ticks, "at": boss.core_position(stage)})
	elif hull <= 0:
		hull = 0
		outcome = Outcome.LOST
		events.append({"type": &"lost", "tick": ticks})


# ---- step 10 ---------------------------------------------------------------

func _remove_departed() -> void:
	var lethal_body_id := -1
	if outcome == Outcome.LOST:
		for event in events:
			if event.get("type", &"") == &"hull_hit" and event.get("cause", &"") == &"body":
				lethal_body_id = int(event.get("enemy_id", -1))
	# Most ticks retire no entities. Walk backwards to preserve spawn order
	# without copying every live shot into new arrays sixty times a second.
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		if enemy.id != lethal_body_id and _enemy_left(enemy):
			enemies.remove_at(i)
	for i in range(stripes.size() - 1, -1, -1):
		var stripe := stripes[i]
		if ticks - stripe.start_tick >= stripe_life(stripe):
			stripes.remove_at(i)
	for i in range(friendly_shots.size() - 1, -1, -1):
		if not Rect2(Vector2.ZERO, ARENA).has_point(friendly_shots[i].position):
			friendly_shots.remove_at(i)
	for i in range(enemy_shots.size() - 1, -1, -1):
		var shot := enemy_shots[i]
		if not Rect2(Vector2.ZERO, ARENA).grow(shot.radius).has_point(shot.position):
			enemy_shots.remove_at(i)
	for i in range(cells.size() - 1, -1, -1):
		if cells[i].position.y >= ARENA.y:
			cells.remove_at(i)


func _enemy_left(enemy: Enemy) -> bool:
	match enemy.motion:
		&"hover", &"chapter":
			return enemy.leave_tick >= 0 and ticks >= enemy.leave_tick
		&"skiff_cross":
			return enemy.position.x >= ARENA.x + stage.skiff_size.x / 2.0
		&"skiff_down":
			return enemy.position.y >= ARENA.y + stage.skiff_size.y / 2.0
		&"drop":
			return enemy.position.y >= ARENA.y
		&"flank", &"cross_left", &"cross_right":
			return enemy.position.y >= ARENA.y or enemy.position.x <= 0.0 or enemy.position.x >= ARENA.x
		&"rail_anchor":
			return enemy.position.y >= ARENA.y
		&"wreck", &"gate":
			return enemy.position.y - enemy.size.y / 2.0 >= ARENA.y
		&"magpie":
			return enemy.move_ticks > 60 and enemy.position.y <= 0.0
		&"drift":
			return enemy.position.y >= ARENA.y or enemy.position.x <= 0.0 or enemy.position.x >= ARENA.x
		_:
			return false
