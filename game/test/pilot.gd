extends RefCounted
## Scripted pilot helpers for tests and captures. Lives in test/ so the export
## excludes it from the APK. Reads only Encounter's public state.


## Forbidden x intervals for the fighter at ship_y from warnings and shots.
static func forbidden_intervals(encounter: Encounter, ship_y: float, avoid_cells: bool = false) -> Array:
	var intervals: Array = []
	for stripe in encounter.stripes:
		if not stripe.harmful:
			continue
		var half: float = encounter.stage.lane_width / 2.0 + 2.5
		intervals.append(Vector2(stripe.center_x - half, stripe.center_x + half))
	var reach: float = encounter.stage.hit_radius + encounter.stage.enemy_shot_radius + 6.0
	for enemy in encounter.enemies:
		if enemy.kind == &"sentry" and enemy.flashing:
			var dirs: PackedVector2Array = enemy.lock_directions
			if dirs.is_empty():
				dirs = PackedVector2Array([enemy.lock_direction])
			for dir: Vector2 in dirs:
				if dir.y > 0.001:
					var line_x: float = enemy.position.x + dir.x / dir.y * (ship_y - enemy.position.y)
					intervals.append(Vector2(line_x - reach, line_x + reach))
	for shot in encounter.enemy_shots:
		if shot.passing:
			continue
		if shot.velocity.y > 0.001 and shot.position.y <= ship_y:
			var radius: float = shot.radius + encounter.stage.hit_radius + 6.0
			var line_x2: float = shot.position.x + shot.velocity.x * (ship_y - shot.position.y) / shot.velocity.y
			intervals.append(Vector2(line_x2 - radius, line_x2 + radius))
	if avoid_cells:
		for cell in encounter.cells:
			if cell.position.y <= ship_y + 20.0:
				var cell_half: float = encounter.stage.cell_collect_radius + 4.0
				intervals.append(Vector2(cell.position.x - cell_half, cell.position.x + cell_half))
	return intervals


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
	var y: float = encounter.ship.y
	var intervals: Array = forbidden_intervals(encounter, y, avoid_cells)
	var min_x: float = encounter.stage.flight_area.position.x
	var max_x: float = encounter.stage.flight_area.end.x
	if chase_cells:
		for cell in encounter.cells:
			if cell.position.y <= y + 10.0 and cell.position.x >= min_x and cell.position.x <= max_x:
				if not _x_forbidden(cell.position.x, intervals):
					return Vector2(cell.position.x - encounter.ship.x, 0.0)
	var target_x: float = choose_safe_x(intervals, encounter.ship.x, min_x, max_x)
	return Vector2(target_x - encounter.ship.x, 0.0)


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


## Scripted boss pilot. Stays at ship_y, attacks the chosen clamp (0 left,
## 1 right), steps off clamp stripes, crosses every wall at the marked gap
## and lines up under the drive as early as the wall allows.
## one_barrel=true keeps only one Rail Sweeper barrel on the boss part.
static func boss_drag(encounter: Encounter, side: int, one_barrel: bool, ship_y: float) -> Vector2:
	var target: float = encounter.ship.x
	var stage: LaunchRail = encounter.stage
	var edge: float = stage.clamp_positions[side].x
	if encounter.phase == Encounter.Phase.CLAMPS:
		if one_barrel:
			var prefs: Array[float] = []
			if side == 0:
				prefs = [edge + 40.0, edge - 26.0]
			else:
				prefs = [edge - 40.0, edge + 26.0]
			for pref in prefs:
				if not _x_in_harmful_stripe(encounter, pref):
					target = pref
					break
		else:
			target = edge
			for stripe in encounter.stripes:
				if stripe.harmful and absf(edge - stripe.center_x) <= stage.lane_width / 2.0:
					target = edge + 4.0 if stripe.center_x < edge else edge - 4.0
	elif encounter.phase == Encounter.Phase.DRIVE:
		var drive_x: float = 222.0 if one_barrel else 180.0
		var stay_at_gap: bool = false
		if encounter.drive_step == Encounter.DriveStep.WARNING:
			stay_at_gap = true
		elif encounter.drive_step == Encounter.DriveStep.WALL:
			for shot in encounter.enemy_shots:
				if shot.kind == &"wall" and shot.position.y <= ship_y + stage.hit_radius + shot.radius + 2.0:
					stay_at_gap = true
					break
		target = encounter.drive_gap_center if stay_at_gap else drive_x
	elif encounter.phase == Encounter.Phase.TILT:
		target = 222.0 if one_barrel else 180.0
	else:
		# Before the boss exists keep quietly under the drive, away from lanes 180's centre.
		target = 222.0 if one_barrel else 180.0
	var step: float = target - encounter.ship.x
	return Vector2(step, 0.0)


static func _x_in_harmful_stripe(encounter: Encounter, x: float) -> bool:
	for stripe in encounter.stripes:
		if stripe.harmful and absf(x - stripe.center_x) <= encounter.stage.lane_width / 2.0:
			return true
	return false
