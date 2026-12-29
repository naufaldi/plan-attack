extends RefCounted
## Scripted pilot helpers for tests and captures. Lives in test/ so the export
## excludes it from the APK. Reads only Encounter's public, visible state:
## stripes, flashing/charging enemies, their exposed muzzles/directions, live
## shots, bodies and cells never hidden spawn schedules.

## Emitter-fitted half width plus hull radius plus a little air.
const SAFE_PAD := 2.5


## Forbidden x intervals for the fighter at ship_y from warnings, live shots
## and future enemy body paths.
static func forbidden_intervals(encounter: Encounter, ship_y: float, avoid_cells: bool = false,
		ignore_enemy_id: int = -1) -> Array:
	var intervals: Array = []
	var stage: LaunchRail = encounter.stage
	for stripe in encounter.stripes:
		if not stripe.harmful:
			continue
		var half: float = stripe.width / 2.0 + stage.hit_radius + SAFE_PAD
		intervals.append(Vector2(stripe.center_x - half, stripe.center_x + half))
	for enemy in encounter.enemies:
		if enemy.destroyed:
			continue
		if enemy.kind == &"sentry" and enemy.flashing:
			var dirs: PackedVector2Array = enemy.lock_directions
			if dirs.is_empty():
				dirs = PackedVector2Array([enemy.lock_direction])
			var muzzles: PackedVector2Array = encounter.enemy_muzzles(enemy)
			_add_warning_lines(muzzles, dirs, stage.hit_radius + stage.enemy_shot_radius + 6.0,
				ship_y, stage.nose_offset, intervals)
		elif enemy.kind == &"turret" and (enemy.charging or enemy.burst_left > 0):
			var all_muzzles: PackedVector2Array = encounter.enemy_muzzles(enemy)
			var muzzles := PackedVector2Array()
			var dirs := PackedVector2Array()
			for barrel in encounter.unfired_barrels(enemy):
				muzzles.append(all_muzzles[barrel])
				dirs.append(enemy.lock_directions[barrel])
			var shot_radius: float = stage.heavy_shell_radius \
				if enemy.variant == &"siege_tower" else stage.enemy_shot_radius
			_add_warning_lines(muzzles, dirs, stage.hit_radius + shot_radius + 6.0,
				ship_y, stage.nose_offset, intervals)
	for shot in encounter.enemy_shots:
		if shot.passing:
			continue
		if shot.velocity.y > 0.001 and shot.position.y <= ship_y:
			var reach: float = shot.radius + stage.hit_radius + 6.0
			var y_start: float = maxf(shot.position.y, ship_y - stage.nose_offset)
			var x_a: float = shot.position.x + shot.velocity.x / shot.velocity.y * (y_start - shot.position.y)
			var x_b: float = shot.position.x + shot.velocity.x / shot.velocity.y * (ship_y - shot.position.y)
			var lo: float = minf(x_a, x_b) - reach
			var hi: float = maxf(x_a, x_b) + reach
			intervals.append(Vector2(lo, hi))
	_body_intervals(encounter, ship_y, intervals, ignore_enemy_id)
	if avoid_cells:
		for cell in encounter.cells:
			if cell.position.y <= ship_y + 20.0:
				var cell_half: float = stage.cell_collect_radius + 4.0
				intervals.append(Vector2(cell.position.x - cell_half, cell.position.x + cell_half))
	return intervals


## Warning lines from each actual muzzle along its locked direction, covering
## the fighter's whole solid capsule (nose to core) at its current height.
static func _add_warning_lines(muzzles: PackedVector2Array, dirs: PackedVector2Array,
		reach: float, ship_y: float, nose_offset: float, intervals: Array) -> void:
	if muzzles.is_empty():
		return
	for i in dirs.size():
		var dir: Vector2 = dirs[i]
		if dir.y <= 0.001:
			continue
		var muzzle: Vector2 = muzzles[mini(i, muzzles.size() - 1)]
		if muzzle.y > ship_y:
			continue
		var y_start: float = maxf(muzzle.y, ship_y - nose_offset)
		var x_a: float = muzzle.x + dir.x / dir.y * (y_start - muzzle.y)
		var x_b: float = muzzle.x + dir.x / dir.y * (ship_y - muzzle.y)
		intervals.append(Vector2(minf(x_a, x_b) - reach, maxf(x_a, x_b) + reach))


## Every living enemy body is solid. For falling, scrolling tower and drifting
## enemies, forbid the x span swept while their body crosses the fighter's
## hull capsule near ship_y.
static func _body_intervals(encounter: Encounter, ship_y: float, intervals: Array,
		ignore_enemy_id: int = -1) -> void:
	var stage: LaunchRail = encounter.stage
	var radius: float = stage.hit_radius
	var nose: float = stage.nose_offset
	for enemy in encounter.enemies:
		if enemy.destroyed or (ignore_enemy_id >= 0 and enemy.id == ignore_enemy_id):
			continue
		var half: Vector2 = enemy.size * 0.5
		var pad: float = half.x + radius + 6.0
		var top_hit: float = ship_y - nose - radius - half.y
		var bottom_hit: float = ship_y + radius + half.y
		match enemy.motion:
			&"flank":
				for age in range(enemy.move_ticks + 1, 215):
					var at := Encounter.flank_at(enemy.move_start.x, age)
					if at.y > bottom_hit or at.x <= 0 or at.x >= Encounter.ARENA.x:
						break
					if at.y >= top_hit:
						intervals.append(Vector2(at.x - pad, at.x + pad))
			&"drop":
				var speed: float = stage.bulwark_speed if enemy.variant == &"bulwark" else stage.scout_drop_speed
				if speed <= 0.0:
					continue
				var m_exit: float = bottom_hit * 60.0 / speed
				var m_start: float = maxf(float(enemy.move_ticks + 1), top_hit * 60.0 / speed)
				if m_start > m_exit:
					continue
				var min_x := INF
				var max_x := -INF
				for s in 9:
					var m: float = m_start + (m_exit - m_start) * float(s) / 8.0
					var x: float = _drop_x_at(enemy, stage, m)
					min_x = minf(min_x, x)
					max_x = maxf(max_x, x)
				intervals.append(Vector2(min_x - pad, max_x + pad))
			&"cross_left", &"cross_right":
				var vertical: float = stage.scout_descend_speed
				if vertical <= 0.0:
					continue
				var cross_exit: float = bottom_hit * 60.0 / vertical
				var cross_start: float = maxf(float(enemy.move_ticks + 1), top_hit * 60.0 / vertical)
				if cross_start > cross_exit:
					continue
				var xa: float = _cross_x_at(enemy, stage, cross_start)
				var xb: float = _cross_x_at(enemy, stage, cross_exit)
				intervals.append(Vector2(minf(xa, xb) - pad, maxf(xa, xb) + pad))
			&"skiff_down":
				if enemy.position.y >= bottom_hit:
					continue
				intervals.append(Vector2(enemy.position.x - pad, enemy.position.x + pad))
			&"rail_anchor":
				_add_moving_body_interval(enemy.position,
					Vector2(0.0, stage.rail_speed / 60.0), half, pad, top_hit, bottom_hit, intervals)
			&"drift":
				_add_moving_body_interval(enemy.position,
					enemy.drift / 60.0, half, pad, top_hit, bottom_hit, intervals)
			&"hover":
				if enemy.position.y + half.y >= top_hit and enemy.position.y - half.y <= bottom_hit:
					intervals.append(Vector2(enemy.position.x - pad, enemy.position.x + pad))
			_:
				pass


static func _add_moving_body_interval(pos: Vector2, vel_per_tick: Vector2, half: Vector2,
		pad: float, top_hit: float, bottom_hit: float, intervals: Array) -> void:
	if vel_per_tick.y <= 0.0001:
		if pos.y + half.y >= top_hit and pos.y - half.y <= bottom_hit:
			intervals.append(Vector2(pos.x - pad, pos.x + pad))
		return
	if pos.y >= bottom_hit:
		return
	var t_start: float = maxf(0.0, (top_hit - pos.y) / vel_per_tick.y)
	var t_end: float = (bottom_hit - pos.y) / vel_per_tick.y
	if t_end < t_start:
		return
	var x0: float = pos.x + vel_per_tick.x * t_start
	var x1: float = pos.x + vel_per_tick.x * t_end
	intervals.append(Vector2(minf(x0, x1) - pad, maxf(x0, x1) + pad))


static func _drop_x_at(enemy: Encounter.Enemy, stage: LaunchRail, m: float) -> float:
	if enemy.variant == &"weaver" and stage.weaver_period_ticks > 0:
		return enemy.move_start.x + stage.weaver_amplitude * sin(TAU * m / float(stage.weaver_period_ticks))
	return enemy.move_start.x


static func _cross_x_at(enemy: Encounter.Enemy, stage: LaunchRail, m: float) -> float:
	if enemy.motion == &"cross_left":
		return stage.cross_x_min + m * stage.scout_cross_speed / 60.0
	return stage.cross_x_max - m * stage.scout_cross_speed / 60.0


## Nearest x to current_x outside every forbidden interval, inside [min_x, max_x].
static func choose_safe_x(intervals: Array, current_x: float, min_x: float, max_x: float) -> float:
	var clamped: float = clampf(current_x, min_x, max_x)
	var candidates: Array[float] = [clamped]
	for iv: Vector2 in intervals:
		var lo: float = iv.x - 0.5
		var hi: float = iv.y + 0.5
		if lo >= min_x and lo <= max_x:
			candidates.append(lo)
		if hi >= min_x and hi <= max_x:
			candidates.append(hi)
	var best: float = clamped
	var best_dist: float = INF
	for candidate in candidates:
		var safe: bool = true
		for iv: Vector2 in intervals:
			if candidate >= iv.x and candidate <= iv.y:
				safe = false
				break
		if safe:
			var dist: float = absf(candidate - current_x)
			if dist < best_dist:
				best_dist = dist
				best = candidate
	return best


## Drag for one approach tick. Returns zero unless a warning or live shot
## threatens the current lane. chase_cells=true stands under a falling cell
## whenever that column is safe, so the pilot can collect both upgrades.
static func approach_drag(encounter: Encounter, avoid_cells: bool = true, chase_cells: bool = false) -> Vector2:
	# CALM is the quiet run-in to Deadbolt; line up under the left clamp.
	if encounter.phase == Encounter.Phase.CALM:
		return Vector2(90.0 - encounter.ship.x, 0.0)
	var y: float = encounter.ship.y
	var intervals: Array = forbidden_intervals(encounter, y, avoid_cells)
	var barriers: Array = _current_barriers(encounter, y)
	var min_x: float = encounter.stage.flight_area.position.x
	var max_x: float = encounter.stage.flight_area.end.x
	var target_x: float = choose_safe_x(intervals, encounter.ship.x, min_x, max_x)
	var restricted := _restricted_range(encounter.ship.x, min_x, max_x, barriers)
	if _crosses_barrier(encounter.ship.x, target_x, barriers):
		var lo: float = restricted.x
		var hi: float = restricted.y
		if lo <= hi:
			target_x = choose_safe_x(intervals, encounter.ship.x, lo, hi)
		else:
			target_x = encounter.ship.x
		if _crosses_barrier(encounter.ship.x, target_x, barriers):
			target_x = encounter.ship.x
	if chase_cells:
		for cell in encounter.cells:
			if cell.position.y <= y + 10.0 and cell.position.x >= min_x and cell.position.x <= max_x:
				if not _x_forbidden(cell.position.x, intervals) \
						and not _crosses_barrier(encounter.ship.x, cell.position.x, barriers):
					return Vector2(cell.position.x - encounter.ship.x, 0.0)
		# To reach a later cell, line up under a skiff while it is still high
		# above the ship and its own future body cannot be hit yet.
		for enemy in encounter.enemies:
			if enemy.destroyed or enemy.kind != &"skiff":
				continue
			if enemy.position.y + enemy.size.y / 2.0 > y - 100.0:
				continue
			var aim_x: float = _skiff_aim_x(encounter, enemy)
			var aim_x_clamped: float = clampf(aim_x, min_x, max_x)
			var aim_intervals: Array = forbidden_intervals(encounter, y, false, enemy.id)
			if not _x_forbidden(aim_x_clamped, aim_intervals) \
					and not _crosses_barrier(encounter.ship.x, aim_x_clamped, barriers):
				return Vector2(aim_x_clamped - encounter.ship.x, 0.0)
	return Vector2(target_x - encounter.ship.x, 0.0)


## Where to stand so a forward shot meets a skiff. Straight-down skiffs keep
## their column; crossing skiffs move during the shot's flight.
static func _skiff_aim_x(encounter: Encounter, enemy: Encounter.Enemy) -> float:
	if enemy.motion != &"skiff_cross":
		return enemy.position.x
	var flight_ticks: float = maxf(encounter.ship.y - enemy.position.y, 0.0) / (encounter.stage.friendly_shot_speed / 60.0)
	return enemy.position.x + encounter.stage.skiff_cross_speed * flight_ticks / 60.0


static func _enemy_preview_next(enemy: Encounter.Enemy, stage: LaunchRail) -> Vector2:
	var m: float = float(enemy.move_ticks + 1)
	match enemy.motion:
		&"flank":
			return Encounter.flank_at(enemy.move_start.x, m)
		&"drop":
			var speed: float = stage.bulwark_speed if enemy.variant == &"bulwark" else stage.scout_drop_speed
			return Vector2(_drop_x_at(enemy, stage, m), m * speed / 60.0)
		&"cross_left", &"cross_right":
			return Vector2(_cross_x_at(enemy, stage, m), m * stage.scout_descend_speed / 60.0)
		&"skiff_down":
			return Vector2(enemy.position.x, enemy.position.y + stage.skiff_down_speed / 60.0)
		&"rail_anchor":
			return enemy.position + Vector2(0.0, stage.rail_speed / 60.0)
		&"drift":
			return enemy.position + enemy.drift / 60.0
		_:
			return enemy.position


## X intervals the fighter must stay on one side of during this tick's move:
## an active harmful beam, shots already beside the hull, or a body touching
## its vertical band. Crossing one in a fast drag is a swept collision.
static func _current_barriers(encounter: Encounter, ship_y: float) -> Array:
	var stage: LaunchRail = encounter.stage
	var barriers: Array = []
	for stripe in encounter.stripes:
		if not stripe.harmful:
			continue
		var age: int = encounter.ticks - stripe.start_tick
		if age >= stage.stripe_warning_ticks and age < stage.stripe_warning_ticks + stage.stripe_strike_ticks:
			var half: float = stripe.width / 2.0 + stage.hit_radius
			barriers.append(Vector2(stripe.center_x - half, stripe.center_x + half))
	var r: float = stage.hit_radius
	var nose: float = stage.nose_offset
	var low: float = ship_y - nose - r - 4.0
	var high: float = ship_y + r + 4.0
	for shot in encounter.enemy_shots:
		if shot.passing:
			continue
		var next_pos: Vector2 = shot.position + shot.velocity / 60.0
		var y0: float = minf(shot.position.y, next_pos.y) - shot.radius
		var y1: float = maxf(shot.position.y, next_pos.y) + shot.radius
		if y1 >= low and y0 <= high:
			var x_lo: float = minf(minf(shot.position.x, next_pos.x), shot.prev_position.x) - r - shot.radius - 2.0
			var x_hi: float = maxf(maxf(shot.position.x, next_pos.x), shot.prev_position.x) + r + shot.radius + 2.0
			barriers.append(Vector2(x_lo, x_hi))
	for enemy in encounter.enemies:
		if enemy.destroyed:
			continue
		var half_size: Vector2 = enemy.size * 0.5
		var nxt: Vector2 = _enemy_preview_next(enemy, stage)
		var min_y: float = minf(enemy.position.y, nxt.y)
		var max_y: float = maxf(enemy.position.y, nxt.y)
		if max_y + half_size.y >= low and min_y - half_size.y <= high:
			var min_x: float = minf(enemy.position.x, nxt.x)
			var max_x: float = maxf(enemy.position.x, nxt.x)
			barriers.append(Vector2(min_x - half_size.x - r - 2.0, max_x + half_size.x + r + 2.0))
	return barriers


static func _restricted_range(current_x: float, min_x: float, max_x: float, barriers: Array) -> Vector2:
	var lo: float = min_x
	var hi: float = max_x
	for iv: Vector2 in barriers:
		if current_x <= iv.x:
			hi = minf(hi, iv.x)
		elif current_x >= iv.y:
			lo = maxf(lo, iv.y)
	return Vector2(lo, hi)


static func _crosses_barrier(from_x: float, to_x: float, barriers: Array) -> bool:
	var lo: float = minf(from_x, to_x)
	var hi: float = maxf(from_x, to_x)
	for iv: Vector2 in barriers:
		if hi > iv.x and lo < iv.y:
			return true
	return false


static func _x_forbidden(x: float, intervals: Array) -> bool:
	for iv: Vector2 in intervals:
		if x >= iv.x and x <= iv.y:
			return true
	return false


## A boss-only LaunchRail starting at CLAMPS on tick 1 with no approach.
static func boss_stage(ship_y: float, side: int) -> LaunchRail:
	var stage := LaunchRail.new()
	stage.spawns = []
	stage.calm_tick = 0
	stage.clamps_tick = 0
	stage.calm_preview_offsets = PackedInt32Array()
	stage.start = Vector2(stage.clamp_positions[side].x, ship_y)
	return stage


## A beam-safe x that still lands one Sweeper barrel on the clamp:
## left clamp x90 beam 48 wide, safe x46 fits right barrel x58 on [58,122];
## right clamp x270, safe x314 fits left barrel x302 on [238,302].
static func clamp_safe_x(stage: LaunchRail, side: int) -> float:
	var edge: float = stage.clamp_positions[side].x
	return edge - 44.0 if side == 0 else edge + 44.0


## Scripted boss pilot. Stays at ship_y, attacks the chosen clamp (0 left,
## 1 right), reads its visible local clamp warning, moves outside the
## emitter beam corridor before the strike and returns after it, waits for
## the falling wall pellets, crosses at their natural gap and lines up under
## the drive as early as the wall allows. one_barrel=true flies a legitimate
## one-barrel line that is already outside the clamp beam corridor.
static func boss_drag(encounter: Encounter, side: int, one_barrel: bool, ship_y: float) -> Vector2:
	var target: float = encounter.ship.x
	var stage: LaunchRail = encounter.stage
	var edge: float = stage.clamp_positions[side].x
	if encounter.phase == Encounter.Phase.CLAMPS:
		var safe_x: float = clamp_safe_x(stage, side)
		if one_barrel:
			target = safe_x
		else:
			target = edge
			for stripe in encounter.stripes:
				if not stripe.harmful or stripe.source != &"clamp" or stripe.owner_id != side:
					continue
				var half: float = stripe.width / 2.0 + stage.hit_radius
				if absf(target - stripe.center_x) >= half:
					continue
				var next_tick: int = encounter.ticks + 1
				var age_next: int = next_tick - stripe.start_tick
				var leave_from: int = stage.stripe_warning_ticks - 1
				var leave_until: int = stage.stripe_warning_ticks + stage.stripe_strike_ticks
				if age_next >= leave_from and age_next < leave_until:
					target = safe_x
	elif encounter.phase == Encounter.Phase.DRIVE:
		var drive_x: float = 222.0 if one_barrel else 180.0
		var stay_at_gap := false
		if encounter.drive_step == Encounter.DriveStep.WALL:
			for shot in encounter.enemy_shots:
				if shot.kind == &"wall" and shot.position.y <= ship_y + stage.hit_radius + shot.radius + 2.0:
					stay_at_gap = true
					break
		# Do not steer for the gap during the local warning. Once the falling
		# pellets exist, move into their natural gap; return under the drive
		# after the wall has passed the ship so the next opening stays lined up.
		target = encounter.drive_gap_center if stay_at_gap else drive_x
	elif encounter.phase == Encounter.Phase.TILT:
		target = 222.0 if one_barrel else 180.0
	else:
		target = 222.0 if one_barrel else 180.0
	var step: float = target - encounter.ship.x
	return Vector2(step, 0.0)
