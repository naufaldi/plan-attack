extends RefCounted
## Keep clear of the couriers. Move across the locked line, then wait for
## the fan to pass before lining up with the exposed bridge.

const Admiral = preload("res://chapters/ghost_fleet/boss.gd")
const REACTION := 12
var goal := 180.0
var seen := -1
var last_fan := -1
var clear_ticks := 0


func drag(e: Encounter) -> Vector2:
	for body in e.enemies:
		if body.flashing and body.id != seen and e.ticks - body.flash_start_tick >= REACTION:
			seen = body.id
			goal = 108.0 if e.ship.x >= 180 else 252.0
	if e.phase == Encounter.Phase.BOSS:
		var boss: Admiral = e.boss
		if boss.warning and boss.age >= Admiral.SCAN + REACTION and last_fan != boss.cycle:
			last_fan = boss.cycle
			goal = 42.0 if e.ship.x >= 180 else 318.0
		if boss.exposed and boss.age >= boss.fire_at + REACTION:
			var safe := true
			for shot in e.enemy_shots:
				if shot.position.y < e.ship.y + 40:
					safe = false
			clear_ticks = clear_ticks + 1 if safe else 0
			if clear_ticks >= REACTION:
				goal = boss.core_position(e.stage).x
		else:
			clear_ticks = 0
	return Vector2(clampf(goal - e.ship.x, -6, 6), 0)
