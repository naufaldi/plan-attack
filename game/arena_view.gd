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
const WINDOW_LIT := Color("f3b45c")
const WINDOW_OFF := Color("3a3a3e")
const OUTLINE := Color("05080e")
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
				effects.append({"kind": &"hull_hit", "pos": event.at, "ttl": 30, "max_ttl": 30})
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
	for v: Vector3 in encounter_now.fighter.forward_shots(rank):
		effects.append({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(v.x, -26.0),
			"ttl": 3, "max_ttl": 3, "diagonal": false,
		})
	if rank >= 2:
		effects.append({"kind": &"muzzle", "pos": encounter_now.ship + Vector2(-20.0, -2.0), "ttl": 3, "max_ttl": 3, "diagonal": true})
		effects.append({"kind": &"muzzle", "pos": encounter_now.ship + Vector2(20.0, -2.0), "ttl": 3, "max_ttl": 3, "diagonal": true})


func _visible_rect() -> Rect2:
	return Rect2(-position, get_viewport_rect().size)


func _draw() -> void:
	if encounter == null:
		draw_rect(_visible_rect(), SPACE)
		return
	if main != null and OS.is_debug_build() and main.sketch_mode:
		_draw_map_picture()
		return
	_draw_gameplay()
	if main != null and OS.is_debug_build() and main.opening_mode and main.opening_done:
		_draw_opening_overlay()


# ---- gameplay --------------------------------------------------------------

func _draw_gameplay() -> void:
	var ticks_total: int = int(main.scroll_ticks) if main != null else 0
	var phase: int = encounter.phase
	var rail_ticks: int = ticks_total
	var rail_scroll: float = float(ticks_total) * 0.6667
	var coils_lit_from_y: float = -1000.0
	var window_dim: float = 1.0
	var elapsed: float = float(encounter.ticks)
	if phase == Encounter.Phase.APPROACH:
		elapsed = clampf(float(encounter.ticks) / maxf(float(encounter.stage.calm_tick), 1.0), 0.0, 1.0)
		window_dim = lerpf(1.0, 0.42, elapsed)
	else:
		rail_scroll = float(encounter.stage.calm_tick) * 0.6667
		rail_ticks = 0
		coils_lit_from_y = 300.0
		window_dim = 0.35
		if encounter.phase == Encounter.Phase.CALM and encounter.ticks < encounter.stage.calm_tick + 180:
			coils_lit_from_y = -1000.0
	_draw_scenery(ticks_total, rail_scroll, window_dim, true, coils_lit_from_y)
	_draw_stripes()
	_draw_enemy_shots_and_walls_underlay()
	_draw_ship_shadow(encounter.ship)
	_draw_boss()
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
	var scroll: float = fposmod(float(scroll_ticks) * 0.3333, 470.0)
	for k in range(-2, 5):
		var base_y: float = float(k) * 235.0 + scroll - 140.0
		for side in 2:
			var tx: float = 2.0 if side == 0 else 314.0
			var ty: float = base_y + (92.0 if side == 1 else 0.0)
			if ty < -150.0 or ty > 880.0:
				continue
			_draw_transport(Rect2(tx, ty, 44.0, 92.0), window_dim)


func _draw_transport(rect: Rect2, window_dim: float) -> void:
	draw_rect(rect, TRANSPORT)
	draw_rect(rect, TRANSPORT_EDGE, false, 2.0)
	# Engine stub at the top, tail fins at the bottom.
	draw_rect(Rect2(rect.position.x + 14.0, rect.position.y - 8.0, 16.0, 8.0), TRANSPORT_EDGE)
	draw_rect(Rect2(rect.position.x + 4.0, rect.end.y, 8.0, 6.0), TRANSPORT_EDGE)
	draw_rect(Rect2(rect.end.x - 12.0, rect.end.y, 8.0, 6.0), TRANSPORT_EDGE)
	var lit: Color = WINDOW_OFF.lerp(WINDOW_LIT, clampf(window_dim, 0.0, 1.0))
	for row in 5:
		for col in 2:
			var wx: float = rect.position.x + 8.0 + float(col) * 17.0
			var wy: float = rect.position.y + 18.0 + float(row) * 13.0
			draw_rect(Rect2(wx, wy, 11.0, 6.0), lit)
			if window_dim > 0.6:
				draw_rect(Rect2(wx, wy, 11.0, 1.0), Color(1.0, 0.95, 0.78, 0.35))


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


func _draw_enemy_shots_and_walls_underlay() -> void:
	pass


func _draw_ship_shadow(at: Vector2) -> void:
	var offset := Vector2(7.0, 10.0)
	var points := PackedVector2Array()
	if encounter.fighter.shape == &"latch":
		points = PackedVector2Array([
			at + offset + Vector2(-9, -24), at + offset + Vector2(0, -11), at + offset + Vector2(9, -24),
			at + offset + Vector2(20, -6), at + offset + Vector2(22, 12), at + offset + Vector2(12, 24),
			at + offset + Vector2(-12, 24), at + offset + Vector2(-22, 12), at + offset + Vector2(-20, -6),
		])
	else:
		points = PackedVector2Array([
			at + offset + Vector2(-16, -22), at + offset + Vector2(16, -22), at + offset + Vector2(24, -8),
			at + offset + Vector2(24, 20), at + offset + Vector2(12, 25), at + offset + Vector2(-12, 25),
			at + offset + Vector2(-24, 20), at + offset + Vector2(-24, -8),
		])
	draw_colored_polygon(points, Color(0.02, 0.03, 0.06, 0.42))


# ---- boss ------------------------------------------------------------------

func _draw_boss() -> void:
	if encounter == null:
		return
	var stage: LaunchRail = encounter.stage
	var phase: int = encounter.phase
	if phase == Encounter.Phase.CALM:
		var close_frac: float = clampf(float(encounter.ticks - stage.calm_tick) / maxf(float(stage.calm_clamps_close_offset), 1.0), 0.0, 1.0)
		var spread: float = (1.0 - close_frac) * 18.0
		_draw_deadbolt(Vector2.ZERO, spread, false, false, -1, 0.0, false)
		return
	if phase != Encounter.Phase.CLAMPS and phase != Encounter.Phase.TILT and phase != Encounter.Phase.DRIVE:
		return
	var running: bool = encounter.outcome == Encounter.Outcome.RUNNING
	if phase == Encounter.Phase.DRIVE and encounter.drive_step == Encounter.DriveStep.WARNING and running:
		_draw_gap_marker(encounter.drive_gap_center, stage.drive_position.y + stage.drive_size.y / 2.0 - 3.0, stage.drive_gap_width)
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
	var y_shift: float = 10.0 * eased
	var open_amount: float = 0.0
	if phase == Encounter.Phase.DRIVE:
		match encounter.drive_step:
			Encounter.DriveStep.PARTING:
				open_amount = clampf(float(encounter.ticks - encounter.drive_step_start_tick) / float(maxi(stage.drive_parting_ticks, 1)), 0.0, 1.0)
			Encounter.DriveStep.OPEN:
				open_amount = 1.0
			_:
				open_amount = 0.0
	if not running:
		open_amount = 1.0
	var pivot := Vector2(180.0, 140.0)
	draw_set_transform(pivot + Vector2(0.0, y_shift), angle, Vector2.ONE)
	_draw_deadbolt(-pivot, 0.0, phase != Encounter.Phase.CLAMPS, phase != Encounter.Phase.CLAMPS,
		encounter.broken_clamp, open_amount, not running)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_deadbolt(shift: Vector2, spread: float, guns_dark: bool, exposed: bool, broken_clamp: int, open_amount: float, core_broken: bool) -> void:
	var stage: LaunchRail = encounter.stage
	var drive_c: Vector2 = stage.drive_position + shift
	# Connecting hull beam between the parts.
	var beam := Rect2(104.0 + shift.x, 88.0 + shift.y, 152.0, 36.0)
	draw_panel_box(beam, Color("18263b"), OUTLINE, 6.0, 2)
	draw_rect(Rect2(beam.position.x + 5.0, beam.position.y + 3.0, beam.size.x - 10.0, 4.0), Color("2c4264"))
	draw_line(Vector2(beam.position.x + 8.0, beam.position.y + 20.0), Vector2(beam.end.x - 8.0, beam.position.y + 20.0), Color("0f1b2c"), 2.0)
	# Drive housing with its two blast plates.
	var house := Rect2(drive_c.x - 38.0, drive_c.y - 30.0, 76.0, 60.0)
	draw_panel_box(house, Color("1d2e47"), OUTLINE, 7.0, 3)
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
		draw_panel_box(Rect2(drive_c.x - 22.0, drive_c.y - 22.0, 44.0, 44.0), Color("243652"), Color("0d1624"), 4.0, 2)
		draw_rect(Rect2(drive_c.x - 14.0, drive_c.y - 14.0, 28.0, 4.0), Color("34507a"))
	# Clamps.
	for i in 2:
		var pos: Vector2 = stage.clamp_positions[i] + shift + Vector2(-spread if i == 0 else spread, 0.0)
		var size: Vector2 = stage.clamp_size
		if i == broken_clamp:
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
	draw_panel_box(rect, Color("2a3e5c") if not guns_dark else Color("21314a"), OUTLINE, 8.0, 3)
	# Light from upper left, dark lower/right thickness.
	draw_panel_box(Rect2(rect.position.x + 4.0, rect.position.y + 4.0, rect.size.x - 8.0, 10.0), Color("446590") if not guns_dark else Color("314a6c"), Color("0e1828"), 4.0, 1)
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
	draw_panel_box(rect, Color("18263a"), OUTLINE, 8.0, 3)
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
	var c: Vector2 = enemy.position
	var s: float = enemy.size.x / 2.0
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
		if shot.diagonal:
			_draw_diagonal_shot(shot.position, direction)
		elif encounter.fighter.shape == &"latch":
			_draw_ion_spear(shot.position, direction)
		else:
			_draw_lance_bolt(shot.position, direction)


func _draw_ion_spear(at: Vector2, direction: Vector2) -> void:
	var perp := Vector2(-direction.y, direction.x)
	# Comet trail behind the shot.
	draw_line(at - direction * 20.0, at - direction * 6.0, Color(BLUE_TRAIL.r, BLUE_TRAIL.g, BLUE_TRAIL.b, 0.55), 3.0)
	draw_line(at - direction * 12.0, at - direction * 4.0, Color(MINT.r, MINT.g, MINT.b, 0.6), 1.5)
	var spear := PackedVector2Array([
		at + direction * 10.0, at + perp * 3.0, at - direction * 8.0, at - perp * 3.0,
	])
	draw_colored_polygon(spear, BLUE)
	var closed := PackedVector2Array(spear)
	closed.append(spear[0])
	draw_polyline(closed, OUTLINE, 1.5)
	draw_line(at + direction * 7.0, at - direction * 4.0, BLUE_CORE, 2.0)


func _draw_lance_bolt(at: Vector2, direction: Vector2) -> void:
	# Thin gold bolt with a mint comet trail.
	draw_line(at - direction * 16.0, at - direction * 5.0, Color(MINT.r, MINT.g, MINT.b, 0.6), 2.0)
	draw_line(at + direction * 7.0, at - direction * 5.0, OUTLINE, 3.5)
	draw_line(at + direction * 6.0, at - direction * 4.0, GOLD, 2.0)
	draw_line(at + direction * 6.0, at + direction * 1.0, GOLD_CORE, 1.5)


func _draw_diagonal_shot(at: Vector2, direction: Vector2) -> void:
	var perp := Vector2(-direction.y, direction.x)
	draw_line(at - direction * 16.0, at, Color(MINT.r, MINT.g, MINT.b, 0.55), 2.0)
	for k in 2:
		var base: Vector2 = at - direction * (2.0 + float(k) * 6.0)
		var left: Vector2 = base + perp * 4.0
		var right: Vector2 = base - perp * 4.0
		draw_line(left, base + direction * 3.0, OUTLINE, 3.0)
		draw_line(right, base + direction * 3.0, OUTLINE, 3.0)
		draw_line(left, base + direction * 3.0, VIOLET, 1.8)
		draw_line(right, base + direction * 3.0, VIOLET, 1.8)


func _draw_fighter() -> void:
	_draw_ship(encounter.ship, encounter.fighter, encounter.rank, encounter.immune_ticks > 0, true, float(encounter.ticks))


## Draws a craft at game size. With lit=false the outline reads but lamps are out.
func _draw_ship(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool, ticks_now: float) -> void:
	var solid: bool = not immune
	var hull_color: Color = fighter.hull_color if lit else Color("16243a")
	var accent: Color = fighter.accent_color if lit else Color("2a3d59")
	var edge: Color = OUTLINE
	if fighter.shape == &"latch":
		var body := PackedVector2Array([
			at + Vector2(-9, -25), at + Vector2(0, -12), at + Vector2(9, -25),
			at + Vector2(20, -6), at + Vector2(22, 12), at + Vector2(12, 24),
			at + Vector2(-12, 24), at + Vector2(-22, 12), at + Vector2(-20, -6),
		])
		if solid:
			draw_colored_polygon(body, hull_color)
			# Orange cheek plates.
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(-21, 0), at + Vector2(-13, 6), at + Vector2(-14, 17), at + Vector2(-20, 12),
			]), accent)
			draw_colored_polygon(PackedVector2Array([
				at + Vector2(21, 0), at + Vector2(13, 6), at + Vector2(14, 17), at + Vector2(20, 12),
			]), accent)
			draw_rect(Rect2(at.x - 9.0, at.y + 14.0, 18.0, 4.0), accent)
		var closed := PackedVector2Array(body)
		closed.append(body[0])
		draw_polyline(closed, IVORY if immune else edge, 3.0 if immune else 2.5)
		if immune:
			draw_polyline(closed, Color(IVORY.r, IVORY.g, IVORY.b, 0.35), 1.0)
		# Nose barrels: one heavy at rank 1-2, two at rank 3.
		if gun_rank >= 3:
			_draw_barrel(at + Vector2(-4.5, -24.0), 4.0, 9.0, lit, Color("f3a447"))
			_draw_barrel(at + Vector2(4.5, -24.0), 4.0, 9.0, lit, Color("f3a447"))
		else:
			_draw_barrel(at + Vector2(0.0, -25.0), 5.0, 10.0, lit, Color("f3a447"))
		if gun_rank >= 2:
			_draw_port(at + Vector2(-21.0, 8.0), lit)
			_draw_port(at + Vector2(21.0, 8.0), lit)
	else:
		var body := PackedVector2Array([
			at + Vector2(-16, -22), at + Vector2(16, -22), at + Vector2(24, -8),
			at + Vector2(24, 20), at + Vector2(12, 25), at + Vector2(-12, 25),
			at + Vector2(-24, 20), at + Vector2(-24, -8),
		])
		if solid:
			draw_colored_polygon(body, hull_color)
			# Hazard band and blunt nose plate.
			draw_rect(Rect2(at.x - 22.0, at.y + 8.0, 44.0, 5.0), accent)
			draw_rect(Rect2(at.x - 22.0, at.y + 8.0, 8.0, 5.0), OUTLINE)
			draw_rect(Rect2(at.x - 6.0, at.y + 8.0, 12.0, 5.0), OUTLINE)
			draw_rect(Rect2(at.x + 14.0, at.y + 8.0, 8.0, 5.0), OUTLINE)
			draw_rect(Rect2(at.x - 14.0, at.y - 16.0, 28.0, 4.0), Color("f5efdc"))
		var closed := PackedVector2Array(body)
		closed.append(body[0])
		draw_polyline(closed, IVORY if immune else edge, 3.0 if immune else 2.5)
		if immune:
			draw_polyline(closed, Color(IVORY.r, IVORY.g, IVORY.b, 0.35), 1.0)
		# Spaced twin barrels, doubled at rank 3.
		var barrel_color := Color("f0b23f")
		if gun_rank >= 3:
			for bx: float in [-15.0, -9.0, 9.0, 15.0]:
				_draw_barrel(at + Vector2(bx, -21.0), 3.2, 11.0, lit, barrel_color)
		else:
			for bx: float in [-12.0, 12.0]:
				_draw_barrel(at + Vector2(bx, -21.0), 4.2, 11.0, lit, barrel_color)
		if gun_rank >= 2:
			_draw_port(at + Vector2(-24.0, 2.0), lit)
			_draw_port(at + Vector2(24.0, 2.0), lit)
	# Bright center: the same hit circle on both craft.
	if immune:
		draw_arc(at, 36.0, 0.0, TAU, 40, Color(IVORY.r, IVORY.g, IVORY.b, 0.85), 2.0)
		draw_circle(at, encounter.stage.hit_radius + 2.0, OUTLINE)
		draw_circle(at, encounter.stage.hit_radius, Color(CORE.r, CORE.g, CORE.b, 0.55))
	else:
		draw_circle(at, encounter.stage.hit_radius + 2.0, OUTLINE)
		draw_circle(at, encounter.stage.hit_radius, CORE if lit else Color("263247"))
		if lit:
			draw_circle(at + Vector2(-2.0, -2.0), 3.2, Color("fff6c8"))
			# Engine pulse below the tail.
			var pulse: float = 0.5 + 0.5 * sin(ticks_now * 0.35)
			draw_line(at + Vector2(0.0, 27.0), at + Vector2(0.0, 33.0 + 3.0 * pulse), Color(MINT.r, MINT.g, MINT.b, 0.6 + 0.25 * pulse), 3.0)


func _draw_barrel(at: Vector2, width: float, height: float, lit: bool, color: Color) -> void:
	var rect := Rect2(at.x - width / 2.0, at.y - height, width, height)
	draw_rect(rect.grow(1.5), OUTLINE)
	draw_rect(rect, color if lit else Color("263247"))
	if lit:
		draw_rect(Rect2(rect.position.x, rect.position.y, width, 2.0), Color(1.0, 0.97, 0.84, 0.8))


func _draw_port(at: Vector2, lit: bool) -> void:
	draw_rect(Rect2(at.x - 3.5, at.y - 4.5, 7.0, 9.0), OUTLINE)
	draw_rect(Rect2(at.x - 2.0, at.y - 3.0, 4.0, 6.0), VIOLET if lit else Color("263247"))
	if lit:
		draw_rect(Rect2(at.x - 2.0, at.y - 3.0, 4.0, 2.0), Color("e6d8ff"))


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
			draw_arc(pos, radius2, 0.0, TAU, 16, Color(MINT.r, MINT.g, MINT.b, fade), 2.0)
			draw_line(pos + Vector2(-radius2, 0), pos + Vector2(radius2, 0), Color(1, 0.98, 0.9, fade), 2.5)
			draw_line(pos + Vector2(0, -radius2), pos + Vector2(0, radius2), Color(1, 0.98, 0.9, fade), 2.5)
			draw_line(pos + Vector2(-radius2 * 0.6, -radius2 * 0.6), pos + Vector2(radius2 * 0.6, radius2 * 0.6), Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.0)
			draw_line(pos + Vector2(radius2 * 0.6, -radius2 * 0.6), pos + Vector2(-radius2 * 0.6, radius2 * 0.6), Color(VIOLET.r, VIOLET.g, VIOLET.b, fade), 2.0)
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
			draw_circle(pos, 5.0 * fade + 1.0, Color(1.0, 0.5, 0.4, fade))
			draw_arc(pos, radius5, 0.0, TAU, 18, Color(1.0, 0.72, 0.62, fade), 2.5)
			draw_arc(encounter.ship, 26.0 + 10.0 * t, 0.0, TAU, 22, Color(1.0, 0.44, 0.36, fade * 0.9), 2.0)
		&"muzzle":
			if bool(fx.get("diagonal", false)):
				draw_circle(pos, 2.5 + 1.5 * t, Color(VIOLET.r, VIOLET.g, VIOLET.b, fade))
			else:
				draw_circle(pos, 3.5 + 2.0 * t, Color(1.0, 0.93, 0.72, fade))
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


# ---- debug opening overlay (replaced by real menus in step 6) --------------

func _draw_opening_overlay() -> void:
	draw_rect(_visible_rect(), Color(0.02, 0.03, 0.055, 0.72))
	if int(main.opening_hold) < int(main.LOST_HOLD_TICKS):
		return
	var view_rect: Rect2 = main.opening_retry_rect()
	var local := Rect2(view_rect.position - position, view_rect.size)
	var panel := Rect2(local.position.x - 26.0, local.position.y - 106.0, local.size.x + 52.0, 190.0)
	draw_panel_box(panel, Color("0e1829"), Color("3a516e"), 12.0, 2.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(panel.position.x, panel.position.y + 44.0), "OPENING CHECK",
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 22, IVORY)
	draw_string(font, Vector2(panel.position.x, panel.position.y + 72.0), "0:34",
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 14, Color("ffd98c"))
	draw_button_face(local, "RETRY", true)


func draw_panel_box(rect: Rect2, fill: Color, border: Color, radius: float = 10.0, border_width: int = 2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(int(radius))
	box.anti_aliasing = true
	draw_style_box(box, rect)


func draw_button_face(rect: Rect2, label: String, primary: bool) -> void:
	var font := ThemeDB.fallback_font
	if primary:
		draw_panel_box(Rect2(rect.position.x, rect.position.y + 3.0, rect.size.x, rect.size.y), Color("a8955f"), Color("5f5230"), 10.0, 2)
		draw_panel_box(rect, IVORY, Color("fffbe8"), 10.0, 2)
		draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y / 2.0 + 7.5), label,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 20, Color("0a111e"))
	else:
		draw_panel_box(rect, Color("0e1829"), Color("b9c6d8"), 10.0, 2)
		draw_string(font, Vector2(rect.position.x, rect.position.y + rect.size.y / 2.0 + 6.0), label,
			HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 16, IVORY)


# ---- orbital map picture (shared by the step 4a sketch and step 6 map) -----

func _draw_map_picture() -> void:
	var visible := _visible_rect()
	draw_rect(visible, SPACE)
	draw_rect(Rect2(0.0, visible.position.y, 360.0, visible.size.y), SPACE_BAND)
	# Static stars.
	for i in 56:
		var sx: float = fposmod(float(i) * 173.3 + 11.0, 352.0) + 4.0
		var sy: float = fposmod(float(i) * 197.7 + 29.0, 840.0) - 100.0
		if sy < visible.position.y or sy > visible.end.y:
			continue
		var big: bool = i % 8 == 0
		draw_rect(Rect2(sx, sy, 2.0 if big else 1.0, 2.0 if big else 1.0), Color(STAR.r, STAR.g, STAR.b, 0.5))
	# Distant quiet orbital silhouettes at the edges.
	draw_circle(Vector2(30.0, 336.0), 84.0, Color("0d1728"))
	draw_arc(Vector2(30.0, 336.0), 84.0, -1.1, 1.1, 28, Color("1b2d49"), 3.0)
	draw_circle(Vector2(338.0, 430.0), 62.0, Color("0d1728"))
	draw_arc(Vector2(338.0, 430.0), 62.0, 1.9, 4.3, 24, Color("1b2d49"), 3.0)

	# Twin rail: lower segment up to the break, upper segment above it.
	_draw_map_rail(258.0, 520.0, false)
	_draw_map_rail(30.0, 196.0, true)
	# Unlit coils above, lit coils below the break.
	for y: float in [58.0, 86.0, 114.0]:
		_draw_map_coil(y, false)
	for y: float in [300.0, 344.0, 388.0, 432.0, 476.0, 520.0]:
		_draw_map_coil(y, true)

	# The break in the rail: bright ivory jagged ends and loose chips.
	_draw_map_rail_break(196.0, 258.0)

	# Deadbolt clamped across the rail near the top (silhouette only, no tactics).
	_draw_map_deadbolt()

	# Convoy parked at the bottom, flanking the launch rails, windows lit.
	_draw_map_transport(Rect2(22.0, 520.0, 118.0, 96.0))
	_draw_map_transport(Rect2(220.0, 520.0, 118.0, 96.0))
	# Docking arms from each transport toward the rail base.
	draw_rect(Rect2(140.0, 548.0, 10.0, 8.0), Color("2f4568"))
	draw_rect(Rect2(210.0, 548.0, 10.0, 8.0), Color("2f4568"))


func _draw_map_rail(top: float, bottom: float, upper: bool) -> void:
	var y: float = top + 12.0
	while y < bottom - 2.0:
		draw_rect(Rect2(141.0, y, 78.0, 4.0), Color("17323c") if upper else TIE)
		y += 26.0
	var rail_col: Color = Color("22484f") if upper else RAIL
	var edge_col: Color = Color("2f6068") if upper else RAIL_EDGE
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


func _draw_map_rail_break(gap_top: float, gap_bottom: float) -> void:
	# Upper rail ends point down with jagged teeth; lower ends point up.
	for rx: float in [149.0, 205.0]:
		# Dark gap backing so the break reads as missing rail.
		draw_rect(Rect2(rx - 2.0, gap_top, 10.0, gap_bottom - gap_top), Color("060b14"))
		var top_tip := PackedVector2Array([
			Vector2(rx, gap_top - 4.0), Vector2(rx, gap_top + 12.0), Vector2(rx + 3.0, gap_top + 4.0),
			Vector2(rx + 6.0, gap_top + 13.0), Vector2(rx + 6.0, gap_top - 4.0),
		])
		draw_colored_polygon(top_tip, EDGE_LIGHT)
		var bottom_tip := PackedVector2Array([
			Vector2(rx, gap_bottom + 4.0), Vector2(rx, gap_bottom - 12.0), Vector2(rx + 3.0, gap_bottom - 4.0),
			Vector2(rx + 6.0, gap_bottom - 13.0), Vector2(rx + 6.0, gap_bottom + 4.0),
		])
		draw_colored_polygon(bottom_tip, EDGE_LIGHT)
		draw_rect(Rect2(rx, gap_top - 14.0, 6.0, 12.0), EDGE_LIGHT)
		draw_rect(Rect2(rx, gap_bottom + 2.0, 6.0, 12.0), EDGE_LIGHT)
	# Loose chips in the break.
	draw_rect(Rect2(158.0, gap_top + 22.0, 7.0, 4.0), EDGE_LIGHT)
	draw_rect(Rect2(196.0, gap_top + 34.0, 6.0, 4.0), EDGE_LIGHT)
	draw_rect(Rect2(164.0, gap_top + 44.0, 5.0, 3.0), Color("d8c68f"))
	draw_rect(Rect2(190.0, gap_top + 10.0, 5.0, 3.0), Color("d8c68f"))


func _draw_map_deadbolt() -> void:
	# The rail inside Deadbolt's grip is dark.
	draw_rect(Rect2(148.0, 110.0, 8.0, 86.0), Color("0c1824"))
	draw_rect(Rect2(204.0, 110.0, 8.0, 86.0), Color("0c1824"))
	# Heavy hull across the rails (no drive, no warning markings).
	var hull := PackedVector2Array([
		Vector2(108.0, 112.0), Vector2(252.0, 112.0), Vector2(274.0, 132.0), Vector2(268.0, 164.0),
		Vector2(240.0, 184.0), Vector2(120.0, 184.0), Vector2(92.0, 164.0), Vector2(86.0, 132.0),
	])
	draw_colored_polygon(hull, Color("22344d"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(108.0, 112.0), Vector2(252.0, 112.0), Vector2(270.0, 128.0), Vector2(90.0, 128.0),
	]), Color("33496b"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(120.0, 184.0), Vector2(240.0, 184.0), Vector2(268.0, 164.0), Vector2(92.0, 164.0),
	]), Color("142033"))
	var closed := PackedVector2Array(hull)
	closed.append(hull[0])
	draw_polyline(closed, OUTLINE, 3.0)
	# Two clamp jaws straddling the rails.
	for cx: float in [139.0, 195.0]:
		var jaw := Rect2(cx, 94.0, 32.0, 82.0)
		draw_rect(jaw, Color("1a2a40"))
		draw_rect(Rect2(cx, 94.0, 32.0, 6.0), Color("4d6a90"))
		draw_rect(Rect2(cx, 94.0, 5.0, 82.0), Color("3a5375"))
		draw_rect(jaw, OUTLINE, false, 2.5)
		for by: float in [110.0, 148.0]:
			draw_circle(Vector2(cx + 17.0, by), 3.5, Color("5c7a9f"))
		# Grip notch showing where the jaw closes on the rail.
		draw_rect(Rect2(cx + 11.0, 170.0, 10.0, 8.0), Color("0a131f"))
	# A few rivet lines on the hull.
	draw_line(Vector2(124.0, 142.0), Vector2(236.0, 142.0), Color("17263b"), 2.0)
	draw_line(Vector2(130.0, 158.0), Vector2(230.0, 158.0), Color("17263b"), 2.0)


func _draw_map_transport(rect: Rect2) -> void:
	# Engine nozzles above, docking feet below.
	draw_rect(Rect2(rect.position.x + 14.0, rect.position.y - 10.0, 16.0, 10.0), Color("2a3f5f"))
	draw_rect(Rect2(rect.end.x - 30.0, rect.position.y - 10.0, 16.0, 10.0), Color("2a3f5f"))
	draw_rect(Rect2(rect.position.x + 10.0, rect.end.y, 12.0, 8.0), Color("2a3f5f"))
	draw_rect(Rect2(rect.end.x - 22.0, rect.end.y, 12.0, 8.0), Color("2a3f5f"))
	# Hull with top-left light face and dark lower edge.
	draw_rect(rect, Color("1b2b44"))
	draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 8.0), Color("2d4467"))
	draw_rect(Rect2(rect.position.x, rect.end.y - 10.0, rect.size.x, 10.0), Color("132036"))
	draw_rect(rect, Color("3a557d"), false, 2.0)
	draw_rect(Rect2(rect.position.x + 4.0, rect.position.y + 14.0, rect.size.x - 8.0, rect.size.y - 30.0), Color("152338"))
	# Lit amber windows: 4 columns by 3 rows.
	for row in 3:
		for col in 4:
			var wx: float = rect.position.x + 10.0 + float(col) * 25.5
			var wy: float = rect.position.y + 20.0 + float(row) * 20.0
			draw_rect(Rect2(wx - 1.0, wy - 1.0, 20.0, 13.0), Color("2a2a25"))
			draw_rect(Rect2(wx, wy, 18.0, 11.0), WINDOW_LIT)
			draw_rect(Rect2(wx, wy, 18.0, 3.0), Color("ffe0a3"))
