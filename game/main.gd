extends Node2D
## Owns touch and pause, steps the encounter once per tick.

const NO_FINGER := -1
const LATCH: Fighter = preload("res://fighters/latch.tres")
const SWEEPER: Fighter = preload("res://fighters/rail_sweeper.tres")
const STAGE: LaunchRail = preload("res://launch_rail.tres")

var encounter: Encounter
var paused := false
var fighter_index := 0
var scroll_ticks := 0

## The finger that steers. While paused, the finger holding Resume.
var _finger := NO_FINGER
var _drag := Vector2.ZERO
var _activity: JavaObject
var _debug_rank := 1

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
	encounter = _new_encounter()
	arena.encounter = encounter
	if Engine.has_singleton("AndroidRuntime"):
		_activity = Engine.get_singleton("AndroidRuntime").getActivity()


func _new_encounter() -> Encounter:
	var chosen := LATCH if fighter_index == 0 else SWEEPER
	var made := Encounter.new(STAGE, chosen)
	if OS.is_debug_build():
		made.rank = _debug_rank
	return made


func _process(_delta: float) -> void:
	arena.queue_redraw()
	hud.show_run(encounter, paused, _finger != NO_FINGER)


func _physics_process(_delta: float) -> void:
	if _is_covered():
		_pause()
	if paused:
		return
	advance_tick()


## Advances the non-paused game by one 1/60 s tick. Tests call it directly.
func advance_tick() -> void:
	scroll_ticks += 1
	arena.advance_effects()
	encounter.step(_drag)
	_drag = Vector2.ZERO
	_consume_events()
	if encounter.outcome != Encounter.Outcome.RUNNING:
		arena.queue_redraw()
		hud.show_run(encounter, paused, _finger != NO_FINGER)


func _consume_events() -> void:
	arena.consume(encounter.events, encounter)
	sfx.play_events(encounter.events, encounter.rank)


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
		_drag += event.relative


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if paused or encounter.outcome != Encounter.Outcome.RUNNING:
				get_tree().quit()
			else:
				_pause()


## Android reports lost focus to Godot only when the whole app pauses. The
## notification shade and system dialogs take focus without that.
func _is_covered() -> bool:
	return _activity != null and not _activity.hasWindowFocus()


func _touch_down(index: int, at: Vector2) -> void:
	if paused:
		if _finger == NO_FINGER and hud.resume_rect().has_point(at):
			_finger = index
	elif hud.pause_rect().has_point(at):
		_pause()
	elif _finger == NO_FINGER:
		_finger = index


func _pause() -> void:
	if paused or encounter.outcome != Encounter.Outcome.RUNNING:
		return
	paused = true
	_forget_touch()
	sfx.stop_all()


func _forget_touch() -> void:
	_finger = NO_FINGER
	_drag = Vector2.ZERO


func _center_arena() -> void:
	arena.position = ((get_viewport_rect().size - Encounter.ARENA) / 2).floor()


# ---- debug-only shortcuts (absent from release builds) ---------------------

func _apply_debug_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--fighter="):
			fighter_index = 1 if arg.get_slice("=", 1) == "sweeper" else 0
		elif arg.begins_with("--rank="):
			_debug_rank = clampi(int(arg.get_slice("=", 1)), 1, 3)


func _debug_key(keycode: int) -> void:
	match keycode:
		KEY_F1:
			fighter_index = 1 - fighter_index
			_restart_debug_run()
		KEY_F2:
			_debug_rank = 1 + (_debug_rank % 3)
			_restart_debug_run()
		_:
			pass


func _restart_debug_run() -> void:
	encounter = _new_encounter()
	arena.encounter = encounter
	arena.reset_effects()
	paused = false
	_forget_touch()
	arena.queue_redraw()
	hud.show_run(encounter, paused, false)
