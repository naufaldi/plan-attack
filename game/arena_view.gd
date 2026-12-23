extends Node2D
## Draws the arena from Encounter state and one-shot events. Plain shapes only.
## View-only effects live here; they never feed back into the rules.

const SPACE := Color("0a111e")
const SPACE_BAND := Color("0d1627")
const STAR := Color("a9bee0")
const DISTANT := Color("132036")
const DISTANT_EDGE := Color("1a2c48")
const RAIL := Color("2f6b70")
const RAIL_EDGE := Color("5ea9a8")
const RAIL_DARK := Color("163338")
const TIE := Color("1f424d")
const TIE_LIGHT := Color("2a5a63")
const COIL_ON := Color("74d6c6")
const COIL_OFF := Color("1b3138")
const COIL_CORE := Color("dcfff7")
const TRANSPORT := Color("152035")
const TRANSPORT_EDGE := Color("243655")
const PARKED_HULL := Color("101c30")
const PARKED_LIGHT := Color("172740")
const PARKED_SHADE := Color("0b1424")
const PARKED_EDGE := Color("1f3350")
const PARKED_WINDOW_OFF := Color("2a3545")
const PARKED_WINDOW_ON := Color("a67c46")
const WINDOW_LIT := Color("f3b45c")
const WINDOW_OFF := Color("3a3a3e")
const OUTLINE := Color("05080e")
const SHIP_SHADOW := Color("03070d")
const IVORY := Color("fff3c4")
const HULL := Color("efe2c2")
const ORANGE := Color("e8873a")
const CORE := Color("ffe066")
const CORE_RING := Color("2a2410")
const BLUE := Color("62c6ff")
const BLUE_CORE := Color("e8f8ff")
const BLUE_TRAIL := Color("3d8fd6")
const GOLD := Color("ffd166")
const GOLD_CORE := Color("fff6d8")
const MINT := Color("8ff0d0")
const VIOLET := Color("b892ff")
const ORCHID_HI := Color("e4d2ff")
const JADE := Color("7fe6c2")
const SWEEPER_STEEL := Color("263649")
const SCOUT := Color("b29ac6")
const SCOUT_DARK := Color("6d5a85")
const SENTRY := Color("c7a6b7")
const SENTRY_DARK := Color("7b6076")
const BATTERY := Color("8fa1c0")
const BATTERY_DARK := Color("56657f")
const SKIFF := Color("8291b4")
const SKIFF_DARK := Color("4c5a7c")
const CARGO := Color("f0b45c")
const ENEMY_SHOT := Color("ff7a66")
const ENEMY_SHOT_HI := Color("ffc2b0")
const ENEMY_SHOT_EDGE := Color("240b10")
const CELL := Color("9ff0d2")
const HATCH := Color("ffd98c")
const FILL := Color("9c5f31")
const FILL_EDGE := Color("fff1c9")
const EDGE_LIGHT := Color("ffeec2")
const EDGE_DARK := Color("140d12")
const STRIKE := Color("ffe7ae")

## Effects are plain dictionaries: kind, pos, ttl, max_ttl and optional extras.
var effects: Array[Dictionary] = []
var main: Node = null
var encounter: Encounter = null
## >= 0 only while drawing the convoy escape in VICTORY (0..1 over 7 s).
var _victory_progress := -1.0


func reset_effects() -> void:
	effects.clear()


func advance_effects() -> void:
	if effects.is_empty():
		return
	var kept: Array[Dictionary] = []
	for fx in effects:
		fx.ttl = int(fx.ttl) - 1
		if int(fx.ttl) > 0:
			kept.append(fx)
	effects = kept


## Turns one tick of Encounter events into short-lived view effects.
func consume(events: Array[Dictionary], encounter_now: Encounter) -> void:
	if events.is_empty():
		return
	var groups: Dictionary = {}
	for event: Dictionary in events:
		match event.get("type", &""):
			&"shot_hit":
				var key: String = "%d:%d:%d" % [int(event.volley), int(event.group), int(event.target_id)]
				if not groups.has(key):
					groups[key] = []
				groups[key].append(event)
			&"enemy_destroyed":
				var kind: StringName = event.kind
				var size: float = 16.0
				match kind:
					&"sentry": size = 24.0
					&"skiff": size = 28.0
					&"battery": size = 32.0
				effects.append({"kind": &"explosion", "pos": event.at, "ttl": 15, "max_ttl": 15, "size": size})
			&"cell_collected":
				effects.append({"kind": &"pickup", "pos": encounter_now.ship, "ttl": 18, "max_ttl": 18, "rank": int(event.rank)})
			&"hull_hit":
				effects.append({
					"kind": &"hull_hit", "pos": event.at, "ttl": 30, "max_ttl": 30,
					"cause": event.get("cause", &""),
					"lethal_stripe": event.get("lethal_stripe"),
				})
			&"sentry_fired":
				effects.append({"kind": &"muzzle_enemy", "pos": event.at, "ttl": 5, "max_ttl": 5, "dir": Vector2.DOWN})
			&"clamp_broken":
				effects.append({"kind": &"clamp_break", "pos": event.at, "ttl": 24, "max_ttl": 24, "size": 40.0})
			&"drive_broken":
				effects.append({"kind": &"drive_break", "pos": event.at, "ttl": 30, "max_ttl": 30, "size": 46.0})
			&"volley_fired":
				_spawn_muzzles(event, encounter_now)
			_:
				pass
	for key: String in groups:
		var list: Array = groups[key]
		if list.size() >= 2:
			var sum := Vector2.ZERO
			for event: Dictionary in list:
				sum += Vector2(event.at)
			effects.append({"kind": &"spark_joined", "pos": sum / float(list.size()), "ttl": 12, "max_ttl": 12})
		else:
			var shot: Dictionary = list[0]
			effects.append({
				"kind": &"spark", "pos": shot.at, "ttl": 9, "max_ttl": 9,
				"size": 4.5 + float(int(shot.damage)) * 0.6,
			})


func _spawn_muzzles(event: Dictionary, encounter_now: Encounter) -> void:
	var rank: int = int(event.rank)
	var shape: StringName = encounter_now.fighter.shape
	for v: Vector3 in encounter_now.fighter.forward_shots(rank):
		effects.append({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(v.x, -27.0),
			"ttl": 3, "max_ttl": 3, "diagonal": false, "shape": shape,
		})
	if rank >= 2:
		effects.append({"kind": &"muzzle", "pos": encounter_now.ship + Vector2(-20.0, -2.0), "ttl": 3, "max_ttl": 3, "diagonal": true, "shape": shape})
		effects.append({"kind": &"muzzle", "pos": encounter_now.ship + Vector2(20.0, -2.0), "ttl": 3, "max_ttl": 3, "diagonal": true, "shape": shape})


func _visible_rect() -> Rect2:
	return Rect2(-position, get_viewport_rect().size)


func _draw() -> void:
	_victory_progress = -1.0
	if main == null:
		draw_rect(_visible_rect(), SPACE)
		return
	# Screen ids follow Main.Screen: 0 FIGHTER, 1 MAP, 2 LAUNCH, 3 PLAYING, 4 VICTORY, 5 LOST, 6 CLEAR.
	match int(main.screen):
		0:
			_draw_fighter_screen()
		1:
			_draw_map_screen()
		2:
			if encounter != null:
				_draw_launch_screen()
		3, 5:
			if encounter != null:
				_draw_gameplay()
		4:
			if encounter != null:
				_draw_gameplay()
		6:
			if encounter != null:
				_draw_clear_screen()
		_:
			draw_rect(_visible_rect(), SPACE)


# ---- gameplay --------------------------------------------------------------

func _draw_gameplay() -> void:
	var ticks_total: int = int(main.scroll_ticks)
	var phase: int = encounter.phase
	var rail_scroll: float = float(ticks_total) * 0.6667
	var coils_lit_from_y: float = -1000.0
	var window_dim: float = 1.0
	var victory_mode: bool = int(main.screen) == 4
	var victory_v: float = 0.0
	var elapsed: float = float(encounter.ticks)
	if victory_mode:
		victory_v = clampf(float(main.state_ticks) / float(main.VICTORY_TICKS), 0.0, 1.0)
		_victory_progress = victory_v
		rail_scroll = float(encounter.stage.calm_tick) * 0.6667
		coils_lit_from_y = lerpf(720.0, -80.0, clampf(victory_v / 0.65, 0.0, 1.0))
		window_dim = 0.35
	elif phase == Encounter.Phase.APPROACH:
		elapsed = clampf(float(encounter.ticks) / maxf(float(encounter.stage.calm_tick), 1.0), 0.0, 1.0)
		window_dim = lerpf(1.0, 42.0 / 100.0, elapsed)
	else:
		rail_scroll = float(encounter.stage.calm_tick) * 0.6667
		coils_lit_from_y = 300.0
		window_dim = 0.35
		if encounter.phase == Encounter.Phase.CALM and encounter.ticks < encounter.stage.calm_tick + 180:
			coils_lit_from_y = -1000.0
	_draw_scenery(ticks_total, rail_scroll, window_dim, true, coils_lit_from_y)
	_draw_ship_shadow(encounter.ship, encounter.fighter.shape)
	_draw_stripes()
	_draw_boss()
	if victory_mode:
		_draw_victory_convoy(victory_v)
	_draw_enemies()
	_draw_effects_layer(&"explosion")
	_draw_effects_layer(&"clamp_break")
	_draw_effects_layer(&"drive_break")
	_draw_friendly_shots()
	_draw_fighter()
	_draw_cells()
	_draw_effects_layer(&"spark")
	_draw_effects_layer(&"spark_joined")
	_draw_effects_layer(&"pickup")
	_draw_effects_layer(&"hull_hit")
	_draw_effects_layer(&"muzzle")
	_draw_effects_layer(&"muzzle_enemy")
	_draw_enemy_shots()


func _draw_scenery(scroll_ticks: int, rail_scroll: float, window_dim: float, show_transports: bool, coils_lit_from_y: float) -> void:
	var visible := _visible_rect()
	draw_rect(visible, SPACE)
	# Subtle vertical band around the arena for depth.
	draw_rect(Rect2(0.0, visible.position.y, 360.0, visible.size.y), SPACE_BAND)
	# Stars: fixed field drifting slowly for parallax.
	var star_scroll: float = fmod(float(scroll_ticks) * 0.06, 880.0)
	for i in 72:
		var sx: float = fposmod(float(i) * 137.53 + 19.0, 356.0) + 2.0
		var sy: float = fposmod(float(i) * 211.31 + 43.0 + star_scroll, 880.0) - 80.0
		if sy < visible.position.y - 2.0 or sy > visible.end.y + 2.0:
			continue
		var brightness: float = 0.28 + 0.45 * float((i * 7) % 10) / 10.0
		var big: bool = i % 6 == 0
		draw_rect(Rect2(sx, sy, 2.0 if big else 1.0, 2.0 if big else 1.0), Color(STAR.r, STAR.g, STAR.b, brightness))
	# Distant gantries sliding at a slower parallax.
	var far_scroll: float = fposmod(float(scroll_ticks) * 0.27, 520.0)
	for i in 3:
		var fy: float = fposmod(float(i) * 260.0 + 60.0 + far_scroll, 900.0) - 140.0
		_draw_distant(fy, i)
	if show_transports:
		_draw_transports(scroll_ticks, window_dim)
	_draw_track(rail_scroll, coils_lit_from_y)


func _draw_distant(y: float, index: int) -> void:
	var side: int = index % 2
	var x: float = 6.0 if side == 0 else 306.0
	draw_rect(Rect2(x, y, 48.0, 14.0), DISTANT)
	draw_rect(Rect2(x + 8.0, y - 18.0, 10.0, 18.0), DISTANT)
	draw_rect(Rect2(x + 30.0, y + 14.0, 8.0, 22.0), DISTANT)
	draw_rect(Rect2(x, y, 48.0, 2.0), DISTANT_EDGE)


func _draw_transports(scroll_ticks: int, window_dim: float) -> void:
	var scroll: float = fposmod(float(scroll_ticks) * 0.3333, 560.0)
	for k in range(-2, 4):
		var base_y: float = float(k) * 280.0 + scroll - 190.0
		for side in 2:
			var tx: float = 3.0 if side == 0 else 309.0
			var ty: float = base_y + (126.0 if side == 1 else 0.0)
			if ty < -150.0 or ty > 890.0:
				continue
			_draw_parked_transport(Rect2(tx, ty, 48.0, 112.0), window_dim)


## Low-contrast parked transport: chamfered nose, cockpit slit, six small dim
## cabin windows, twin nozzles and tail fins. Quiet enough for shots to read.
func _draw_parked_transport(rect: Rect2, window_dim: float) -> void:
	var x: float = rect.position.x
	var y: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	var hull := PackedVector2Array([
		Vector2(x + 11.0, y), Vector2(x + w - 11.0, y), Vector2(x + w, y + 16.0),
		Vector2(x + w, y + h - 18.0), Vector2(x + w - 7.0, y + h - 8.0),
		Vector2(x + w - 7.0, y + h), Vector2(x + 7.0, y + h),
		Vector2(x + 7.0, y + h - 8.0), Vector2(x, y + h - 18.0), Vector2(x, y + 16.0),
	])
	draw_colored_polygon(hull, PARKED_HULL)
	# Upper-left light face and dark lower/right side.
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + 11.0, y), Vector2(x + 25.0, y), Vector2(x + 25.0, y + 74.0),
		Vector2(x + 7.0, y + 74.0), Vector2(x + 7.0, y + 20.0),
	]), PARKED_LIGHT)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + w - 5.0, y + 18.0), Vector2(x + w, y + 16.0), Vector2(x + w, y + h - 18.0),
		Vector2(x + w - 4.0, y + h - 12.0), Vector2(x + w - 4.0, y + 18.0),
	]), PARKED_SHADE)
	draw_rect(Rect2(x + 7.0, y + h - 10.0, w - 14.0, 10.0), PARKED_SHADE)
	_closed_stroke(hull, OUTLINE, 2.0)
	_closed_stroke(hull, PARKED_EDGE, 1.0)
	# Cockpit slit near the nose.
	var dim: float = clampf(window_dim, 0.0, 1.0)
	var glass: Color = Color("25384e").lerp(Color("5d7286"), dim)
	draw_rect(Rect2(x + 13.0, y + 9.0, w - 26.0, 3.0), glass)
	# Six small cabin windows, two columns by three rows.
	var lit: Color = PARKED_WINDOW_OFF.lerp(PARKED_WINDOW_ON, dim)
	for row in 3:
		for col in 2:
			var wx: float = x + 13.0 + float(col) * 16.0
			var wy: float = y + 25.0 + float(row) * 11.0
			draw_rect(Rect2(wx - 1.0, wy - 1.0, 8.0, 5.0), Color("0b1424"))
			draw_rect(Rect2(wx, wy, 6.0, 3.0), lit)
			if dim > 0.75:
				draw_rect(Rect2(wx, wy, 6.0, 1.0), Color(1.0, 0.92, 0.72, 0.18))
	# Cargo seam and twin nozzles at the tail.
	draw_rect(Rect2(x + 10.0, y + 66.0, w - 20.0, 1.0), Color("0b1424"))
	for nx: float in [x + 11.0, x + 29.0]:
		draw_rect(Rect2(nx - 1.0, y + 76.0, 9.0, 11.0), OUTLINE)
		draw_rect(Rect2(nx, y + 76.0, 7.0, 9.0), PARKED_SHADE)
		draw_rect(Rect2(nx, y + 76.0, 7.0, 2.0), PARKED_EDGE)


func _draw_track(scroll_px: float, coils_lit_from_y: float) -> void:
	var tie_offset: float = fposmod(scroll_px, 40.0)
	for k in range(-4, 22):
		var y: float = float(k) * 40.0 + tie_offset
		if y < -120.0 or y > 860.0:
			continue
		draw_rect(Rect2(141.0, y, 78.0, 4.0), TIE)
		draw_rect(Rect2(141.0, y, 78.0, 1.0), TIE_LIGHT)
	# Twin rails.
	for rx: float in [150.0, 206.0]:
		draw_rect(Rect2(rx - 1.0, -160.0, 6.0, 1000.0), RAIL_DARK)
		draw_rect(Rect2(rx, -160.0, 4.0, 1000.0), RAIL)
		draw_rect(Rect2(rx, -160.0, 1.0, 1000.0), RAIL_EDGE)
	# Rail coils on the outside of each rail.
	var coil_offset: float = fposmod(scroll_px, 80.0)
	for k in range(-3, 13):
		var cy: float = float(k) * 80.0 + coil_offset
		if cy < -110.0 or cy > 850.0:
			continue
		var lit: bool = cy >= coils_lit_from_y
		for cx: float in [137.0, 213.0]:
			draw_rect(Rect2(cx - 1.0, cy - 11.0, 12.0, 22.0), OUTLINE)
			draw_rect(Rect2(cx, cy - 10.0, 10.0, 20.0), COIL_ON if lit else COIL_OFF)
			if lit:
				draw_rect(Rect2(cx + 2.0, cy - 7.0, 3.0, 14.0), COIL_CORE)


# ---- lane stripes ----------------------------------------------------------

func _draw_stripes() -> void:
	for stripe in encounter.stripes:
		_draw_stripe(stripe)
	if encounter.outcome == Encounter.Outcome.LOST:
		for fx in effects:
			var lethal: Encounter.LaneStripe = fx.get("lethal_stripe")
			if lethal != null and not encounter.stripes.has(lethal):
				_draw_stripe(lethal)


func _draw_stripe(stripe: Encounter.LaneStripe) -> void:
	var half: float = encounter.stage.lane_width / 2.0
	var left: float = stripe.center_x - half
	var right: float = stripe.center_x + half
	var top: float = stripe.top
	var bottom: float = Encounter.ARENA.y
	var height: float = bottom - top
	var age: int = encounter.ticks - stripe.start_tick
	var warn_ticks: int = encounter.stage.stripe_warning_ticks
	var strike_ticks: int = encounter.stage.stripe_strike_ticks
	if age < warn_ticks:
		var fraction: float = clampf(float(age) / float(warn_ticks), 0.0, 1.0)
		var fill_height: float = height * fraction
		if fill_height > 0.0:
			draw_rect(Rect2(left, top, half * 2.0, fill_height), FILL)
			draw_rect(Rect2(left, top + fill_height - 2.0, half * 2.0, 2.0), FILL_EDGE)
		# Hatching: 2 units wide, 12 apart, across the whole lane.
		var span: int = int(half * 2.0)
		for d in range(-int(height), span + 12, 12):
			var y0: int = maxi(0, -d)
			var y1: int = mini(int(height), span - d)
			if y1 <= y0:
				continue
			draw_line(Vector2(left + float(d + y0), top + float(y0)), Vector2(left + float(d + y1), top + float(y1)), HATCH, 2.0)
		# Complete outline from the first tick: dark outer edge, light inner line.
		draw_line(Vector2(left, top), Vector2(left, bottom), EDGE_DARK, 5.0)
		draw_line(Vector2(right, top), Vector2(right, bottom), EDGE_DARK, 5.0)
		draw_line(Vector2(left, top), Vector2(right, top), EDGE_DARK, 5.0)
		draw_line(Vector2(left, top), Vector2(left, bottom), EDGE_LIGHT, 2.0)
		draw_line(Vector2(right, top), Vector2(right, bottom), EDGE_LIGHT, 2.0)
		draw_line(Vector2(left, top), Vector2(right, top), EDGE_LIGHT, 2.0)
	elif age < warn_ticks + strike_ticks:
		draw_rect(Rect2(left - 2.0, top - 2.0, half * 2.0 + 4.0, height + 2.0), EDGE_DARK)
		draw_rect(Rect2(left, top, half * 2.0, height), STRIKE)
		draw_rect(Rect2(left, top, 2.0, height), Color(1.0, 1.0, 1.0, 0.55))
		draw_rect(Rect2(right - 2.0, top, 2.0, height), Color(1.0, 1.0, 1.0, 0.55))


func _closed_stroke(points: PackedVector2Array, color: Color, width: float) -> void:
	if points.is_empty():
		return
	var closed := PackedVector2Array(points)
	closed.append(points[0])
	draw_polyline(closed, color, width)


func _shift_points(points: PackedVector2Array, at: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(at + p)
	return out


func _latch_hull_points() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-11, -8), Vector2(-23, 4), Vector2(-27, 14), Vector2(-14, 17),
		Vector2(-11, 24), Vector2(11, 24), Vector2(14, 17), Vector2(27, 14),
		Vector2(23, 4), Vector2(11, -8), Vector2(0, -13),
	])


func _latch_prong_points(left: bool) -> PackedVector2Array:
	var side: float = -1.0 if left else 1.0
	return PackedVector2Array([
		Vector2(side * 13.2, -9.0), Vector2(side * 8.6, -9.0), Vector2(side * 8.6, -26.0),
		Vector2(side * 10.2, -31.0), Vector2(side * 12.6, -26.0),
	])


func _latch_bridge_points() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-14, -11), Vector2(14, -11), Vector2(15, -6), Vector2(10, -4),
		Vector2(-10, -4), Vector2(-15, -6),
	])


func _sweeper_hull_points() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-20, -12), Vector2(20, -12), Vector2(25, -5), Vector2(25, 14),
		Vector2(18, 25), Vector2(-18, 25), Vector2(-25, 14), Vector2(-25, -5),
	])


func _sweeper_bumper_points() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-19, -15), Vector2(19, -15), Vector2(21, -8), Vector2(-21, -8),
	])


func _sweeper_housing_points(cx: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(cx - 6.0, -9.0), Vector2(cx - 6.0, -18.0), Vector2(cx - 4.0, -21.0),
		Vector2(cx + 4.0, -21.0), Vector2(cx + 6.0, -18.0), Vector2(cx + 6.0, -9.0),
	])


## Flat shadow matching the drawn silhouette, offset down-right (T10).
func _draw_ship_shadow(at: Vector2, shape: StringName) -> void:
	var offset: Vector2 = at + Vector2(8.0, 12.0)
	if shape == &"latch":
		draw_colored_polygon(_shift_points(_latch_hull_points(), offset), SHIP_SHADOW)
		draw_colored_polygon(_shift_points(_latch_prong_points(true), offset), SHIP_SHADOW)
		draw_colored_polygon(_shift_points(_latch_prong_points(false), offset), SHIP_SHADOW)
		draw_colored_polygon(_shift_points(_latch_bridge_points(), offset), SHIP_SHADOW)
	else:
		draw_colored_polygon(_shift_points(_sweeper_hull_points(), offset), SHIP_SHADOW)
		draw_colored_polygon(_shift_points(_sweeper_bumper_points(), offset), SHIP_SHADOW)
		for cx: float in [-12.0, 12.0]:
			draw_colored_polygon(_shift_points(_sweeper_housing_points(cx), offset), SHIP_SHADOW)


# ---- boss ------------------------------------------------------------------

func _draw_boss() -> void:
	if encounter == null:
		return
	var stage: LaunchRail = encounter.stage
	var phase: int = encounter.phase
	if phase == Encounter.Phase.CALM:
		var close_frac: float = clampf(float(encounter.ticks - stage.calm_tick) / maxf(float(stage.calm_clamps_close_offset), 1.0), 0.0, 1.0)
		var spread: float = (1.0 - close_frac) * 18.0
		_draw_deadbolt(Vector2.ZERO, spread, false, false, -1, 0.0, false, 0.0)
		return
	if phase != Encounter.Phase.CLAMPS and phase != Encounter.Phase.TILT and phase != Encounter.Phase.DRIVE:
		return
	var defeated: bool = encounter.outcome == Encounter.Outcome.WON
	if phase == Encounter.Phase.DRIVE and not defeated:
		if encounter.drive_step == Encounter.DriveStep.WARNING:
			_draw_gap_marker(encounter.drive_gap_center, stage.drive_position.y + stage.drive_size.y / 2.0 - 3.0, stage.drive_gap_width)
		elif encounter.drive_step == Encounter.DriveStep.WALL:
			_draw_wall_gap_brackets(encounter.drive_gap_center, stage.drive_gap_width)
	var tilt: float = 0.0
	if phase == Encounter.Phase.TILT:
		tilt = 1.0 - clampf(float(encounter.tilt_end_tick - encounter.ticks) / float(maxi(stage.tilt_ticks, 1)), 0.0, 1.0)
	elif phase == Encounter.Phase.DRIVE:
		tilt = 1.0
	var eased: float = 1.0 - (1.0 - tilt) * (1.0 - tilt)
	var angle: float = 0.0
	if encounter.broken_clamp == 0:
		angle = -0.10 * eased
	elif encounter.broken_clamp == 1:
		angle = 0.10 * eased
	var open_amount: float = 0.0
	if phase == Encounter.Phase.DRIVE:
		match encounter.drive_step:
			Encounter.DriveStep.PARTING:
				open_amount = clampf(float(encounter.ticks - encounter.drive_step_start_tick) / float(maxi(stage.drive_parting_ticks, 1)), 0.0, 1.0)
			Encounter.DriveStep.OPEN:
				open_amount = 1.0
			_:
				open_amount = 0.0
	if defeated:
		open_amount = 1.0
	var pivot := stage.drive_position
	draw_set_transform(pivot, angle, Vector2.ONE)
	var other_release: float = 0.0
	if _victory_progress >= 0.0 and defeated:
		other_release = clampf(_victory_progress / 0.28, 0.0, 1.0)
	_draw_deadbolt(-pivot, 0.0, phase != Encounter.Phase.CLAMPS, phase != Encounter.Phase.CLAMPS,
		encounter.broken_clamp, open_amount, defeated, other_release)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_deadbolt(shift: Vector2, spread: float, guns_dark: bool, exposed: bool, broken_clamp: int, open_amount: float, core_broken: bool, other_release: float = 0.0) -> void:
	var stage: LaunchRail = encounter.stage
	var drive_c: Vector2 = stage.drive_position + shift
	# Connecting hull beam between the parts.
	var beam := Rect2(104.0 + shift.x, 88.0 + shift.y, 152.0, 36.0)
	_panel(beam, Color("18263b"), OUTLINE, 6.0, 2)
	draw_rect(Rect2(beam.position.x + 5.0, beam.position.y + 3.0, beam.size.x - 10.0, 4.0), Color("2c4264"))
	draw_line(Vector2(beam.position.x + 8.0, beam.position.y + 20.0), Vector2(beam.end.x - 8.0, beam.position.y + 20.0), Color("0f1b2c"), 2.0)
	# Drive housing with its two blast plates.
	var house := Rect2(drive_c.x - 38.0, drive_c.y - 30.0, 76.0, 60.0)
	_panel(house, Color("1d2e47"), OUTLINE, 7.0, 3)
	draw_rect(Rect2(house.position.x + 5.0, house.position.y + 4.0, house.size.x - 10.0, 4.0), Color("3c587f"))
	draw_rect(Rect2(drive_c.x - 23.0, drive_c.y - 26.0, 46.0, 52.0), Color("0a1220"))
	if exposed:
		_draw_drive_core(drive_c, open_amount, core_broken)
		# Blast plates slide outward with the parting and opening.
		var plate_offset: float = 20.0 * open_amount
		_draw_drive_plate(Rect2(drive_c.x - 26.0 - plate_offset, drive_c.y - 24.0, 26.0, 48.0), false)
		_draw_drive_plate(Rect2(drive_c.x + plate_offset, drive_c.y - 24.0, 26.0, 48.0), true)
		# Drive health: nine 10-point segments under the housing.
		for i in 9:
			var lit: bool = not core_broken and encounter.drive_health > i * 10
			var seg := Rect2(drive_c.x - 29.0 + float(i) * 6.6, drive_c.y + 33.0, 5.2, 4.0)
			draw_rect(seg.grow(0.8), OUTLINE)
			draw_rect(seg, Color("ffd166") if lit else Color("263242"))
	else:
		# Phase 1: drive hidden behind a plain closed cowl, no hint of the gap.
		_panel(Rect2(drive_c.x - 22.0, drive_c.y - 22.0, 44.0, 44.0), Color("243652"), Color("0d1624"), 4.0, 2)
		draw_rect(Rect2(drive_c.x - 14.0, drive_c.y - 14.0, 28.0, 4.0), Color("34507a"))
	# Clamps.
	for i in 2:
		var pos: Vector2 = stage.clamp_positions[i] + shift + Vector2(-spread if i == 0 else spread, 0.0)
		var size: Vector2 = stage.clamp_size
		var dir: float = -1.0 if i == 0 else 1.0
		if i == broken_clamp:
			_draw_broken_clamp(pos, size, i == 0)
		elif other_release > 0.0:
			if other_release < 0.55:
				_draw_clamp(pos + Vector2(dir * 26.0 * other_release, 12.0 * other_release), size, i, true)
			else:
				_draw_broken_clamp(pos, size, i == 0)
		else:
			_draw_clamp(pos, size, i, guns_dark)


func _draw_drive_plate(rect: Rect2, right_half: bool) -> void:
	draw_rect(rect, Color("314b71"))
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 6.0), Color("5277ab"))
	draw_rect(Rect2(rect.position.x, rect.position.y, 4.0, rect.size.y), Color("446592"))
	draw_rect(Rect2(rect.position.x, rect.end.y - 5.0, rect.size.x, 5.0), Color("1a2a43"))
	draw_rect(rect, OUTLINE, false, 2.0)
	# Hazard notch at the meeting edge.
	var edge_x: float = rect.position.x if right_half else rect.end.x
	draw_rect(Rect2(edge_x - 3.0, rect.position.y + 16.0, 6.0, 16.0), Color("142235"))


func _draw_drive_core(at: Vector2, open_amount: float, broken_core: bool) -> void:
	var core := Rect2(at.x - 17.0, at.y - 22.0, 34.0, 44.0)
	if broken_core:
		draw_rect(core, Color("201a1a"))
		draw_rect(Rect2(at.x - 8.0, at.y - 10.0, 16.0, 20.0), Color("3a2a24"))
		draw_line(at + Vector2(-14, -16), at + Vector2(-2, 4), Color("ff9a3c"), 2.0)
		draw_line(at + Vector2(12, 14), at + Vector2(3, -4), Color("ffd166"), 2.0)
		draw_line(at + Vector2(8, -16), at + Vector2(-3, -12), Color("ff9a3c"), 1.5)
		return
	if open_amount <= 0.0:
		# Closed: a thin dark ember seam between the plates.
		draw_rect(Rect2(at.x - 1.5, at.y - 20.0, 3.0, 40.0), Color("5a3a26"))
		return
	draw_rect(core, Color("c65a24"))
	var inset := core.grow(-5.0)
	draw_rect(inset, Color("ff9f3f"))
	draw_rect(inset.grow(-7.0), Color("ffd166"))
	draw_rect(Rect2(at.x - 3.0, at.y - 9.0, 6.0, 18.0), Color("fff6d6"))
	# Bright inner edges to read as the exposed drive.
	draw_rect(Rect2(core.position.x, core.position.y, core.size.x, 2.0), Color("ffe7b0"))
	draw_rect(Rect2(core.position.x, core.end.y - 2.0, core.size.x, 2.0), Color("ffe7b0"))


func _draw_clamp(pos: Vector2, size: Vector2, index: int, guns_dark: bool) -> void:
	var rect := Rect2(pos - size / 2.0, size)
	_panel(rect, Color("2a3e5c") if not guns_dark else Color("21314a"), OUTLINE, 8.0, 3)
	# Light from upper left, dark lower/right thickness.
	_panel(Rect2(rect.position.x + 4.0, rect.position.y + 4.0, rect.size.x - 8.0, 10.0), Color("446590") if not guns_dark else Color("314a6c"), Color("0e1828"), 4.0, 1)
	draw_rect(Rect2(rect.position.x + 4.0, rect.end.y - 10.0, rect.size.x - 8.0, 6.0), Color("152236"))
	# Grip slot at the bottom where the clamp bites the rail.
	draw_rect(Rect2(pos.x - 10.0, pos.y + 12.0, 20.0, 28.0), Color("0a1320"))
	draw_rect(Rect2(pos.x - 14.0, pos.y + 14.0, 5.0, 26.0), Color("4d6f9a"))
	draw_rect(Rect2(pos.x + 9.0, pos.y + 14.0, 5.0, 26.0), Color("355078"))
	# Armor segments: six pips on the face, one per ~27 health.
	for k in 6:
		var lit: bool = encounter.clamp_health[index] > float(k) * float(encounter.stage.clamp_health) / 6.0
		var pip := Rect2(pos.x - 24.0 + float(k) * 8.2, pos.y - 22.0, 6.2, 5.0)
		draw_rect(pip.grow(0.8), OUTLINE)
		draw_rect(pip, Color("ffd166") if lit else Color("1a2a40"))
	# Hazard strip.
	for k in 4:
		draw_rect(Rect2(pos.x - 22.0 + float(k) * 12.0, pos.y - 12.0, 7.0, 4.0), Color("e8873a") if not guns_dark else Color("5c5040"))
	# Gun port at the bottom center.
	var port := Rect2(pos.x - 6.0, pos.y + size.y / 2.0 - 12.0, 12.0, 14.0)
	draw_rect(port.grow(1.5), OUTLINE)
	if guns_dark:
		draw_rect(port, Color("1a2636"))
		return
	var charge: float = _clamp_charge(index)
	var striking: bool = _clamp_striking(index)
	draw_rect(port, Color("3c2a24"))
	if striking:
		draw_rect(port, Color("ffe7ae"))
	elif charge > 0.0:
		draw_rect(Rect2(port.position.x, port.position.y, port.size.x, port.size.y * charge), Color("ff7a66"))
		draw_rect(Rect2(port.position.x + 3.0, port.position.y + 1.0, 6.0, maxf(port.size.y * charge - 2.0, 0.0)), Color("ffd166"))
	else:
		draw_circle(pos + Vector2(0.0, size.y / 2.0 - 5.0), 3.2, Color("ff7a66"))


func _clamp_charge(index: int) -> float:
	for stripe in encounter.stripes:
		if stripe.source == &"clamp" and stripe.owner_id == index:
			var age: int = encounter.ticks - stripe.start_tick
			if age < encounter.stage.stripe_warning_ticks:
				return clampf(float(age) / float(maxi(encounter.stage.stripe_warning_ticks, 1)), 0.0, 1.0)
	return 0.0


func _clamp_striking(index: int) -> bool:
	for stripe in encounter.stripes:
		if stripe.source == &"clamp" and stripe.owner_id == index:
			var age: int = encounter.ticks - stripe.start_tick
			if age >= encounter.stage.stripe_warning_ticks and age < encounter.stage.stripe_warning_ticks + encounter.stage.stripe_strike_ticks:
				return true
	return false


func _draw_broken_clamp(pos: Vector2, size: Vector2, left_side: bool) -> void:
	# The broken clamp hangs open away from the rail, dark, with a jagged edge.
	var dir: float = -1.0 if left_side else 1.0
	var center: Vector2 = pos + Vector2(dir * 16.0, 22.0)
	var rect := Rect2(center - size / 2.0, size)
	_panel(rect, Color("18263a"), OUTLINE, 8.0, 3)
	# Jagged torn inner edge.
	var inner_x: float = rect.end.x if left_side else rect.position.x
	for k in 4:
		var y: float = rect.position.y + 8.0 + float(k) * 18.0
		var tip_x: float = inner_x - dir * 10.0
		var tri := PackedVector2Array([
			Vector2(inner_x, y), Vector2(tip_x, y + 9.0), Vector2(inner_x, y + 18.0),
		])
		draw_colored_polygon(tri, Color("18263a"))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2]]), Color("ffd166"), 1.6)
	# A couple of dead cables/hinges.
	draw_line(center + Vector2(dir * 22.0, -26.0), center + Vector2(dir * 34.0, -36.0), Color("3f5d86"), 3.0)
	draw_line(center + Vector2(dir * 8.0, -32.0), center + Vector2(dir * 2.0, -42.0), Color("e8873a"), 2.0)


func _draw_gap_marker(center_x: float, top: float, width: float) -> void:
	var half: float = width / 2.0
	var bottom: float = Encounter.ARENA.y
	var left: float = center_x - half
	# Safe lane: faint mint wash and solid edge lines, never hatched.
	draw_rect(Rect2(left, top, width, bottom - top), Color(MINT.r, MINT.g, MINT.b, 0.13))
	draw_line(Vector2(left, top), Vector2(left, bottom), Color(MINT.r, MINT.g, MINT.b, 0.9), 3.0)
	draw_line(Vector2(left + width, top), Vector2(left + width, bottom), Color(MINT.r, MINT.g, MINT.b, 0.9), 3.0)
	# Downward chevrons inside the lane mark the safe place to stand.
	for k in 7:
		var cy: float = top + 34.0 + float(k) * 70.0
		if cy > bottom - 12.0:
			break
		draw_polyline(PackedVector2Array([
			Vector2(center_x - 13.0, cy - 7.0), Vector2(center_x, cy + 5.0), Vector2(center_x + 13.0, cy - 7.0),
		]), Color(MINT.r, MINT.g, MINT.b, 0.85), 3.0)
	# Cap marker at the top of the zone.
	draw_line(Vector2(left, top), Vector2(left + width, top), Color(MINT.r, MINT.g, MINT.b, 0.9), 2.0)


## During the falling wall the safe gap is unhatched mint brackets at the wall's
## current row: low clutter, and the same safe language as the warning marker.
func _draw_wall_gap_brackets(center_x: float, width: float) -> void:
	var wall_y: float = encounter.stage.drive_wall_start_y
	for shot in encounter.enemy_shots:
		if shot.kind == &"wall":
			wall_y = maxf(wall_y, shot.position.y)
			break
	var left: float = center_x - width / 2.0
	var right: float = center_x + width / 2.0
	var top: float = wall_y - 9.0
	var bottom: float = wall_y + 9.0
	var mint := Color(MINT.r, MINT.g, MINT.b, 0.95)
	var dark := Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.9)
	for side in 2:
		var edge_x: float = left if side == 0 else right
		var tick: float = 7.0 if side == 0 else -7.0
		var path := PackedVector2Array([
			Vector2(edge_x + tick, top), Vector2(edge_x, top),
			Vector2(edge_x, bottom), Vector2(edge_x + tick, bottom),
		])
		draw_polyline(path, dark, 4.5)
		draw_polyline(path, mint, 2.2)
	# One small downward pip in the gap centre, also unhatched.
	var pip := PackedVector2Array([
		Vector2(center_x - 6.0, wall_y - 4.0), Vector2(center_x, wall_y + 3.0),
		Vector2(center_x + 6.0, wall_y - 4.0),
	])
	draw_polyline(pip, dark, 4.5)
	draw_polyline(pip, mint, 2.2)


# ---- enemies ---------------------------------------------------------------

func _draw_enemies() -> void:
	for enemy in encounter.enemies:
		match enemy.kind:
			&"scout":
				_draw_scout(enemy)
			&"sentry":
				_draw_sentry(enemy)
			&"skiff":
				_draw_skiff(enemy)
			&"battery":
				_draw_battery(enemy)


func _draw_scout(enemy: Encounter.Enemy) -> void:
	_draw_scout_shape(enemy.position, enemy.size.x / 2.0)


func _draw_scout_shape(c: Vector2, s: float) -> void:
	var hull := PackedVector2Array([
		c + Vector2(0.0, s), c + Vector2(s * 0.9, -s * 0.55), c + Vector2(0.0, -s * 0.1), c + Vector2(-s * 0.9, -s * 0.55),
	])
	draw_colored_polygon(hull, SCOUT)
	var closed := PackedVector2Array(hull)
	closed.append(hull[0])
	draw_polyline(closed, OUTLINE, 2.5)
	# Dark center slit and wing tips give the dart a face.
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, s - 5), c + Vector2(4, -2), c + Vector2(0, -4), c + Vector2(-4, -2)]), SCOUT_DARK)
	draw_line(c + Vector2(-s * 0.75, -s * 0.45), c + Vector2(-s * 0.2, -s * 0.15), SCOUT_DARK, 2.0)
	draw_line(c + Vector2(s * 0.75, -s * 0.45), c + Vector2(s * 0.2, -s * 0.15), SCOUT_DARK, 2.0)


func _draw_sentry(enemy: Encounter.Enemy) -> void:
	var c: Vector2 = enemy.position
	var s: float = enemy.size.x / 2.0
	var body := PackedVector2Array([
		c + Vector2(-s * 0.7, -s), c + Vector2(s * 0.7, -s), c + Vector2(s, -s * 0.4),
		c + Vector2(s, s * 0.5), c + Vector2(s * 0.55, s), c + Vector2(-s * 0.55, s),
		c + Vector2(-s, s * 0.5), c + Vector2(-s, -s * 0.4),
	])
	draw_colored_polygon(body, SENTRY)
	# Top-left light face and darker lower edge.
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.7, -s), c + Vector2(s * 0.7, -s), c + Vector2(s * 0.8, -s * 0.45), c + Vector2(-s * 0.8, -s * 0.45),
	]), Color("e3c6d4"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.55, s), c + Vector2(s * 0.55, s), c + Vector2(s, s * 0.5), c + Vector2(-s, s * 0.5),
	]), SENTRY_DARK)
	var closed := PackedVector2Array(body)
	closed.append(body[0])
	draw_polyline(closed, OUTLINE, 2.5)
	# Muzzle port.
	var muzzle := c + Vector2(0.0, s * 0.55)
	draw_rect(Rect2(muzzle.x - 4.0, muzzle.y - 2.0, 8.0, 8.0), OUTLINE)
	draw_rect(Rect2(muzzle.x - 2.5, muzzle.y - 1.0, 5.0, 6.0), SENTRY_DARK)
	# Eye lens.
	draw_circle(c + Vector2(0.0, -s * 0.15), 4.5, OUTLINE)
	draw_circle(c + Vector2(0.0, -s * 0.15), 2.5, ENEMY_SHOT)
	_draw_sentry_warning(enemy)


func _draw_sentry_warning(enemy: Encounter.Enemy) -> void:
	if not enemy.flashing:
		return
	var c: Vector2 = enemy.position
	var total: int = encounter.stage.sentry_flash_ticks
	var elapsed: int = clampi(encounter.ticks - enemy.flash_start_tick, 0, total)
	var fraction: float = float(elapsed) / float(maxi(total, 1))
	# Locked aim line (dashed) from the sentry along the locked direction.
	var direction: Vector2 = enemy.lock_direction
	if direction.length_squared() > 0.0001:
		var reach: float = 760.0
		_draw_dashed(c + direction * 14.0, c + direction * reach, Color(ENEMY_SHOT.r, ENEMY_SHOT.g, ENEMY_SHOT.b, 0.65), 2.0, 8.0, 7.0)
	# Charge arc around the body grows through the 0.6 s flash.
	draw_arc(c, 24.0, -PI / 2.0, -PI / 2.0 + TAU, 40, Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.7), 5.0)
	draw_arc(c, 24.0, -PI / 2.0, -PI / 2.0 + TAU * fraction, 40, FILL_EDGE, 3.0)
	var muzzle: Vector2 = c + Vector2(0.0, enemy.size.y / 2.0 + 2.0)
	draw_circle(muzzle, 2.0 + 4.0 * fraction, ENEMY_SHOT)
	draw_circle(muzzle, 1.0 + 2.0 * fraction, ENEMY_SHOT_HI)


func _draw_battery(enemy: Encounter.Enemy) -> void:
	var c: Vector2 = enemy.position
	var s: float = enemy.size.x / 2.0
	# Base sled.
	draw_rect(Rect2(c.x - s, c.y + s - 12.0, s * 2.0, 12.0), BATTERY_DARK)
	# Two coil fins and the gun housing.
	draw_rect(Rect2(c.x - s, c.y - s, 10.0, s * 2.0 - 10.0), BATTERY)
	draw_rect(Rect2(c.x + s - 10.0, c.y - s, 10.0, s * 2.0 - 10.0), BATTERY)
	draw_rect(Rect2(c.x - s + 8.0, c.y - s + 6.0, s * 2.0 - 16.0, s * 2.0 - 18.0), BATTERY_DARK)
	draw_rect(Rect2(c.x - s, c.y - s, s * 2.0, 4.0), Color("b6c6e0"))
	# Outline.
	draw_rect(Rect2(c.x - s, c.y - s, s * 2.0, s * 2.0), OUTLINE, false, 2.5)
	draw_line(Vector2(c.x - s + 10.0, c.y - s + 4.0), Vector2(c.x - s + 10.0, c.y + s - 12.0), OUTLINE, 2.0)
	draw_line(Vector2(c.x + s - 10.0, c.y - s + 4.0), Vector2(c.x + s - 10.0, c.y + s - 12.0), OUTLINE, 2.0)
	# Gun port at the bottom.
	var muzzle := Vector2(c.x, c.y + s - 6.0)
	draw_rect(Rect2(muzzle.x - 5.0, muzzle.y - 2.0, 10.0, 8.0), OUTLINE)
	var charging: float = _battery_charge(enemy)
	draw_rect(Rect2(muzzle.x - 3.0, muzzle.y - 1.0, 6.0, 8.0), ENEMY_SHOT if charging > 0.0 else BATTERY_DARK)
	if charging > 0.0:
		draw_rect(Rect2(muzzle.x - 3.0, muzzle.y + 7.0 - 8.0 * charging, 6.0, 8.0 * charging), FILL_EDGE)


func _battery_charge(enemy: Encounter.Enemy) -> float:
	for stripe in encounter.stripes:
		if stripe.source == &"battery" and stripe.owner_id == enemy.id:
			var age: int = encounter.ticks - stripe.start_tick
			if age < encounter.stage.stripe_warning_ticks:
				return clampf(float(age) / float(encounter.stage.stripe_warning_ticks), 0.0, 1.0)
	return 0.0


func _draw_skiff(enemy: Encounter.Enemy) -> void:
	var c: Vector2 = enemy.position
	var s: float = enemy.size.x / 2.0
	# Side pods.
	draw_rect(Rect2(c.x - s, c.y - s * 0.55, 12.0, s * 1.1), SKIFF_DARK)
	draw_rect(Rect2(c.x + s - 12.0, c.y - s * 0.55, 12.0, s * 1.1), SKIFF_DARK)
	# Central cargo hull.
	var body := PackedVector2Array([
		c + Vector2(-s * 0.72, -s * 0.8), c + Vector2(s * 0.72, -s * 0.8),
		c + Vector2(s * 0.8, -s * 0.45), c + Vector2(s * 0.8, s * 0.45),
		c + Vector2(s * 0.6, s * 0.8), c + Vector2(-s * 0.6, s * 0.8),
		c + Vector2(-s * 0.8, s * 0.45), c + Vector2(-s * 0.8, -s * 0.45),
	])
	draw_colored_polygon(body, SKIFF)
	draw_rect(Rect2(c.x - s * 0.68, c.y - s * 0.74, s * 1.36, 4.0), Color("aeb9d6"))
	draw_rect(Rect2(c.x - s * 0.62, c.y + s * 0.55, s * 1.24, 5.0), SKIFF_DARK)
	var closed := PackedVector2Array(body)
	closed.append(body[0])
	draw_polyline(closed, OUTLINE, 2.5)
	draw_rect(Rect2(c.x - s + 1.0, c.y - s * 0.55, 12.0, s * 1.1), OUTLINE, false, 2.0)
	draw_rect(Rect2(c.x + s - 13.0, c.y - s * 0.55, 12.0, s * 1.1), OUTLINE, false, 2.0)
	# Marked hollow cargo ring, hinting at the cell inside.
	draw_arc(c + Vector2(0.0, -2.0), 9.5, 0.0, TAU, 20, OUTLINE, 5.0)
	draw_arc(c + Vector2(0.0, -2.0), 9.5, 0.0, TAU, 20, CARGO, 2.5)
	# Thruster nubs.
	draw_rect(Rect2(c.x - s * 0.5, c.y + s * 0.8, 8.0, 4.0), OUTLINE)
	draw_rect(Rect2(c.x + s * 0.5 - 8.0, c.y + s * 0.8, 8.0, 4.0), OUTLINE)


# ---- friendly shots, fighter and cells --------------------------------------

func _draw_friendly_shots() -> void:
	for shot in encounter.friendly_shots:
		var direction: Vector2 = shot.velocity.normalized()
		_draw_friendly_shot(encounter.fighter.shape, shot.diagonal, shot.position, direction)


func _draw_friendly_shot(shape: StringName, diagonal: bool, at: Vector2, direction: Vector2) -> void:
	if diagonal:
		if shape == &"latch":
			_draw_orchid_dart(at, direction)
		else:
			_draw_jade_rocket(at, direction)
	elif shape == &"latch":
		_draw_ion_spear(at, direction)
	else:
		_draw_solar_lance(at, direction)


## Latch forward: bright cyan arrowhead energy spear, thin short trail.
func _draw_ion_spear(at: Vector2, direction: Vector2) -> void:
	var perp := Vector2(-direction.y, direction.x)
	draw_line(at - direction * 21.0, at - direction * 6.0, Color(BLUE_TRAIL.r, BLUE_TRAIL.g, BLUE_TRAIL.b, 0.55), 2.4)
	draw_line(at - direction * 14.0, at - direction * 4.0, Color(BLUE_CORE.r, BLUE_CORE.g, BLUE_CORE.b, 0.5), 1.2)
	var arrow := PackedVector2Array([
		at + direction * 15.0, at - direction * 9.0 + perp * 6.5,
		at - direction * 2.5, at - direction * 9.0 - perp * 6.5,
	])
	draw_colored_polygon(arrow, BLUE)
	_closed_stroke(arrow, OUTLINE, 2.0)
	var core := PackedVector2Array([
		at + direction * 9.5, at - direction * 3.0 + perp * 2.4,
		at + direction * 0.5, at - direction * 3.0 - perp * 2.4,
	])
	draw_colored_polygon(core, BLUE_CORE)


## Sweeper forward: pointed gold Solar Lance bolt.
func _draw_solar_lance(at: Vector2, direction: Vector2) -> void:
	var perp := Vector2(-direction.y, direction.x)
	draw_line(at - direction * 13.0, at - direction * 7.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.45), 2.0)
	var bolt := PackedVector2Array([
		at + direction * 12.0, at + direction * 3.0 + perp * 2.8,
		at - direction * 8.0, at + direction * 3.0 - perp * 2.8,
	])
	draw_colored_polygon(bolt, GOLD)
	_closed_stroke(bolt, OUTLINE, 2.0)
	draw_line(at + direction * 8.0, at - direction * 3.0, GOLD_CORE, 1.6)


## Latch side dart: violet Orchid chevron with two short echo chevrons.
func _draw_orchid_dart(at: Vector2, direction: Vector2) -> void:
	var perp := Vector2(-direction.y, direction.x)
	for k in range(2, 0, -1):
		var c: Vector2 = at - direction * (7.0 * float(k))
		var scale: float = 1.0 - 0.18 * float(k)
		var echo := PackedVector2Array([
			c - direction * 4.0 * scale + perp * 6.0 * scale, c + direction * 6.5 * scale,
			c - direction * 4.0 * scale - perp * 6.0 * scale,
		])
		draw_polyline(echo, Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.55), 4.0)
		draw_polyline(echo, Color(VIOLET.r, VIOLET.g, VIOLET.b, 0.62 - 0.16 * float(k)), 2.0)
	var dart := PackedVector2Array([
		at - direction * 4.5 + perp * 6.5, at + direction * 7.0, at - direction * 4.5 - perp * 6.5,
	])
	draw_polyline(dart, OUTLINE, 5.2)
	draw_polyline(dart, VIOLET, 2.6)
	draw_line(at + direction * 4.5, at - direction * 1.5, ORCHID_HI, 1.1)


## Sweeper side shot: small jade rocket with a short mint exhaust flame.
func _draw_jade_rocket(at: Vector2, direction: Vector2) -> void:
	var perp := Vector2(-direction.y, direction.x)
	draw_line(at - direction * 5.0, at - direction * 14.0, Color(MINT.r, MINT.g, MINT.b, 0.65), 2.4)
	draw_line(at - direction * 6.0, at - direction * 11.0, Color(0.9, 1.0, 0.97, 0.8), 1.2)
	draw_circle(at - direction * 12.5, 1.8, Color(MINT.r, MINT.g, MINT.b, 0.65))
	draw_circle(at - direction * 17.0, 1.2, Color(MINT.r, MINT.g, MINT.b, 0.35))
	var body := PackedVector2Array([
		at + direction * 8.5, at + direction * 1.5 + perp * 2.9,
		at - direction * 5.0 + perp * 2.5, at - direction * 5.0 - perp * 2.5,
		at + direction * 1.5 - perp * 2.9,
	])
	draw_colored_polygon(body, JADE)
	_closed_stroke(body, OUTLINE, 1.8)
	draw_colored_polygon(PackedVector2Array([
		at + direction * 7.5, at + direction * 2.8 + perp * 1.8, at + direction * 2.8 - perp * 1.8,
	]), Color("e6fff6"))
	draw_line(at - direction * 1.0, at - direction * 4.0, Color("3aa98c"), 1.2)


func _draw_fighter() -> void:
	_draw_ship(encounter.ship, encounter.fighter, encounter.rank, encounter.immune_ticks > 0, true, float(encounter.ticks))


## Draws a craft at game size. With lit=false the outline reads but lamps are out.
func _draw_ship(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool, ticks_now: float) -> void:
	var core_radius: float = encounter.stage.hit_radius if encounter != null else 8.0
	if fighter.shape == &"latch":
		_draw_latch_craft(at, fighter, gun_rank, immune, lit, ticks_now, core_radius)
	else:
		_draw_sweeper_craft(at, fighter, gun_rank, immune, lit, ticks_now, core_radius)


func _draw_latch_craft(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool,
		ticks_now: float, core_radius: float) -> void:
	var hull_color: Color = fighter.hull_color if lit else Color("18263b")
	var accent: Color = fighter.accent_color if lit else Color("564337")
	var line: Color = IVORY if immune else (OUTLINE if lit else Color("8fa6c4"))
	var hull_pts: PackedVector2Array = _shift_points(_latch_hull_points(), at)
	var bridge_pts: PackedVector2Array = _shift_points(_latch_bridge_points(), at)
	var left_prong: PackedVector2Array = _shift_points(_latch_prong_points(true), at)
	var right_prong: PackedVector2Array = _shift_points(_latch_prong_points(false), at)
	var pulse: float = 0.5 + 0.5 * sin(ticks_now * 0.35)
	if lit and not immune:
		# Teal twin engine trails below the two tail nozzles.
		for ex: float in [-7.5, 7.5]:
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(ex - 2.6, 24.0), at + Vector2(ex + 2.6, 24.0),
				at + Vector2(ex + 1.3, 27.5), at + Vector2(ex, 31.0 + 2.0 * pulse),
				at + Vector2(ex - 1.3, 27.5),
			]), Color(MINT.r, MINT.g, MINT.b, 0.92))
			draw_line(at + Vector2(ex, 25.0), at + Vector2(ex, 28.0 + 1.4 * pulse),
				Color(0.92, 1.0, 0.97, 0.9), 1.3)
	if immune:
		_closed_stroke(hull_pts, line, 2.2)
		_closed_stroke(left_prong, line, 2.0)
		_closed_stroke(right_prong, line, 2.0)
		_closed_stroke(bridge_pts, line, 2.0)
		_draw_latch_guns(at, gun_rank, false, true, line)
		if gun_rank >= 2:
			for px: float in [-20.0, 20.0]:
				draw_arc(at + Vector2(px, -2.0), 2.6, 0.0, TAU, 12, line, 1.6)
		_draw_ship_core(at, core_radius, true, false)
		return
	# Angular swept-wing hull, lit upper-left and shaded lower-right.
	draw_colored_polygon(hull_pts, hull_color)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(11, -8), at + Vector2(23, 4), at + Vector2(27, 14),
		at + Vector2(14, 17), at + Vector2(9, 7),
	]), hull_color.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-14, 17), at + Vector2(-11, 24), at + Vector2(11, 24),
		at + Vector2(14, 17), at + Vector2(8, 20.5), at + Vector2(-8, 20.5),
	]), hull_color.darkened(0.32))
	draw_line(at + Vector2(-12, -6.5), at + Vector2(-22.5, 3.5), hull_color.lightened(0.35), 1.8)
	# Ivory-orange rescue stripes on both wings and the tail.
	var right_accent: Color = accent.darkened(0.1)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-25, 8), at + Vector2(-22, 7), at + Vector2(-18.5, 15.5), at + Vector2(-21.5, 16.5),
	]), accent)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-20, 3.8), at + Vector2(-17, 2.8), at + Vector2(-13.5, 11.5), at + Vector2(-16.5, 12.5),
	]), accent)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(25, 8), at + Vector2(22, 7), at + Vector2(18.5, 15.5), at + Vector2(21.5, 16.5),
	]), right_accent)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(20, 3.8), at + Vector2(17, 2.8), at + Vector2(13.5, 11.5), at + Vector2(16.5, 12.5),
	]), right_accent)
	draw_rect(Rect2(at.x - 6.5, at.y + 14.5, 13.0, 4.0), accent)
	draw_rect(Rect2(at.x - 6.5, at.y + 17.5, 13.0, 1.0), accent.darkened(0.3))
	_closed_stroke(hull_pts, line, 2.4)
	# Two slim fork-nose accelerator prongs with a teal accelerator slot.
	for side_i in 2:
		var is_left: bool = side_i == 0
		var side: float = -1.0 if is_left else 1.0
		var prong: PackedVector2Array = left_prong if is_left else right_prong
		draw_colored_polygon(prong, hull_color if is_left else hull_color.darkened(0.14))
		if is_left:
			draw_line(at + Vector2(-12.4, -10.0), at + Vector2(-11.7, -26.5), hull_color.lightened(0.32), 1.2)
		else:
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(8.6, -9.0), at + Vector2(10.6, -9.0),
				at + Vector2(10.2, -31.0), at + Vector2(8.6, -26.0),
			]), hull_color.darkened(0.32))
		if lit:
			draw_line(at + Vector2(side * 10.9, -12.0), at + Vector2(side * 10.9, -23.0),
				Color(MINT.r, MINT.g, MINT.b, 0.9), 1.4)
		_closed_stroke(prong, line, 2.1)
	# Joined central bridge across the prong bases.
	draw_colored_polygon(bridge_pts, hull_color.lightened(0.08))
	draw_line(at + Vector2(-12.5, -10.0), at + Vector2(12.5, -10.0), hull_color.lightened(0.4), 1.2)
	draw_line(at + Vector2(-10.0, -5.0), at + Vector2(10.0, -5.0), hull_color.darkened(0.35), 1.4)
	_closed_stroke(bridge_pts, line, 2.2)
	# Rank 2+ side dart ports sit on the wing edges at the diagonal shot offsets.
	if gun_rank >= 2:
		for px: float in [-20.0, 20.0]:
			draw_circle(at + Vector2(px, -2.0), 3.6, line)
			draw_circle(at + Vector2(px, -2.0), 2.2, VIOLET if lit else Color("263247"))
			if lit:
				draw_circle(at + Vector2(px - 0.6, -2.6), 0.8, ORCHID_HI)
	# Two dark tail nozzles over the engine trail roots.
	for nx: float in [-7.5, 7.5]:
		draw_rect(Rect2(at.x + nx - 2.8, at.y + 21.0, 5.6, 4.2), OUTLINE)
		draw_rect(Rect2(at.x + nx - 1.8, at.y + 21.0, 3.6, 3.2), SWEEPER_STEEL if lit else Color("1b2b40"))
	_draw_latch_guns(at, gun_rank, lit, false, line)
	_draw_ship_core(at, core_radius, false, lit)


func _draw_latch_guns(at: Vector2, gun_rank: int, lit: bool, hollow: bool, line: Color) -> void:
	if gun_rank >= 3:
		for cx: float in [-4.0, 4.0]:
			_draw_cannon(at, cx, -27.0, -8.0, 3.0, BLUE, BLUE_CORE, lit, hollow, line)
	else:
		_draw_cannon(at, 0.0, -27.0, -8.0, 5.2, BLUE, BLUE_CORE, lit, hollow, line)


func _draw_sweeper_craft(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool,
		ticks_now: float, core_radius: float) -> void:
	var hull_color: Color = fighter.hull_color if lit else Color("18263b")
	var accent: Color = fighter.accent_color if lit else Color("564337")
	var line: Color = IVORY if immune else (OUTLINE if lit else Color("8fa6c4"))
	var pulse: float = 0.5 + 0.5 * sin(ticks_now * 0.35)
	var hull_pts: PackedVector2Array = _shift_points(_sweeper_hull_points(), at)
	var bumper_pts: PackedVector2Array = _shift_points(_sweeper_bumper_points(), at)
	var left_house: PackedVector2Array = _shift_points(_sweeper_housing_points(-12.0), at)
	var right_house: PackedVector2Array = _shift_points(_sweeper_housing_points(12.0), at)
	if lit and not immune:
		for ex: float in [-9.0, 9.0]:
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(ex - 3.0, 27.0), at + Vector2(ex + 3.0, 27.0),
				at + Vector2(ex + 1.5, 29.0), at + Vector2(ex, 31.0 + 1.5 * pulse),
				at + Vector2(ex - 1.5, 29.0),
			]), Color(GOLD.r, GOLD.g, GOLD.b, 0.8))
	if immune:
		_closed_stroke(hull_pts, line, 2.2)
		_closed_stroke(bumper_pts, line, 2.0)
		_closed_stroke(left_house, line, 2.0)
		_closed_stroke(right_house, line, 2.0)
		_draw_sweeper_guns(at, gun_rank, false, true, line)
		if gun_rank >= 2:
			for px: float in [-20.0, 20.0]:
				draw_arc(at + Vector2(px, -2.0), 2.6, 0.0, TAU, 12, line, 1.6)
		_draw_ship_core(at, core_radius, true, false)
		return
	# Blunt chunky industrial hull with upper-left light and dark lower edges.
	draw_colored_polygon(hull_pts, hull_color)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-20, -12), at + Vector2(20, -12), at + Vector2(23, -7), at + Vector2(-23, -7),
	]), hull_color.lightened(0.26))
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(23, -7), at + Vector2(25, -5), at + Vector2(25, 14),
		at + Vector2(21, 19), at + Vector2(19, 14), at + Vector2(19, -4),
	]), hull_color.darkened(0.18))
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-18, 25), at + Vector2(18, 25), at + Vector2(23, 19),
		at + Vector2(19, 16), at + Vector2(-19, 16), at + Vector2(-23, 19),
	]), hull_color.darkened(0.32))
	draw_line(at + Vector2(-24, -4), at + Vector2(-24, 14), hull_color.lightened(0.35), 1.4)
	# Industrial orange blocks across the rear plate.
	for bx: float in [-14.0, -3.5, 8.0]:
		var block_color: Color = accent if bx < 0.0 else accent.darkened(0.08)
		draw_rect(Rect2(at.x + bx, at.y + 13.5, 6.0, 3.5), block_color)
	_closed_stroke(hull_pts, line, 2.4)
	# Twin chunky thruster blocks over the exhaust roots.
	for tx: float in [-13.0, 5.0]:
		var t_rect := Rect2(at.x + tx, at.y + 20.0, 8.0, 7.0)
		draw_rect(t_rect.grow(1.2), line)
		draw_rect(t_rect, SWEEPER_STEEL if lit else Color("1b2b40"))
		draw_rect(Rect2(t_rect.position.x + 1.5, t_rect.position.y + 3.0, 5.0, 3.0),
			OUTLINE if lit else Color("0e1828"))
	# Side micro-rocket pods (rank 2+), ports exactly at offsets +-20, -2.
	if gun_rank >= 2:
		for side_i in 2:
			var dir: float = -1.0 if side_i == 0 else 1.0
			var pod_x: float = at.x - 25.0 if side_i == 0 else at.x + 17.0
			var pod := Rect2(pod_x, at.y - 8.0, 8.0, 12.0)
			draw_rect(pod.grow(1.2), line)
			draw_rect(pod, SWEEPER_STEEL if lit else Color("1b2b40"))
			draw_rect(Rect2(pod.position.x, pod.position.y, pod.size.x, 2.0),
				Color("3b516e") if lit else Color("243448"))
			draw_circle(at + Vector2(dir * 20.0, -2.0), 3.4, line)
			draw_circle(at + Vector2(dir * 20.0, -2.0), 2.0, JADE if lit else Color("263247"))
			if lit:
				draw_circle(at + Vector2(dir * 20.0 - 0.5, -2.6), 0.7, Color("e6fff6"))
	# Blunt front bumper plate joining the two housings.
	draw_colored_polygon(bumper_pts, hull_color.lightened(0.12))
	draw_line(at + Vector2(-18, -14), at + Vector2(18, -14), hull_color.lightened(0.45), 1.4)
	draw_line(at + Vector2(-19, -9), at + Vector2(19, -9), hull_color.darkened(0.35), 1.5)
	_closed_stroke(bumper_pts, line, 2.2)
	# Two spaced gun housings.
	for i in 2:
		var hp: PackedVector2Array = left_house if i == 0 else right_house
		var cx: float = -12.0 if i == 0 else 12.0
		draw_colored_polygon(hp, hull_color.darkened(0.06 if i == 0 else 0.14))
		draw_line(at + Vector2(cx - 4.0, -20.0), at + Vector2(cx + 4.0, -20.0),
			hull_color.lightened(0.35 if i == 0 else 0.2), 1.2)
		draw_rect(Rect2(at.x + cx - 6.0, at.y - 12.0, 12.0, 2.0), hull_color.darkened(0.3))
		_closed_stroke(hp, line, 2.2)
	_draw_sweeper_guns(at, gun_rank, lit, false, line)
	_draw_ship_core(at, core_radius, false, lit)


func _draw_sweeper_guns(at: Vector2, gun_rank: int, lit: bool, hollow: bool, line: Color) -> void:
	if gun_rank >= 3:
		for cx: float in [-15.0, -9.0, 9.0, 15.0]:
			_draw_sweeper_port(at, cx, 2.6, 3.2, lit, hollow, line)
			_draw_cannon(at, cx, -27.0, -19.0, 2.6, GOLD, GOLD_CORE, lit, hollow, line)
	else:
		for cx: float in [-12.0, 12.0]:
			_draw_sweeper_port(at, cx, 3.6, 4.4, lit, hollow, line)
			_draw_cannon(at, cx, -27.0, -19.0, 3.8, GOLD, GOLD_CORE, lit, hollow, line)


func _draw_sweeper_port(at: Vector2, cx: float, inner_r: float, outer_r: float,
		lit: bool, hollow: bool, line: Color) -> void:
	var base: Vector2 = at + Vector2(cx, -19.5)
	if hollow:
		draw_arc(base, outer_r, 0.0, TAU, 14, line, 1.6)
		return
	draw_circle(base, outer_r, line)
	draw_circle(base, inner_r, GOLD if lit else Color("263247"))
	if lit:
		draw_circle(base + Vector2(-inner_r * 0.3, -inner_r * 0.3), inner_r * 0.35, GOLD_CORE)


func _draw_cannon(at: Vector2, cx: float, top_y: float, bottom_y: float, width: float,
		lit_color: Color, core_color: Color, lit: bool, hollow: bool, line_color: Color) -> void:
	var rect := Rect2(at.x + cx - width / 2.0, at.y + top_y, width, bottom_y - top_y)
	if hollow:
		draw_rect(rect, line_color, false, 1.8)
		return
	draw_rect(rect.grow(1.2), line_color)
	draw_rect(rect, lit_color if lit else Color("263247"))
	if lit:
		draw_rect(Rect2(rect.position.x + 0.7, rect.position.y + 1.0, maxf(1.2, width * 0.32), rect.size.y - 4.0), core_color)
		draw_rect(Rect2(rect.position.x, rect.position.y, width, 1.8), core_color)


func _draw_ship_core(at: Vector2, core_radius: float, immune: bool, lit: bool) -> void:
	if immune:
		# Hollow immune state: outline only, with the same bright center ring.
		draw_arc(at, 34.0, 0.0, TAU, 32, Color(IVORY.r, IVORY.g, IVORY.b, 0.8), 1.8)
		draw_arc(at, core_radius + 1.0, 0.0, TAU, 24, CORE, 2.2)
		draw_arc(at, core_radius - 2.0, 0.0, TAU, 20, Color(CORE.r, CORE.g, CORE.b, 0.55), 1.4)
	elif lit:
		draw_circle(at, core_radius + 2.0, OUTLINE)
		draw_circle(at, core_radius, CORE)
		draw_circle(at + Vector2(-2.0, -2.0), 3.0, Color("fff6c8"))
	else:
		# Lamps out: visible outline ring and dark core.
		draw_circle(at, core_radius + 2.0, Color("0b1422"))
		draw_circle(at, core_radius, Color("22344d"))
		draw_arc(at, core_radius + 1.0, 0.0, TAU, 24, Color("8fa6c4"), 1.6)


func _draw_cells() -> void:
	for cell in encounter.cells:
		_draw_cell(cell, float(encounter.ticks))


func _draw_cell(cell: Encounter.Cell, ticks_now: float) -> void:
	var p: Vector2 = cell.position
	var ready: bool = int(ticks_now) - cell.born_tick >= encounter.stage.cell_collect_delay
	var spin: float = ticks_now * 0.09
	var col: Color = CELL if ready else Color(CELL.r, CELL.g, CELL.b, 0.55)
	var diamond := PackedVector2Array()
	for i in 4:
		var angle: float = spin + float(i) * PI / 2.0
		diamond.append(p + Vector2(cos(angle), sin(angle)) * 11.0)
	diamond.append(diamond[0])
	draw_polyline(diamond, OUTLINE, 5.0)
	draw_polyline(diamond, col, 2.5)
	if ready:
		draw_arc(p, 15.0, spin + PI, spin + PI * 1.5, 6, Color(CELL.r, CELL.g, CELL.b, 0.7), 1.5)
	else:
		draw_arc(p, 15.0, spin, spin + PI * 0.6, 6, Color(CELL.r, CELL.g, CELL.b, 0.45), 1.2)


# ---- enemy shots and effects -----------------------------------------------

func _draw_enemy_shots() -> void:
	for shot in encounter.enemy_shots:
		_draw_enemy_shot(shot.position, shot.radius)


func _draw_enemy_shot(at: Vector2, radius: float) -> void:
	draw_circle(at, radius + 2.5, ENEMY_SHOT_EDGE)
	draw_circle(at, radius, ENEMY_SHOT)
	draw_circle(at + Vector2(-radius * 0.3, -radius * 0.3), radius * 0.28, ENEMY_SHOT_HI)


func _draw_effects_layer(layer: StringName) -> void:
	for fx in effects:
		if fx.kind == layer:
			_draw_effect(layer, fx)


func _draw_effect(kind: StringName, fx: Dictionary) -> void:
	var pos: Vector2 = fx.pos
	var ttl: int = int(fx.ttl)
	var max_ttl: int = int(fx.max_ttl)
	var t: float = 1.0 - float(ttl) / float(max_ttl)
	var fade: float = 1.0 - t
	match kind:
		&"spark":
			var base_size: float = float(fx.get("size", 5.0))
			var radius: float = base_size + 4.5 * t
			var bright := Color(1.0, 0.98, 0.88, fade)
			var dark := Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.9 * fade)
			for i in 4:
				var angle: float = float(i) * PI / 4.0
				var dir := Vector2(cos(angle), sin(angle))
				var length: float = radius if i % 2 == 0 else radius * 0.58
				draw_line(pos - dir * length, pos + dir * length, dark, 5.0)
			for i in 4:
				var angle2: float = float(i) * PI / 4.0
				var dir2 := Vector2(cos(angle2), sin(angle2))
				var length2: float = radius if i % 2 == 0 else radius * 0.58
				draw_line(pos - dir2 * length2, pos + dir2 * length2, bright, 2.4)
			draw_circle(pos, 3.4, dark)
			draw_circle(pos, 2.3 * fade + 0.7, Color(1, 1, 1, fade))
		&"spark_joined":
			var radius2: float = 8.0 + 8.0 * t
			var dark2 := Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.85 * fade)
			draw_arc(pos, radius2, 0.0, TAU, 18, dark2, 4.0)
			draw_line(pos + Vector2(-radius2, 0), pos + Vector2(radius2, 0), dark2, 5.0)
			draw_line(pos + Vector2(0, -radius2), pos + Vector2(0, radius2), dark2, 5.0)
			draw_arc(pos, radius2, 0.0, TAU, 18, Color(MINT.r, MINT.g, MINT.b, fade), 2.0)
			draw_line(pos + Vector2(-radius2, 0), pos + Vector2(radius2, 0), Color(1, 0.98, 0.9, fade), 2.5)
			draw_line(pos + Vector2(0, -radius2), pos + Vector2(0, radius2), Color(1, 0.98, 0.9, fade), 2.5)
			draw_line(pos + Vector2(-radius2 * 0.6, -radius2 * 0.6), pos + Vector2(radius2 * 0.6, radius2 * 0.6), Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.0)
			draw_line(pos + Vector2(radius2 * 0.6, -radius2 * 0.6), pos + Vector2(-radius2 * 0.6, radius2 * 0.6), Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.0)
			draw_circle(pos, 3.8, dark2)
			draw_circle(pos, 3.5 * fade + 1.0, Color(1, 0.97, 0.82, fade))
		&"explosion", &"clamp_break", &"drive_break":
			var base: float = float(fx.get("size", 20.0))
			var radius3: float = base * (0.35 + 0.75 * t)
			draw_circle(pos, radius3, Color(0.96, 0.47, 0.3, 0.35 * fade))
			draw_arc(pos, radius3, 0.0, TAU, 20, Color(1.0, 0.84, 0.5, fade), 2.5)
			draw_arc(pos, radius3 * 0.55, 0.0, TAU, 14, Color(1.0, 0.96, 0.85, fade), 2.0)
			for i in 4:
				var angle: float = float(i) * PI / 2.0 + PI / 4.0
				var dir := Vector2(cos(angle), sin(angle))
				draw_line(pos + dir * radius3 * 0.3, pos + dir * radius3 * 1.05, Color(1.0, 0.86, 0.6, fade), 2.0)
		&"pickup":
			var radius4: float = 12.0 + 24.0 * t
			draw_arc(pos, radius4, 0.0, TAU, 22, Color(MINT.r, MINT.g, MINT.b, fade), 2.5)
			draw_arc(pos, radius4 * 0.6, 0.0, TAU, 16, Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.0)
			for k in 3:
				var cy: float = pos.y - 20.0 - float(k) * 9.0 - 14.0 * t
				draw_polyline(PackedVector2Array([
					Vector2(pos.x - 7.0, cy + 4.0), Vector2(pos.x, cy - 2.0), Vector2(pos.x + 7.0, cy + 4.0),
				]), Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.0)
		&"hull_hit":
			var radius5: float = 9.0 + 14.0 * t
			var cause: StringName = fx.get("cause", &"")
			draw_circle(pos, 5.0 * fade + 1.0, Color(1.0, 0.5, 0.4, fade))
			draw_arc(pos, radius5, 0.0, TAU, 18, Color(1.0, 0.72, 0.62, fade), 2.5)
			draw_arc(encounter.ship, 26.0 + 10.0 * t, 0.0, TAU, 22, Color(1.0, 0.44, 0.36, fade * 0.9), 2.0)
			# R17: on loss, keep the lethal shot visible on the frozen hit so a
			# wall or sentry loss still shows what caused it during the hold.
			if encounter != null and encounter.outcome == Encounter.Outcome.LOST and (cause == &"sentry" or cause == &"wall"):
				_draw_enemy_shot(pos, 5.0)
				draw_arc(pos, 8.5, 0.0, TAU, 14, Color(ENEMY_SHOT_HI.r, ENEMY_SHOT_HI.g, ENEMY_SHOT_HI.b, 0.95), 1.8)
		&"muzzle":
			var shot_shape: StringName = fx.get("shape", &"latch")
			if bool(fx.get("diagonal", false)):
				if shot_shape == &"latch":
					var chevron := PackedVector2Array([
						pos + Vector2(-4.0 - 1.5 * t, 3.0 + t), pos + Vector2(0.0, -4.0 - 2.0 * t),
						pos + Vector2(4.0 + 1.5 * t, 3.0 + t),
					])
					draw_polyline(chevron, Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.85 * fade), 4.2)
					draw_polyline(chevron, Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.2)
					draw_circle(pos, 1.2 + 0.8 * t, Color(ORCHID_HI.r, ORCHID_HI.g, ORCHID_HI.b, fade))
				else:
					draw_circle(pos, 3.4 + 1.4 * t, Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.85 * fade))
					draw_circle(pos, 2.2 + 1.4 * t, Color(MINT.r, MINT.g, MINT.b, fade))
					draw_circle(pos, 1.0 + 0.8 * t, Color(0.92, 1.0, 0.97, fade))
			elif shot_shape == &"latch":
				# Small electric fork flash echoing Latch's forked nose.
				var fork := PackedVector2Array([
					pos + Vector2(-4.0 - 1.5 * t, -6.0 - 2.0 * t), pos + Vector2(-3.2, -1.0),
					pos + Vector2(0.0, 0.5), pos + Vector2(3.2, -1.0),
					pos + Vector2(4.0 + 1.5 * t, -6.0 - 2.0 * t),
				])
				draw_polyline(fork, Color(OUTLINE.r, OUTLINE.g, OUTLINE.b, 0.85 * fade), 4.0)
				draw_polyline(fork, Color(BLUE.r, BLUE.g, BLUE.b, fade), 2.0)
				draw_circle(pos + Vector2(0.0, -1.0), 2.0 + 1.2 * t, Color(BLUE_CORE.r, BLUE_CORE.g, BLUE_CORE.b, fade))
			else:
				# Compact gold port flash.
				draw_line(pos + Vector2(-4.0, 0.0), pos + Vector2(4.0, 0.0), Color(GOLD.r, GOLD.g, GOLD.b, fade), 2.0 + 1.2 * t)
				draw_line(pos + Vector2(0.0, -5.0 - 1.5 * t), pos + Vector2(0.0, 1.5), Color(GOLD.r, GOLD.g, GOLD.b, fade), 2.0 + 1.2 * t)
				draw_circle(pos, 2.0 + 1.2 * t, Color(GOLD_CORE.r, GOLD_CORE.g, GOLD_CORE.b, fade))
		&"muzzle_enemy":
			draw_circle(pos, 4.0 + 2.0 * t, Color(1.0, 0.62, 0.48, fade))
		_:
			pass


func _draw_dashed(from: Vector2, to: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
	var delta: Vector2 = to - from
	var length: float = delta.length()
	if length <= 0.001:
		return
	var dir: Vector2 = delta / length
	var pos: float = 0.0
	while pos < length:
		var end: float = minf(pos + dash, length)
		draw_line(from + dir * pos, from + dir * end, color, width)
		pos += dash + gap



# ---- screens ---------------------------------------------------------------

func _panel(rect: Rect2, fill: Color, border: Color, radius: float = 10.0, border_width: int = 2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	draw_style_box(box, rect)


func _draw_static_space_backdrop() -> void:
	var visible := _visible_rect()
	draw_rect(visible, SPACE)
	draw_rect(Rect2(0.0, visible.position.y, 360.0, visible.size.y), SPACE_BAND)
	for i in 64:
		var sx: float = fposmod(float(i) * 173.3 + 11.0, 352.0) + 4.0
		var sy: float = fposmod(float(i) * 197.7 + 29.0, 840.0) - 100.0
		if sy < visible.position.y or sy > visible.end.y:
			continue
		var big: bool = i % 8 == 0
		draw_rect(Rect2(sx, sy, 2.0 if big else 1.0, 2.0 if big else 1.0), Color(STAR.r, STAR.g, STAR.b, 0.5))


# ---- fighter screen --------------------------------------------------------

func _draw_fighter_screen() -> void:
	_draw_static_space_backdrop()
	if main == null or main.hud == null:
		return
	var menu: Control = main.hud.menu
	if menu.card_rects.size() < 2:
		return
	var pt: int = int(main.preview_ticks)
	var fighters: Array[Fighter] = [preload("res://fighters/latch.tres"), preload("res://fighters/rail_sweeper.tres")]
	for i in 2:
		var card: Rect2 = Rect2(menu.card_rects[i].position - position, menu.card_rects[i].size)
		var preview: Rect2 = Rect2(menu.preview_rects[i].position - position, menu.preview_rects[i].size)
		var selected: bool = i == int(main.fighter_index)
		_panel(card, Color("0f1d31") if selected else Color("0b1525"), Color("2c4568"), 14.0, 1)
		_panel(preview, Color("091321"), Color("1b2e47"), 9.0, 1)
		for gy in range(int(preview.position.y) + 34, int(preview.end.y) - 12, 44):
			draw_line(Vector2(preview.position.x + 12.0, float(gy)), Vector2(preview.end.x - 12.0, float(gy)),
				Color(0.2, 0.32, 0.5, 0.18), 1.0)
		_draw_fighter_preview(fighters[i], preview, selected, pt)


func _draw_fighter_preview(fighter: Fighter, preview: Rect2, selected: bool, pt: int) -> void:
	var center_x: float = preview.get_center().x
	var craft := Vector2(center_x, preview.end.y - 40.0)
	var scout_y: float = craft.y - 120.0
	var speed: float = 80.0 / 60.0
	# The same crossing scout in each column: fully inside the preview card,
	# crossing the center at tick 75 of every 240-tick cycle at fight speed.
	# Shots fire every 12 ticks (volley ticks 3, 15, ...) at 10 px per tick; the
	# volley fired at tick 63 lands on the scout at tick 75 and stops there.
	var t: int = pt % 240
	var span_ticks: int = int(floor(minf(56.0, preview.size.x * 0.5 - 16.0) / speed))
	var finish_tick: int = 63
	var hit_tick: int = 75
	_draw_ship_shadow(craft, fighter.shape)
	var scout_visible: bool = t >= hit_tick - span_ticks and t <= hit_tick + span_ticks
	var scout_pos := Vector2(center_x + float(t - hit_tick) * speed, scout_y)
	if scout_visible:
		_draw_scout_shape(scout_pos, 14.0)
	# Flying rank 1 forward shots, clipped to the card top; the landed volley stops.
	for back in range(0, 46):
		var f: int = pt - back
		if f < 0 or f % 12 != 3:
			continue
		if t >= hit_tick and back == t - finish_tick:
			continue
		var y: float = craft.y - 10.0 * float(back)
		if y < preview.position.y + 8.0 or y > preview.end.y - 6.0:
			continue
		for v: Vector3 in fighter.forward_shots(1):
			_draw_friendly_shot(fighter.shape, false, Vector2(craft.x + v.x, y), Vector2.UP)
	# The hit tick: one heavy spear at center or two gold lances at +-12 strike
	# the scout; they sink for two ticks while the sparks land on top.
	var impact_i: int = t - hit_tick
	if impact_i >= 0 and impact_i <= 2:
		for v: Vector3 in fighter.forward_shots(1):
			_draw_friendly_shot(fighter.shape, false,
				Vector2(center_x + v.x, scout_y + float(impact_i) * 1.5), Vector2.UP)
	if t >= hit_tick and t <= hit_tick + 5:
		var ttl: int = 6 - (t - hit_tick)
		for v: Vector3 in fighter.forward_shots(1):
			_draw_effect(&"spark", {
				"pos": Vector2(center_x + v.x, scout_y), "ttl": ttl, "max_ttl": 6,
				"size": 6.7 if fighter.shape == &"latch" else 4.3,
			})
	_draw_ship(craft, fighter, 1, false, selected, float(pt))
	if selected:
		draw_arc(craft, 34.0, 0.2, PI - 0.2, 18, Color(MINT.r, MINT.g, MINT.b, 0.55), 2.0)


# ---- orbital map screen ----------------------------------------------------

func _draw_map_screen() -> void:
	_draw_static_space_backdrop()
	if main == null or main.hud == null:
		return
	var scope_view: Rect2 = main.hud.menu.map_scope
	if scope_view.size.y <= 1.0:
		return
	_draw_map_picture(Rect2(scope_view.position - position, scope_view.size))


## Still orbital map inside scope: convoy at the bottom with lit windows, the
## twin rail running up, a wide bright break, and Deadbolt clamped across the
## rail near the top. No text and no tactics (no drive, stripes, cells or wave
## enemies). Identical before and after the Scrap Belt reveal.
func _draw_map_picture(scope: Rect2) -> void:
	var top: float = scope.position.y
	var h: float = scope.size.y
	var hull_h: float = clampf(h * 0.125, 44.0, 78.0)
	var dead_cy: float = top + h * 0.19
	var jaw_h: float = clampf(hull_h * 1.5, 58.0, 92.0)
	var jaw_top: float = dead_cy - hull_h * 0.62
	var gap_top: float = jaw_top + jaw_h + 4.0
	var gap_h: float = clampf(h * 0.135, 34.0, 64.0)
	var gap_bottom: float = gap_top + gap_h
	var convoy_h: float = clampf(h * 0.22, 76.0, 104.0)
	var convoy_top: float = scope.end.y - convoy_h
	# Distant quiet orbital silhouettes at the edges.
	draw_circle(Vector2(24.0, top + h * 0.52), 62.0, Color("0d1728"))
	draw_arc(Vector2(24.0, top + h * 0.52), 62.0, -1.1, 1.1, 24, Color("1b2d49"), 3.0)
	draw_circle(Vector2(342.0, top + h * 0.66), 46.0, Color("0d1728"))
	draw_arc(Vector2(342.0, top + h * 0.66), 46.0, 1.9, 4.2, 20, Color("1b2d49"), 3.0)
	# Twin rail: dark gripped upper segment, bright break, lit lower segment.
	var lower_len: float = convoy_top - gap_bottom
	_draw_map_rail(top + 4.0, gap_top, true, clampf((gap_top - top) / 5.0, 14.0, 24.0))
	_draw_map_rail(gap_bottom, scope.end.y - 2.0, false, clampf(lower_len / 7.0, 14.0, 26.0))
	# Coils: dark above Deadbolt, lit below the break down toward the convoy.
	var upper_coil_y: float = top + 15.0
	if upper_coil_y + 11.0 < jaw_top:
		_draw_map_coil(upper_coil_y, false)
	var coil_count: int = clampi(int(lower_len / 46.0) + 1, 2, 5)
	for i in coil_count:
		var cy: float = lerpf(gap_bottom + 22.0, convoy_top - 16.0, float(i) / float(maxi(coil_count - 1, 1)))
		_draw_map_coil(cy, true)
	# Rail inside Deadbolt's grip is dead dark, then the bright broken ends.
	var dark_top: float = dead_cy - hull_h * 0.5
	for rx: float in [148.0, 204.0]:
		draw_rect(Rect2(rx, dark_top, 8.0, gap_top - dark_top), Color("0b1522"))
	_draw_map_break(gap_top, gap_bottom)
	_draw_map_deadbolt(dead_cy, hull_h, jaw_top, jaw_h)
	# Parked convoy flanking the rail, windows lit, facing up the rail.
	_draw_map_transport(Rect2(scope.position.x + 8.0, convoy_top, 122.0, convoy_h))
	_draw_map_transport(Rect2(scope.position.x + 230.0, convoy_top, 122.0, convoy_h))
	# Small docking arms from each transport toward the rail.
	draw_rect(Rect2(scope.position.x + 126.0, convoy_top + convoy_h * 0.38, 8.0, 7.0), Color("3a557d"))
	draw_rect(Rect2(scope.position.x + 226.0, convoy_top + convoy_h * 0.38, 8.0, 7.0), Color("3a557d"))


func _draw_map_rail(top: float, bottom: float, upper: bool, tie_step: float) -> void:
	var y: float = top + tie_step * 0.45
	while y < bottom - 3.0:
		draw_rect(Rect2(141.0, y, 78.0, 4.0), Color("17323c") if upper else TIE)
		y += tie_step
	var rail_col: Color = Color("203f47") if upper else RAIL
	var edge_col: Color = Color("2c555e") if upper else RAIL_EDGE
	for rx: float in [149.0, 205.0]:
		draw_rect(Rect2(rx - 1.0, top, 8.0, bottom - top), RAIL_DARK)
		draw_rect(Rect2(rx, top, 6.0, bottom - top), rail_col)
		draw_rect(Rect2(rx, top, 2.0, bottom - top), edge_col)


func _draw_map_coil(y: float, lit: bool) -> void:
	for cx: float in [135.0, 215.0]:
		draw_rect(Rect2(cx - 1.0, y - 11.0, 12.0, 22.0), OUTLINE)
		draw_rect(Rect2(cx, y - 10.0, 10.0, 20.0), COIL_ON if lit else Color("182e38"))
		if lit:
			draw_rect(Rect2(cx + 2.0, y - 7.0, 3.0, 14.0), COIL_CORE)


func _draw_map_break(gap_top: float, gap_bottom: float) -> void:
	var span: float = gap_bottom - gap_top
	var tip: float = clampf(span * 0.38, 11.0, 18.0)
	for rx: float in [149.0, 205.0]:
		var top_tip := PackedVector2Array([
			Vector2(rx, gap_top), Vector2(rx, gap_top + tip * 0.55),
			Vector2(rx + 2.0, gap_top + tip * 0.34), Vector2(rx + 3.2, gap_top + tip),
			Vector2(rx + 5.4, gap_top + tip * 0.46), Vector2(rx + 7.0, gap_top + tip * 0.72),
			Vector2(rx + 7.0, gap_top),
		])
		var bottom_tip := PackedVector2Array([
			Vector2(rx, gap_bottom), Vector2(rx, gap_bottom - tip * 0.55),
			Vector2(rx + 2.0, gap_bottom - tip * 0.34), Vector2(rx + 3.2, gap_bottom - tip),
			Vector2(rx + 5.4, gap_bottom - tip * 0.46), Vector2(rx + 7.0, gap_bottom - tip * 0.72),
			Vector2(rx + 7.0, gap_bottom),
		])
		draw_colored_polygon(top_tip, EDGE_LIGHT)
		_closed_stroke(top_tip, OUTLINE, 1.4)
		draw_colored_polygon(bottom_tip, EDGE_LIGHT)
		_closed_stroke(bottom_tip, OUTLINE, 1.4)
		# Bright collar behind each torn end so the cut in the rail reads first.
		draw_rect(Rect2(rx - 2.0, gap_top - 4.0, 10.0, 4.0), OUTLINE)
		draw_rect(Rect2(rx - 1.0, gap_top - 4.0, 8.0, 3.0), Color("fff8de"))
		draw_rect(Rect2(rx - 2.0, gap_bottom, 10.0, 4.0), OUTLINE)
		draw_rect(Rect2(rx - 1.0, gap_bottom + 1.0, 8.0, 3.0), Color("fff8de"))
	# Loose bright chips drifting in the gap.
	draw_rect(Rect2(161.0, gap_top + span * 0.30, 8.0, 4.0), Color("fff8de"))
	draw_rect(Rect2(191.0, gap_top + span * 0.62, 8.0, 4.0), Color("fff8de"))
	draw_rect(Rect2(169.0, gap_top + span * 0.68, 5.0, 3.0), Color("e2d09a"))
	draw_rect(Rect2(186.0, gap_top + span * 0.18, 6.0, 3.0), Color("e2d09a"))


func _draw_map_deadbolt(cy: float, hull_h: float, jaw_top: float, jaw_h: float) -> void:
	# Heavy hull across the rails (silhouette only, no drive or markings).
	var hh: float = hull_h
	var hull := PackedVector2Array([
		Vector2(106.0, cy - hh * 0.46), Vector2(254.0, cy - hh * 0.46), Vector2(276.0, cy - hh * 0.18),
		Vector2(270.0, cy + hh * 0.22), Vector2(246.0, cy + hh * 0.46), Vector2(114.0, cy + hh * 0.46),
		Vector2(90.0, cy + hh * 0.22), Vector2(84.0, cy - hh * 0.18),
	])
	draw_colored_polygon(hull, Color("22344d"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(106.0, cy - hh * 0.46), Vector2(254.0, cy - hh * 0.46),
		Vector2(272.0, cy - hh * 0.26), Vector2(88.0, cy - hh * 0.26),
	]), Color("33496b"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(114.0, cy + hh * 0.46), Vector2(246.0, cy + hh * 0.46),
		Vector2(270.0, cy + hh * 0.22), Vector2(90.0, cy + hh * 0.22),
	]), Color("142033"))
	_closed_stroke(hull, OUTLINE, 3.0)
	# Two chunky clamp jaws straddling the rails and reaching below the hull.
	for jaw_i in 2:
		var jx: float = 132.0 if jaw_i == 0 else 192.0
		var rail_x: float = 149.0 if jaw_i == 0 else 205.0
		var jaw := Rect2(jx, jaw_top, 36.0, jaw_h)
		draw_rect(jaw, Color("1b2d46"))
		draw_rect(Rect2(jx, jaw_top, 36.0, 6.0), Color("4d6a90"))
		draw_rect(Rect2(jx, jaw_top, 5.0, jaw_h), Color("3a5375"))
		draw_rect(Rect2(jx + 30.0, jaw_top + 6.0, 6.0, jaw_h - 6.0), Color("122036"))
		# Dark rail slot runs through the jaw; teeth bite either side.
		draw_rect(Rect2(rail_x - 1.0, cy - hh * 0.2, 9.0, jaw_top + jaw_h - (cy - hh * 0.2)), Color("0a131f"))
		for tooth_y: float in [jaw_top + jaw_h * 0.66, jaw_top + jaw_h * 0.86]:
			draw_rect(Rect2(jx + 8.0, tooth_y, 6.0, 3.0), Color("6c8cb4"))
			draw_rect(Rect2(jx + 23.0, tooth_y, 6.0, 3.0), Color("6c8cb4"))
		draw_rect(jaw, OUTLINE, false, 2.5)
		draw_circle(Vector2(jx + 8.5, jaw_top + 12.0), 2.4, Color("ffd166"))
		draw_circle(Vector2(jx + 27.5, jaw_top + 12.0), 2.4, Color("ffd166"))
	draw_line(Vector2(124.0, cy + hh * 0.02), Vector2(236.0, cy + hh * 0.02), Color("17263b"), 2.0)
	draw_line(Vector2(130.0, cy + hh * 0.16), Vector2(230.0, cy + hh * 0.16), Color("17263b"), 2.0)


func _draw_map_transport(rect: Rect2) -> void:
	var x: float = rect.position.x
	var y: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	var hull_bottom: float = y + h - 6.0
	# Twin engine nozzles at the stern, protruding below the hull.
	for nx: float in [x + w * 0.14, x + w * 0.68]:
		var nozzle := Rect2(nx, hull_bottom - 4.0, w * 0.18, 10.0)
		draw_rect(nozzle, Color("2a3f5f"))
		draw_rect(nozzle, OUTLINE, false, 2.0)
		draw_rect(Rect2(nx + 3.0, hull_bottom + 1.0, w * 0.18 - 6.0, 4.0), Color("0b1424"))
	# Ship-shaped hull: pointed nose at the top, wide body, flat stern.
	var nose_inset: float = w * 0.30
	var hull := PackedVector2Array([
		Vector2(x + nose_inset, y), Vector2(x + w - nose_inset, y), Vector2(x + w, y + 16.0),
		Vector2(x + w, hull_bottom - 16.0), Vector2(x + w - 9.0, hull_bottom),
		Vector2(x + 9.0, hull_bottom), Vector2(x, hull_bottom - 16.0), Vector2(x, y + 16.0),
	])
	draw_colored_polygon(hull, Color("1b2b44"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + nose_inset, y), Vector2(x + w - nose_inset, y), Vector2(x + w, y + 16.0),
		Vector2(x + w, y + 20.0), Vector2(x, y + 20.0), Vector2(x, y + 16.0),
	]), Color("2d4467"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(x + w - 6.0, y + 20.0), Vector2(x + w, y + 16.0),
		Vector2(x + w, hull_bottom - 16.0), Vector2(x + w - 9.0, hull_bottom),
		Vector2(x + w - 6.0, hull_bottom - 6.0),
	]), Color("142137"))
	draw_rect(Rect2(x + 9.0, hull_bottom - 8.0, w - 18.0, 8.0), Color("132036"))
	_closed_stroke(hull, OUTLINE, 2.5)
	_closed_stroke(hull, Color("4a6b98"), 1.2)
	# Lit cockpit bridge slit behind the pointed nose.
	var bridge := Rect2(x + 23.0, y + 8.0, w - 46.0, 7.0)
	draw_rect(bridge.grow(1.5), Color("0a1320"))
	draw_rect(bridge, WINDOW_LIT)
	draw_rect(Rect2(bridge.position.x, bridge.position.y, bridge.size.x, 2.2), Color("ffe7b0"))
	draw_rect(Rect2(bridge.position.x + bridge.size.x * 0.5 - 1.0, bridge.position.y, 2.0, bridge.size.y), Color("0a1320"))
	# Two large lit cabin windows per row, two rows: the convoy's warm lights.
	var win_w: float = w * 0.32
	var win_h: float = clampf(h * 0.13, 9.0, 13.0)
	var row1: float = y + h * 0.30
	var row2: float = y + h * 0.55
	for col in 2:
		var wx: float = x + 11.0 + float(col) * (w - 22.0 - win_w)
		for row in 2:
			var wy: float = row1 if row == 0 else row2
			draw_rect(Rect2(wx - 1.5, wy - 1.5, win_w + 3.0, win_h + 3.0), Color("0a1320"))
			draw_rect(Rect2(wx, wy, win_w, win_h), WINDOW_LIT)
			draw_rect(Rect2(wx, wy, win_w, 3.0), Color("ffe7b0"))


# ---- launch screen ---------------------------------------------------------

func _draw_launch_screen() -> void:
	var total: float = float(main.LAUNCH_TICKS)
	var p: float = clampf(float(main.state_ticks) / total, 0.0, 1.0)
	var drop: float = p * p * (3.0 - 2.0 * p)
	var leave: float = clampf((p - 0.35) / 0.65, 0.0, 1.0)
	var leave_e: float = leave * leave * (3.0 - 2.0 * leave)
	_draw_scenery(int(main.scroll_ticks), float(main.scroll_ticks) * 0.6667, 1.0, true, -1000.0)
	var hull_w: float = 226.0
	var hull_h: float = 112.0
	var hull_x: float = 180.0 - hull_w / 2.0
	var hull_y: float = 16.0 - 250.0 * leave_e
	# Parked transport with lit amber windows.
	_panel(Rect2(hull_x, hull_y, hull_w, hull_h), Color("1b2b44"), Color("3a557d"), 16.0, 3)
	draw_rect(Rect2(hull_x + 8.0, hull_y + 6.0, hull_w - 16.0, 8.0), Color("2d4467"))
	draw_rect(Rect2(hull_x + 8.0, hull_y + hull_h - 12.0, hull_w - 16.0, 8.0), Color("132036"))
	for row in 3:
		for col in 5:
			var wx: float = hull_x + 16.0 + float(col) * 40.0
			var wy: float = hull_y + 28.0 + float(row) * 22.0
			draw_rect(Rect2(wx - 1.0, wy - 1.0, 26.0, 15.0), Color("2a2a25"))
			draw_rect(Rect2(wx, wy, 24.0, 13.0), WINDOW_LIT)
			draw_rect(Rect2(wx, wy, 24.0, 3.0), Color("ffe0a3"))
	var dock_y: float = hull_y + hull_h
	draw_rect(Rect2(hull_x + 54.0, dock_y, 18.0, 14.0), Color("31496d"))
	draw_rect(Rect2(hull_x + hull_w - 72.0, dock_y, 18.0, 14.0), Color("31496d"))
	var fighters: Array[Fighter] = [preload("res://fighters/latch.tres"), preload("res://fighters/rail_sweeper.tres")]
	var chosen: Fighter = encounter.fighter
	var other: Fighter = fighters[1] if chosen == fighters[0] else fighters[0]
	# The unchosen craft stays docked under the transport, dark.
	_draw_ship(Vector2(hull_x + 63.0, dock_y + 40.0), other, 1, false, false, float(main.scroll_ticks))
	# The chosen craft drops away from the lit windows to the flight start.
	var start_pos := Vector2(hull_x + hull_w - 72.0 + 7.0, dock_y + 40.0)
	var end_pos: Vector2 = encounter.stage.start
	var craft_pos: Vector2 = start_pos.lerp(end_pos, drop)
	if p < 0.98:
		draw_line(craft_pos + Vector2(0.0, -28.0), craft_pos + Vector2(0.0, -62.0),
			Color(MINT.r, MINT.g, MINT.b, 0.55 * (1.0 - p)), 4.0)
	_draw_ship(craft_pos, chosen, 1, false, true, float(main.scroll_ticks))


# ---- victory convoy and clear screen ---------------------------------------

func _draw_victory_convoy(v: float) -> void:
	var travel: float = clampf((v - 0.04) / 0.72, 0.0, 1.0)
	var ty: float = lerpf(880.0, -220.0, travel)
	var tx: float = 180.0
	var w: float = 158.0
	var h: float = 116.0
	# The convoy climbs from behind the pilot, exhaust trailing below.
	for nx: float in [tx - 44.0, tx + 44.0]:
		var base := Vector2(nx, ty + h * 0.5)
		draw_rect(Rect2(base - Vector2(10, 0), Vector2(20, 12)), Color("2a3f5f"))
		var flick: float = 3.0 * sin(float(main.state_ticks) * 0.4 + nx)
		draw_line(base + Vector2(0, 12), base + Vector2(0, 23 + flick), MINT, 3.0)
	_panel(Rect2(tx - w / 2.0, ty - h / 2.0, w, h), Color("1b2b44"), Color("4a6b98"), 16.0, 3)
	draw_rect(Rect2(tx - w / 2.0 + 8.0, ty - h / 2.0 + 6.0, w - 16.0, 9.0), Color("2d4467"))
	draw_rect(Rect2(tx - w / 2.0 + 8.0, ty + h / 2.0 - 14.0, w - 16.0, 9.0), Color("132036"))
	for row in 3:
		for col in 4:
			var wx: float = tx - w / 2.0 + 17.0 + float(col) * 32.0
			var wy: float = ty - h / 2.0 + 26.0 + float(row) * 21.0
			draw_rect(Rect2(wx - 1.0, wy - 1.0, 24.0, 15.0), Color("2a2a25"))
			draw_rect(Rect2(wx, wy, 22.0, 13.0), WINDOW_LIT)
			draw_rect(Rect2(wx, wy, 22.0, 3.0), Color("ffe0a3"))
	# Docking clamps carry the other craft along, its lamps out.
	var craft_y: float = ty + h * 0.5 + 34.0
	draw_rect(Rect2(tx - 32.0, ty + h * 0.5 - 2.0, 16.0, 12.0), Color("31496d"))
	draw_rect(Rect2(tx + 16.0, ty + h * 0.5 - 2.0, 16.0, 12.0), Color("31496d"))
	var fighters: Array[Fighter] = [preload("res://fighters/latch.tres"), preload("res://fighters/rail_sweeper.tres")]
	var chosen: Fighter = encounter.fighter
	var other: Fighter = fighters[1] if chosen == fighters[0] else fighters[0]
	_draw_ship(Vector2(tx, craft_y), other, 1, false, false, float(main.state_ticks))


func _draw_clear_screen() -> void:
	# Cleared Launch Rail: every coil lit, nothing blocking the way.
	_draw_scenery(0, float(encounter.stage.calm_tick) * 0.6667, 0.35, false, -1000.0)
