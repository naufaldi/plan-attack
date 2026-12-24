extends Node2D
## Draws the arena from Encounter state and one-shot events with the original
## pixel-art atlases, at 1:1 and on whole pixels. View-only effects live here;
## they never feed back into the rules.

const Art := preload("res://pixel_art.gd")

const TEX_HORIZONS: Texture2D = preload("res://art/horizons.png")
const TEX_BAFFLES: Texture2D = preload("res://art/baffles.png")
const TEX_GANTRIES: Texture2D = preload("res://art/gantries.png")
const TEX_TOWERS: Texture2D = preload("res://art/towers.png")
const TEX_PYLONS: Texture2D = preload("res://art/pylons.png")
const TEX_SIEGE: Texture2D = preload("res://art/siege.png")
const TEX_ASTEROIDS: Texture2D = preload("res://art/asteroids.png")
const TEX_SHARDS: Texture2D = preload("res://art/shards.png")
const SIEGE_FRAME := Vector2i(40, 40)
const SIEGE_PIVOT := Vector2(20, 20)
const TEX_VARIANTS: Texture2D = preload("res://art/variants.png")
const TEX_MODES: Texture2D = preload("res://art/fire_modes.png")
const TEX_MOUNTS: Texture2D = preload("res://art/mounts.png")
const TEX_FLARES: Texture2D = preload("res://art/core_flare.png")
const FLARE_FRAME := Vector2i(48, 48)
const FLARE_PIVOT := Vector2(24, 24)
const SKY_FRAME := Vector2i(360, 1120)
const GANTRY_FRAME := Vector2i(360, 1408)
const SKY_CENTER_SCROLL := [480.0, 1780.0, 3580.0, 4480.0]
const DAWN_TICKS := 120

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
				if kind == &"turret":
					# Only the head explodes. The empty socket stays on the moving rail.
					var life := maxi(1, encounter_now.stage.calm_tick - encounter_now.ticks)
					effects.append({"kind": &"socket", "pos": event.at, "ttl": life, "max_ttl": life,
						"heavy": event.variant == &"siege_tower"})
				if kind == &"asteroid":
					effects.append({"kind": &"shatter", "pos": event.at, "ttl": 20, "max_ttl": 20,
						"row": int(event.variant == &"large")})
					continue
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
					"lethal_shot": event.get("lethal_shot"),
				})
			&"immune_block":
				effects.append({"kind": &"immune_block", "pos": event.at, "ttl": 6, "max_ttl": 6})
			&"sentry_fired", &"turret_fired":
				for muzzle: Vector2 in event.muzzles:
					effects.append({"kind": &"muzzle_enemy", "pos": muzzle, "ttl": 5, "max_ttl": 5, "row": 6})
			&"clamp_broken":
				effects.append({"kind": &"clamp_break", "pos": event.at, "ttl": 24, "max_ttl": 24, "row": 3})
			&"volley_fired":
				_spawn_muzzles(event, encounter_now)
			_:
				pass
	for key: String in groups:
		var list: Array = groups[key]
		var new_flare: bool = encounter_now.gun_mode == 1 and int(list[0].group) >= 0
		if list.size() >= 2:
			var sum := Vector2.ZERO
			for event: Dictionary in list:
				sum += Vector2(event.at)
			effects.append({"kind": &"spark_joined", "pos": sum / float(list.size()), "ttl": 12, "max_ttl": 12,
				"flare": new_flare, "enemy_id": list[0].get("enemy_id", 0)})
		else:
			var shot: Dictionary = list[0]
			effects.append({"kind": &"spark", "pos": shot.at, "ttl": 9, "max_ttl": 9,
				"flare": new_flare, "enemy_id": shot.get("enemy_id", 0)})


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
	# A Slug sees side-only volleys. Rapid alternates ports and can fire
	# twice between diagonals. Use the exact emitted set for this tick.
	for dx: float in event.forward_offsets:
		effects.append({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(dx, -36.0),
			"ttl": 3, "max_ttl": 3, "row": 4 if shape == &"latch" else 5, "flare": event.mode == 1,
		})
	for dx: float in event.diagonal_offsets:
		effects.append({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(dx, -18.0),
			"ttl": 3, "max_ttl": 3, "row": 7 if shape == &"latch" else 5,
		})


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
			Art.frame_clipped(self, TEX_TRUSSES, Vector2i(360, 1080), 0, 0, Vector2.ZERO, Vector2(0.0, float(ty)), visible, Color(1, 1, 1, 0.38))
		k += 1


func _draw_carriers(rail_scroll: float, window_dim: float, visible: Rect2) -> void:
	# Keep the loading cranes in the berths. Their last arms scroll off
	# the foot of the screen as the capacitor banks come into view.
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
			if ty >= int(visible.end.y) or ty + 288 <= int(visible.position.y):
				continue
			# Tie each structure to its position along the rail. A change of
			# sector must never repaint a building that is still on screen.
			var distance := rail_scroll - ty
			if distance < 660:
				Art.frame_clipped(self, TEX_CRANE, Vector2i(96, 288), side, 0, Vector2.ZERO,
					Vector2(crane_x, float(ty)), visible)
			else:
				var row := 0 if distance < 2380 else (1 if distance < 4050 else 2)
				var x := -4 if side == 0 else 300
				Art.frame_clipped(self, TEX_BAFFLES, Vector2i(64, 288), side, row, Vector2.ZERO,
					Vector2(x, ty), visible, Color(0.74, 0.79, 0.84, 1))
				_add_receiver(Rect2(0 if side == 0 else 326, ty + 50, 34, 177), visible)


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


func _draw_horizon(sector: int, rail_scroll: float, clip: Rect2, opacity: float) -> void:
	var offset: float = rail_scroll - SKY_CENTER_SCROLL[sector]
	var origin := Vector2(0, roundf(-240.0 + offset * 0.1))
	Art.frame_clipped(self, TEX_HORIZONS, SKY_FRAME, sector, 0, Vector2.ZERO,
		origin, clip, Color(1, 1, 1, opacity))


func _draw_route(rail_scroll: float, visible: Rect2) -> void:
	var sector: int = encounter.sector_index()
	# Use the encounter clock here. Rail movement stops at the clamps
	# but the last two seconds of the sky transition still have to finish.
	var elapsed: int = encounter.ticks - encounter.stage.sector_ticks[sector]
	var blend := 1.0
	if sector > 0 and elapsed >= 0 and elapsed < DAWN_TICKS:
		blend = smoothstep(0.0, float(DAWN_TICKS), float(elapsed))
		_draw_horizon(sector - 1, rail_scroll, visible, 1.0)
	_draw_horizon(sector, rail_scroll, visible, blend)
	_draw_trusses(rail_scroll, visible)
	# These two frames are a continuous 2816-unit mural from the evacuation
	# berths to the blockade. It moves past the camera exactly once.
	var y := roundf(rail_scroll * 0.4) - 1936.0
	for i in 2:
		Art.frame_clipped(self, TEX_GANTRIES, GANTRY_FRAME, i, 0, Vector2.ZERO,
			Vector2(0, y + i * GANTRY_FRAME.y), visible, Color(0.78, 0.82, 0.90, 0.88))


func _draw_scenery(rail_scroll: float, window_dim: float, show_transports: bool, coils_lit_from_y: float) -> void:
	var visible := _visible_int()
	_receivers.clear()
	draw_rect(visible, SPACE)
	_draw_stars(rail_scroll, visible)
	_draw_route(rail_scroll, visible)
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
		window_dim = lerpf(0.35, 1.0, smoothstep(0.18, 0.58, victory_v))
	elif phase == Encounter.Phase.APPROACH:
		elapsed = clampf(float(encounter.ticks) / maxf(float(encounter.stage.calm_tick), 1.0), 0.0, 1.0)
		window_dim = lerpf(1.0, 0.42, elapsed)
	else:
		coils_lit_from_y = 300.0
		window_dim = 0.35
		if encounter.phase == Encounter.Phase.CALM and encounter.ticks < encounter.stage.calm_tick + 180:
			coils_lit_from_y = -1000.0
	_draw_scenery(rail_scroll, window_dim, true, coils_lit_from_y)
	_draw_pylons()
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
	_draw_effects_layer(&"shatter")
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
	_draw_effects_layer(&"immune_block")


func _course_scroll() -> float:
	var progress := mini(encounter.ticks, encounter.stage.calm_tick)
	if encounter.stage.calm_tick <= 0:
		# Boss practice skips the approach. Start at the end of its mural.
		progress = encounter.stage.sector_ticks[3]
	return (int(main.LAUNCH_TICKS) + progress) * encounter.stage.rail_speed / Encounter.TICKS_PER_SECOND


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
## The retrofit rides on the rigid center chassis. Both wings can bank
## independently without moving the muzzle or changing the hit area.
func _draw_mount(at: Vector2, fighter: Fighter, rank: int, lit: bool, tick: int, clip: Rect2) -> void:
	var slug := fighter.shape == &"latch"
	var row := (0 if slug else 3) + (0 if not lit else (2 if rank == 3 else 1))
	var cycle := fighter.forward_interval(1) * (1 if slug else 2)
	var frame := int(posmod(tick, cycle) * 4 / cycle)
	Art.frame_clipped(self, TEX_MOUNTS, Vector2i(48, 48), frame, row, Vector2(24, 41), at, clip)


func _draw_ship(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool,
		bank_col: int, ticks: int) -> void:
	if immune:
		Art.frame(self, TEX_IMMUNE, FIGHTER_FRAME, bank_col, _immune_row(fighter), FIGHTER_PIVOT, at)
		return
	if lit:
		_draw_engine_pair(at, bank_col, ticks)
	Art.frame(self, TEX_FIGHTERS, FIGHTER_FRAME, bank_col, _fighter_row(fighter, gun_rank, lit), FIGHTER_PIVOT, at)
	if lit and encounter.gun_mode == 1:
		_draw_mount(at, fighter, gun_rank, true, ticks - 1, _visible_int())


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
	if encounter.outcome == Encounter.Outcome.WON and _signal_on(int(main.state_ticks) - 213):
		for direction in [-1, 1]:
			var lamp := ship.round() + Vector2(26 * direction, -5)
			draw_rect(Rect2(lamp - Vector2(7, 7), Vector2(14, 14)), Color(0.27, 1.0, 0.85, 0.23))
			draw_rect(Rect2(lamp - Vector2(4, 4), Vector2(8, 8)), MINT)
			draw_rect(Rect2(lamp - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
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
	if not stripe.harmful:
		return
	var age: int = encounter.ticks - stripe.start_tick
	var warn_ticks: int = encounter.stage.stripe_warning_ticks
	var strike_ticks: int = encounter.stage.stripe_strike_ticks
	if age < warn_ticks or age >= warn_ticks + strike_ticks:
		return
	var half: float = stripe.width / 2.0
	var left: float = stripe.center_x - half
	var top: float = stripe.top
	var height: float = Encounter.ARENA.y - top
	# A hot core and amber edges occupy the exact width of the live attack.
	draw_rect(Rect2(left - 2.0, top - 2.0, half * 2.0 + 4.0, height + 2.0), EDGE_DARK)
	draw_rect(Rect2(left, top, half * 2.0, height), ENEMY_SHOT)
	draw_rect(Rect2(left + 2.0, top, half * 2.0 - 4.0, height), GOLD)
	draw_rect(Rect2(left + 6.0, top, half * 2.0 - 12.0, height), STRIKE)
	draw_rect(Rect2(stripe.center_x - half * 0.4, top, half * 0.8, height), Color("fffcef"))


# ---- boss (Deadbolt) -------------------------------------------------------

func _clamp_charge(index: int) -> float:
	for stripe in encounter.stripes:
		if (stripe.source == &"clamp" or stripe.source == &"preview") and stripe.owner_id == index:
			var age: int = encounter.ticks - stripe.start_tick
			if age < encounter.stage.stripe_warning_ticks:
				return clampf(float(age) / float(maxi(encounter.stage.stripe_warning_ticks, 1)), 0.0, 1.0)
	return 0.0


func _clamp_striking(index: int) -> bool:
	for stripe in encounter.stripes:
		if (stripe.source == &"clamp" or stripe.source == &"preview") and stripe.owner_id == index:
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
			_draw_clamp_charge_glow(row)
			_draw_clamp_meter(pos, row)
	Art.frame(self, TEX_DRIVE, DRIVE_FRAME, drive_col, 0, DRIVE_PIVOT, drive_pos)
	if shutters:
		var dx: float = 14.0 + 21.0 * open_amount
		Art.frame(self, TEX_SHUTTERS, SHUTTER_FRAME, 0, 0, SHUTTER_PIVOT, drive_pos + Vector2(-dx, 0.0))
		Art.frame(self, TEX_SHUTTERS, SHUTTER_FRAME, 1, 0, SHUTTER_PIVOT, drive_pos + Vector2(dx, 0.0))
	if phase == Encounter.Phase.DRIVE and not defeated:
		_draw_launch_rack(stage)
	if phase == Encounter.Phase.DRIVE and not defeated and encounter.drive_step == Encounter.DriveStep.WARNING:
		# The drive charges behind closed shutters. Put the lamps on their
		# visible faces, clear of the player's central stream of shots.
		var elapsed := encounter.ticks - encounter.drive_step_start_tick
		var fraction := float(elapsed) / float(maxi(stage.drive_warning_ticks, 1))
		_draw_charge_glow(drive_pos + Vector2(-14, 5), fraction)
		_draw_charge_glow(drive_pos + Vector2(14, 5), fraction)
	if is_phase2 or defeated:
		_draw_drive_meter(drive_pos, defeated)


## The drive feeds a rack under the hull. All ports look identical until
## release. Only live pellets expose the opening the player can fly through.
func _draw_launch_rack(stage: LaunchRail) -> void:
	var x := stage.wall_first_x
	var age := encounter.ticks - encounter.drive_step_start_tick
	var hot := encounter.drive_step == Encounter.DriveStep.WALL and age < 6
	var y := stage.drive_wall_start_y
	draw_rect(Rect2(0, y - 5, Encounter.ARENA.x, 8), INK)
	draw_rect(Rect2(0, y - 3, Encounter.ARENA.x, 3), Color("486273"))
	while x <= stage.wall_last_x:
		Art.frame(self, TEX_SIEGE, SIEGE_FRAME, int(hot), 1, SIEGE_PIVOT, Vector2(x, y))
		x += stage.wall_shot_spacing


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


func _draw_clamp_charge_glow(index: int) -> void:
	var mouth: Vector2 = encounter.clamp_muzzle(index)
	var charge: float = _clamp_charge(index)
	if charge > 0.0:
		_draw_charge_glow(mouth, charge)
	elif _clamp_striking(index):
		_draw_charge_glow(mouth, 1.0)


## A small charge stays on the gun until it fires.
func _draw_charge_glow(center: Vector2, fraction: float) -> void:
	var f: float = clampf(fraction, 0.0, 1.0)
	if f <= 0.0:
		return
	var c: Vector2 = center.round()
	var arm: float = 4.0 + floorf(f * 5.0)
	draw_rect(Rect2(c.x - arm - 1.0, c.y - 3.0, arm * 2.0 + 2.0, 6.0), INK)
	draw_rect(Rect2(c.x - 3.0, c.y - arm - 1.0, 6.0, arm * 2.0 + 2.0), INK)
	draw_rect(Rect2(c.x - arm, c.y - 1.0, arm * 2.0, 2.0), ENEMY_SHOT)
	draw_rect(Rect2(c.x - 1.0, c.y - arm, 2.0, arm * 2.0), ENEMY_SHOT)
	if f >= 0.35:
		var core: float = 2.0 + floorf(f * 2.0)
		draw_rect(Rect2(c.x - core, c.y - core, core * 2.0, core * 2.0), ENEMY_SHOT_HI)
		draw_rect(Rect2(c.x - 1.0, c.y - 1.0, 2.0, 2.0), Color.WHITE)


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


func _enemy_sheet(enemy: Encounter.Enemy) -> Texture2D:
	if enemy.kind == &"turret":
		return TEX_TOWERS
	if enemy.kind == &"asteroid":
		return TEX_ASTEROIDS
	return TEX_VARIANTS if enemy.variant != &"" else TEX_ENEMIES


func _enemy_cell(enemy: Encounter.Enemy) -> Vector2i:
	if enemy.kind == &"turret":
		# One drawing at each five-degree detent. The middle frame faces down.
		var col := 12 + roundi(rad_to_deg(enemy.aim_angle) / 5.0)
		return Vector2i(col, int(enemy.variant == &"siege_tower"))
	if enemy.kind == &"asteroid":
		var large := enemy.variant == &"large"
		var row := int(large) + (2 if enemy.health * 2 <= enemy.max_health else 0)
		var cadence := 8 if large else 5
		return Vector2i(posmod(int(enemy.move_ticks / cadence) + enemy.id, 16), row)
	match enemy.variant:
		&"weaver":
			# Match the sign of the horizontal velocity, flattening at the extrema.
			var dx := cos(float(enemy.move_ticks) * TAU / maxi(1, encounter.stage.weaver_period_ticks))
			return Vector2i(1 if absf(dx) < 0.23 else (0 if dx < 0.0 else 2), 0)
		&"bulwark":
			return Vector2i(1 if enemy.health * 2 <= enemy.max_health else 0, 1)
		&"twin_sentry":
			return Vector2i(1 if enemy.flashing else 0, 2)
		&"escort":
			return Vector2i(posmod(int(encounter.ticks / 8) + enemy.id, 2), 4)
	match enemy.kind:
		&"sentry":
			return Vector2i(1 if enemy.flashing else 0, 1)
		&"battery":
			var row := 3 if enemy.variant == &"carriage_battery" else 2
			if _battery_striking(enemy):
				return Vector2i(4, row)
			var charge := _battery_charge(enemy)
			return Vector2i(1 + clampi(int(charge * 4.0), 0, 3) if charge > 0.0 else 0, row)
		&"skiff":
			return Vector2i(posmod(int(encounter.ticks / 8) + enemy.id, 2), 3)
	return Vector2i.ZERO


func _draw_carriage_rail(enemy: Encounter.Enemy) -> void:
	if enemy.rail_xs.is_empty():
		return
	var front := mini(enemy.next_warning, enemy.rail_xs.size() - 1)
	var dx := enemy.rail_xs[front] - enemy.position.x
	for side in [-1, 1]:
		var anchor := enemy.position.round() + Vector2(26 * side, 0)
		draw_rect(Rect2(anchor - Vector2(6, 3), Vector2(13, 6)), INK)
		draw_rect(Rect2(anchor - Vector2(5, 1), Vector2(11, 2)), Color("89a3aa"))
		if encounter.ticks >= enemy.rail_lock_until and dx * side < 0:
			var spray := posmod(encounter.ticks, 9)
			draw_rect(Rect2(anchor + Vector2(side * spray, spray), Vector2(2, 2)), GOLD)
			draw_rect(Rect2(anchor + Vector2(side * (4 + spray), -4), Vector2(2, 1)), EDGE_LIGHT)


## Follow the hull, even if it has already moved away from the impact spark.
func _impact_tint(enemy_id: int) -> Color:
	for fx in effects:
		if fx.get("enemy_id", 0) == enemy_id and fx.max_ttl - fx.ttl < 4:
			return Color(2.6, 2.3, 1.8)
	return Color.WHITE


func _draw_pylons() -> void:
	for fx in effects:
		if fx.kind != &"socket":
			continue
		var travel: float = (fx.max_ttl - fx.ttl) * encounter.stage.rail_speed / Encounter.TICKS_PER_SECOND
		var pos: Vector2 = fx.pos + Vector2.DOWN * travel
		if not fx.heavy:
			_draw_truss(pos, Color(0.64, 0.66, 0.68))
		Art.frame(self, TEX_PYLONS, Vector2i(160, 64), int(fx.heavy), 1, Vector2(80, 32), pos)
	for enemy in encounter.enemies:
		if enemy.kind != &"turret":
			continue
		# The big gun bolts directly to the rail. Smaller heads sit on trusses.
		if enemy.variant != &"siege_tower":
			_draw_truss(enemy.position, Color.WHITE)
		var cell := _enemy_cell(enemy)
		Art.frame(self, TEX_TOWERS, ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			enemy.position + Vector2(2, 2), SHADOW_TINT)


func _draw_truss(at: Vector2, tint: Color) -> void:
	var side := int(at.x > Encounter.ARENA.x * 0.5)
	Art.frame(self, TEX_PYLONS, Vector2i(160, 64), side, 0, Vector2(80, 32), at, tint)


func _draw_enemies() -> void:
	for enemy in encounter.enemies:
		var cell := _enemy_cell(enemy)
		if enemy.variant == &"carriage_battery" and cell.x == 0:
			_draw_carriage_rail(enemy)
		Art.frame(self, _enemy_sheet(enemy), ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			enemy.position, _impact_tint(enemy.id))
	# Every muzzle light goes above every body, so a bulwark flying ahead of a
	# gun never hides that gun's warning.
	for enemy in encounter.enemies:
		if enemy.kind == &"battery":
			var charge: float = _battery_charge(enemy)
			if charge > 0.0:
				_draw_charge_glow(encounter.enemy_muzzles(enemy)[0], charge)
		elif enemy.kind == &"sentry" and enemy.flashing:
			_draw_gun_warning(enemy, enemy.flash_start_tick, encounter.stage.sentry_flash_ticks)
		elif enemy.kind == &"turret" and (enemy.charging or enemy.burst_left > 0):
			_draw_gun_warning(enemy, enemy.charge_start_tick, enemy.charge_total)


func _draw_enemy_shadows() -> void:
	for enemy in encounter.enemies:
		if enemy.kind == &"turret":
			continue
		var cell := _enemy_cell(enemy)
		Art.shadow(self, _enemy_sheet(enemy), ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			enemy.position, Vector2(6.0, 8.0), _receivers, SHADOW_TINT)


func _draw_gun_warning(enemy: Encounter.Enemy, start_tick: int, ticks: int) -> void:
	var elapsed := encounter.ticks - start_tick
	var fraction := clampf(float(elapsed) / maxi(ticks, 1), 0.0, 1.0)
	var muzzles := encounter.enemy_muzzles(enemy)
	if enemy.kind == &"turret":
		# During a sweep, a barrel goes dark once its round is out.
		var lit := PackedVector2Array()
		for barrel in encounter.unfired_barrels(enemy):
			lit.append(muzzles[barrel])
		muzzles = lit
	for muzzle: Vector2 in muzzles:
		if enemy.variant == &"siege_tower":
			var ring := 2 if fraction < 0.5 else 3
			Art.frame(self, TEX_SIEGE, SIEGE_FRAME, ring, 1, SIEGE_PIVOT, muzzle)
			_draw_charge_glow(muzzle, fraction)
		elif enemy.kind == &"turret":
			_draw_flash(muzzle.round(), fraction * 0.46)
		else:
			_draw_flash(muzzle.round(), fraction)


func _draw_flash(muzzle: Vector2, fraction: float) -> void:
	var r := 3 + int(fraction * 4.0)
	draw_rect(Rect2(muzzle - Vector2(r + 1, r - 1), Vector2(2 * r + 3, 2 * r - 1)), INK)
	draw_rect(Rect2(muzzle - Vector2(r - 1, r + 1), Vector2(2 * r - 1, 2 * r + 3)), INK)
	draw_rect(Rect2(muzzle - Vector2(r, r - 2), Vector2(2 * r + 1, 2 * r - 3)), ENEMY_SHOT)
	draw_rect(Rect2(muzzle - Vector2(r - 2, r), Vector2(2 * r - 3, 2 * r + 1)), ENEMY_SHOT)
	draw_rect(Rect2(muzzle - Vector2(r - 2, r - 2), Vector2.ONE * (2 * r - 3)), ENEMY_SHOT_HI)
	draw_rect(Rect2(muzzle - Vector2(r - 1, 1), Vector2(2 * r - 1, 3)), Color.WHITE)
	draw_rect(Rect2(muzzle - Vector2(1, r - 1), Vector2(3, 2 * r - 1)), Color.WHITE)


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
		_draw_friendly_shot_sprite(shape, rank, shot.diagonal, shot.position, shot.velocity, shot.slot, ticks, clip, encounter.gun_mode)


func _draw_friendly_shot_sprite(shape: StringName, rank: int, diagonal: bool, at: Vector2,
		velocity: Vector2, slot: int, ticks: int, clip: Rect2, mode: int) -> void:
	var sheet := TEX_ORDNANCE
	var row := 0
	if diagonal:
		var leftward: bool = velocity.x < 0.0
		if shape == &"latch":
			row = 5 if leftward else 6
		else:
			row = 7 if leftward else 8
	elif mode == 1:
		sheet = TEX_MODES
		row = 0 if shape == &"latch" else 2
		if shape == &"latch" and absf(velocity.x) > 24.0:
			row = 4 if velocity.x < 0.0 else 6
		if rank >= 3:
			row += 1
	elif shape == &"latch":
		row = 0 if rank <= 1 else (1 if rank == 2 else 2)
	else:
		row = 4 if rank >= 3 else 3
	var col: int = posmod(int(ticks / 3) + slot, 4)
	if clip.size.x > 0.0 and clip.size.y > 0.0:
		Art.frame_clipped(self, sheet, ORDNANCE_FRAME, col, row, ORDNANCE_PIVOT, at, clip)
	else:
		Art.frame(self, sheet, ORDNANCE_FRAME, col, row, ORDNANCE_PIVOT, at)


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
		if shot.passing:
			# A pellet spent against a shield is no longer a live red threat.
			var p := shot.position.round()
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("345267"))
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color("82a8b3"))
		else:
			_draw_enemy_shot_sprite(shot.position, shot.kind)
	# R17: on loss, keep the lethal projectile visible on the frozen hit
	# above every other effect during the hold.
	if encounter.outcome == Encounter.Outcome.LOST:
		for fx in effects:
			var lethal: Encounter.EnemyShot = fx.get("lethal_shot")
			if lethal != null:
				_draw_enemy_shot_sprite(lethal.position, lethal.kind)


func _draw_enemy_shot_sprite(at: Vector2, kind: StringName) -> void:
	if kind == &"heavy_shell":
		var col := posmod(int(encounter.ticks / 6), 4)
		Art.frame(self, TEX_SIEGE, SIEGE_FRAME, col, 0, SIEGE_PIVOT, at)
		return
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
	if fx.get("flare", false):
		var index := 0 if encounter.fighter.shape == &"latch" else 1
		var col := clampi(int(6.0 * (max_ttl - ttl) / max_ttl), 0, 5)
		if kind == &"muzzle":
			index += 2
		Art.frame(self, TEX_FLARES, FLARE_FRAME, col, index, FLARE_PIVOT, pos)
		if kind != &"spark_joined":
			return
	match kind:
		&"spark":
			_draw_spark(0, ttl, max_ttl, pos)
		&"spark_joined":
			_draw_spark(1, ttl, max_ttl, pos)
		&"pickup":
			_draw_spark(2, ttl, max_ttl, pos)
		&"hull_hit":
			_draw_spark(3, ttl, max_ttl, pos)
		&"immune_block":
			_draw_immune_block(pos, ttl, max_ttl)
		&"muzzle":
			_draw_spark(int(fx.get("row", 4)), ttl, max_ttl, pos)
		&"muzzle_enemy":
			_draw_spark(int(fx.get("row", 6)), ttl, max_ttl, pos)
		&"shatter":
			var col := clampi(int(8.0 * (max_ttl - ttl) / max_ttl), 0, 7)
			Art.frame(self, TEX_SHARDS, ENEMY_FRAME, col, fx.row, ENEMY_PIVOT, pos)
		&"explosion", &"clamp_break":
			_draw_burst(int(fx.get("row", 0)), ttl, max_ttl, pos)
		_:
			pass


func _draw_immune_block(pos: Vector2, ttl: int, max_ttl: int) -> void:
	var life: float = clampf(float(ttl) / float(maxi(max_ttl, 1)), 0.0, 1.0)
	var r: float = 4.0 + roundf((1.0 - life) * 4.0)
	var p: Vector2 = pos.round()
	var ring := PackedVector2Array([
		p + Vector2(0.0, -r), p + Vector2(r, 0.0), p + Vector2(0.0, r),
		p + Vector2(-r, 0.0), p + Vector2(0.0, -r),
	])
	draw_polyline(ring, Color(INK.r, INK.g, INK.b, 0.85 * life), 4.0)
	draw_polyline(ring, Color(MINT.r, MINT.g, MINT.b, 0.9 * life), 2.0)


# ---- launch, convoy and clear scenery --------------------------------------

func _signal_on(tick: int) -> bool:
	return (tick >= 0 and tick < 12) or (tick >= 23 and tick < 35)


## Iri's sister signals from the same cabin before launch and on escape.
## The two short blinks work even when the phone is muted.
func _draw_cabin(center: Vector2, tick: int) -> void:
	var window := Rect2(center.round() + Vector2(-5, -12), Vector2(11, 8))
	var lit := _signal_on(tick)
	if lit:
		draw_rect(window.grow(6), Color(0.16, 1.0, 0.75, 0.12))
		draw_rect(window.grow(3), Color(0.16, 1.0, 0.75, 0.26))
		draw_rect(window, MINT)
		draw_rect(window.grow(-1), Color.WHITE)
	else:
		draw_rect(window, Color("142a39"))
		draw_rect(Rect2(window.position, Vector2(11, 2)), Color("335064"))


func _draw_launch_screen() -> void:
	var total: float = float(main.LAUNCH_TICKS)
	var p: float = clampf(float(main.state_ticks) / total, 0.0, 1.0)
	var drop: float = p * p * (3.0 - 2.0 * p)
	var leave: float = clampf((p - 0.35) / 0.65, 0.0, 1.0)
	var leave_e: float = leave * leave * (3.0 - 2.0 * leave)
	_draw_scenery(float(main.state_ticks) * SCROLL_PER_TICK, 1.0, true, -1000.0)
	var ark_center := Vector2(180.0, 86.0 - 250.0 * leave_e)
	Art.frame(self, TEX_ARK, ARK_FRAME, 0, 0, ARK_PIVOT, ark_center)
	_draw_cabin(ark_center, int(main.state_ticks) - 7)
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
	_draw_cabin(ark_center, ticks - 147)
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
	var mode: int = main.mode_for(0 if fighter == LATCH_FIGHTER else 1)
	var craft := Vector2(clip.get_center().x, clip.end.y - 68.0)
	var row := _fighter_row(fighter, 1, selected)
	Art.frame_clipped(self, TEX_FIGHTERS, FIGHTER_FRAME, 2, row, FIGHTER_PIVOT,
		craft + Vector2(8.0, 12.0), clip, Color(0.0, 0.0, 0.0, 0.6))
	# Use a common loop divisible by all gun intervals. At the center
	# crossing (tick 75), the volley from tick 63 has travelled 120 units.
	var t := pt % 216
	var interval := fighter.forward_interval(mode)
	var offset := 63 % interval
	var scout_y := craft.y - 120.0
	var scout_dx := (t - 75) * (80.0 / 60.0)
	var scout_at := Vector2(craft.x + scout_dx, scout_y)
	var target_hp := 3 if t <= 144 else 0
	var broken := -1
	var burst_at := Vector2.ZERO
	var muzzle_ports := PackedVector3Array()
	var muzzle_age := 0
	# Resolve only the short intersection of the scout path with the ports.
	# Travel from the previous loop continues above the ship after wrap.
	var first := mini(t - 48, 36) if t <= 144 else t - 48
	var impact_age := -1
	var impact_at := Vector2.ZERO
	var both := false
	for fired in range(first + posmod(offset - first, interval), t + 1, interval):
		if pt < t - fired:
			continue
		var index := posmod(int((fired - offset) / interval), 2)
		var ports := fighter.forward_shots(1, mode, index)
		var age := t - fired
		var impact := fired + 12
		var dx := (impact - 75) * (80.0 / 60.0)
		var landed := 0
		var sum := 0.0
		if age < 3:
			muzzle_ports = ports
			muzzle_age = age
		var alive := target_hp > 0
		var direction := Vector2.UP
		if alive and fighter.aim_width(mode) > 0.0:
			var aim := Encounter.assisted_direction(dx, 120.0, 14.0, fighter.aim_width(mode))
			if aim != Vector2.ZERO:
				direction = aim
		for slot in ports.size():
			var port := ports[slot]
			var contact_x := port.x + direction.x * 120.0
			if alive and age >= 12 and absf(contact_x - dx) <= 14.0:
				target_hp -= int(port.y)
				landed += 1
				sum += contact_x
				continue
			if age <= 48:
				var velocity := direction * 600.0
				var at := craft + Vector2(port.x, 0) + velocity * (age / 60.0)
				_draw_friendly_shot_sprite(fighter.shape, 1, false, at, velocity, slot, pt, clip, mode)
		if landed > 0:
			var hit := Vector2(craft.x + sum / landed, scout_y)
			if t - impact < 6:
				impact_age = t - impact
				impact_at = hit
				both = landed == 2
			if target_hp <= 0:
				broken = impact
				burst_at = Vector2(craft.x + dx, scout_y)
	if broken >= 0:
		if t - broken < 15:
			Art.frame_clipped(self, TEX_BURSTS, BURSTS_FRAME, int((t - broken) * 8 / 15.0), 0,
				BURSTS_PIVOT, burst_at, clip)
	elif t <= 144 and absf(scout_dx) < clip.size.x * 0.5 + 32:
		Art.frame_clipped(self, TEX_ENEMIES, ENEMY_FRAME, 0, 0, ENEMY_PIVOT, scout_at, clip)
	if impact_age >= 0:
		_preview_spark(fighter, mode, false, both, impact_age, impact_at, clip)
	if selected:
		_draw_engine_pair(craft, 2, pt)
	Art.frame_clipped(self, TEX_FIGHTERS, FIGHTER_FRAME, 2, row, FIGHTER_PIVOT, craft, clip)
	if mode == 1:
		_draw_mount(craft, fighter, 1, selected, t - offset, clip)
	for port in muzzle_ports:
		_preview_spark(fighter, mode, true, false, 2 * muzzle_age, craft + Vector2(port.x, -36), clip)


func _preview_spark(fighter: Fighter, mode: int, muzzle: bool, joined: bool, col: int,
		at: Vector2, clip: Rect2) -> void:
	var family := 0 if fighter.shape == &"latch" else 1
	if mode == 1:
		var row := family + 2 if muzzle else family
		Art.frame_clipped(self, TEX_FLARES, FLARE_FRAME, col, row, FLARE_PIVOT, at, clip)
	else:
		var row := 4 + family if muzzle else int(joined)
		Art.frame_clipped(self, TEX_SPARKS, SPARKS_FRAME, col, row, SPARKS_PIVOT, at, clip)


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
	var origin := scope.get_center().round() - Vector2(160, 140)
	Art.frame(self, TEX_ORBITAL, ORBITAL_FRAME, 0, 0, Vector2.ZERO, origin)
	if menu.log_open:
		return
	# A single lit cabin answers on the map as well as at launch. The
	# navigation marks stop at the break, leaving the upper track dark.
	var tick := posmod(int(main.scroll_ticks), 210)
	if _signal_on(tick - 15):
		draw_rect(Rect2(origin + Vector2(162, 209), Vector2(12, 7)), MINT)
		draw_rect(Rect2(origin + Vector2(163, 210), Vector2(10, 5)), Color.WHITE)
	var arrow := int(posmod(int(main.scroll_ticks), 120) / 20)
	if arrow < 3:
		var tip := origin + Vector2(160, 171 - arrow * 23)
		for k in 5:
			draw_rect(Rect2(tip + Vector2(k, k), Vector2(2, 2)), MINT)
			draw_rect(Rect2(tip + Vector2(-k, k), Vector2(2, 2)), MINT)
