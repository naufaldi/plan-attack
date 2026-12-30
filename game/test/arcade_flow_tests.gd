extends RefCounted
## Exercise the real Main scene with isolated stores and a controllable UTC day.
## Only the outcome boundaries are scripted unless a pilot or parked loss is used.

var t: SceneTree
var day := 20000


class CountingStore extends ArcadeStore:
	var writes := 0
	var reads := 0

	func _init() -> void:
		super("")
		_memory = true

	func load_records() -> Dictionary:
		reads += 1
		return super.load_records()

	func save_records(value: ArcadeRecords, equipping := false) -> Dictionary:
		writes += 1
		return super.save_records(value, equipping)


func _main(store: ArcadeStore, campaign: ProgressStore = null) -> Main:
	t.root.size = Vector2i(720, 1280)
	var m: Main = load("res://main.tscn").instantiate()
	m.progress_store = campaign if campaign != null else ProgressStore.memory()
	m.arcade_store = store
	m.day_provider = func() -> int: return day
	t.root.add_child(m)
	m.set_physics_process(false)
	return m


func _dispose(m: Main) -> void:
	m.sfx.stop_all()
	await t.process_frame
	m.free()


func _open(m: Main, mode: StringName) -> void:
	m._fighter_action(&"arcade")
	m._fighter_action(mode)
	m._fighter_action(&"start_run")
	t.tick_main(m, Main.LAUNCH_TICKS)


func _win(m: Main, ticks: int, hull := 1) -> void:
	m.encounter.ticks = ticks
	m.encounter.hull = hull
	m.encounter.outcome = Encounter.Outcome.WON
	m.advance_tick()


func _quit(m: Main) -> void:
	m._pause()
	m._pause_action(&"end_run")
	m._pause_action(&"confirm_end")
	m._pause_action(&"confirm_end")


func test_daily_pins_recipe_and_credit_through_real_loss_and_midnight() -> void:
	day = 20000
	var store := CountingStore.new()
	var m := _main(store)
	m._fighter_action(&"hard")
	m._fighter_action(&"mode_1")
	m._fighter_action(&"arcade")
	m._fighter_action(&"playtest")
	m._fighter_action(&"toggle_notes")
	m._back_pressed()
	m._fighter_action(&"choose")
	m._fighter_action(&"next")
	m._fighter_action(&"start_run")
	t.check([m.arcade_page, m.encounter, m.fighter_index], [&"hub", null, 1], "no hidden actions")
	m._fighter_action(&"daily")
	var spec := m.today
	day += 1
	m._fighter_action(&"start_run")
	m._fighter_action(&"start_run")
	var reads := store.reads
	t.tick_main(m, Main.LAUNCH_TICKS)
	t.check([m.encounter.fighter, m.encounter.gun_mode, m.run_difficulty.level],
		[Main.FIGHTERS[spec.fighter_index], spec.gun, 1], "detail owns the flight recipe")
	for i in 9000:
		if m.screen != Main.Screen.PLAYING:
			break
		m.advance_tick()
	t.check([m.screen, m.notes.rows.size(), store.reads, store.writes],
		[Main.Screen.LOST, 1, reads, 0], "parked loss never writes or polls")
	t.check(m.notes.rows[0].cause, m.encounter.last_damage_source, "captures lethal source")
	t.check(m.notes.rows[0].zone, "LOW MID", "captures coarse zone")
	t.check([m.hud.menu.damage_source, m.hud.menu._run_ticks, m.hud.menu.loss_sector],
		[m.notes.rows[0].cause, m.notes.rows[0].ticks, m.encounter.stage.sector_names[m.notes.rows[0].step - 1]],
		"Daily loss agrees with the flight notes")
	t.tick_main(m, 47)
	m._result_action(&"retry")
	t.check(m.screen, Main.Screen.LOST, "hold blocks retry")
	m.advance_tick()
	m._result_action(&"map")
	m._result_action(&"retry")
	m._result_action(&"retry")
	t.check([m.run_spec, m.notes.rows[0].followup, m.encounter.ticks], [spec, &"retry", 0], "retry once")
	t.check([m.hud.menu.loss_sector, m.hud.menu.damage_source, m.hud.menu._run_ticks], ["", &"", 0], "Daily clears its feedback")
	_win(m, 8500, 0)
	t.check(m.victory_ticks(), 90, "Daily ends after the drive breaks, without the convoy sequence")
	t.tick_main(m, 89)
	m._enter_clear()
	t.check([m.screen, store.writes], [Main.Screen.VICTORY, 0], "no early award")
	m.advance_tick()
	m._enter_clear()
	m._result_action(&"next")
	t.check([m.screen, m.records.daily_best(day - 1), m.records.daily_best(day), store.writes],
		[Main.Screen.CLEAR, 8500, 0, 1], "lethal victory credits the pinned day once")
	m._result_action(&"replay")
	t.check([m.run_spec, m.notes.rows[1].followup], [spec, &"replay"], "replay original recipe")
	_win(m, 8500)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([m.clear_result.new_best, store.writes], [false, 1], "ties do not write")
	m._result_action(&"arcade")
	t.check([m.arcade_page, m.today.day, m.notes.rows.back().followup], [&"hub", day, &"arcade"], "hub refresh")
	m._back_pressed()
	t.check([m.fighter_index, m.gun_mode, m.difficulty_index, m.chapters_cleared, m.progress_store._snapshot],
		[1, 1, 2, 0, ""], "campaign choices and save intact")
	await _dispose(m)


func test_endless_plays_a_lap_and_counts_lethal_win_once() -> void:
	var store := CountingStore.new()
	var m := _main(store)
	await t.process_frame
	m.notes.start()
	_open(m, &"endless")
	var first := m.encounter
	t.run_scripted_stage(m)
	t.check([first.outcome, m.screen, m.lap, m.prior_ticks],
		[Encounter.Outcome.WON, Main.Screen.LAUNCH, 2, first.ticks], "real pilot reaches lap card")
	t.check([m.encounter.hull, m.encounter.rank, m.run_difficulty.level, m.notes.rows.size(), store.writes],
		[first.hull, 1, 2, 0, 0], "only hull carries to Hard")
	t.check(m.hud.stage_label.text, "LAP 2", "refresh label before the next flight")
	m.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.tick_main(m, 10)
	t.check([m.paused, m.state_ticks], [true, 0], "lap card pauses")
	t.tap(2, m.hud.resume_rect().get_center())
	t.check(m.paused, false, "lap card resumes on release")
	t.tick_main(m, Main.LAUNCH_TICKS)
	m.encounter.rank = 3
	_win(m, 9100)
	t.tick_main(m, Main.LAUNCH_TICKS)
	t.check([m.lap, m.encounter.hull, m.encounter.rank, m.encounter.enemy_shots.size(), m.encounter.cells.size(),
		m.encounter.stage.twin_spread_deg], [3, 1, 1, 0, 0, first.stage.twin_spread_deg], "clean alternating lap")
	_win(m, 8800, 0)
	m._enter_lost()
	t.check([m.screen, m.clear_result.laps, m.clear_result.step, m.records.laps, store.writes],
		[Main.Screen.LOST, 3, 0, 3, 1], "lethal win counts lap without another sector")
	t.check([m.notes.rows.size(), m.notes.rows[0].ticks, m.notes.rows[0].level],
		[1, first.ticks + 9100 + 8800, 2], "one terminal row includes prior simulation time")
	t.check(m.hud.menu._run_ticks, m.notes.rows[0].ticks, "Endless shows total flight time across laps")
	t.tick_main(m, 48)
	m._result_action(&"retry")
	t.check([m.lap, m.prior_ticks, m.run_difficulty.level, m.encounter.hull],
		[1, 0, 1, first.max_hull], "new survival attempt")
	t.check([m.hud.stage_label.text, m.hud.gun_label.text], ["LAP 1", "GUN 1"], "retry refreshes both labels")
	_win(m, 8900)
	_quit(m)
	t.check([m.arcade_page, store.writes, m.progress_store._snapshot, m.notes.totals.quit],
		[&"hub", 1, "", 1], "no lap card quit award")
	await _dispose(m)


func test_confirmation_and_focus_do_not_finish_victory() -> void:
	for mode in [&"campaign", &"daily"]:
		var store := CountingStore.new()
		var m := _main(store)
		await t.process_frame
		m.notes.start()
		if mode == &"campaign":
			m._choose()
			m._launch()
			t.tick_main(m, Main.LAUNCH_TICKS)
		else:
			_open(m, mode)
		_win(m, 8300)
		m.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		var resume: Vector2 = m.hud.resume_rect().get_center()
		t.touch(1, resume, true)
		t.check(m._finger, 1, "Resume held before losing focus")
		m.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		t.touch(1, resume, false)
		t.tick_main(m, Main.VICTORY_TICKS)
		t.check([m.paused, m.state_ticks, m.notes.rows.size()], [true, 0, 0], "stale release cannot resume")
		m._back_pressed()
		t.tap(1, resume)
		t.check([m.paused, m.confirming_end], [true, true], "resume hidden behind confirmation")
		m._back_pressed()
		m._pause_action(&"confirm_end")
		t.check([m.paused, m.confirming_end], [true, false], "Back cancels")
		_quit(m)
		m._enter_clear()
		t.check([m.encounter, m.notes.totals.quit, m.notes.totals.clear, store.writes, m.progress_store._snapshot],
			[null, 1, 0, 0, ""], "quit invalidates victory")
		t.check(m.screen, Main.Screen.MAP if mode == &"campaign" else Main.Screen.FIGHTER, "return to origin")
		await _dispose(m)


func test_stale_daily_rollback_blocked_and_debug() -> void:
	day = 20300
	var store := CountingStore.new()
	var m := _main(store)
	_open(m, &"daily")
	var other := ArcadeRecords.new()
	for offset in 7:
		other.record_daily(day + offset, 7900)
	store.save_records(other)
	_win(m, 8100)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([m.clear_result.new_best, store.writes, m.records.daily_best(day)], [false, 1, 7900], "latest wins")
	m._back_pressed()
	day -= 1
	_open(m, &"daily")
	_win(m, 7500)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([m.clear_result.new_best, store.writes, m.arcade_session_only], [false, 1, true], "rollback")
	m._back_pressed()
	await _dispose(m)
	m = _main(ArcadeStore.memory(false))
	_open(m, &"daily")
	_win(m, 8350)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([m.records.daily_best(day), m.arcade_session_only, m.session_only], [8350, true, false], "memory PB")
	m._back_pressed()
	t.check(m.records.daily_best(day), 8350, "still visible on returning to the hub")
	await _dispose(m)
	m = _main(store)
	m._debug_session = true
	m.notes.start()
	_open(m, &"daily")
	_win(m, 7000)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([store.writes, m.notes.rows.size(), m.chapters_cleared, m.clear_result.accepted],
		[1, 0, 0, false], "debug challenge never reveals or records")
	await _dispose(m)


func test_endless_defeat_compares_latest_distance_and_preserves_choice() -> void:
	var store := CountingStore.new()
	var m := _main(store)
	_open(m, &"endless")
	var other := ArcadeRecords.new()
	other.color = 1
	other.record_endless(0, 5)
	store.save_records(other, true)
	for i in 9000:
		if m.screen != Main.Screen.PLAYING:
			break
		m.advance_tick()
	t.check([m.screen, m.clear_result.new_best, m.records.step, store.writes],
		[Main.Screen.LOST, false, 5, 1], "parked loss cannot replace a later boss loss")
	t.tick_main(m, Main.LOST_HOLD_TICKS)
	m._retry()
	_win(m, 9000)
	t.tick_main(m, Main.LAUNCH_TICKS)
	m.encounter.ticks = 60
	m.encounter.hull = 0
	m.encounter.outcome = Encounter.Outcome.LOST
	m.advance_tick()
	var saved: ArcadeRecords = store.load_records().records
	t.check([saved.laps, saved.step, saved.color, m.active_color, store.writes],
		[1, 1, 1, 0, 2], "one lap beats boss, preserves latest choice and checks ownership")
	t.check(m.notes.rows.size(), 0, "default off")
	await _dispose(m)


func test_arcade_session_color_survives_readable_mirror_and_daily_save() -> void:
	var fixtures := preload("res://test/arcade_data_tests.gd").new()
	var campaign := ProgressStore.memory()
	campaign.save_progress(fixtures._campaign())
	var before := campaign._snapshot
	var dir := DirAccess.create_temp("session_color")
	var store := ArcadeStore.new(dir.get_current_dir().path_join("arcade.json"))
	var shared := {"text": JSON.stringify(ArcadeRecords.new().to_data())}
	store._web = true
	store._mirror = fixtures.Mirror.new(shared)
	store._mirror.writable = false
	var m := _main(store, campaign)
	m._fighter_action(&"arcade")
	m._fighter_action(&"colors")
	m._fighter_action(&"color_1")
	m._fighter_action(&"equip")
	t.check([m.active_color, m.arcade_session_only], [1, true], "failed equip keeps Ember")
	m._back_pressed()
	t.check([m.active_color, m.arcade_session_only], [1, true], "readable Stock on Back")
	m._back_pressed()
	m._choose()
	m._launch()
	t.tick_main(m, Main.LAUNCH_TICKS)
	t.check([m.screen, m.active_color, m.arcade_session_only], [Main.Screen.PLAYING, 1, true], "campaign")
	_quit(m)
	m._back_pressed()
	_open(m, &"daily")
	t.check([m.screen, m.active_color, m.arcade_session_only], [Main.Screen.PLAYING, 1, true], "Daily")
	# Another tab explicitly equips Aurora before this tab saves its first Daily best.
	var other := ArcadeRecords.new()
	other.equip(2, m.progress)
	shared.text = JSON.stringify(other.to_data())
	store._mirror.writable = true
	_win(m, 8100)
	t.tick_main(m, Main.VICTORY_TICKS)
	var saved: ArcadeRecords = store.load_records().records
	t.check([saved.color, saved.daily_best(day), campaign._snapshot], [2, 8100, before], "PB preserves Aurora")
	t.check([m.active_color, m.arcade_session_only], [1, true], "PB cannot dismiss session paint")
	m._result_action(&"arcade")
	m._fighter_action(&"colors")
	t.check(m.color_index, 1, "reopen on Ember")
	m._fighter_action(&"color_2")
	m._fighter_action(&"equip")
	t.check([m.active_color, m.arcade_session_only], [2, false], "explicit equip replaces override")
	await _dispose(m)


func test_entitlement_dispatch_and_session_controls() -> void:
	var store := CountingStore.new()
	var campaign := ProgressStore.memory()
	var m := _main(store, campaign)
	m.records.color = 2
	t.check(m.active_color, 0, "unearned accent ignored")
	m._fighter_action(&"arcade")
	m._fighter_action(&"colors")
	m._fighter_action(&"color_1")
	m._fighter_action(&"equip")
	t.check([m.active_color, store.writes], [0, 0], "locked")
	m._back_pressed()
	m._back_pressed()
	m.notes.start()
	m._choose()
	m._launch()
	t.tick_main(m, Main.LAUNCH_TICKS)
	_win(m, 7900)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([m.clear_result.grade_up, m.clear_result.new_color], [true, 1], "first dispatch")
	m._result_action(&"replay")
	m.encounter.rank = 3
	_win(m, 9000)
	t.tick_main(m, Main.VICTORY_TICKS)
	t.check([m.clear_result.grade_up, m.clear_result.new_color, m.clear_result.new_best],
		[true, -1, false], "slower complementary clear")
	m._result_action(&"map")
	m._back_pressed()
	m._fighter_action(&"arcade")
	m._fighter_action(&"colors")
	m._fighter_action(&"color_1")
	m._fighter_action(&"equip")
	m._fighter_action(&"equip")
	t.check([m.active_color, store.writes], [1, 1], "equip once")
	m._back_pressed()
	m._fighter_action(&"playtest")
	m._fighter_action(&"toggle_notes")
	m._fighter_action(&"view_notes")
	t.check([m.notes.enabled, m.note_index, m.notes.rows[1].followup], [false, 1, &"map"], "latest first")
	m._fighter_action(&"older")
	m._fighter_action(&"older")
	t.check(m.note_index, 0, "oldest")
	m._fighter_action(&"newer")
	m._back_pressed()
	m._fighter_action(&"erase_notes")
	m._fighter_action(&"cancel")
	t.check(m.notes.rows.size(), 2, "cancel preserves")
	m._fighter_action(&"erase_notes")
	m._fighter_action(&"confirm_erase")
	t.check([m.notes.enabled, m.notes.rows.size(), m.arcade_page], [false, 0, &"playtest"], "erased")
	await _dispose(m)
	m = _main(store, campaign)
	t.check([m.active_color, m.notes.enabled, m.notes.rows.size()], [1, false, 0], "restart")
	await _dispose(m)
