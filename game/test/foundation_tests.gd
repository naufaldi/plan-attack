extends RefCounted
## Exercise extension points without registering a fake chapter in the game.
var t: SceneTree


class Rules extends ChapterRules:
	var exposed := false
	var hazard: StringName = &""
	var clears := 0

	func ship_delta(_e: Encounter, drag: Vector2) -> Vector2:
		return drag * 10.0

	func move_shot(_e: Encounter, shot: Encounter.Projectile, friendly: bool) -> void:
		shot.velocity = Vector2(6000 if friendly else -6000, 0)

	func can_hit_enemy(_e: Encounter, _body: Encounter.Enemy) -> bool:
		return exposed

	func can_contact(_e: Encounter, _body: Encounter.Enemy) -> bool:
		return exposed

	func hazard_hit(_e: Encounter) -> StringName:
		return hazard

	func clear(_e: Encounter) -> void:
		clears += 1
		hazard = &""


class Stage extends LaunchRail:
	var applied := -1

	func apply_chapter_difficulty(difficulty: Difficulty) -> void:
		applied = difficulty.level

	func schedule(level: int) -> Array[Dictionary]:
		return [{"kind": &"fixture", "move": &"chapter", "x": 180, "y": 520,
			"leave_tick": 10, "tick": 0 if applied == level else 100}]

	func make_rules() -> ChapterRules:
		return Rules.new()


func test_foundation_catalog_and_stage_isolation() -> void:
	for i in ChapterCatalog.count():
		var stage := ChapterCatalog.stage(i)
		t.check(stage.chapter, i, "save ID matches registration")
		t.check(stage != ChapterCatalog.stage(i), true, "fresh stage")
	t.check(ChapterCatalog.stage(-1), null, "negative IDs cannot wrap to the finale")
	t.check(ChapterCatalog.stage(ChapterCatalog.count()), null, "no implicit fallback")
	var stage: LaunchRail = t.DIFFICULTY_LIST[2].tune_stage(Stage.new())
	var e := Encounter.new(stage)
	t.check(e.enemies.size(), 1, "chapter tuning precedes schedule")
	e.step(Vector2(10, 0))
	t.check(e.ship, stage.start + Vector2(e.speed_limit(), 0), "cap applies after steering")
	e.step(Vector2.ZERO)
	t.check(e.ship, e.prev_ship, "release stops steering")
	t.check(e.hull, e.max_hull, "hidden body cannot ram")
	t.check(Encounter.new(stage).rules != e.rules, true, "retry creates fresh rules")


func test_foundation_sweeps_and_damage_source() -> void:
	var stage: LaunchRail = t.DIFFICULTY_LIST[1].tune_stage(Stage.new())
	var e := Encounter.new(stage)
	var rules := e.rules as Rules
	rules.exposed = true
	rules.hazard = &"flare"
	var round := Encounter.FriendlyShot.new()
	round.damage = 2
	round.position = Vector2(130, 520)
	e.friendly_shots.append(round)
	var incoming := Encounter.EnemyShot.new()
	incoming.position = Vector2(230, 520)
	incoming.kind = &"ambush"
	e.enemy_shots.append(incoming)
	e.step(Vector2.ZERO)
	t.check(e.enemies.is_empty(), true, "deflected friendly crosses and destroys the body")
	t.check(e.last_damage_source, &"ambush", "swept shot wins a tie with a hazard")
	t.check(e.hull, e.max_hull - 1, "only one hit")
	e.step(Vector2.ZERO)
	t.check(e.last_damage_source, &"ambush", "immune contact cannot replace feedback")
	e.immune_ticks = 0
	e.hull = 1
	e.step(Vector2.ZERO)
	t.check([e.outcome, e.last_damage_source], [Encounter.Outcome.LOST, &"flare"], "lethal hazard")
	t.check(Encounter.new(stage).last_damage_source, &"", "fresh feedback on retry")
	stage.calm_tick = 1
	var preview := Encounter.new(stage)
	preview.step(Vector2.ZERO)
	t.check((preview.rules as Rules).clears, 1, "calm clears chapter hazards")
