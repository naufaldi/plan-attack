extends Node2D
## Owns touch and pause, and steps the encounter once per tick.

const NO_FINGER := -1

var encounter := Encounter.new()
var paused := false

## The finger that steers. While paused, the finger holding Resume.
var _finger := NO_FINGER
var _drag := Vector2.ZERO
var _activity: JavaObject

@onready var arena: Node2D = $Arena
@onready var hud: CanvasLayer = $HUD


func _ready() -> void:
	get_viewport().size_changed.connect(_center_arena)
	_center_arena()
	arena.encounter = encounter
	if Engine.has_singleton("AndroidRuntime"):
		_activity = Engine.get_singleton("AndroidRuntime").getActivity()


func _process(_delta: float) -> void:
	arena.queue_redraw()
	hud.show_run(encounter, paused, _finger != NO_FINGER)


func _physics_process(_delta: float) -> void:
	if _is_covered():
		_pause()
	if paused:
		return
	encounter.step(_drag)
	_drag = Vector2.ZERO


## Buttons are checked here by position, because Godot's own buttons follow only
## the first finger and that one is usually steering.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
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
	if encounter.outcome != Encounter.Outcome.RUNNING:
		return
	paused = true
	_forget_touch()


func _forget_touch() -> void:
	_finger = NO_FINGER
	_drag = Vector2.ZERO


func _center_arena() -> void:
	arena.position = ((get_viewport_rect().size - Encounter.ARENA) / 2).floor()
