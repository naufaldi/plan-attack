class_name ChapterView
extends RefCounted
## Cached by chapter. Store immutable copy and warmed art here, never run state.
## Story, route and profile fields follow FieldLog's existing data shapes.

var story: Dictionary = {}
var routes: Array[String] = []
## Four sector thumbnails and a dispatch icon, independent of the roster order.
var route_icons: Array[StringName] = []
var roster: Dictionary = {}
## Damage source -> [display name, actionable tip].
var tips: Dictionary = {}


func threat_stats(stage: LaunchRail, action: StringName) -> Vector2i:
	var entry: Dictionary = roster[action]
	var hp := 0 if entry.get("solid", false) else int(stage.get(entry.hp))
	return Vector2i(hp, entry.get("damage", LaunchRail.STANDARD_DAMAGE))


func threat_counter(_stage: LaunchRail, action: StringName) -> String:
	return roster[action].counter


func warm() -> void:
	pass


func map(_v: Node2D, _scope: Rect2, _tick: int, _open: bool) -> void:
	pass


func scenery(_v: Node2D, _e: Encounter, _scroll: float, _visible: Rect2) -> void:
	pass


func owns(_body: Encounter.Enemy) -> bool:
	return false


func enemy(_v: Node2D, _body: Encounter.Enemy, _e: Encounter, _tint: Color) -> void:
	pass


func overlay(_v: Node2D, _e: Encounter) -> void:
	pass


func boss(_v: Node2D, _e: Encounter, _fall: float) -> void:
	pass


func victory(_v: Node2D, _e: Encounter, _ship: Vector2, _tick: int) -> void:
	pass


func portrait(_canvas: Control, _action: StringName, _box: Rect2, _detailed: bool) -> void:
	pass
