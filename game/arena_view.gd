extends Node2D
## Draws the arena from Encounter state and one-shot events with the original
## pixel-art atlases, at 1:1 and on whole pixels. View-only effects live here;
## they never feed back into the rules.

const Art := preload("res://pixel_art.gd")

const TEX_FIGHTERS: Texture2D = preload("res://art/fighters.png")
const TEX_IMMUNE: Texture2D = preload("res://art/immune.png")
const TEX_OBJECTS: Texture2D = preload("res://art/objects.png")
const TEX_CHARGE: Texture2D = preload("res://art/charge.png")
const TEX_ORDNANCE: Texture2D = preload("res://art/ordnance.png")
const TEX_ENEMIES: Texture2D = preload("res://art/enemies.png")
const TEX_BURSTS: Texture2D = preload("res://art/bursts.png")
const TEX_SPARKS: Texture2D = preload("res://art/sparks.png")
const TEX_STARS: Texture2D = preload("res://art/stars.png")
const TEX_TRUSSES: Texture2D = preload("res://art/trusses.png")
const TEX_RAIL: Texture2D = preload("res://art/rail.png")
const TEX_CARRIERS: Texture2D = preload("res://art/carriers.png")
const TEX_CRANE: Texture2D = preload("res://art/crane.png")
const TEX_CROSSBAR: Texture2D = preload("res://art/crossbar.png")
const TEX_CLAMPS: Texture2D = preload("res://art/clamps.png")
const TEX_DRIVE: Texture2D = preload("res://art/drive.png")
const TEX_SHUTTERS: Texture2D = preload("res://art/shutters.png")
const TEX_ORBITAL: Texture2D = preload("res://art/orbital.png")
const TEX_ARK: Texture2D = preload("res://art/ark.png")

const LATCH_FIGHTER: Fighter = preload("res://fighters/latch.tres")
const SWEEPER_FIGHTER: Fighter = preload("res://fighters/rail_sweeper.tres")

const FIGHTER_FRAME := Vector2i(112, 96)
const FIGHTER_PIVOT := Vector2(56.0, 44.0)
const OBJECT_FRAME := Vector2i(40, 48)
const CHARGE_FRAME := Vector2i(88, 64)
const CHARGE_PIVOT := Vector2(44.0, 56.0)
const ORDNANCE_FRAME := Vector2i(48, 112)
const ORDNANCE_PIVOT := Vector2(24.0, 20.0)
const ENEMY_FRAME := Vector2i(64, 64)
const ENEMY_PIVOT := Vector2(32.0, 32.0)
const BURSTS_FRAME := Vector2i(128, 128)
const BURSTS_PIVOT := Vector2(64.0, 64.0)
const SPARKS_FRAME := Vector2i(88, 88)
const SPARKS_PIVOT := Vector2(44.0, 44.0)
const CROSSBAR_FRAME := Vector2i(224, 72)
const CROSSBAR_PIVOT := Vector2(112.0, 36.0)
const CLAMP_FRAME := Vector2i(120, 96)
const CLAMP_PIVOT := Vector2(60.0, 48.0)
const DRIVE_FRAME := Vector2i(96, 96)
const DRIVE_PIVOT := Vector2(48.0, 48.0)
const SHUTTER_FRAME := Vector2i(32, 56)
const SHUTTER_PIVOT := Vector2(16.0, 28.0)
const ARK_FRAME := Vector2i(240, 128)
const ARK_PIVOT := Vector2(120.0, 70.0)
const ORBITAL_FRAME := Vector2i(320, 280)
const SCROLL_PER_TICK := 2.0 / 3.0
const DRIVE_BREAK_TICKS := 30
## Opaque spans of the tapered docked carrier in local art pixels, from
## nose to tail. The hull narrows above the window bank and at the engines.
const CARRIER_SPANS := [
	Rect2(0, 12, 9, 51), Rect2(0, 63, 15, 41), Rect2(0, 104, 22, 16),
	Rect2(0, 120, 30, 15), Rect2(0, 135, 36, 245), Rect2(0, 380, 28, 20),
	Rect2(0, 400, 22, 22), Rect2(0, 422, 17, 37), Rect2(0, 459, 10, 18),
]

const SPACE := Color("040f20")
const INK := Color("03070f")
const MINT := Color("64f8cc")
const SHADOW_TINT := Color(0.012, 0.024, 0.04, 0.86)
const GOLD := Color("ffd166")
const GOLD_DARK := Color("14263a")
const HATCH := Color("ffd98c")
const FILL := Color("9c5f31")
const FILL_EDGE := Color("fff1c9")
const EDGE_LIGHT := Color("ffeec2")
const EDGE_DARK := Color("140d12")
const STRIKE := Color("ffe7ae")
const ENEMY_SHOT := Color("ff7a66")
const ENEMY_SHOT_HI := Color("ffc2b0")
const PREVIEW_BG := Color("030b16")

## Effects are plain dictionaries: kind, pos, ttl, max_ttl and optional extras.
var effects: Array[Dictionary] = []
var main: Node = null
var encounter: Encounter = null
## >= 0 only while drawing the convoy escape in VICTORY (0..1 over 7 s).
var _victory_progress := -1.0

## Fighter screen-space banking measured from the simulation: column 0 is the
## hardest left bank, 2 is level and 4 the hardest right bank.
var _bank_col := 2
var _bank_target := 2
var _bank_hold := 0
var _prev_ship_x := 0.0
var _has_prev_ship_x := false

## Whole-pixel rail/carrier rectangles currently on screen; shadows land only here.
var _receivers: Array[Rect2] = []
## Launch information for trails still in flight. Moving or upgrading the
## fighter must not move a trail's starting point or change its sprite.
var _launches: Dictionary[int, Dictionary] = {}


func reset_effects() -> void:
	effects.clear()
	_launches.clear()
	_bank_col = 2
	_bank_target = 2
	_bank_hold = 0
	_prev_ship_x = 0.0
	_has_prev_ship_x = false


func advance_effects() -> void:
	if effects.is_empty():
		return
	var kept: Array[Dictionary] = []
	for fx in effects:
		fx.ttl = int(fx.ttl) - 1
		if int(fx.ttl) > 0:
			kept.append(fx)
	effects = kept


## Turns one tick of Encounter events into short-lived view effects, and reads
## the ship's sideways movement for banking before any empty-events return.
func consume(events: Array[Dictionary], encounter_now: Encounter) -> void:
	_track_bank(encounter_now)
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
				var row: int = 2
				match kind:
					&"scout": row = 0
					&"sentry": row = 1
					&"skiff", &"battery": row = 2
				effects.append({"kind": &"explosion", "pos": event.at, "ttl": 15, "max_ttl": 15, "row": row})
			&"cell_collected":
				effects.append({"kind": &"pickup", "pos": encounter_now.ship, "ttl": 18, "max_ttl": 18, "rank": int(event.rank)})
			&"hull_hit":
				effects.append({
					"kind": &"hull_hit", "pos": event.at, "ttl": 30, "max_ttl": 30,
					"cause": event.get("cause", &""),
					"lethal_stripe": event.get("lethal_stripe"),
				})
			&"sentry_fired":
				effects.append({"kind": &"muzzle_enemy", "pos": event.at, "ttl": 5, "max_ttl": 5, "row": 6})
			&"clamp_broken":
				effects.append({"kind": &"clamp_break", "pos": event.at, "ttl": 24, "max_ttl": 24, "row": 3})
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
			effects.append({"kind": &"spark", "pos": shot.at, "ttl": 9, "max_ttl": 9})


func _track_bank(e: Encounter) -> void:
	var dx := 0.0
	if not _has_prev_ship_x:
		_has_prev_ship_x = true
		dx = e.ship.x - e.stage.start.x
		_prev_ship_x = e.ship.x
	else:
		dx = e.ship.x - _prev_ship_x
		_prev_ship_x = e.ship.x
	var mag: float = absf(dx)
	if mag >= 0.75:
		var steps: int = 2 if mag >= 3.5 else 1
		_bank_target = clampi(2 + steps * (1 if dx > 0.0 else -1), 0, 4)
		_bank_hold = 4
	elif _bank_hold > 0:
		_bank_hold -= 1
	else:
		_bank_target = 2
	if _bank_col < _bank_target:
		_bank_col += 1
	elif _bank_col > _bank_target:
		_bank_col -= 1


func _spawn_muzzles(event: Dictionary, encounter_now: Encounter) -> void:
	var rank: int = int(event.rank)
	var shape: StringName = encounter_now.fighter.shape
	var volley: int = event.volley
	var shots := encounter_now.friendly_shots
	var oldest: int = volley if shots.is_empty() else shots.front().volley
	for id: int in _launches.keys():
		if id < oldest:
			_launches.erase(id)
	_launches[volley] = {"rank": rank, "y": encounter_now.ship.y}
	var forward_row: int = 4 if shape == &"latch" else 5
	for v: Vector3 in encounter_now.fighter.forward_shots(rank):
		effects.append({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(v.x, -36.0),
			"ttl": 3, "max_ttl": 3, "row": forward_row,
		})
	if rank >= 2:
		var side_row: int = 7 if shape == &"latch" else 5
		effects.append({"kind": &"muzzle", "pos": encounter_now.ship + Vector2(-25.0, -18.0), "ttl": 3, "max_ttl": 3, "row": side_row})
		effects.append({"kind": &"muzzle", "pos": encounter_now.ship + Vector2(25.0, -18.0), "ttl": 3, "max_ttl": 3, "row": side_row})


func _visible_rect() -> Rect2:
	return Rect2(-position, get_viewport_rect().size)


func _visible_int() -> Rect2:
	var r := _visible_rect()
	return Art.integer_rect(r)


func _draw() -> void:
	_victory_progress = -1.0
	_receivers.clear()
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


# ---- shared scenery --------------------------------------------------------

func _draw_stars(rail_scroll: float, visible: Rect2) -> void:
	var off: int = int(roundf(fposmod(rail_scroll * 0.1, 960.0)))
	var k: int = int(floor((visible.position.y - float(off)) / 960.0))
	while true:
		var ty: int = k * 960 + off
		if ty >= int(visible.end.y):
			break
		if ty + 960 > int(visible.position.y):
			Art.frame_clipped(self, TEX_STARS, Vector2i(360, 960), 0, 0, Vector2.ZERO, Vector2(0.0, float(ty)), visible)
		k += 1


func _draw_trusses(rail_scroll: float, visible: Rect2) -> void:
	var off: int = int(roundf(fposmod(rail_scroll * 0.4, 1080.0)))
	var k: int = int(floor((visible.position.y - float(off)) / 1080.0))
	while true:
		var ty: int = k * 1080 + off
		if ty >= int(visible.end.y):
			break
		if ty + 1080 > int(visible.position.y):
			Art.frame_clipped(self, TEX_TRUSSES, Vector2i(360, 1080), 0, 0, Vector2.ZERO, Vector2(0.0, float(ty)), visible)
		k += 1


func _draw_carriers(rail_scroll: float, window_dim: float, visible: Rect2) -> void:
	var period := 880.0
	var base_left := fposmod(rail_scroll + 472.0, period) - period
	for side in 2:
		var side_offset := 0.0 if side == 0 else 440.0
		var carrier_x := -4.0 if side == 0 else 308.0
		var crane_x := 0.0 if side == 0 else 265.0
		var carrier_base := base_left + side_offset
		var crane_base := carrier_base + 550.0
		for n in range(-3, 4):
			var cy: int = int(roundf(carrier_base + float(n) * period))
			if cy < int(visible.end.y) and cy + 512 > int(visible.position.y):
				Art.frame_clipped(self, TEX_CARRIERS, Vector2i(56, 512), side, 0, Vector2.ZERO, Vector2(carrier_x, float(cy)), visible)
				var alpha: float = clampf(window_dim, 0.0, 1.0)
				if alpha > 0.01:
					Art.frame_clipped(self, TEX_CARRIERS, Vector2i(56, 512), side, 1, Vector2.ZERO,
						Vector2(carrier_x, float(cy)), visible, Color(1.0, 1.0, 1.0, alpha))
				for span: Rect2 in CARRIER_SPANS:
					var hull_x := carrier_x if side == 0 else carrier_x + 56.0 - span.size.x
					_add_receiver(Rect2(Vector2(hull_x, cy + span.position.y), span.size), visible)
			var ty: int = int(roundf(crane_base + float(n) * period))
			if ty < int(visible.end.y) and ty + 288 > int(visible.position.y):
				Art.frame_clipped(self, TEX_CRANE, Vector2i(96, 288), side, 0, Vector2.ZERO, Vector2(crane_x, float(ty)), visible)


func _draw_rail(rail_scroll: float, coils_lit_from_y: float, visible: Rect2) -> void:
	var off: int = int(roundf(fposmod(rail_scroll, 544.0)))
	var k: int = int(floor((visible.position.y - float(off)) / 544.0))
	while true:
		var ty: int = k * 544 + off
		if ty >= int(visible.end.y):
			break
		if ty + 544 > int(visible.position.y):
			var origin := Vector2(124.0, ty)
			var tile := visible.intersection(Rect2(origin, Vector2(112, 544)))
			var split := clampf(ceilf(coils_lit_from_y), tile.position.y, tile.end.y)
			if split > tile.position.y:
				var off_clip := Rect2(tile.position, Vector2(tile.size.x, split - tile.position.y))
				Art.frame_clipped(self, TEX_RAIL, Vector2i(112, 544), 0, 0, Vector2.ZERO, origin, off_clip)
			if split < tile.end.y:
				var lit_clip := Rect2(tile.position.x, split, tile.size.x, tile.end.y - split)
				Art.frame_clipped(self, TEX_RAIL, Vector2i(112, 544), 1, 0, Vector2.ZERO, origin, lit_clip)
			_add_receiver(Rect2(124.0, float(ty), 26.0, 544.0), visible)
			_add_receiver(Rect2(210.0, float(ty), 26.0, 544.0), visible)
			for t in 4:
				_add_receiver(Rect2(150.0, float(ty + 31 + 136 * t), 60.0, 19.0), visible)
		k += 1


func _add_receiver(rect: Rect2, visible: Rect2) -> void:
	var clipped := Art.integer_rect(rect.intersection(visible))
	if clipped.size.x > 0.0 and clipped.size.y > 0.0:
		_receivers.append(clipped)


func _draw_scenery(rail_scroll: float, window_dim: float, show_transports: bool, coils_lit_from_y: float) -> void:
	var visible := _visible_int()
	_receivers.clear()
	draw_rect(visible, SPACE)
	_draw_stars(rail_scroll, visible)
	_draw_trusses(rail_scroll, visible)
	if show_transports:
		_draw_carriers(rail_scroll, window_dim, visible)
	_draw_rail(rail_scroll, coils_lit_from_y, visible)


# ---- gameplay --------------------------------------------------------------

func _draw_gameplay() -> void:
	var phase: int = encounter.phase
	# Stop the same scroll clock at the blockade, regardless of menu time.
	var rail_scroll := _course_scroll()
	var coils_lit_from_y: float = -1000.0
	var window_dim: float = 1.0
	var victory_mode: bool = int(main.screen) == 4
	var victory_v: float = 0.0
	var elapsed: float = float(encounter.ticks)
	if victory_mode:
		victory_v = clampf(float(main.state_ticks) / float(main.VICTORY_TICKS), 0.0, 1.0)
		_victory_progress = victory_v
		coils_lit_from_y = lerpf(720.0, -80.0, clampf(victory_v / 0.65, 0.0, 1.0))
		window_dim = 0.35
	elif phase == Encounter.Phase.APPROACH:
		elapsed = clampf(float(encounter.ticks) / maxf(float(encounter.stage.calm_tick), 1.0), 0.0, 1.0)
		window_dim = lerpf(1.0, 0.42, elapsed)
	else:
		coils_lit_from_y = 300.0
		window_dim = 0.35
		if encounter.phase == Encounter.Phase.CALM and encounter.ticks < encounter.stage.calm_tick + 180:
			coils_lit_from_y = -1000.0
	_draw_scenery(rail_scroll, window_dim, true, coils_lit_from_y)
	_draw_fighter_shadow()
	var boss := _deadbolt_state() if phase != Encounter.Phase.APPROACH else {}
	if not boss.is_empty():
		_draw_deadbolt_shadow(boss)
	_draw_enemy_shadows()
	_draw_stripes()
	if not boss.is_empty():
		_draw_boss(boss)
	if victory_mode:
		_draw_victory_convoy(victory_v)
	_draw_enemies()
	_draw_effects_layer(&"explosion")
	_draw_effects_layer(&"clamp_break")
	# The outcome clears combat effects. The first half-second of the rescue
	# owns this burst, so it can finish even though Encounter no longer steps.
	if victory_mode and main.state_ticks < DRIVE_BREAK_TICKS:
		_draw_burst(4, DRIVE_BREAK_TICKS - int(main.state_ticks), DRIVE_BREAK_TICKS, encounter.stage.drive_position)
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


func _course_scroll() -> float:
	return (int(main.LAUNCH_TICKS) + mini(encounter.ticks, encounter.stage.calm_tick)) * SCROLL_PER_TICK


# ---- fighter, engines and charge -------------------------------------------

func _fighter_row(fighter: Fighter, gun_rank: int, lit: bool) -> int:
	if fighter.shape == &"latch":
		return clampi(gun_rank, 1, 3) if lit else 0
	return 4 + clampi(gun_rank, 1, 3) if lit else 4


func _immune_row(fighter: Fighter) -> int:
	return 0 if fighter.shape == &"latch" else 1


func _draw_engine_pair(at: Vector2, bank_col: int, ticks: int, separation: float = -1.0) -> void:
	var sep := separation
	if sep < 0.0:
		if bank_col == 1 or bank_col == 3:
			sep = 12.0
		elif bank_col == 0 or bank_col == 4:
			sep = 10.0
		else:
			sep = 13.0
	var col_left: int = posmod(int(ticks / 3), 4)
	var col_right: int = posmod(int((ticks + 2) / 3), 4)
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, col_left, 0, Vector2(20.0, 8.0), at + Vector2(-sep, 28.0))
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, col_right, 0, Vector2(20.0, 8.0), at + Vector2(sep, 28.0))


## Draws one craft at game scale. lit=false uses the dark docked frame; lit
## craft get animated engine exhausts. Menus pass bank_col 2.
func _draw_ship(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool,
		bank_col: int, ticks: int) -> void:
	if immune:
		Art.frame(self, TEX_IMMUNE, FIGHTER_FRAME, bank_col, _immune_row(fighter), FIGHTER_PIVOT, at)
		return
	if lit:
		_draw_engine_pair(at, bank_col, ticks)
	Art.frame(self, TEX_FIGHTERS, FIGHTER_FRAME, bank_col, _fighter_row(fighter, gun_rank, lit), FIGHTER_PIVOT, at)


func _draw_fighter_shadow() -> void:
	var immune: bool = encounter.immune_ticks > 0 and encounter.outcome != Encounter.Outcome.WON
	if immune:
		Art.shadow(self, TEX_IMMUNE, FIGHTER_FRAME, _bank_col, _immune_row(encounter.fighter), FIGHTER_PIVOT,
			encounter.ship, Vector2(8.0, 12.0), _receivers, SHADOW_TINT)
	else:
		var row := _fighter_row(encounter.fighter, encounter.rank, true)
		Art.shadow(self, TEX_FIGHTERS, FIGHTER_FRAME, _bank_col, row, FIGHTER_PIVOT,
			encounter.ship, Vector2(8.0, 12.0), _receivers, SHADOW_TINT)


func _draw_fighter() -> void:
	var ship: Vector2 = encounter.ship
	var immune: bool = encounter.immune_ticks > 0 and encounter.outcome != Encounter.Outcome.WON
	var fighter: Fighter = encounter.fighter
	var ticks: int = encounter.ticks
	if encounter.outcome == Encounter.Outcome.WON:
		ticks += int(main.state_ticks)
	_draw_ship(ship, fighter, encounter.rank, immune, true, _bank_col, ticks)
	if immune:
		return
	if encounter.rank >= 2 and encounter.outcome == Encounter.Outcome.RUNNING:
		var charge_row: int = 0 if fighter.shape == &"latch" else 1
		var charge_col: int = posmod(int(ticks / 3), 4)
		Art.frame(self, TEX_CHARGE, CHARGE_FRAME, charge_col, charge_row, CHARGE_PIVOT, ship)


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


# ---- boss (Deadbolt) -------------------------------------------------------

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


func _deadbolt_state() -> Dictionary:
	var stage: LaunchRail = encounter.stage
	var phase: int = encounter.phase
	var defeated: bool = encounter.outcome == Encounter.Outcome.WON
	var is_calm: bool = phase == Encounter.Phase.CALM
	var is_clamps: bool = phase == Encounter.Phase.CLAMPS
	var is_phase2: bool = phase == Encounter.Phase.TILT or phase == Encounter.Phase.DRIVE
	var spread := 0.0
	if is_calm:
		var close_frac: float = clampf(float(encounter.ticks - stage.calm_tick) / maxf(float(stage.calm_clamps_close_offset), 1.0), 0.0, 1.0)
		spread = (1.0 - close_frac) * 18.0
	var tilt := 0.0
	if phase == Encounter.Phase.TILT:
		tilt = 1.0 - clampf(float(encounter.tilt_end_tick - encounter.ticks) / float(maxi(stage.tilt_ticks, 1)), 0.0, 1.0)
	elif phase == Encounter.Phase.DRIVE:
		tilt = 1.0
	var eased: float = 1.0 - (1.0 - tilt) * (1.0 - tilt)
	var frame_col := 2
	if is_phase2:
		if encounter.broken_clamp == 0:
			frame_col = 2 - int(roundf(eased * 2.0))
		elif encounter.broken_clamp == 1:
			frame_col = 2 + int(roundf(eased * 2.0))
	var open_amount := 0.0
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
	var other_release := 0.0
	if _victory_progress >= 0.0 and defeated:
		other_release = clampf(_victory_progress / 0.28, 0.0, 1.0)
	var drive_col := 1
	if defeated:
		drive_col = 2
	elif is_clamps or is_calm:
		drive_col = 0
	var shutters_visible: bool = is_phase2 or defeated
	var clamps: Array[Dictionary] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var pos: Vector2 = stage.clamp_positions[i]
		if is_calm:
			pos.x += (-spread if i == 0 else spread)
		pos.y += float(frame_col - 2) * 9.0 * side
		var col := 0
		if i == encounter.broken_clamp:
			col = 7
		elif other_release > 0.0:
			var dir := -1.0 if i == 0 else 1.0
			pos += Vector2(dir * 26.0 * other_release, 12.0 * other_release)
			col = 6 if other_release < 0.55 else 7
		elif is_phase2 or defeated:
			col = 6
		else:
			var charge := _clamp_charge(i)
			if _clamp_striking(i):
				col = 5
			elif charge > 0.0:
				col = 1 + clampi(int(charge * 4.0), 0, 3)
			else:
				col = 0
		clamps.append({"pos": pos, "row": i, "col": col})
	return {
		"spread": spread, "frame_col": frame_col, "drive_col": drive_col,
		"drive_pos": stage.drive_position, "open_amount": open_amount,
		"shutters_visible": shutters_visible, "clamps": clamps,
		"defeated": defeated, "is_phase2": is_phase2,
	}


func _draw_deadbolt_shadow(d: Dictionary) -> void:
	var drive_pos: Vector2 = d.get("drive_pos", Vector2.ZERO)
	var frame_col: int = int(d.get("frame_col", 2))
	var drive_col: int = int(d.get("drive_col", 0))
	var open_amount: float = float(d.get("open_amount", 0.0))
	var offset := Vector2(12.0, 18.0)
	Art.shadow(self, TEX_CROSSBAR, CROSSBAR_FRAME, frame_col, 0, CROSSBAR_PIVOT, drive_pos, offset, _receivers, SHADOW_TINT)
	var clamps: Array = d.get("clamps", [])
	for entry: Dictionary in clamps:
		var pos: Vector2 = entry.get("pos", Vector2.ZERO)
		var row: int = int(entry.get("row", 0))
		var col: int = int(entry.get("col", 0))
		Art.shadow(self, TEX_CLAMPS, CLAMP_FRAME, col, row, CLAMP_PIVOT, pos, offset, _receivers, SHADOW_TINT)
	Art.shadow(self, TEX_DRIVE, DRIVE_FRAME, drive_col, 0, DRIVE_PIVOT, drive_pos, offset, _receivers, SHADOW_TINT)
	if bool(d.get("shutters_visible", false)):
		var dx: float = 14.0 + 21.0 * open_amount
		Art.shadow(self, TEX_SHUTTERS, SHUTTER_FRAME, 0, 0, SHUTTER_PIVOT, drive_pos + Vector2(-dx, 0.0), offset, _receivers, SHADOW_TINT)
		Art.shadow(self, TEX_SHUTTERS, SHUTTER_FRAME, 1, 0, SHUTTER_PIVOT, drive_pos + Vector2(dx, 0.0), offset, _receivers, SHADOW_TINT)


func _draw_boss(d: Dictionary) -> void:
	var stage: LaunchRail = encounter.stage
	var phase: int = encounter.phase
	var defeated: bool = encounter.outcome == Encounter.Outcome.WON
	if phase == Encounter.Phase.DRIVE and not defeated:
		if encounter.drive_step == Encounter.DriveStep.WARNING:
			_draw_gap_marker(encounter.drive_gap_center, stage.drive_position.y + stage.drive_size.y / 2.0 - 3.0, stage.drive_gap_width)
		elif encounter.drive_step == Encounter.DriveStep.WALL:
			_draw_wall_gap_brackets(encounter.drive_gap_center, stage.drive_gap_width)
	var drive_pos: Vector2 = d.get("drive_pos", stage.drive_position)
	var frame_col: int = int(d.get("frame_col", 2))
	var drive_col: int = int(d.get("drive_col", 0))
	var open_amount: float = float(d.get("open_amount", 0.0))
	var shutters: bool = bool(d.get("shutters_visible", false))
	var is_phase2: bool = bool(d.get("is_phase2", false))
	var clamps: Array = d.get("clamps", [])
	Art.frame(self, TEX_CROSSBAR, CROSSBAR_FRAME, frame_col, 0, CROSSBAR_PIVOT, drive_pos)
	for entry: Dictionary in clamps:
		var pos: Vector2 = entry.get("pos", Vector2.ZERO)
		var row: int = int(entry.get("row", 0))
		var col: int = int(entry.get("col", 0))
		Art.frame(self, TEX_CLAMPS, CLAMP_FRAME, col, row, CLAMP_PIVOT, pos)
		if not is_phase2:
			_draw_clamp_meter(pos, row)
	Art.frame(self, TEX_DRIVE, DRIVE_FRAME, drive_col, 0, DRIVE_PIVOT, drive_pos)
	if shutters:
		var dx: float = 14.0 + 21.0 * open_amount
		Art.frame(self, TEX_SHUTTERS, SHUTTER_FRAME, 0, 0, SHUTTER_PIVOT, drive_pos + Vector2(-dx, 0.0))
		Art.frame(self, TEX_SHUTTERS, SHUTTER_FRAME, 1, 0, SHUTTER_PIVOT, drive_pos + Vector2(dx, 0.0))
	if is_phase2 or defeated:
		_draw_drive_meter(drive_pos, defeated)


func _draw_clamp_meter(pos: Vector2, index: int) -> void:
	var base := Vector2(roundf(pos.x), roundf(pos.y))
	draw_rect(Rect2(base.x - 23.0, base.y - 23.0, 46.0, 4.0), Color("06111e"))
	for k in 6:
		var lit: bool = encounter.clamp_health[index] > float(k) * float(encounter.stage.clamp_health) / 6.0
		draw_rect(Rect2(base.x - 23.0 + float(k) * 8.0, base.y - 23.0, 6.0, 4.0), GOLD if lit else GOLD_DARK)


func _draw_drive_meter(pos: Vector2, core_broken: bool) -> void:
	var base := Vector2(roundf(pos.x), roundf(pos.y))
	draw_rect(Rect2(base.x - 27.0, base.y + 31.0, 55.0, 6.0), Color("06111e"))
	for i in 9:
		var lit: bool = not core_broken and encounter.drive_health > i * 10
		draw_rect(Rect2(base.x - 26.0 + float(i) * 6.0, base.y + 32.0, 5.0, 4.0), GOLD if lit else GOLD_DARK)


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
	var dark := Color(INK.r, INK.g, INK.b, 0.9)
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

func _battery_charge(enemy: Encounter.Enemy) -> float:
	for stripe in encounter.stripes:
		if stripe.source == &"battery" and stripe.owner_id == enemy.id:
			var age: int = encounter.ticks - stripe.start_tick
			if age < encounter.stage.stripe_warning_ticks:
				return clampf(float(age) / float(encounter.stage.stripe_warning_ticks), 0.0, 1.0)
	return 0.0


func _battery_striking(enemy: Encounter.Enemy) -> bool:
	for stripe in encounter.stripes:
		if stripe.source == &"battery" and stripe.owner_id == enemy.id:
			var age: int = encounter.ticks - stripe.start_tick
			if age >= encounter.stage.stripe_warning_ticks and age < encounter.stage.stripe_warning_ticks + encounter.stage.stripe_strike_ticks:
				return true
	return false


## Returns (column, row) in enemies.png for the enemy's current state.
func _enemy_cell(enemy: Encounter.Enemy) -> Vector2i:
	match enemy.kind:
		&"scout":
			return Vector2i(0, 0)
		&"sentry":
			return Vector2i(1 if enemy.flashing else 0, 1)
		&"battery":
			if _battery_striking(enemy):
				return Vector2i(4, 2)
			var charge := _battery_charge(enemy)
			if charge > 0.0:
				return Vector2i(1 + clampi(int(charge * 4.0), 0, 3), 2)
			return Vector2i(0, 2)
		&"skiff":
			return Vector2i(posmod(int(encounter.ticks / 8) + enemy.id, 2), 3)
	return Vector2i(0, 0)


func _draw_enemies() -> void:
	for enemy in encounter.enemies:
		var cell := _enemy_cell(enemy)
		Art.frame(self, TEX_ENEMIES, ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT, enemy.position)
		if enemy.kind == &"sentry" and enemy.flashing:
			_draw_sentry_warning(enemy)


func _draw_enemy_shadows() -> void:
	for enemy in encounter.enemies:
		var cell := _enemy_cell(enemy)
		Art.shadow(self, TEX_ENEMIES, ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			enemy.position, Vector2(6.0, 8.0), _receivers, SHADOW_TINT)


func _draw_sentry_warning(enemy: Encounter.Enemy) -> void:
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
	draw_arc(c, 24.0, -PI / 2.0, -PI / 2.0 + TAU, 40, Color(INK.r, INK.g, INK.b, 0.7), 5.0)
	draw_arc(c, 24.0, -PI / 2.0, -PI / 2.0 + TAU * fraction, 40, FILL_EDGE, 3.0)
	var muzzle: Vector2 = c + Vector2(0.0, enemy.size.y / 2.0 + 2.0)
	draw_circle(muzzle, 2.0 + 4.0 * fraction, ENEMY_SHOT)
	draw_circle(muzzle, 1.0 + 2.0 * fraction, ENEMY_SHOT_HI)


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


# ---- friendly shots, cells, enemy shots ------------------------------------

func _draw_friendly_shots() -> void:
	var ticks: int = encounter.ticks
	var shape: StringName = encounter.fighter.shape
	for shot in encounter.friendly_shots:
		var launch: Dictionary = _launches.get(shot.volley, {})
		var rank: int = launch.get("rank", encounter.rank)
		var clip := Rect2()
		if launch.has("y"):
			var port_y: float = launch.y - (18.0 if shot.diagonal else 36.0)
			var top := shot.position.y - ORDNANCE_PIVOT.y
			if top >= port_y:
				continue
			if top + ORDNANCE_FRAME.y > port_y:
				clip = Rect2(shot.position.x - ORDNANCE_PIVOT.x, top, ORDNANCE_FRAME.x, port_y - top)
		_draw_friendly_shot_sprite(shape, rank, shot.diagonal, shot.position, shot.velocity, shot.slot, ticks, clip)


func _draw_friendly_shot_sprite(shape: StringName, rank: int, diagonal: bool, at: Vector2,
		velocity: Vector2, slot: int, ticks: int, clip: Rect2 = Rect2()) -> void:
	var row := 0
	if diagonal:
		var leftward: bool = velocity.x < 0.0
		if shape == &"latch":
			row = 5 if leftward else 6
		else:
			row = 7 if leftward else 8
	elif shape == &"latch":
		row = 0 if rank <= 1 else (1 if rank == 2 else 2)
	else:
		row = 4 if rank >= 3 else 3
	var col: int = posmod(int(ticks / 3) + slot, 4)
	if clip.size.x > 0.0 and clip.size.y > 0.0:
		Art.frame_clipped(self, TEX_ORDNANCE, ORDNANCE_FRAME, col, row, ORDNANCE_PIVOT, at, clip)
	else:
		Art.frame(self, TEX_ORDNANCE, ORDNANCE_FRAME, col, row, ORDNANCE_PIVOT, at)


func _draw_cells() -> void:
	for cell in encounter.cells:
		_draw_cell(cell, float(encounter.ticks))


func _draw_cell(cell: Encounter.Cell, ticks_now: float) -> void:
	var ready: bool = int(ticks_now) - cell.born_tick >= encounter.stage.cell_collect_delay
	var col: int = posmod(int(ticks_now / 4.0), 8)
	var mod: Color = Color.WHITE if ready else Color(1.0, 1.0, 1.0, 0.55)
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, col, 1, Vector2(20.0, 22.0), cell.position, mod)


func _draw_enemy_shots() -> void:
	for shot in encounter.enemy_shots:
		_draw_enemy_shot_sprite(shot.position)
	# R17: on loss, keep the lethal sentry or wall shot visible on the frozen hit
	# above every other effect during the hold.
	if encounter.outcome == Encounter.Outcome.LOST:
		for fx in effects:
			if fx.kind == &"hull_hit":
				var cause: StringName = fx.get("cause", &"")
				if cause == &"sentry" or cause == &"wall":
					_draw_enemy_shot_sprite(fx.get("pos", Vector2.ZERO))


func _draw_enemy_shot_sprite(at: Vector2) -> void:
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, 0, 2, Vector2(20.0, 22.0), at)


# ---- effects ---------------------------------------------------------------

func _draw_effects_layer(layer: StringName) -> void:
	for fx in effects:
		if fx.kind == layer:
			_draw_effect(layer, fx)


func _draw_spark(row: int, ttl: int, max_ttl: int, pos: Vector2) -> void:
	var col: int = clampi(int((1.0 - float(ttl) / float(maxi(max_ttl, 1))) * 6.0), 0, 5)
	Art.frame(self, TEX_SPARKS, SPARKS_FRAME, col, row, SPARKS_PIVOT, pos)


func _draw_burst(row: int, ttl: int, max_ttl: int, pos: Vector2) -> void:
	var col: int = clampi(int((1.0 - float(ttl) / float(maxi(max_ttl, 1))) * 8.0), 0, 7)
	Art.frame(self, TEX_BURSTS, BURSTS_FRAME, col, row, BURSTS_PIVOT, pos)


func _draw_effect(kind: StringName, fx: Dictionary) -> void:
	var pos: Vector2 = fx.get("pos", Vector2.ZERO)
	var ttl: int = int(fx.get("ttl", 1))
	var max_ttl: int = int(fx.get("max_ttl", 1))
	match kind:
		&"spark":
			_draw_spark(0, ttl, max_ttl, pos)
		&"spark_joined":
			_draw_spark(1, ttl, max_ttl, pos)
		&"pickup":
			_draw_spark(2, ttl, max_ttl, pos)
		&"hull_hit":
			_draw_spark(3, ttl, max_ttl, pos)
		&"muzzle":
			_draw_spark(int(fx.get("row", 4)), ttl, max_ttl, pos)
		&"muzzle_enemy":
			_draw_spark(int(fx.get("row", 6)), ttl, max_ttl, pos)
		&"explosion", &"clamp_break":
			_draw_burst(int(fx.get("row", 0)), ttl, max_ttl, pos)
		_:
			pass


# ---- launch, convoy and clear scenery --------------------------------------

func _draw_launch_screen() -> void:
	var total: float = float(main.LAUNCH_TICKS)
	var p: float = clampf(float(main.state_ticks) / total, 0.0, 1.0)
	var drop: float = p * p * (3.0 - 2.0 * p)
	var leave: float = clampf((p - 0.35) / 0.65, 0.0, 1.0)
	var leave_e: float = leave * leave * (3.0 - 2.0 * leave)
	_draw_scenery(float(main.state_ticks) * SCROLL_PER_TICK, 1.0, true, -1000.0)
	var ark_center := Vector2(180.0, 86.0 - 250.0 * leave_e)
	Art.frame(self, TEX_ARK, ARK_FRAME, 0, 0, ARK_PIVOT, ark_center)
	var chosen: Fighter = encounter.fighter
	var other: Fighter = SWEEPER_FIGHTER if chosen == LATCH_FIGHTER else LATCH_FIGHTER
	var dock_other := ark_center + Vector2(-53.0, 90.0)
	var dock_chosen := ark_center + Vector2(53.0, 90.0)
	_draw_ship(dock_other, other, 1, false, false, 2, int(main.scroll_ticks))
	var craft_pos: Vector2 = dock_chosen.lerp(encounter.stage.start, drop)
	_draw_ship(craft_pos, chosen, 1, false, true, 2, int(main.scroll_ticks))


func _draw_victory_convoy(v: float) -> void:
	var travel: float = clampf((v - 0.04) / 0.72, 0.0, 1.0)
	var ty: float = lerpf(880.0, -220.0, travel)
	var ark_center := Vector2(180.0, ty)
	var ticks: int = int(main.state_ticks)
	var col_left: int = posmod(int(ticks / 3), 4)
	var col_right: int = posmod(int((ticks + 2) / 3), 4)
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, col_left, 0, Vector2(20.0, 8.0), ark_center + Vector2(-90.0, 52.0))
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, col_right, 0, Vector2(20.0, 8.0), ark_center + Vector2(90.0, 52.0))
	Art.frame(self, TEX_ARK, ARK_FRAME, 0, 0, ARK_PIVOT, ark_center)
	var chosen: Fighter = encounter.fighter
	var other: Fighter = SWEEPER_FIGHTER if chosen == LATCH_FIGHTER else LATCH_FIGHTER
	_draw_ship(ark_center + Vector2(0.0, 90.0), other, 1, false, false, 2, ticks)


func _draw_clear_screen() -> void:
	# Cleared Launch Rail: every coil lit, nothing blocking the way.
	_draw_scenery(_course_scroll(), 0.35, false, -1000.0)


# ---- fighter screen --------------------------------------------------------

func _draw_fighter_screen() -> void:
	var visible := _visible_int()
	draw_rect(visible, SPACE)
	_draw_stars(float(main.scroll_ticks) * SCROLL_PER_TICK, visible)
	if main == null or main.hud == null:
		return
	var menu: Control = main.hud.menu
	if menu.card_rects.size() < 2:
		return
	var pt: int = int(main.preview_ticks)
	var fighters: Array[Fighter] = [LATCH_FIGHTER, SWEEPER_FIGHTER]
	for i in 2:
		var card: Rect2 = Rect2(menu.card_rects[i].position - position, menu.card_rects[i].size)
		var preview: Rect2 = Rect2(menu.preview_rects[i].position - position, menu.preview_rects[i].size)
		var selected: bool = i == int(main.fighter_index)
		Art.fill_cut(self, card, 8.0, Color("0a1a2c") if selected else Color("071322"))
		var clip := Art.integer_rect(preview)
		draw_rect(clip, PREVIEW_BG)
		_draw_fighter_preview(fighters[i], clip, selected, pt)


func _draw_fighter_preview(fighter: Fighter, clip: Rect2, selected: bool, pt: int) -> void:
	var center_x: float = clip.get_center().x
	var craft := Vector2(center_x, clip.end.y - 68.0)
	var scout_y: float = craft.y - 120.0
	var speed: float = 80.0 / 60.0
	# The same crossing scout in each column: fully inside the preview card,
	# crossing the center at tick 75 of every 240-tick cycle at fight speed.
	# Shots fire every 12 ticks (volley ticks 3, 15, ...) at 10 px per tick; the
	# volley fired at tick 63 lands on the scout at tick 75 and stops there.
	var t: int = pt % 240
	var span_ticks: int = int(floor(minf(56.0, clip.size.x * 0.5 - 16.0) / speed))
	var finish_tick: int = 63
	var hit_tick: int = 75
	var shots: PackedVector3Array = fighter.forward_shots(1)
	# Plain dark menu preview: flat shadow under the craft, clipped to the preview.
	var shadow_row := _fighter_row(fighter, 1, selected)
	Art.frame_clipped(self, TEX_FIGHTERS, FIGHTER_FRAME, 2, shadow_row, FIGHTER_PIVOT,
		craft + Vector2(8.0, 12.0), clip, Color(0.0, 0.0, 0.0, 0.6))
	var scout_visible: bool = t >= hit_tick - span_ticks and t <= hit_tick + span_ticks
	var scout_pos := Vector2(center_x + float(t - hit_tick) * speed, scout_y)
	if scout_visible:
		Art.frame_clipped(self, TEX_ENEMIES, ENEMY_FRAME, 0, 0, ENEMY_PIVOT, scout_pos, clip)
	# Flying rank 1 forward shots, clipped to the card; the landed volley stops.
	for back in range(0, 46):
		var f: int = pt - back
		if f < 0 or f % 12 != 3:
			continue
		if t >= hit_tick and back == t - finish_tick:
			continue
		var y: float = craft.y - 10.0 * float(back)
		for slot_i in shots.size():
			var v: Vector3 = shots[slot_i]
			_draw_friendly_shot_sprite(fighter.shape, 1, false, Vector2(craft.x + v.x, y), Vector2.UP, slot_i, pt, clip)
	# The hit tick: one heavy spear at center or two gold lances at +-12 strike
	# the scout; they sink for two ticks while the sparks land on top.
	var impact_i: int = t - hit_tick
	if impact_i >= 0 and impact_i <= 2:
		for slot_i in shots.size():
			var v2: Vector3 = shots[slot_i]
			_draw_friendly_shot_sprite(fighter.shape, 1, false,
				Vector2(center_x + v2.x, scout_y + float(impact_i) * 1.5), Vector2.UP, slot_i, pt, clip)
	if t >= hit_tick and t <= hit_tick + 5:
		var ttl: int = 6 - (t - hit_tick)
		var spark_row: int = 0 if fighter.shape == &"latch" else 1
		var col: int = clampi(int((1.0 - float(ttl) / 6.0) * 6.0), 0, 5)
		Art.frame_clipped(self, TEX_SPARKS, SPARKS_FRAME, col, spark_row, SPARKS_PIVOT,
			Vector2(center_x, scout_y), clip)
	if selected:
		_draw_engine_pair(craft, 2, pt)
	Art.frame_clipped(self, TEX_FIGHTERS, FIGHTER_FRAME, 2, _fighter_row(fighter, 1, selected), FIGHTER_PIVOT, craft, clip)
	# Muzzle flashes at the real forward ports (y - 36).
	for back in range(0, 3):
		var f2: int = pt - back
		if f2 < 0 or f2 % 12 != 3:
			continue
		var muzzle_ttl: int = 3 - back
		var muzzle_row: int = 4 if fighter.shape == &"latch" else 5
		var mcol: int = clampi(int((1.0 - float(muzzle_ttl) / 3.0) * 6.0), 0, 5)
		for slot_i in shots.size():
			var v3: Vector3 = shots[slot_i]
			Art.frame_clipped(self, TEX_SPARKS, SPARKS_FRAME, mcol, muzzle_row, SPARKS_PIVOT,
				Vector2(craft.x + v3.x, craft.y - 36.0), clip)


# ---- orbital map screen ----------------------------------------------------

func _draw_map_screen() -> void:
	var visible := _visible_int()
	draw_rect(visible, SPACE)
	_draw_stars(float(main.scroll_ticks) * SCROLL_PER_TICK, visible)
	if main == null or main.hud == null:
		return
	var menu: Control = main.hud.menu
	var scope_view: Rect2 = menu.map_scope
	if scope_view.size.y <= 1.0:
		return
	var scope := Rect2(scope_view.position - position, scope_view.size)
	var center := scope.get_center()
	Art.frame(self, TEX_ORBITAL, ORBITAL_FRAME, 0, 0, Vector2.ZERO, center - Vector2(160.0, 140.0))
