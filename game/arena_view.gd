extends Node2D
## Draws the arena from Encounter state and one-shot events with the original
## pixel-art atlases, at 1:1 and on whole pixels. View-only effects live here;
## they never feed back into the rules.

const Art := preload("res://pixel_art.gd")
const Motion := preload("res://motion.gd")
const Campaign := preload("res://campaign_view.gd")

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
const TEX_INTERCEPTORS: Texture2D = preload("res://art/interceptors.png")
const TEX_BREECHES: Texture2D = preload("res://art/breeches.png")
const HEAT: Shader = preload("res://sentry_heat.gdshader")
const TEX_VARIANTS: Texture2D = preload("res://art/variants.png")
const TEX_MODES: Texture2D = preload("res://art/fire_modes.png")
const TEX_MOUNTS: Texture2D = preload("res://art/mounts.png")
const TEX_FLARES: Texture2D = preload("res://art/core_flare.png")
const FLARE_FRAME := Vector2i(48, 48)
const FLARE_PIVOT := Vector2(24, 24)
const SKY_FRAME := Vector2i(360, 1120)
# Empty gaps occupy almost half of the truss sheet.
const TRUSS_BANDS := [Rect2(0, 132, 360, 337), Rect2(0, 577, 360, 192),
		Rect2(297, 770, 27, 101), Rect2(215, 925, 141, 97)]
const STAR_BAND := [Rect2(0, 0, 360, 960)]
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

const TEX_VIPER: Texture2D = preload("res://art/viper.png")
const TEX_VIPER_IMMUNE: Texture2D = preload("res://art/viper_immune.png")
const TEX_VIPER_MOUNTS: Texture2D = preload("res://art/viper_mounts.png")
const TEX_VIPER_SHOTS: Texture2D = preload("res://art/viper_shots.png")
const TEX_VIPER_FLARE: Texture2D = preload("res://art/viper_flare.png")
const TEX_VIPER_CHARGE: Texture2D = preload("res://art/viper_charge.png")
const TEX_HERO: Texture2D = preload("res://art/hero_craft.png")
const TEX_HERO_MOUNTS: Texture2D = preload("res://art/hero_mounts.png")
const TEX_HERO_SHOTS: Texture2D = preload("res://art/hero_shots.png")
const TEX_HERO_FLAME: Texture2D = preload("res://art/hero_flame.png")
const TEX_HERO_SCOUT: Texture2D = preload("res://art/hero_scout.png")
const TEX_HANGAR: Texture2D = preload("res://art/hangar.png")

## Where each craft's drawings live, keyed by Fighter.shape. `row` is the dark
## docked frame, with ranks 1 to 3 below it. `flares` holds the impact row and
## the muzzle row. `ember` and `side` are the plain muzzle rows in sparks.png.
const LOOKS := {
	&"latch": {
		"sheet": TEX_FIGHTERS, "row": 0, "immune": TEX_IMMUNE, "immune_row": 0,
		"mounts": TEX_MOUNTS, "mount_row": 0, "mount_volleys": 1, "charge": TEX_CHARGE, "charge_row": 0,
		"flare": TEX_FLARES, "flares": Vector2i(0, 2), "always_flares": false,
		"ember": 4, "side": 7, "dart_rows": Vector2i(5, 6), "engines": [10.0, 12.0, 13.0], "hero": 0,
	},
	&"sweeper": {
		"sheet": TEX_FIGHTERS, "row": 4, "immune": TEX_IMMUNE, "immune_row": 1,
		"mounts": TEX_MOUNTS, "mount_row": 3, "mount_volleys": 2, "charge": TEX_CHARGE, "charge_row": 1,
		"flare": TEX_FLARES, "flares": Vector2i(1, 3), "always_flares": false,
		"ember": 5, "side": 5, "dart_rows": Vector2i(7, 8), "engines": [10.0, 12.0, 13.0], "hero": 1,
	},
	&"viper": {
		"sheet": TEX_VIPER, "row": 0, "immune": TEX_VIPER_IMMUNE, "immune_row": 0,
		"mounts": TEX_VIPER_MOUNTS, "mount_row": 0, "mount_volleys": 1, "charge": TEX_VIPER_CHARGE, "charge_row": 0,
		"flare": TEX_VIPER_FLARE, "flares": Vector2i(0, 1), "always_flares": true,
		"ember": 7, "side": 7, "dart_rows": Vector2i(5, 6), "engines": [6.0, 6.0, 6.0], "hero": 2,
	},
}
## Hangar drawings are twice the size of the fight, in their own frames.
const HERO_SCALE := 2.0
const HERO_FRAME := Vector2i(224, 192)
const HERO_PIVOT := Vector2(112.0, 88.0)
## First row of each gun's rounds in hero_shots.png.
const HERO_SHOT_ROWS := {&"spear": 0, &"slug": 1, &"twin": 4, &"rapid": 5, &"burst": 6, &"spread": 7}
const DEMO_PASS_TICKS := 180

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
const DIM := Color(0.016, 0.04, 0.08)
const THRUST := Color("3fe0c8")
const THRUST_HOT := Color("b8fff0")
## Unlit steel, for a hull that can no longer hurt or be hurt.
const POWERED_DOWN := Color(0.50, 0.58, 0.68)

# Motion timing (T26), in 1/60 s ticks and whole units.
const VEIL_TICKS := 10
const CLEAR_DIM := 0.62
## Hangar: one craft to the next, and the pull and drag of the turntable.
const TURN_GAP := 288.0
const TURN_PULL := 0.26
const TURN_KEEP := 0.47
const TURN_DIP := 14.0
const NOT_READY := 1 << 30
const MOUNT_TICKS := 6
const DEPART_TICKS := 24
const EDGE_DEPART_TICKS := 150
const MAX_CHIPS := 48
const MAX_EFFECTS := 64
const OPEN_TICKS := 21
const SIDES := [-1, 1]
const MAX_STRAYS := 24
const CATCH_TICKS := 6
const BOSS_ARRIVE_TICKS := 90
const COAST_TICKS := 60
const RACK_IN_TICKS := 24
const RACK_OUT_TICKS := 18
const SHUT_TICKS := 5
const EXIT_TICK := 356

## Effects are plain dictionaries: kind, pos, ttl, max_ttl and optional extras.
var effects: Array[Dictionary] = []
var main: Node = null
var _finish := 0
var encounter: Encounter = null
## >= 0 only while drawing the convoy escape in VICTORY (0..1 over 7 s).
var _victory_progress := -1.0

## The run's craft: lean, throttle and wake.
var _flight := Motion.Flight.new()
## Pictures of things the rules have already dropped. None of them has a hit box.
var _known: Dictionary[int, Encounter.Enemy] = {}
var _departures: Array[Dictionary] = []
var _chips: Array[Dictionary] = []
var _catch: Dictionary = {}
## A dark cover that lifts off a new page.
var _veil_ticks := 0

## Hangar turntable. Whole values stand for a craft on the pad; every third one
## is the same craft, so the table can turn either way forever.
var _table := Motion.Spring.new()
var _bay_flight := Motion.Flight.new()
var _mount := 0.0
var _berths: Array[Dictionary] = []
## First preview tick whose rounds may show. Nothing fires from a moving craft.
var _demo_gate := 0
var _strays: Array[Dictionary] = []

## Whole-pixel rail/carrier rectangles currently on screen; shadows land only here.
var _receivers: Array[Rect2] = []
## Launch information for trails still in flight. Moving or upgrading the
## fighter must not move a trail's starting point or change its sprite.
var _launches: Dictionary[int, Dictionary] = {}

## The hangar demonstration is a real Encounter with two scouts, so the preview
## fires, aims, pierces and pauses exactly as the gun does in flight.
var _demo: Encounter = null
var _demo_key: Array = []
var _demo_effects: Array[Dictionary] = []


# T16 allows one warning at a time, with at most two sentry ports.
var _heat: Array[ColorRect] = []
var _active_ports := 0


func _ready() -> void:
	var local_heat := ShaderMaterial.new()
	local_heat.shader = HEAT
	for i in 2:
		var aperture := ColorRect.new()
		aperture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		aperture.size = Vector2(9, 9)
		aperture.material = local_heat
		aperture.hide()
		add_child(aperture)
		_heat.append(aperture)


## Clears every short-lived picture. The craft keeps its lean.
func reset_effects() -> void:
	effects.clear()
	_launches.clear()
	_known.clear()
	_departures.clear()
	_chips.clear()
	_catch = {}


## A new screen or run: nothing carries over from the last one.
func enter_screen() -> void:
	reset_effects()
	_flight.reset()
	_veil_ticks = VEIL_TICKS
	if int(main.screen) == Main.Screen.FIGHTER:
		_seat_hangar()
	elif int(main.screen) == Main.Screen.PLAYING:
		# Retry and Replay start flying at once, so only the engines announce it.
		_flight.surge = 1.6


## The results page takes over from the dark end of the escape.
func enter_clear() -> void:
	_veil_ticks = VEIL_TICKS


func advance_effects() -> void:
	_age(effects)
	_age(_chips)
	_age(_departures)
	if not _catch.is_empty():
		_catch.ttl -= 1
		if _catch.ttl <= 0:
			_catch = {}


func _age(list: Array[Dictionary]) -> void:
	var kept := 0
	for fx in list:
		fx.ttl = int(fx.ttl) - 1
		if fx.ttl > 0:
			list[kept] = fx
			kept += 1
	if kept < list.size():
		list.resize(kept)


## Keep loss evidence and newly exposed targets even in a dense volley.
func _add_effect(fx: Dictionary) -> void:
	if effects.size() >= MAX_EFFECTS:
		var drop := 0
		while drop < effects.size() and effects[drop].kind in [&"hull_hit", &"opening", &"clamp_break", &"socket"]:
			drop += 1
		if drop == effects.size():
			if fx.kind != &"hull_hit":
				return
			drop = 0
		effects.remove_at(drop)
	effects.append(fx)


## One unpaused tick of everything that is not a combat effect.
func advance_motion() -> void:
	_veil_ticks = maxi(_veil_ticks - 1, 0)
	match int(main.screen):
		Main.Screen.FIGHTER:
			if not main.reduced_motion:
				_advance_hangar()
		Main.Screen.LAUNCH, Main.Screen.VICTORY:
			_fly_to(_ship_at())


func _fly_to(at: Vector2) -> void:
	var from: Vector2 = at if _flight.wake.is_empty() else _flight.wake[0]
	_flight.step(at, at - from, encounter.speed_limit(), _agility(encounter.fighter))


func _agility(fighter: Fighter) -> float:
	return clampf(fighter.speed_percent / 100.0, 0.7, 1.3)


## Where the craft is drawn. In a live run this is always the hull the rules use.
func _ship_at() -> Vector2:
	match int(main.screen):
		Main.Screen.LAUNCH:
			return _launch_pose(int(main.state_ticks))
		Main.Screen.VICTORY:
			return encounter.ship + Vector2(0.0, _exit_lift(int(main.state_ticks)))
	return encounter.ship


## Turns one tick of Encounter events into short-lived view effects, and reads
## the ship's movement for banking before any empty-events return.
func consume(events: Array[Dictionary], encounter_now: Encounter) -> void:
	_flight.step(encounter_now.ship, encounter_now.ship - encounter_now.prev_ship,
		encounter_now.speed_limit(), _agility(encounter_now.fighter))
	_note_departures(encounter_now, events)
	if events.is_empty():
		return
	var groups: Dictionary[Vector3i, Array] = {}
	var opened := false
	for event: Dictionary in events:
		match event.get("type", &""):
			&"shot_hit":
				var key := Vector3i(event.volley, event.group, event.target_id)
				if not groups.has(key):
					groups[key] = []
				groups[key].append(event)
			&"enemy_destroyed":
				var kind: StringName = event.kind
				if kind != &"asteroid":
					_throw_chips(event.at, int(event.enemy_id))
				if kind == &"turret":
					# Only the head explodes. The empty socket stays on the moving rail.
					var life := maxi(1, encounter_now.stage.calm_tick - encounter_now.ticks)
					_add_effect({"kind": &"socket", "pos": event.at, "ttl": life, "max_ttl": life,
						"heavy": event.variant == &"siege_tower"})
				if kind == &"asteroid":
					_add_effect({"kind": &"shatter", "pos": event.at, "ttl": 20, "max_ttl": 20,
						"row": int(event.variant == &"large")})
					continue
				var row: int = 2
				match kind:
					&"scout", &"magpie": row = 0
					&"sentry", &"echo", &"warden": row = 1
					&"skiff", &"battery": row = 2
				_add_effect({"kind": &"explosion", "pos": event.at, "ttl": 15, "max_ttl": 15, "row": row})
			&"cell_collected":
				_catch = {"from": event.position, "ttl": CATCH_TICKS}
				_add_effect({"kind": &"pickup", "pos": encounter_now.ship, "ttl": 18, "max_ttl": 18, "rank": int(event.rank)})
			&"hull_hit":
				_add_effect({
					"kind": &"hull_hit", "pos": event.at, "ttl": 30, "max_ttl": 30,
					"cause": event.get("cause", &""),
					"lethal_stripe": event.get("lethal_stripe"),
					"lethal_shot": event.get("lethal_shot"),
				})
			&"immune_block":
				_add_effect({"kind": &"immune_block", "pos": event.at, "ttl": 6, "max_ttl": 6})
			&"sentry_fired", &"turret_fired", &"echo_fired", &"hopper_fired", &"transmitter_fired":
				for muzzle: Vector2 in event.muzzles:
					_add_effect({"kind": &"muzzle_enemy", "pos": muzzle, "ttl": 5, "max_ttl": 5, "row": 6})
			&"clamp_broken", &"arm_broken", &"transmitter_broken":
				_add_effect({"kind": &"clamp_break", "pos": event.at, "ttl": 24, "max_ttl": 24})
			&"drive_open", &"choir_open", &"hopper_jammed":
				# The jam happens at the mouth. Only the core becomes vulnerable.
				if not opened:
					var stage := encounter_now.stage
					var core := stage.drive_position if encounter_now.boss == null else encounter_now.boss.core_position(stage)
					if event.type != &"hopper_jammed":
						core = event.get("at", core)
					_add_effect({"kind": &"opening", "pos": core, "ttl": OPEN_TICKS, "max_ttl": OPEN_TICKS})
					opened = true
			&"shot_blocked", &"shield_block":
				_add_effect({"kind": &"ping", "pos": event.at, "ttl": 7, "max_ttl": 7, "shield": event.type == &"shield_block"})
			&"volley_fired":
				_spawn_muzzles(event, encounter_now)
			_:
				pass
	for key: Vector3i in groups:
		var list: Array = groups[key]
		var new_flare: bool = int(list[0].group) >= 0 \
			and (encounter_now.gun_mode == 1 or bool(_look(encounter_now.fighter).always_flares))
		if list.size() >= 2:
			var sum := Vector2.ZERO
			for event: Dictionary in list:
				sum += Vector2(event.at)
			_add_effect({"kind": &"spark_joined", "pos": sum / float(list.size()), "ttl": 12, "max_ttl": 12,
				"first": list[0].at, "second": list[1].at, "enemy_id": list[0].target_id})
		else:
			var shot: Dictionary = list[0]
			_add_effect({"kind": &"spark", "pos": shot.at, "ttl": 9, "max_ttl": 9,
				"flare": new_flare, "enemy_id": shot.target_id})


## An enemy that is gone without being destroyed left, or was called off. Its
## picture powers down and clears the view; the rules no longer know it.
func _note_departures(e: Encounter, events: Array[Dictionary]) -> void:
	var view := ChapterCatalog.presentation(e.stage.chapter)
	var now: Dictionary[int, Encounter.Enemy] = {}
	for enemy in e.enemies:
		if view == null or not view.owns(enemy):
			now[enemy.id] = enemy
	if not _known.is_empty():
		var broken: Array[int] = []
		for event in events:
			if event.type == &"enemy_destroyed":
				broken.append(int(event.enemy_id))
		for id: int in _known:
			if now.has(id) or broken.has(id):
				continue
			var enemy := _known[id]
			var at := enemy.position
			var past_edge := at.y >= Encounter.ARENA.y or at.x <= 0.0 or at.x >= Encounter.ARENA.x
			var life := EDGE_DEPART_TICKS if past_edge else DEPART_TICKS
			if enemy.motion == &"held" or enemy.kind == &"gate":
				continue
			_departures.append({"enemy": enemy, "ttl": life, "max_ttl": life, "fades": not past_edge,
				"lifts": not past_edge and enemy.kind != &"turret" and enemy.kind != &"wreck", "velocity": enemy.position - enemy.prev_position})
	_known = now


## Six steel splinters. The enemy's id picks their directions, so every replay matches.
func _throw_chips(at: Vector2, id: int) -> void:
	for i in 6:
		var velocity := Vector2.from_angle(id * 0.7 + i * TAU / 6.0) * (1.5 + 0.7 * (i % 3))
		_chips.append({"pos": at, "velocity": velocity, "ttl": 20, "max_ttl": 20})
	while _chips.size() > MAX_CHIPS:
		_chips.pop_front()


func _spawn_muzzles(event: Dictionary, encounter_now: Encounter) -> void:
	var rank: int = int(event.rank)
	var look := _look(encounter_now.fighter)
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
		_add_effect({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(dx, -36.0),
			"ttl": 3, "max_ttl": 3, "row": look.ember,
			"flare": event.mode == 1 or bool(look.always_flares),
		})
	for dx: float in event.diagonal_offsets:
		_add_effect({
			"kind": &"muzzle", "pos": encounter_now.ship + Vector2(dx, -18.0),
			"ttl": 3, "max_ttl": 3, "row": look.side,
		})


func _visible_rect() -> Rect2:
	return Rect2(-position, get_viewport_rect().size)


func _visible_int() -> Rect2:
	var r := _visible_rect()
	return Art.integer_rect(r)


func _draw() -> void:
	_active_ports = 0
	_victory_progress = -1.0
	_receivers.clear()
	if main == null:
		for aperture in _heat:
			aperture.hide()
		return
	_finish = main.active_color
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
	for i in _heat.size():
		_heat[i].visible = i < _active_ports
	if int(main.screen) < Main.Screen.PLAYING and _veil_ticks > 0:
		_draw_dim(0.9 * Motion.ease_in(Motion.unit(_veil_ticks, VEIL_TICKS)))


func _draw_dim(amount: float) -> void:
	if amount > 0.0:
		draw_rect(_visible_rect(), Color(DIM, minf(amount, 1.0)))


# ---- shared scenery --------------------------------------------------------

func _draw_tiles(sheet: Texture2D, regions: Array, scroll: float, visible: Rect2, tint := Color.WHITE) -> void:
	var period := sheet.get_height()
	var top := int(visible.position.y)
	# Start with the tile that straddles the top edge, including a negative origin.
	var y := top - posmod(top - roundi(scroll), period)
	while y < visible.end.y:
		var offset := Vector2(0, y)
		for src: Rect2 in regions:
			var dest := Rect2(src.position + offset, src.size).intersection(visible)
			if dest.has_area():
				draw_texture_rect_region(sheet, dest, Rect2(dest.position - offset, dest.size), tint)
		y += period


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
	# Each sky is opaque. Only very tall views can see past its top or foot.
	if opacity == 1.0 and (clip.position.y < origin.y or clip.end.y > origin.y + SKY_FRAME.y):
		_draw_tiles(TEX_STARS, STAR_BAND, rail_scroll * 0.1, clip)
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
	_draw_tiles(TEX_TRUSSES, TRUSS_BANDS, rail_scroll * 0.4, visible, Color(1, 1, 1, 0.38))
	# These two frames are a continuous 2816-unit mural from the evacuation
	# berths to the blockade. It moves past the camera exactly once.
	var y := roundf(rail_scroll * 0.4) - 1936.0
	for i in 2:
		Art.frame_clipped(self, TEX_GANTRIES, GANTRY_FRAME, i, 0, Vector2.ZERO,
			Vector2(0, y + i * GANTRY_FRAME.y), visible, Color(0.78, 0.82, 0.90, 0.88))


func _draw_scenery(rail_scroll: float, window_dim: float, show_transports: bool, coils_lit_from_y: float) -> void:
	var visible := _visible_int()
	_receivers.clear()
	if encounter.stage.chapter > 0:
		Campaign.scenery(self, encounter, rail_scroll, visible)
		return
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
		victory_v = clampf(float(main.state_ticks) / float(main.victory_ticks()), 0.0, 1.0)
		_victory_progress = victory_v
		coils_lit_from_y = lerpf(720.0, -80.0, clampf(victory_v / 0.65, 0.0, 1.0))
		# The power drops down the rail before the wave of light climbs it.
		coils_lit_from_y = minf(coils_lit_from_y, 300.0 + 40.0 * main.state_ticks)
		window_dim = lerpf(0.35, 1.0, smoothstep(0.18, 0.58, victory_v))
	elif phase == Encounter.Phase.APPROACH:
		elapsed = clampf(float(encounter.ticks) / maxf(float(encounter.stage.calm_tick), 1.0), 0.0, 1.0)
		window_dim = lerpf(1.0, 0.42, elapsed)
	else:
		coils_lit_from_y = 300.0
		window_dim = 0.35
		var seated: int = encounter.ticks - encounter.stage.calm_tick - encounter.stage.calm_clamps_close_offset
		if encounter.phase == Encounter.Phase.CALM and seated < 24:
			# The coils go dark from the top as the closed clamps take their power.
			var top := _visible_rect().position.y
			coils_lit_from_y = -1000.0 if seated < 0 else lerpf(top, 300.0, Motion.ease_out(seated / 24.0))
	_draw_scenery(rail_scroll, window_dim, true, coils_lit_from_y)
	if int(main.screen) == Main.Screen.PLAYING:
		# Retry clears the loss panel's shade from the scenery only. Threats stay bright.
		_draw_dim(0.5 * Motion.unit(_veil_ticks, VEIL_TICKS))
	_draw_pylons()
	_draw_departures()
	_draw_fighter_shadow()
	var deadbolt := encounter.stage.boss == &"deadbolt"
	var boss := _deadbolt_state() if deadbolt and phase != Encounter.Phase.APPROACH else {}
	if not boss.is_empty():
		_draw_deadbolt_shadow(boss)
	_draw_enemy_shadows()
	_draw_wake()
	_draw_stripes()
	if not boss.is_empty():
		_draw_boss(boss)
	if not deadbolt:
		Campaign.boss(self, encounter, victory_v)
	if victory_mode and not main._challenge():
		match encounter.stage.chapter:
			0:
				_draw_victory_convoy(victory_v)
			1:
				Campaign.recorder(self, encounter, _ship_at(), int(main.state_ticks))
			2:
				Campaign.escort(self, int(main.state_ticks))
			_:
				var view := ChapterCatalog.presentation(encounter.stage.chapter)
				if view != null:
					view.victory(self, encounter, _ship_at(), int(main.state_ticks))
	_draw_enemies()
	_draw_effects_layer(&"explosion")
	_draw_effects_layer(&"shatter")
	_draw_effects_layer(&"ping")
	_draw_effects_layer(&"clamp_break")
	_draw_chips()
	_draw_effects_layer(&"spark")
	_draw_effects_layer(&"spark_joined")
	_draw_effects_layer(&"opening")
	# A pair of friendly rounds can cross a locked muzzle on every volley.
	_draw_friendly_shots()
	_draw_warnings()
	# The outcome clears combat effects. The first half-second of the rescue
	# owns this burst, so it can finish even though Encounter no longer steps.
	var core := encounter.stage.drive_position if encounter.boss == null else encounter.boss.core_position(encounter.stage)
	if victory_mode and main.state_ticks < DRIVE_BREAK_TICKS:
		_draw_burst(4, DRIVE_BREAK_TICKS - int(main.state_ticks), DRIVE_BREAK_TICKS, core)
	if victory_mode:
		# Two small aftershocks as the wreck lets go of the rail.
		for i in 2:
			var age: int = int(main.state_ticks) - 26 - 26 * i
			if age >= 0 and age < 16:
				_draw_burst(2, 16 - age, 16, core + Vector2(-58.0 + 112.0 * i, 6.0 - 14.0 * i))
	_draw_fighter()
	_draw_cells()
	_draw_effects_layer(&"pickup")
	_draw_effects_layer(&"hull_hit")
	_draw_effects_layer(&"muzzle")
	_draw_effects_layer(&"muzzle_enemy")
	_draw_enemy_shots()
	_draw_effects_layer(&"immune_block")
	if victory_mode:
		_draw_dim(Motion.ease_in(Motion.unit(main.state_ticks - (main.victory_ticks() - 24), 24)))


func _course_scroll() -> float:
	var progress := mini(encounter.ticks, encounter.stage.calm_tick)
	if encounter.stage.calm_tick <= 0:
		# Boss practice skips the approach. Start at the end of its mural.
		progress = encounter.stage.sector_ticks[3]
	var coast := 0.0
	if encounter.stage.calm_tick > 0:
		# The rail brakes to a stop once nothing is anchored to it.
		var t := Motion.unit(encounter.ticks - encounter.stage.calm_tick, COAST_TICKS)
		coast = COAST_TICKS * (t - t * t * 0.5)
	return (int(main.LAUNCH_TICKS) + progress + coast) * encounter.stage.rail_speed / Encounter.TICKS_PER_SECOND


# ---- fighter, engines and charge -------------------------------------------

func _look(fighter: Fighter) -> Dictionary:
	return LOOKS.get(fighter.shape, LOOKS[&"latch"])


func _fighter_row(fighter: Fighter, gun_rank: int, lit: bool) -> int:
	return int(_look(fighter).row) + (clampi(gun_rank, 1, 3) if lit else 0)


## `throttle` runs from -1 to 1. A climb lengthens both flames, falling back
## draws them in under the hull, and a bank burns harder on the side that pushes.
func _draw_engine_pair(at: Vector2, fighter: Fighter, bank_col: int, ticks: int, throttle := 0.0, lit := 1.0) -> void:
	var sep: float = _look(fighter).engines[2 - absi(bank_col - 2)]
	for side in [-1, 1]:
		var col: int = posmod(int((ticks + 1 + side) / 3), 4)
		_draw_flame(at + Vector2(side * sep, 28.0), col, _burn(throttle, bank_col - 2, side), lit)


func _burn(throttle: float, bank: int, side: int) -> int:
	return clampi(roundi(throttle * 9.0) + (2 * absi(bank) if side == -signi(bank) else 0), -8, 13)


func _draw_flame(nozzle: Vector2, col: int, burn: int, lit: float) -> void:
	if lit <= 0.0:
		return
	var clip := _visible_int()
	if lit < 1.0:
		clip = clip.intersection(Rect2(nozzle.x - 20.0, nozzle.y - 8.0, 40.0, 8.0 + 34.0 * lit))
	_draw_long_flame(TEX_OBJECTS, OBJECT_FRAME, col, Vector2(20.0, 8.0), nozzle, burn, Vector2i(11, 15), clip)


## A longer flame is its own drawing cut across the straight neck, with those neck
## rows (`neck`, from and to) repeated in the gap. No pixel is stretched or drawn twice.
func _draw_long_flame(tex: Texture2D, frame_size: Vector2i, col: int, pivot: Vector2, nozzle: Vector2,
		burn: int, neck: Vector2i, clip: Rect2) -> void:
	if burn <= 0:
		Art.frame_clipped(self, tex, frame_size, col, 0, pivot, nozzle + Vector2(0, burn), clip)
		return
	var corner := Art.screen_snap(self, nozzle - pivot)
	var part := func(from: float, to: float, drop: int) -> void:
		Art.frame_clipped(self, tex, frame_size, col, 0, pivot, nozzle + Vector2(0, drop),
			clip.intersection(Rect2(corner.x, corner.y + from, frame_size.x, to - from)))
	part.call(0, neck.y, 0)
	var filled := 0
	while filled < burn:
		var more := mini(neck.y - neck.x, burn - filled)
		part.call(neck.y + filled, neck.y + filled + more, filled + neck.y - neck.x)
		filled += more
	part.call(neck.y + burn, frame_size.y + burn, burn)


## Exhaust hangs in the air behind a moving craft and falls back with the rail.
## A craft that holds still leaves none. Always drawn under every threat.
func _draw_wake() -> void:
	if encounter.immune_ticks > 0 and encounter.outcome != Encounter.Outcome.WON:
		return
	var wake := _flight.wake
	var sep: float = _look(encounter.fighter).engines[2 - absi(_flight.frame)]
	for i in range(1, wake.size()):
		var length := wake[i - 1].distance_to(wake[i])
		if length < 1.5:
			continue
		var fresh := 1.0 - float(i) / Motion.Flight.WAKE
		var tint := Color(THRUST, 0.62 * fresh * minf(length / 6.0, 1.0))
		var width := 3.0 if i < 3 else (2.0 if i < 7 else 1.0)
		var dots := ceili(length / 3.0)
		for side in [-1.0, 1.0]:
			var a := wake[i - 1] + Vector2(side * sep, 38.0 + (i - 1) * 2.0)
			var b := wake[i] + Vector2(side * sep, 38.0 + i * 2.0)
			for k in dots:
				var at := a.lerp(b, float(k) / dots).round()
				draw_rect(Rect2(at - Vector2(floorf(width / 2.0), 0.0), Vector2(width, width)), tint)
	if _flight.jet_ticks > 0:
		var age := Motion.Flight.JET_TICKS - _flight.jet_ticks
		var side := float(_flight.jet_side)
		for k in 4:
			var at := (wake[0] + Vector2(side * (22.0 + age * 3.0 + k * 4.0), 2.0 + (k % 2) * 5.0 + age)).round()
			var size := 3.0 if age < 2 else 2.0
			draw_rect(Rect2(at, Vector2(size, size)), Color(THRUST_HOT if age < 2 else THRUST, 0.9 - 0.13 * age))


## Draws one craft at game scale. lit=false uses the dark docked frame; lit
## craft get animated engine exhausts. Menus pass bank_col 2.
## The retrofit rides on the rigid center chassis. Both wings can bank
## independently without moving the muzzle or changing the hit area.
func _draw_mount(at: Vector2, fighter: Fighter, rank: int, lit: bool, tick: int, clip: Rect2) -> void:
	var look := _look(fighter)
	var row: int = look.mount_row + (0 if not lit else (2 if rank == 3 else 1))
	var cycle: int = fighter.forward_interval(1) * int(look.mount_volleys)
	var frame := int(posmod(tick, cycle) * 4 / cycle)
	Art.frame_clipped(self, look.mounts, Vector2i(48, 48), frame, row, Vector2(24, 41), at, clip)


func _draw_ship(at: Vector2, fighter: Fighter, gun_rank: int, immune: bool, lit: bool,
		bank_col: int, ticks: int, throttle := 0.0, engines := 1.0) -> void:
	var look := _look(fighter)
	if immune:
		# The hollow outline stays intact. Armor returns from the engines to
		# the nose over the actual immunity window, even while banking.
		var left := float(encounter.immune_ticks) / Encounter.IMMUNITY_TICKS
		var edge := roundf(at.y - 36.0 + 68.0 * left)
		var clip := Rect2(at.x - FIGHTER_PIVOT.x, edge, FIGHTER_FRAME.x, FIGHTER_FRAME.y)
		var sheet := ShipColors.sheet(look.sheet, _finish)
		var row := _fighter_row(fighter, gun_rank, lit)
		Art.frame_clipped(self, sheet, FIGHTER_FRAME, bank_col, row, FIGHTER_PIVOT, at, clip, Color("94e6f4df"))
		clip.size.y = 2
		Art.frame_clipped(self, sheet, FIGHTER_FRAME, bank_col, row, FIGHTER_PIVOT, at, clip, Color(1.3, 3.2, 3.2))
		Art.frame(self, look.immune, FIGHTER_FRAME, bank_col, look.immune_row, FIGHTER_PIVOT, at)
		return
	if lit:
		_draw_engine_pair(at, fighter, bank_col, ticks, throttle, engines)
	Art.frame(self, ShipColors.sheet(look.sheet, _finish), FIGHTER_FRAME, bank_col, _fighter_row(fighter, gun_rank, lit), FIGHTER_PIVOT, at)
	if lit and encounter.gun_mode == 1:
		_draw_mount(at, fighter, gun_rank, true, ticks - 1, _visible_int())


func _draw_fighter_shadow(strength := 1.0) -> void:
	var immune: bool = encounter.immune_ticks > 0 and encounter.outcome != Encounter.Outcome.WON
	var look := _look(encounter.fighter)
	var tint := Color(SHADOW_TINT, SHADOW_TINT.a * strength)
	var sheet: Texture2D = look.immune if immune else look.sheet
	var row: int = look.immune_row if immune else _fighter_row(encounter.fighter, encounter.rank, true)
	Art.shadow(self, sheet, FIGHTER_FRAME, 2 + _flight.frame, row, FIGHTER_PIVOT,
		_ship_at(), Vector2(8.0, 12.0), _receivers, tint)


func _draw_fighter() -> void:
	var ship := _ship_at()
	var immune: bool = encounter.immune_ticks > 0 and encounter.outcome != Encounter.Outcome.WON
	var fighter: Fighter = encounter.fighter
	var ticks: int = encounter.ticks
	if encounter.outcome == Encounter.Outcome.WON:
		ticks += int(main.state_ticks)
	_draw_ship(ship, fighter, encounter.rank, immune, true, 2 + _flight.frame, ticks, _flight.surge)
	if encounter.outcome == Encounter.Outcome.WON and encounter.stage.chapter in [0, 2] and _signal_on(int(main.state_ticks) - 213):
		for direction in [-1, 1]:
			var lamp := ship.round() + Vector2(26 * direction, -5)
			draw_rect(Rect2(lamp - Vector2(7, 7), Vector2(14, 14)), Color(0.27, 1.0, 0.85, 0.23))
			draw_rect(Rect2(lamp - Vector2(4, 4), Vector2(8, 8)), MINT)
			draw_rect(Rect2(lamp - Vector2(2, 2), Vector2(4, 4)), Color.WHITE)
	if immune:
		return
	if encounter.rank >= 2 and encounter.outcome == Encounter.Outcome.RUNNING:
		var look := _look(fighter)
		var charge_col: int = posmod(int(ticks / 3), 4)
		Art.frame(self, look.charge, CHARGE_FRAME, charge_col, look.charge_row, CHARGE_PIVOT, ship)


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
	var age: int = encounter.ticks - stripe.start_tick
	if age < encounter.stripe_warning(stripe) or age >= encounter.stripe_life(stripe):
		return
	if stripe.harmful:
		# A hot core and amber edges occupy the exact width of the live attack.
		Campaign.beam(self, encounter, stripe)
	elif stripe.source == &"sweep":
		Campaign.work_light(self, encounter, stripe)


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
		spread = (1.0 - Motion.ease_in(close_frac)) * 18.0
	var tilt := 0.0
	if phase == Encounter.Phase.TILT:
		tilt = 1.0 - clampf(float(encounter.tilt_end_tick - encounter.ticks) / float(maxi(stage.tilt_ticks, 1)), 0.0, 1.0)
	elif phase == Encounter.Phase.DRIVE:
		tilt = 1.0
	var eased: float = 1.0 - (1.0 - tilt) * (1.0 - tilt)
	var heel := 0.0
	if is_phase2:
		heel = -eased if encounter.broken_clamp == 0 else eased
	var frame_col := 2 + int(roundf(heel * 2.0))
	var open_amount := 0.0
	if phase == Encounter.Phase.DRIVE:
		match encounter.drive_step:
			Encounter.DriveStep.PARTING:
				open_amount = clampf(float(encounter.ticks - encounter.drive_step_start_tick) / float(maxi(stage.drive_parting_ticks, 1)), 0.0, 1.0)
			Encounter.DriveStep.OPEN:
				open_amount = 1.0
			Encounter.DriveStep.WARNING:
				# The plates slam behind an opening. The drive is already safe from fire.
				if encounter.drive_gap_index > 0:
					open_amount = 1.0 - Motion.ease_in(Motion.unit(encounter.ticks - encounter.drive_step_start_tick, SHUT_TICKS))
	elif phase == Encounter.Phase.TILT:
		# The blast bares the drive for a moment, then its plates close over it.
		open_amount = 1.0 - Motion.ease_both(tilt * 2.0)
	if defeated:
		open_amount = 1.0
	# Deadbolt lowers itself onto the rail, just past its mark, and settles back.
	var descent := 0.0
	if is_calm:
		var age := float(encounter.ticks - stage.calm_tick)
		var above := 162.0 - _visible_rect().position.y
		if age < BOSS_ARRIVE_TICKS - 14:
			descent = lerpf(-above, 4.0, Motion.ease_out(age / (BOSS_ARRIVE_TICKS - 14)))
		else:
			descent = 4.0 * (1.0 - Motion.ease_both(Motion.unit(age - BOSS_ARRIVE_TICKS + 14, 14)))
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
		pos.y += heel * 18.0 * side + descent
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
		"drive_pos": stage.drive_position + Vector2(0.0, descent), "tilt": tilt, "open_amount": open_amount,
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
	if phase == Encounter.Phase.DRIVE or phase == Encounter.Phase.TILT:
		var gap := 0.0
		if defeated:
			gap = Motion.ease_in(Motion.unit(main.state_ticks, RACK_OUT_TICKS))
		elif phase == Encounter.Phase.TILT:
			gap = 1.0 - Motion.ease_out(1.0 - Motion.unit(encounter.tilt_end_tick - encounter.ticks, RACK_IN_TICKS))
		if gap < 1.0:
			_draw_launch_rack(stage, gap)
	if phase == Encounter.Phase.DRIVE and not defeated and encounter.drive_step == Encounter.DriveStep.WARNING:
		# The drive charges behind closed shutters. Put the lamps on their
		# visible faces, clear of the player's central stream of shots.
		var elapsed := encounter.ticks - encounter.drive_step_start_tick
		var fraction := float(elapsed) / float(maxi(stage.drive_warning_ticks, 1))
		var plate := 14.0 + 21.0 * open_amount
		_draw_charge_glow(drive_pos + Vector2(-plate, 5), fraction)
		_draw_charge_glow(drive_pos + Vector2(plate, 5), fraction)
	if is_phase2 or defeated:
		_draw_drive_meter(drive_pos, defeated, float(d.tilt))


## The drive feeds a rack under the hull. All ports look identical until
## release. Only live pellets expose the opening the player can fly through.
## `gap` slides the two halves in from the sides (1 is out of view, 0 is seated).
func _draw_launch_rack(stage: LaunchRail, gap: float) -> void:
	var slide := roundf(gap * (Encounter.ARENA.x * 0.5 + 24.0))
	var x := stage.wall_first_x
	var age := encounter.ticks - encounter.drive_step_start_tick
	var hot := encounter.drive_step == Encounter.DriveStep.WALL and age < 6
	var y := stage.drive_wall_start_y
	var half := Encounter.ARENA.x * 0.5
	for left in [-slide, half + slide]:
		draw_rect(Rect2(left, y - 5, half, 8), INK)
		draw_rect(Rect2(left, y - 3, half, 3), Color("486273"))
	while x <= stage.wall_last_x:
		Art.frame(self, TEX_SIEGE, SIEGE_FRAME, int(hot), 1, SIEGE_PIVOT, Vector2(x + (-slide if x < half else slide), y))
		x += stage.wall_shot_spacing


func _draw_clamp_meter(pos: Vector2, index: int) -> void:
	var base := Vector2(roundf(pos.x), roundf(pos.y))
	draw_rect(Rect2(base.x - 23.0, base.y - 23.0, 46.0, 4.0), Color("06111e"))
	for k in 6:
		var lit: bool = encounter.clamp_health[index] > float(k) * float(encounter.stage.clamp_health) / 6.0
		draw_rect(Rect2(base.x - 23.0 + float(k) * 8.0, base.y - 23.0, 6.0, 4.0), GOLD if lit else GOLD_DARK)


## The meter fills as the hull tilts, before the drive can be hurt.
func _draw_drive_meter(pos: Vector2, core_broken: bool, charge: float) -> void:
	var base := Vector2(roundf(pos.x), roundf(pos.y))
	draw_rect(Rect2(base.x - 27.0, base.y + 31.0, 55.0, 6.0), Color("06111e"))
	for i in 9:
		var lit: bool = not core_broken and encounter.drive_health * 9 > i * encounter.stage.drive_health and charge * 12.0 >= i + 1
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
	if enemy.kind == &"sentry" or (enemy.kind == &"scout" and enemy.variant == &""):
		return TEX_INTERCEPTORS
	if enemy.kind == &"turret":
		return TEX_TOWERS
	if enemy.kind == &"asteroid":
		return TEX_ASTEROIDS
	return TEX_VARIANTS if enemy.variant != &"" else TEX_ENEMIES


## `age` keeps a rock tumbling after the rules let go of it.
func _enemy_cell(enemy: Encounter.Enemy, age: int = 0) -> Vector2i:
	if enemy.kind == &"turret":
		# One drawing at each five-degree detent. The middle frame faces down.
		var col := 12 + roundi(rad_to_deg(enemy.aim_angle) / 5.0)
		return Vector2i(col, int(enemy.variant == &"siege_tower"))
	if enemy.kind == &"asteroid":
		var large := enemy.variant == &"large"
		var row := int(large) + (2 if enemy.health * 2 <= enemy.max_health else 0)
		var cadence := 8 if large else 5
		return Vector2i(posmod(int((enemy.move_ticks + age) / cadence) + enemy.id, 16), row)
	var dx := enemy.position.x - enemy.prev_position.x
	var bank := signi(roundi(dx))
	match enemy.variant:
		&"weaver":
			return Vector2i(1 + bank, 0)
		&"bulwark":
			return Vector2i(1 if enemy.health * 2 <= enemy.max_health else 0, 1)
		&"twin_sentry":
			return Vector2i(1, 1)
		&"escort":
			return Vector2i(posmod(int(encounter.ticks / 8) + enemy.id, 2), 4)
	match enemy.kind:
		&"sentry":
			return Vector2i(0, 1)
		&"scout":
			return Vector2i(2 + bank * (2 if absf(dx) >= 1.6 else 1), 0)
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
			var age: int = fx.max_ttl - fx.ttl
			return Color(2.6, 2.3, 1.8).lerp(Color.WHITE, age * 0.25)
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


## Show only enemies already seen in play. Reading future spawns would give tall
## screens an earlier warning (T2). Departures stay under every live threat.
func _draw_departures() -> void:
	for gone in _departures:
		var age: int = gone.max_ttl - gone.ttl
		var at: Vector2 = gone.enemy.position + gone.velocity * age
		if gone.lifts:
			at = gone.enemy.position - Vector2(0.0, 0.42 * age * age)
		var tint := Color.WHITE.lerp(POWERED_DOWN, Motion.unit(age + 2, 5))
		if gone.fades:
			tint.a = 1.0 - Motion.ease_in(Motion.unit(age, gone.max_ttl))
		if _visible_rect().grow(ENEMY_PIVOT.x).has_point(at):
			if Campaign.owns(gone.enemy):
				Campaign.Sprites.draw(self, Campaign.sprite_of(gone.enemy, encounter), at, tint)
			else:
				_draw_quiet_enemy(gone.enemy, at, tint, age)


func _draw_quiet_enemy(enemy: Encounter.Enemy, at: Vector2, tint: Color, age: int) -> void:
	var cell := _enemy_cell(enemy, age)
	var shade := Color(SHADOW_TINT, SHADOW_TINT.a * tint.a)
	if enemy.kind == &"battery":
		cell.x = 0
	if enemy.kind == &"turret":
		if enemy.variant != &"siege_tower":
			_draw_truss(at, tint)
		Art.frame(self, TEX_TOWERS, ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT, at + Vector2(2, 2), shade)
	else:
		Art.shadow(self, _enemy_sheet(enemy), ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			at, Vector2(6.0, 8.0), _receivers, shade)
	Art.frame(self, _enemy_sheet(enemy), ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT, at, tint)
	if enemy.kind == &"sentry":
		_draw_sentry(enemy, at, tint, true)


func _draw_chips() -> void:
	for chip in _chips:
		var age: int = chip.max_ttl - chip.ttl
		var at: Vector2 = (chip.pos + chip.velocity * age + Vector2(0.0, 0.05 * age * age)).round()
		var tint := Color("c3d2d8") if age < 6 else Color("6d8796")
		draw_rect(Rect2(at, Vector2(2, 2)), Color(tint, minf(chip.ttl / 8.0, 1.0)))


func _draw_enemies() -> void:
	var view := ChapterCatalog.presentation(encounter.stage.chapter)
	for enemy in encounter.enemies:
		if view != null and view.owns(enemy):
			view.enemy(self, enemy, encounter, _impact_tint(enemy.id))
			continue
		if Campaign.owns(enemy):
			Campaign.enemy(self, enemy, encounter, _impact_tint(enemy.id))
			continue
		var cell := _enemy_cell(enemy)
		if enemy.variant == &"carriage_battery" and cell.x == 0:
			_draw_carriage_rail(enemy)
		Art.frame(self, _enemy_sheet(enemy), ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			enemy.position, _impact_tint(enemy.id))
		if enemy.kind == &"sentry" and not enemy.flashing:
			_draw_sentry(enemy, enemy.position)
		if enemy.kind == &"skiff" and enemy.variant != &"escort":
			# Match the bright caps on the cargo to the cell it drops.
			for side in [-20, 20]:
				draw_rect(Rect2(enemy.position.round() + Vector2(side - 4, -11), Vector2(8, 3)), MINT)


## Charge lights remain visible through debris and impact sparks.
func _draw_warnings() -> void:
	var view := ChapterCatalog.presentation(encounter.stage.chapter)
	for enemy in encounter.enemies:
		if enemy.kind == &"battery":
			var charge: float = _battery_charge(enemy)
			if charge > 0.0:
				_draw_charge_glow(encounter.enemy_muzzles(enemy)[0], charge)
		elif enemy.kind == &"sentry" and enemy.flashing:
			_draw_sentry(enemy, enemy.position)
		elif enemy.kind == &"turret" and (enemy.charging or enemy.burst_left > 0):
			_draw_gun_warning(enemy, enemy.charge_start_tick, enemy.charge_total)
	Campaign.overlay(self, encounter)
	if view != null:
		view.overlay(self, encounter)


func _draw_enemy_shadows() -> void:
	var view := ChapterCatalog.presentation(encounter.stage.chapter)
	for enemy in encounter.enemies:
		if view != null and view.owns(enemy):
			continue
		if enemy.kind == &"turret":
			continue
		if Campaign.owns(enemy):
			Campaign.shadow(self, enemy, encounter, SHADOW_TINT)
			continue
		var cell := _enemy_cell(enemy)
		Art.shadow(self, _enemy_sheet(enemy), ENEMY_FRAME, cell.x, cell.y, ENEMY_PIVOT,
			enemy.position, Vector2(6.0, 8.0), _receivers, SHADOW_TINT)


## A short breech turns behind each fixed socket. The shot and the light
## stay registered to the muzzle even when the metal kicks back.
func _draw_sentry(enemy: Encounter.Enemy, at: Vector2, tint := Color.WHITE, quiet := false) -> void:
	var elapsed := encounter.ticks - enemy.flash_start_tick
	var since := elapsed - encounter.stage.sentry_flash_ticks
	var kick := 0
	if not quiet and not enemy.lock_directions.is_empty() and since >= 0:
		kick = 2 if since < 2 else (1 if since < 7 else 0)
	for i in (2 if enemy.variant == &"twin_sentry" else 1):
		var muzzle := encounter.sentry_muzzle(enemy, i)
		var aim := Vector2.DOWN if quiet else encounter.sentry_pose(enemy, muzzle, i)
		var col := clampi(roundi(rad_to_deg(atan2(aim.x, aim.y)) / 10.0), -9, 9)
		var port := (muzzle + (at - enemy.position)).round()
		Art.frame(self, TEX_BREECHES, Vector2i(32, 32), 9 + col, 0, Vector2(16, 16),
			port - (aim * kick).round(), tint)
		if quiet or not enemy.flashing:
			continue
		var heat := clampi(4 * elapsed / maxi(1, encounter.stage.sentry_flash_ticks), 0, 3)
		# A dark-edged flare grows in four steps, centered on the lock.
		# The twin sockets have enough space to stay separate at full heat.
		_draw_flash(port, heat * 0.25, 4)
		# The small shader child draws last. Yield to cells and live rounds.
		if _active_ports < _heat.size() and _clear_aperture(port):
			var aperture := _heat[_active_ports]
			aperture.position = port - Vector2(4, 4)
			aperture.color = Color((heat + 1) * 0.25, 0, 0)
			_active_ports += 1


func _clear_aperture(port: Vector2) -> bool:
	for shot in encounter.enemy_shots:
		if port.distance_squared_to(shot.position) < 256.0:
			return false
	for cell in encounter.cells:
		if port.distance_squared_to(cell.position) < 400.0:
			return false
	return true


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
		else:
			_draw_flash(muzzle.round(), fraction * 0.46)


func _draw_flash(muzzle: Vector2, fraction: float, base_radius: int = 3) -> void:
	var r := base_radius + int(fraction * 4.0)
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
		_draw_friendly_shot_sprite(shape, rank, shot.diagonal, shot.position, shot.velocity, shot.slot, ticks, clip, encounter.gun_mode,
			clampf((shot.position.y + 4.0) / 24.0, 0.0, 1.0))


func _draw_friendly_shot_sprite(shape: StringName, rank: int, diagonal: bool, at: Vector2,
		velocity: Vector2, slot: int, ticks: int, clip: Rect2, mode: int, strength: float) -> void:
	var sheet := TEX_ORDNANCE
	var row := 0
	if diagonal:
		var leftward: bool = velocity.x < 0.0
		var darts: Vector2i = LOOKS[shape].dart_rows
		row = darts.x if leftward else darts.y
	elif shape == &"viper":
		sheet = TEX_VIPER_SHOTS
		if mode == 0:
			row = 1 if rank >= 3 else 0
		else:
			row = 2 if absf(velocity.x) < 24.0 else (3 if velocity.x < 0.0 else 4)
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
	# Spent rounds thin out over the last of their range.
	var tint := Color(1.0, 1.0, 1.0, strength)
	if clip.size.x > 0.0 and clip.size.y > 0.0:
		Art.frame_clipped(self, sheet, ORDNANCE_FRAME, col, row, ORDNANCE_PIVOT, at, clip, tint)
	else:
		var crop := _shot_bounds(sheet, row)
		var dest := Art.screen_snap(self, at - ORDNANCE_PIVOT) + crop.position
		crop.position += Vector2(Vector2i(col, row) * ORDNANCE_FRAME)
		draw_texture_rect_region(sheet, Rect2(dest, crop.size), crop, tint)


## Skip the transparent padding shared by all four animation frames in a row.
static func _shot_bounds(sheet: Texture2D, row: int) -> Rect2:
	if sheet == TEX_VIPER_SHOTS:
		return Rect2(13, 6, 23, 47)
	if sheet == TEX_MODES:
		return Rect2(10, 5, 29, 54)
	if row < 3:
		return Rect2(6, 3, 37, 94)
	if row < 5:
		return Rect2(16, 0, 17, 58)
	return Rect2(8, 10, 32, 67)


func _draw_cells() -> void:
	for cell in encounter.cells:
		_draw_cell(cell.position, encounter.ticks - cell.born_tick)
	if not _catch.is_empty():
		var t := Motion.ease_in(1.0 - float(_catch.ttl) / CATCH_TICKS)
		var at: Vector2 = _catch.from.lerp(encounter.ship, t)
		Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, posmod(encounter.ticks, 8), 1, Vector2(20.0, 22.0), at)


## The two caps slide apart as the skiff's cargo arms. Only a loose, ready
## cell has white handles, visible even as the hollow ring turns edge-on.
func _draw_cell(at: Vector2, age := -1) -> void:
	var delay := encounter.stage.cell_collect_delay
	var ready := age >= delay
	var tint := Color.WHITE if ready else Color("add5d9bb")
	var center := at.round()
	if ready:
		for side in SIDES:
			var wing := Rect2(center + Vector2(9 * side - 5, -1), Vector2(11, 3))
			draw_rect(wing.grow(2), INK)
			draw_rect(wing, MINT)
			draw_rect(Rect2(center + Vector2(11 * side - 1, -3), Vector2(3, 7)), MINT)
	Art.frame(self, TEX_OBJECTS, OBJECT_FRAME, encounter.ticks / 4 % 8, 1, Vector2(20, 22), at, tint)
	var arm := 7 + 5 * clampi(age, 0, delay) / maxi(1, delay)
	for side in SIDES:
		var cap := center + Vector2(0, side * arm)
		draw_rect(Rect2(cap - Vector2(6, 3), Vector2(12, 6)), INK)
		draw_rect(Rect2(cap - Vector2(4, 2), Vector2(8, 4)), Color.WHITE if ready else MINT)


func _draw_enemy_shots() -> void:
	# All trails and spent pellets sit behind every live round.
	for shot in encounter.enemy_shots:
		if shot.passing:
			# A pellet spent against a shield is no longer a live red threat.
			var p := shot.position.round()
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("345267"))
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color("82a8b3"))
		elif shot.kind != &"wall":
			_draw_trail(shot)
	for shot in encounter.enemy_shots:
		if not shot.passing:
			_draw_enemy_shot_sprite(shot)
	# R17: on loss, keep the lethal projectile visible on the frozen hit
	# above every other effect during the hold.
	if encounter.outcome == Encounter.Outcome.LOST:
		for fx in effects:
			var lethal: Encounter.EnemyShot = fx.get("lethal_shot")
			if lethal != null:
				_draw_enemy_shot_sprite(lethal)


func _draw_trail(shot: Encounter.EnemyShot) -> void:
	var at := shot.position
	# Use the last step, including any deflection by a well. No aim prediction.
	var travel := at - shot.prev_position
	if travel.is_zero_approx():
		return
	var back := -travel.normalized()
	var tail := at + back * (shot.radius + 5.0)
	var end := (tail + back * 4.0).round()
	draw_line(at.round(), end, INK, 5)
	draw_line(at.round(), end, Color("ad3748"), 3)
	draw_line(at.round(), tail.round(), ENEMY_SHOT_HI, 3)


func _draw_enemy_shot_sprite(shot: Encounter.EnemyShot) -> void:
	var at := shot.position
	if shot.kind == &"heavy_shell":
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
		var look := _look(encounter.fighter)
		var rows: Vector2i = look.flares
		var col := clampi(int(6.0 * (max_ttl - ttl) / max_ttl), 0, 5)
		Art.frame(self, look.flare, FLARE_FRAME, col, rows.y if kind == &"muzzle" else rows.x, FLARE_PIVOT, pos)
		return
	match kind:
		&"spark":
			_draw_spark(0, ttl, max_ttl, pos)
		&"spark_joined":
			# Start at both real contacts, then converge into a single expanding ring.
			var age := max_ttl - ttl
			if age < 3:
				var inward := age / 3.0
				_draw_spark(0, 5 - age, 9, fx.first.lerp(pos, inward))
				_draw_spark(0, 5 - age, 9, fx.second.lerp(pos, inward))
			else:
				_draw_spark(1, ttl, max_ttl - 3, pos)
		&"pickup":
			_draw_spark(2, ttl, max_ttl, encounter.ship)
		&"hull_hit":
			_draw_spark(3, ttl, max_ttl, pos)
		&"immune_block":
			_draw_immune_block(pos, ttl, max_ttl)
		&"ping":
			# A flat stop and two falling flecks, never a damage star.
			var age := max_ttl - ttl
			var ink := Campaign.SHIELD if fx.shield else Color("ffe8c0")
			var half := 7 - age
			var p := pos.round()
			draw_rect(Rect2(p - Vector2(half + 1, 2), Vector2(half * 2 + 2, 4)), INK)
			draw_rect(Rect2(p - Vector2(half, 1), Vector2(half * 2, 2)), ink)
			for side: int in SIDES:
				draw_rect(Rect2(p + Vector2(side * (4 + age), 2 + age), Vector2(2, 2)), ink)
		&"opening":
			_draw_release(pos.round(), max_ttl - ttl)
		&"muzzle":
			_draw_spark(int(fx.get("row", 4)), ttl, max_ttl, pos)
		&"muzzle_enemy":
			_draw_spark(int(fx.get("row", 6)), ttl, max_ttl, pos)
		&"shatter":
			var col := clampi(int(8.0 * (max_ttl - ttl) / max_ttl), 0, 7)
			Art.frame(self, TEX_SHARDS, ENEMY_FRAME, col, fx.row, ENEMY_PIVOT, pos)
		&"clamp_break":
			_draw_burst(3, ttl, max_ttl, pos)
			# Two broken plates tumble apart, with a bright sheared edge.
			var age := max_ttl - ttl
			for side: int in SIDES:
				var p := (pos + Vector2(side * (8 + 1.6 * age), 0.11 * age * age - 2.0 * age)).round()
				var w := 3 if age % 8 < 4 else 8
				var fade := minf(1.0, ttl / 8.0)
				draw_rect(Rect2(p - Vector2.ONE, Vector2(w + 2, 8)), Color(INK, fade))
				draw_rect(Rect2(p, Vector2(w, 6)), Color(Color("708593"), fade))
				draw_rect(Rect2(p, Vector2(w, 2)), Color(Color("ffeed0"), fade))
		&"explosion":
			_draw_burst(int(fx.get("row", 0)), ttl, max_ttl, pos)
		_:
			pass


## Paired shutter teeth pull away sideways, leaving the center, muzzle
## and health strip uncovered. They mark no lane or projectile trajectory.
func _draw_release(at: Vector2, age: int) -> void:
	var travel := roundf(19.0 * Motion.ease_out(Motion.unit(age, 15)))
	var fade := minf(1.0, (OPEN_TICKS - age) / 9.0)
	for side: int in SIDES:
		var p := at + Vector2(side * (22 + travel), -4)
		for tooth in 3:
			var edge := p + Vector2(side * (3 if tooth == 1 else 0), tooth * 7 - 7)
			draw_rect(Rect2(edge - Vector2(4, 3), Vector2(8, 7)), Color(INK, fade))
			draw_rect(Rect2(edge - Vector2(3, 2), Vector2(6, 5)), Color(MINT, fade))
			draw_rect(Rect2(edge - Vector2(2, 2), Vector2(4, 2)), Color(Color.WHITE, fade))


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


## The two craft Iri leaves behind, in hangar order.
func _dockmates(chosen: Fighter) -> Array[Fighter]:
	var out: Array[Fighter] = []
	for fighter in Main.FIGHTERS:
		if fighter.id != chosen.id:
			out.append(fighter)
	return out


## Held on the dock, a lift against the clamp, the drop, then a short climb onto
## the exact start. Only a picture: the encounter is not stepped until 0:00.
func _launch_pose(tick: int) -> Vector2:
	var start := encounter.stage.start
	var dock := Vector2(start.x, 176.0)
	if tick < 24:
		return dock - Vector2(0.0, 4.0 * Motion.ease_both((tick - 14) / 10.0))
	if tick < 98:
		return (dock - Vector2(0.0, 4.0)).lerp(start + Vector2(0.0, 10.0), Motion.ease_both((tick - 24) / 74.0))
	return start + Vector2(0.0, 10.0 * (1.0 - Motion.ease_both((tick - 98) / 19.0)))


func _draw_launch_screen() -> void:
	var tick := int(main.state_ticks)
	var clock := int(main.scroll_ticks)
	_draw_scenery(tick * SCROLL_PER_TICK, 1.0, true, -1000.0)
	_draw_fighter_shadow(Motion.unit(tick - 40, 50))
	# The Ark clears the real top of the view, whatever the phone's height.
	var leave := Motion.ease_both(Motion.unit(tick - 42, 74))
	var ark_center := Vector2(180.0, lerpf(86.0, _visible_rect().position.y - 156.0, leave))
	Art.frame(self, TEX_ARK, ARK_FRAME, 0, 0, ARK_PIVOT, ark_center)
	_draw_cabin(ark_center, tick - 7)
	var chosen: Fighter = encounter.fighter
	var mates := _dockmates(chosen)
	for i in mates.size():
		_draw_ship(ark_center + Vector2(-88.0 + 176.0 * i, 90.0), mates[i], 1, false, false, 2, clock)
	_draw_wake()
	_draw_ship(_ship_at(), chosen, 1, false, tick >= 4, 2 + _flight.frame, clock, _flight.surge, Motion.unit(tick - 3, 11))


## Iri answers the two blinks, then boosts after the convoy.
func _exit_lift(tick: int) -> float:
	var age := tick - EXIT_TICK
	if age <= 0:
		return 0.0
	if age < 10:
		return 6.0 * Motion.ease_both(age / 10.0)
	var far := encounter.ship.y - _visible_rect().position.y + 96.0
	return 6.0 - far * Motion.ease_in(Motion.unit(age - 10, 44))


func _draw_victory_convoy(v: float) -> void:
	var travel: float = clampf((v - 0.04) / 0.72, 0.0, 1.0)
	var ty: float = lerpf(880.0, -220.0, travel)
	var ark_center := Vector2(180.0, ty)
	var ticks: int = int(main.state_ticks)
	for side in [-1, 1]:
		_draw_flame(ark_center + Vector2(90.0 * side, 52.0), posmod(int((ticks + 1 + side) / 3), 4), 0, 1.0)
	Art.frame(self, TEX_ARK, ARK_FRAME, 0, 0, ARK_PIVOT, ark_center)
	_draw_cabin(ark_center, ticks - 147)
	var mates := _dockmates(encounter.fighter)
	for i in mates.size():
		_draw_ship(ark_center + Vector2(-52.0 + 104.0 * i, 90.0), mates[i], 1, false, false, 2, ticks)


func _draw_clear_screen() -> void:
	# Cleared Launch Rail: every coil lit, nothing blocking the way.
	_draw_scenery(_course_scroll(), 0.35, false, -1000.0)
	_draw_dim(lerpf(CLEAR_DIM, 1.0, Motion.unit(_veil_ticks, VEIL_TICKS)))


# ---- hangar ----------------------------------------------------------------

func _draw_fighter_screen() -> void:
	var visible := _visible_int()
	_draw_tiles(TEX_STARS, STAR_BAND, float(main.scroll_ticks) * SCROLL_PER_TICK * 0.1, visible)
	if main == null or main.hud == null:
		return
	var menu: Control = main.hud.menu
	var bay: Rect2 = menu.bay_rect
	if bay.size.y <= 1.0:
		return
	bay = Art.integer_rect(Rect2(bay.position - position, bay.size))
	var fighter: Fighter = Main.FIGHTERS[int(main.fighter_index)]
	var tick := int(main.preview_ticks)
	var pad := Vector2(bay.get_center().x, bay.end.y - 84.0).round()
	_draw_bay(bay, pad, tick)
	var below_strip := Rect2(bay.position + Vector2(0.0, 44.0), bay.size - Vector2(0.0, 44.0))
	for i in _berths.size():
		var look := _look(Main.FIGHTERS[_berths[i].craft])
		var berth := Vector2(bay.position.x + 50.0 if i == 0 else bay.end.x - 50.0, _berth_y(bay, pad) - _hoist(bay, pad, i))
		Art.frame_clipped(self, ShipColors.sheet(look.sheet, _finish), FIGHTER_FRAME, 2, look.row, FIGHTER_PIVOT, berth, below_strip, Color(0.62, 0.70, 0.80))
	_draw_demo(bay, pad, fighter, tick)


# The turntable. Main says which way the player tapped, so the craft never guess.

func _seat_hangar() -> void:
	_table.snap(float(main.fighter_index))
	_bay_flight.reset()
	_strays.clear()
	_demo_gate = 0
	_mount = float(main.gun_mode)
	_berths.clear()
	for i in 2:
		_berths.append({"craft": _berth_craft(i), "lift": 0.0})


## Dockmates in hangar order, left berth first.
func _berth_craft(berth: int) -> int:
	return berth if berth < int(main.fighter_index) else berth + 1


func turn_hangar(step: int) -> void:
	if main.reduced_motion:
		_seat_hangar()
		return
	_leave_strays()
	_table.target += step
	# Three craft repeat, so skipping a whole lap is invisible and taps never queue up.
	while absf(_table.target - _table.value) > 3.0:
		_table.value += 3.0 * signf(_table.target - _table.value)
	_mount = float(main.gun_mode)
	_demo_gate = NOT_READY


func swap_gun() -> void:
	if main.reduced_motion:
		_seat_hangar()
		return
	_leave_strays()
	if _demo_gate != NOT_READY:
		_demo_gate = int(main.preview_ticks) + MOUNT_TICKS


func _advance_hangar() -> void:
	var before := _table.value
	_table.step(TURN_PULL, TURN_KEEP)
	var travel := (_table.value - before) * TURN_GAP
	var move := Vector2(-travel, -absf(travel) * 0.25)
	if absf(_table.target - _table.value) < 0.01 and absf(travel) < 1.0:
		if _demo_gate == NOT_READY:
			_demo_gate = int(main.preview_ticks)
		# A slow lean each way shows that the craft banks.
		var sway := posmod(int(main.preview_ticks), 360)
		if sway >= 200 and sway < 277:
			move.x = -1.0 if sway < 208 or sway >= 272 else -4.0
		elif sway >= 290 and sway < 355:
			move.x = 1.0 if sway < 298 or sway >= 350 else 4.0
	_bay_flight.step(Vector2.ZERO, move, 10.0, 1.0)
	_mount = move_toward(_mount, float(main.gun_mode), 1.0 / MOUNT_TICKS)
	for i in _berths.size():
		var berth := _berths[i]
		var due := _berth_craft(i)
		if berth.craft != due:
			berth.lift = move_toward(berth.lift, 1.0, 1.0 / 6.0)
			if berth.lift >= 1.0:
				berth.craft = due
		else:
			berth.lift = move_toward(berth.lift, 0.0, 1.0 / 9.0)
	for stray in _strays:
		stray.velocity += stray.push
		stray.at += stray.velocity
	_age(_strays)


## Rounds and targets from the gun just swapped out finish their flight.
func _leave_strays() -> void:
	if _demo == null:
		return
	var per_tick := HERO_SCALE / Encounter.TICKS_PER_SECOND
	for enemy in _demo.enemies:
		_strays.append({"row": -1, "slot": 0, "at": (enemy.position - _demo.ship) * HERO_SCALE, "ttl": 40,
			"velocity": (enemy.position - enemy.prev_position) * HERO_SCALE, "push": Vector2(0.0, -0.45)})
	for shot in _demo.friendly_shots:
		if _demo_round_shows(shot):
			_strays.append({"row": _demo_round_row(shot), "slot": shot.slot, "at": (shot.position - _demo.ship) * HERO_SCALE,
				"ttl": 24, "velocity": shot.velocity * per_tick, "push": Vector2.ZERO})
	while _strays.size() > MAX_STRAYS:
		_strays.pop_front()
	_demo = null


func _demo_round_shows(shot: Encounter.FriendlyShot) -> bool:
	var age := (shot.position.y - _demo.ship.y) * Encounter.TICKS_PER_SECOND / minf(shot.velocity.y, -1.0)
	return _demo.ticks - roundi(age) >= _demo_gate


func _demo_round_row(shot: Encounter.FriendlyShot) -> int:
	var row: int = HERO_SHOT_ROWS[_demo.fighter.mode_id(_demo.gun_mode)]
	if absf(shot.velocity.x) > 24.0:
		row += 1 if shot.velocity.x < 0.0 else 2
	return row


## How far a berth's craft is drawn up behind the window strip.
func _hoist(bay: Rect2, pad: Vector2, berth: int) -> float:
	return roundf(Motion.ease_both(_berths[berth].lift) * (_berth_y(bay, pad) - bay.position.y + 10.0))


## The two berths hang beside the craft, always clear of the window strip.
func _berth_y(bay: Rect2, pad: Vector2) -> float:
	return maxf(pad.y - 74.0, bay.position.y + 88.0)


## Bay doors, ribs, two berth arms and a landing pad behind the craft.
func _draw_bay(bay: Rect2, pad: Vector2, tick: int) -> void:
	Art.fill_cut(self, bay, 8.0, Color("050e1b"))
	var mid := bay.get_center().x
	for berth in 2:
		var side := -1.0 if berth == 0 else 1.0
		# Ribs step back toward the open door in the middle.
		for i in 4:
			var x: float = mid + side * (bay.size.x * 0.5 - 13.0 - 22.0 * i)
			var shade := Color("0e2236").lerp(Color("071424"), i / 4.0)
			draw_rect(Rect2(x - 6.0, bay.position.y + 10.0, 12.0, bay.size.y - 20.0), shade)
			draw_rect(Rect2(x - 6.0, bay.position.y + 10.0, 1.0, bay.size.y - 20.0), Color("1d3a52"))
		var arm := Vector2(mid + side * (bay.size.x * 0.5 - 50.0), _berth_y(bay, pad) - _hoist(bay, pad, berth))
		var length := maxf(arm.y - bay.position.y - 40.0, 0.0)
		draw_rect(Rect2(arm.x - 5.0, bay.position.y + 8.0, 10.0, length), Color("1b3445"))
		draw_rect(Rect2(arm.x - 5.0, bay.position.y + 8.0, 2.0, length), Color("486273"))
	for i in 2:
		Art.frame_clipped(self, TEX_HANGAR, Vector2i(160, 40), 1, 0, Vector2.ZERO,
			Vector2(mid - 160.0 + 160.0 * i, bay.position.y + 5.0), bay)
	# Pad lights chase toward the door. They stay dim and small.
	var ring := Rect2(pad - Vector2(74, 44), Vector2(148, 100))
	Art.fill_cut(self, ring, 26.0, Color("0a1c2e"))
	Art.stroke_cut(self, ring, 26.0, Color("29455c"), 2.0)
	Art.stroke_cut(self, ring.grow(-9.0), 20.0, Color("17324a"), 1.0)
	var y := ring.position.y - 12.0
	var step := 0
	while y > bay.position.y + 52.0:
		var lit := posmod(int(tick / 8.0) - step, 6) == 0
		for side in [-1.0, 1.0]:
			draw_rect(Rect2(pad.x + side * 72.0 - 2.0, y, 4.0, 8.0), Color("2f8f86") if lit else Color("14324a"))
		y -= 18.0
		step += 1


## Steps the demonstration to the menu clock, then draws it at hangar scale.
func _draw_demo(bay: Rect2, pad: Vector2, fighter: Fighter, tick: int) -> void:
	var gap := clampf((pad.y - bay.position.y - 62.0) / HERO_SCALE, 48.0, 92.0)
	var key := [fighter.id, main.gun_mode, gap]
	if _demo == null or key != _demo_key or tick < _demo.ticks or tick - _demo.ticks > 2 * DEMO_PASS_TICKS:
		_demo_key = key
		_demo_effects.clear()
		_demo = _new_demo(fighter, main.gun_mode)
		# Replay the previous pass, too. Its last rounds may still be visible.
		_demo.ticks = maxi(0, tick - tick % DEMO_PASS_TICKS - DEMO_PASS_TICKS)
	while _demo.ticks < tick:
		_step_demo(gap)
	var at := func(point: Vector2) -> Vector2:
		return pad + (point - _demo.ship) * HERO_SCALE
	for enemy in _demo.enemies:
		Art.frame_clipped(self, TEX_HERO_SCOUT, Vector2i(128, 128), 0, 0, Vector2(64, 64), at.call(enemy.position), bay)
	# Rounds come out of the barrels, not out of the hull.
	var ports := Rect2(bay.position, Vector2(bay.size.x, pad.y - 66.0 - bay.position.y))
	for stray in _strays:
		if stray.row < 0:
			Art.frame_clipped(self, TEX_HERO_SCOUT, Vector2i(128, 128), 0, 0, Vector2(64, 64), pad + stray.at, bay)
		else:
			_draw_hero_round(stray.row, stray.slot, tick, pad + stray.at, ports)
	for shot in _demo.friendly_shots:
		if _demo_round_shows(shot):
			_draw_hero_round(_demo_round_row(shot), shot.slot, tick, at.call(shot.position), ports)
	# The pad craft and, while the table turns, the neighbor it changes places with.
	var here := floori(_table.value)
	for slot in ([here] if _table.value == here else [here, here + 1]):
		_draw_hero(bay, pad, slot, tick)
	var look := _look(fighter)
	for fx in _demo_effects:
		if int(fx.tick) < _demo_gate + (0 if fx.kind == &"muzzle" else 10) and _demo_gate > 0:
			continue
		var age: int = tick - int(fx.tick)
		var spot: Vector2 = at.call(fx.pos)
		match fx.kind:
			&"burst":
				Art.frame_clipped(self, TEX_BURSTS, BURSTS_FRAME, clampi(int(age * 8 / 18.0), 0, 7), 1, BURSTS_PIVOT, spot, bay)
			_:
				var rows: Vector2i = look.flares
				if _demo.gun_mode == 1 or look.always_flares:
					Art.frame_clipped(self, look.flare, FLARE_FRAME, clampi(int(age * 6 / float(fx.life)), 0, 5),
						rows.y if fx.kind == &"muzzle" else rows.x, FLARE_PIVOT, spot, bay)
				else:
					Art.frame_clipped(self, TEX_SPARKS, SPARKS_FRAME, clampi(int(age * 6 / float(fx.life)), 0, 5),
						look.ember if fx.kind == &"muzzle" else 0, SPARKS_PIVOT, spot, bay)


func _draw_hero_round(row: int, slot: int, tick: int, at: Vector2, ports: Rect2) -> void:
	Art.frame_clipped(self, TEX_HERO_SHOTS, Vector2i(96, 224), posmod(int(tick / 3.0) + slot, 4), row, Vector2(48, 40), at, ports)


## One craft on the turntable. `slot` counts on forever; every third is the same craft.
func _draw_hero(bay: Rect2, pad: Vector2, slot: int, tick: int) -> void:
	var index := posmod(slot, Main.FIGHTERS.size())
	var fighter: Fighter = Main.FIGHTERS[index]
	var look := _look(fighter)
	var away := slot - _table.value
	var craft := (pad + Vector2(away * TURN_GAP, TURN_DIP * sin(PI * minf(absf(away), 1.0)))).round()
	var bank := 2 + _bay_flight.frame
	var engine: float = look.engines[2 - absi(_bay_flight.frame)] * HERO_SCALE
	Art.frame_clipped(self, TEX_HERO, HERO_FRAME, bank, look.hero, HERO_PIVOT, craft + Vector2(12, 14), bay, Color(0, 0, 0, 0.45))
	for side in [-1, 1]:
		var burn := _burn(_bay_flight.surge, _bay_flight.frame, side) * int(HERO_SCALE)
		_draw_long_flame(TEX_HERO_FLAME, Vector2i(80, 96), posmod(int((tick + side) / 3.0), 4), Vector2(40, 16),
			craft + Vector2(side * engine, 56), burn, Vector2i(23, 28), bay)
	Art.frame_clipped(self, ShipColors.sheet(TEX_HERO, _finish), HERO_FRAME, bank, look.hero, HERO_PIVOT, craft, bay)
	var chosen := index == int(main.fighter_index)
	var mode: int = main.gun_mode if chosen else main.gun_of(index)
	var seated := _mount if chosen else float(mode)
	if seated > 0.0:
		var cycle: int = fighter.forward_interval(1) * int(look.mount_volleys)
		var frame := int(posmod(tick - 1, cycle) * 4 / cycle) if seated == 1.0 and _demo_gate <= tick else 0
		Art.frame_clipped(self, TEX_HERO_MOUNTS, Vector2i(96, 96), frame, look.hero, Vector2(48, 82),
			craft - Vector2(0.0, roundf(14.0 * (1.0 - Motion.ease_out(seated)))), bay, Color(1.0, 1.0, 1.0, seated))


func _new_demo(fighter: Fighter, mode: int) -> Encounter:
	var stage := LaunchRail.new()
	stage.calm_tick = 1 << 30
	stage.sector_ticks = PackedInt32Array([0])
	stage.spawns = []
	return Encounter.new(stage, fighter, mode)


## The first pair and every later pass use the same clock, even after a gun switch.
func _step_demo(gap: float) -> void:
	if _demo.ticks % DEMO_PASS_TICKS == 0:
		var from_left := int(_demo.ticks / DEMO_PASS_TICKS) % 2 == 0
		var speed := _demo.stage.scout_cross_speed
		for row in 2:
			_demo._spawn({"tick": _demo.ticks, "kind": &"scout", "move": &"drift",
				"x": 64.0 if from_left else 296.0, "y": _demo.ship.y - gap - 32.0 * row,
				"vx": speed if from_left else -speed, "vy": 0.0})
	_demo.step(Vector2.ZERO)
	for event in _demo.events:
		match event.type:
			&"shot_hit":
				_demo_effects.append({"kind": &"spark", "pos": event.at, "tick": _demo.ticks, "life": 9})
			&"enemy_destroyed":
				_demo_effects.append({"kind": &"burst", "pos": event.at, "tick": _demo.ticks, "life": 18})
			&"volley_fired":
				for x: float in event.forward_offsets:
					_demo_effects.append({"kind": &"muzzle", "pos": _demo.ship + Vector2(x, -38), "tick": _demo.ticks, "life": 4})
	_demo_effects = _demo_effects.filter(func(fx: Dictionary) -> bool: return _demo.ticks - int(fx.tick) < int(fx.life))


# ---- orbital map screen ----------------------------------------------------

func _draw_map_screen() -> void:
	var visible := _visible_int()
	_draw_tiles(TEX_STARS, STAR_BAND, float(main.scroll_ticks) * SCROLL_PER_TICK * 0.1, visible)
	if main == null or main.hud == null:
		return
	var menu: Control = main.hud.menu
	var scope_view: Rect2 = menu.map_scope
	if scope_view.size.y <= 1.0:
		return
	var scope := Rect2(scope_view.position - position, scope_view.size)
	if main.chapter_index > 0:
		Campaign.map(self, main.chapter_index, scope, int(main.scroll_ticks), main.is_open(main.chapter_index))
		return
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
	# The route mark glides up the open track and thins out at the break.
	var run := posmod(int(main.scroll_ticks), 120) / 60.0
	if run < 1.0:
		var tip := origin + Vector2(160, 171 - roundf(69.0 * Motion.ease_both(run)))
		var ink := Color(MINT, minf(1.0, minf(run, 1.0 - run) * 6.0))
		for k in 5:
			draw_rect(Rect2(tip + Vector2(k, k), Vector2(2, 2)), ink)
			if k > 0:
				draw_rect(Rect2(tip + Vector2(-k, k), Vector2(2, 2)), ink)
