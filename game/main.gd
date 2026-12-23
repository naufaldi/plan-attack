extends Node2D
## Owns touch and pause, steps the encounter once per tick.

const NO_FINGER := -1
const LATCH: Fighter = preload("res://fighters/latch.tres")
const SWEEPER: Fighter = preload("res://fighters/rail_sweeper.tres")
const STAGE: LaunchRail = preload("res://launch_rail.tres")
## Debug opening practice stops at 0:34 (T18). The hold matches LOST.
const OPENING_END_TICK := 2040
const LOST_HOLD_TICKS := 48

var encounter: Encounter
var paused := false
var fighter_index := 0
var scroll_ticks := 0

## Debug-only opening practice (T18) and still map sketch. Absent in release.
var opening_mode := false
var opening_done := false
var opening_hold := 0
var sketch_mode := false

## The finger that steers. While paused, the finger holding Resume.
var _finger := NO_FINGER
var _drag := Vector2.ZERO
var _activity: JavaObject
var _debug_rank := 1
var _debug_start_opening := false
var _debug_start_boss := false
var _debug_at_boss := false
var _opening_first_drag_logged := false

@onready var arena: Node2D = $Arena
@onready var hud: CanvasLayer = $HUD
@onready var sfx: Node = $Sfx


func _ready() -> void:
	if OS.is_debug_build():
		_apply_debug_args()
	_activity = null
	get_viewport().size_changed.connect(_center_arena)
	_center_arena()
	arena.main = self
	if OS.is_debug_build() and _debug_start_boss:
		start_boss_debug()
	elif OS.is_debug_build() and _debug_start_opening:
		start_opening()
	else:
		encounter = _new_encounter()
		arena.encounter = encounter
	if Engine.has_singleton("AndroidRuntime"):
		_activity = Engine.get_singleton("AndroidRuntime").getActivity()


func _new_encounter(chosen_rank: int = -1) -> Encounter:
	var chosen := LATCH if fighter_index == 0 else SWEEPER
	var made := Encounter.new(STAGE, chosen)
	if chosen_rank >= 0:
		made.rank = chosen_rank
	elif OS.is_debug_build():
		made.rank = _debug_rank
	return made


## Debug opening practice: starts at W1, stops at 0:34, then offers Retry.
func start_opening() -> void:
	opening_mode = true
	opening_done = false
	opening_hold = 0
	sketch_mode = false
	_debug_at_boss = false
	_opening_first_drag_logged = false
	encounter = _new_encounter(1)
	arena.encounter = encounter
	arena.reset_effects()
	paused = false
	_forget_touch()
	print("[opening] start fighter=%s" % encounter.fighter.id)


## Debug shortcut: start directly at Deadbolt with the debug fighter and rank.
func start_boss_debug() -> void:
	_debug_at_boss = true
	opening_mode = false
	opening_done = false
	opening_hold = 0
	sketch_mode = false
	var boss_stage := LaunchRail.new()
	boss_stage.spawns = []
	boss_stage.calm_tick = 0
	boss_stage.clamps_tick = 0
	boss_stage.calm_preview_offsets = PackedInt32Array()
	var chosen := LATCH if fighter_index == 0 else SWEEPER
	encounter = Encounter.new(boss_stage, chosen)
	encounter.rank = _debug_rank
	arena.encounter = encounter
	arena.reset_effects()
	paused = false
	_forget_touch()
	arena.queue_redraw()


func _process(_delta: float) -> void:
	if OS.is_debug_build() and sketch_mode:
		if hud.visible:
			hud.visible = false
		arena.queue_redraw()
		return
	if not hud.visible:
		hud.visible = true
	arena.queue_redraw()
	var active: bool = not (opening_mode and opening_done)
	hud.show_run(encounter, paused, _finger != NO_FINGER, active)


func _physics_process(_delta: float) -> void:
	if _is_covered():
		_pause()
	if paused:
		return
	advance_tick()


## Advances the non-paused game by one 1/60 s tick. Tests call it directly.
func advance_tick() -> void:
	scroll_ticks += 1
	if opening_mode and opening_done:
		if opening_hold < LOST_HOLD_TICKS:
			opening_hold += 1
		return
	arena.advance_effects()
	var drag_now := _drag
	encounter.step(drag_now)
	_drag = Vector2.ZERO
	_consume_events()
	if opening_mode and OS.is_debug_build():
		if not _opening_first_drag_logged and drag_now.length_squared() > 0.0:
			_opening_first_drag_logged = true
			print("[opening] tick=%d first_drag x=%.1f y=%.1f" % [encounter.ticks, drag_now.x, drag_now.y])
		if not opening_done and encounter.ticks >= OPENING_END_TICK and encounter.outcome == Encounter.Outcome.RUNNING:
			opening_done = true
			opening_hold = 0
			_forget_touch()
			print("[opening] tick=%d stopped" % encounter.ticks)
	if encounter.outcome != Encounter.Outcome.RUNNING:
		arena.queue_redraw()
		hud.show_run(encounter, paused, _finger != NO_FINGER, not (opening_mode and opening_done))


func _consume_events() -> void:
	if opening_mode and OS.is_debug_build():
		_log_opening_events(encounter.events)
	arena.consume(encounter.events, encounter)
	sfx.play_events(encounter.events, encounter.rank)


func _log_opening_events(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		match event.get("type", &""):
			&"sentry_flash":
				print("[opening] tick=%d sentry_flash enemy=%d" % [encounter.ticks, int(event.enemy_id)])
			&"hull_hit":
				print("[opening] tick=%d hull_hit hull=%d cause=%s" % [encounter.ticks, int(event.hull), event.cause])
			&"enemy_destroyed":
				print("[opening] tick=%d enemy_destroyed kind=%s" % [encounter.ticks, event.kind])
			&"cell_collected":
				print("[opening] tick=%d cell_collected rank=%d" % [encounter.ticks, int(event.rank)])
			_:
				pass


## Buttons are checked here by position, because Godot's own buttons follow only
## the first finger and that one is usually steering.
func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		_debug_key(event.keycode)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		elif event.index == _finger:
			var resume: bool = paused and not event.canceled and hud.resume_rect().has_point(event.position)
			_forget_touch()
			if resume:
				paused = false
	elif event is InputEventScreenDrag and event.index == _finger and not paused:
		if not (opening_mode and opening_done) and not sketch_mode:
			_drag += event.relative


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if sketch_mode:
				return
			if paused or (opening_mode and opening_done) or encounter.outcome != Encounter.Outcome.RUNNING:
				get_tree().quit()
			else:
				_pause()


## Android reports lost focus to Godot only when the whole app pauses. The
## notification shade and system dialogs take focus without that.
func _is_covered() -> bool:
	return _activity != null and not _activity.hasWindowFocus()


func _touch_down(index: int, at: Vector2) -> void:
	if sketch_mode:
		return
	if opening_mode and opening_done:
		if opening_hold >= LOST_HOLD_TICKS and opening_retry_rect().has_point(at):
			_retry_opening()
		return
	if paused:
		if _finger == NO_FINGER and hud.resume_rect().has_point(at):
			_finger = index
	elif hud.pause_rect().has_point(at):
		_pause()
	elif _finger == NO_FINGER:
		_finger = index


## Debug opening retry: a fresh encounter, same fighter, W1 at 0:00.
func _retry_opening() -> void:
	print("[opening] tick=%d retry fighter=%s" % [encounter.ticks, encounter.fighter.id])
	encounter = _new_encounter(1)
	arena.encounter = encounter
	arena.reset_effects()
	opening_done = false
	opening_hold = 0
	_opening_first_drag_logged = false
	paused = false
	_forget_touch()
	arena.queue_redraw()


## Retry button rect in viewport units while the opening end panel is shown.
func opening_retry_rect() -> Rect2:
	var origin := _arena_origin()
	return Rect2(origin.x + 80.0, origin.y + 372.0, 200.0, 56.0)


func _arena_origin() -> Vector2:
	return ((get_viewport_rect().size - Encounter.ARENA) / 2.0).floor()


func _pause() -> void:
	if paused or sketch_mode or (opening_mode and opening_done) or encounter.outcome != Encounter.Outcome.RUNNING:
		return
	paused = true
	_forget_touch()
	sfx.stop_all()


func _forget_touch() -> void:
	_finger = NO_FINGER
	_drag = Vector2.ZERO


func _center_arena() -> void:
	arena.position = _arena_origin()


# ---- debug-only shortcuts (absent from release builds) ---------------------

func _apply_debug_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fighter="):
			fighter_index = 1 if arg.get_slice("=", 1) == "sweeper" else 0
		elif arg.begins_with("--rank="):
			_debug_rank = clampi(int(arg.get_slice("=", 1)), 1, 3)
		elif arg == "--opening":
			_debug_start_opening = true
		elif arg == "--boss":
			_debug_start_boss = true
		elif arg == "--map-sketch":
			sketch_mode = true


func _debug_key(keycode: int) -> void:
	match keycode:
		KEY_F1:
			fighter_index = 1 - fighter_index
			_restart_debug_run()
		KEY_F2:
			_debug_rank = 1 + (_debug_rank % 3)
			_restart_debug_run()
		KEY_F3:
			start_boss_debug()
		KEY_F4:
			start_opening()
		KEY_F5:
			sketch_mode = not sketch_mode
			opening_mode = false
			opening_done = false
		_:
			pass


func _restart_debug_run() -> void:
	if OS.is_debug_build() and _debug_at_boss:
		start_boss_debug()
		return
	opening_mode = false
	opening_done = false
	opening_hold = 0
	sketch_mode = false
	_debug_at_boss = false
	encounter = _new_encounter()
	arena.encounter = encounter
	arena.reset_effects()
	paused = false
	_forget_touch()
	arena.queue_redraw()
	hud.show_run(encounter, paused, false)
