class_name ChapterRules
extends RefCounted
## One instance per encounter. Hooks run synchronously in Encounter.step.
## Never retain the encounter or make a second clock.


func configure_enemy(_e: Encounter, _enemy: Encounter.Enemy, _entry: Dictionary) -> void:
	pass


func plan(_e: Encounter) -> void:
	pass


func ship_delta(_e: Encounter, drag: Vector2) -> Vector2:
	return drag


## Change velocity only. Encounter snapshots and integrates position once.
func move_shot(_e: Encounter, _shot: Encounter.Projectile, _friendly: bool) -> void:
	pass


func move(_e: Encounter) -> void:
	pass


func can_hit_enemy(_e: Encounter, _enemy: Encounter.Enemy) -> bool:
	return true


func can_contact(_e: Encounter, _enemy: Encounter.Enemy) -> bool:
	return true


## Return a one-point hazard's source key, or empty for no contact.
func hazard_hit(_e: Encounter) -> StringName:
	return &""


## Discard local hazards on entering calm, starting combat and winning.
func clear(_e: Encounter) -> void:
	pass
