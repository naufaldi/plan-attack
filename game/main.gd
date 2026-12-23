extends Node2D

var encounter := Encounter.new()

@onready var arena: Node2D = $Arena


func _ready() -> void:
	get_viewport().size_changed.connect(_center_arena)
	_center_arena()


func _physics_process(_delta: float) -> void:
	encounter.step(Vector2.ZERO)


func _center_arena() -> void:
	arena.position = ((get_viewport_rect().size - Encounter.ARENA) / 2).floor()
	arena.queue_redraw()
