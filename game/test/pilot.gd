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
			var dir: Vector2 = enemy.lock_direction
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
## (or, with avoid_cells, a falling cell) threatens the current lane.
static func approach_drag(encounter: Encounter, avoid_cells: bool = true) -> Vector2:
	var y: float = encounter.ship.y
	var intervals: Array = forbidden_intervals(encounter, y, avoid_cells)
	var target_x: float = choose_safe_x(intervals, encounter.ship.x,
		encounter.stage.flight_area.position.x, encounter.stage.flight_area.end.x)
	return Vector2(target_x - encounter.ship.x, 0.0)
