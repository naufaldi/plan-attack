extends RefCounted

var t: SceneTree


func test_notes_consent_and_session_lifetime() -> void:
	var notes := SessionNotes.new()
	var e := Encounter.new()
	notes.begin(&"campaign", 0, 0, 0, 1)
	notes.start()
	notes.finish(&"quit", e)
	t.check(notes.rows, [], "opt-in cannot include a flight begun while off")
	notes.begin(&"daily", 0, 2, 1, 1)
	notes.finish(&"clear", e)
	notes.stop()
	notes.followup(&"replay")
	notes.start()
	notes.followup(&"map")
	notes.begin(&"campaign", 1, 0, 1, 0)
	notes.stop()
	notes.start()
	notes.finish(&"lost", e)
	t.check(notes.rows.size(), 1, "stop freezes results and discards unfinished attempts")
	t.check(notes.rows[0].followup, &"", "resuming cannot amend frozen results")
	var fresh := SessionNotes.new()
	t.check([fresh.enabled, fresh.rows, fresh.totals.clear], [false, [], 0], "new session is private")
	notes.begin(&"daily", 0, 0, 1, 1)
	notes.clear()
	t.check([notes.enabled, notes.rows, notes.totals], [false, [], fresh.totals], "erase disables and resets")
	notes.start()
	notes.finish(&"quit", e)
	t.check(notes.rows, [], "erase forgets the pending attempt too")


func test_notes_lethal_tick_and_single_followup() -> void:
	var notes := SessionNotes.new()
	notes.start()
	notes.begin(&"campaign", 2, 1, 0, 2)
	notes.begin(&"daily", 0, 0, 1, 1)
	var e := Encounter.new()
	e.ticks = e.stage.sector_ticks[1] - 1
	e.ship = Vector2(70, 500)
	e.rank = 3
	e.hull = 1
	var shot := Encounter.EnemyShot.new()
	shot.kind = &"heavy_shell"
	shot.position = e.ship
	e.enemy_shots.append(shot)
	e.step(Vector2.ZERO)
	t.check(e.outcome, Encounter.Outcome.LOST, "real lethal shot at the sector boundary")
	notes.finish(&"lost", e)
	e.ship = Vector2.ZERO
	e.last_damage_source = &"wall"
	notes.finish(&"quit", e)
	notes.followup(&"retry")
	notes.followup(&"map")
	t.check(notes.rows, [{
		"mode": &"campaign", "chapter": 2, "fighter_index": 1, "gun": 0, "level": 2,
		"lap": 1, "step": 2, "ticks": e.stage.sector_ticks[1], "rank": 3,
		"zone": "LOW LEFT", "cause": &"heavy_shell", "outcome": &"lost", "followup": &"retry",
	}], "only the terminal snapshot survives")
	t.check(notes.totals, {"lost": 1, "clear": 0, "quit": 0, "retry": 1,
		"replay": 0, "map": 0, "arcade": 0}, "one outcome and one choice")


func test_notes_endless_and_unknown_inputs() -> void:
	var notes := SessionNotes.new()
	notes.start()
	var e := Encounter.new()
	notes.begin(&"private text", 0, 0, 0, 1)
	notes.finish(&"quit", e)
	notes.begin(&"endless", 0, 2, 1, 1)
	notes.finish(&"clear", e)
	notes.finish(&"private text", e)
	t.check(notes.rows, [], "unknown events and lap wins are not terminal attempts")
	e.phase = Encounter.Phase.DRIVE
	e.ship = Vector2(999, -1)
	e.ticks = 400
	e.last_damage_source = &"wall"
	notes.finish(&"lost", e, 3, 12000)
	notes.followup(&"private text")
	notes.followup(&"arcade")
	var row: Dictionary = notes.rows[0]
	t.check([row.mode, row.lap, row.level, row.step, row.ticks, row.zone, row.cause, row.followup],
		[&"endless", 3, 2, 5, 12400, "HIGH RIGHT", &"wall", &"arcade"], "one multi-lap defeat")
	notes.begin(&"endless", 0, 2, 1, 1)
	e.last_damage_source = &"private text"
	e.ship = Vector2(NAN, 0)
	notes.finish(&"lost", e, 2, 9223372036854775807)
	row = notes.rows[1]
	t.check([row.zone, row.cause, row.ticks], ["-", &"", 2147483647], "no arbitrary cause or overflow")


func test_notes_history_and_totals() -> void:
	var notes := SessionNotes.new()
	notes.start()
	var e := Encounter.new()
	e.last_damage_source = &"sentry"
	for tick in range(1, 23):
		e.ticks = tick
		notes.begin(&"campaign", 0, 0, 1, 1)
		notes.finish(&"clear" if tick < 22 else &"quit", e)
		notes.followup(&"next" if tick == 1 else &"replay")
	t.check(notes.rows.size(), 20, "bounded history")
	t.check([notes.rows.front().ticks, notes.rows.back().ticks], [3, 22], "oldest retained first")
	t.check([notes.rows.back().followup, notes.rows.back().zone, notes.rows.front().cause],
		[&"", "-", &""], "quit has no followup and nonlethal damage is omitted")
	t.check([notes.totals.clear, notes.totals.quit, notes.totals.map, notes.totals.replay],
		[21, 1, 1, 20], "totals survive eviction and next counts as map")
