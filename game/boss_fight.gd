class_name BossFight
extends RefCounted
## What Encounter asks of a boss outside Chapter 1. A boss keeps its own steps in
## ticks, touches no nodes, and puts its shots, beams and bodies in Encounter's
## lists, so every hazard goes through the same collision rules.

var defeated := false


## The fight starts. Everything shown during the calm is already cleared.
func begin(_e: Encounter) -> void:
	pass


## Runs with the attack schedule, before the fighter moves. Also runs in the calm.
func plan(_e: Encounter) -> void:
	pass


## Runs with everything else that moves.
func move(_e: Encounter) -> void:
	pass


## Parts that can be hurt now, as Encounter's hit candidates.
func targets(_e: Encounter) -> Array[Dictionary]:
	return []


func hurt(_target: StringName, _damage: int, _e: Encounter) -> void:
	pass


## A friendly shot stopped at this body.
func push_block(_body: Encounter.Enemy, _damage: int) -> void:
	pass


func core_position(_stage: LaunchRail) -> Vector2:
	return Vector2(180, 110)
