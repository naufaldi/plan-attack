extends RefCounted
## Drive the shipping HUD layout independently of Main's navigation tests.

var t: SceneTree


func _buttons(menu: Control, actions: Array) -> void:
	var seen: Array[Rect2] = []
	for action: StringName in actions:
		var r: Rect2 = menu.hit_rect(action)
		t.check(menu.area.encloses(r), true, "%s inside safe insets" % action)
		t.check(minf(r.size.x, r.size.y) >= menu.min_touch, true, "%s accepts a thumb" % action)
		t.check(menu.button_at(r.get_center()), action, "%s owns its center" % action)
		for other in seen:
			t.check(r.intersects(other), false, "%s clears its neighbors" % action)
		seen.append(r)
	t.check(menu._order.size(), actions.size(), "only foreground taps registered")


func _page(main: Node, page: StringName, actions: Array) -> void:
	main.arcade_page = page
	main.hud.refresh(main)
	_buttons(main.hud.menu, actions)
	await t.process_frame


func test_arcade_safe_pages_and_confirmations() -> void:
	var main: Node = await t.start_main(ProgressStore.memory())
	var menu: Control = main.hud.menu
	main.today = RunSpec.daily(20500)
	main.arcade_session_only = true
	for h in [640, 800]:
		for scale in [1.0, 1.25]:
			main.hud.fit(Rect2(0, 30, 360, h - 46), scale)
			main.notes.clear()
			main.progress = Progress.new()
			main.color_index = 0
			await _page(main, &"guide", [&"motion", &"back"])
			await _page(main, &"", [&"guide", &"prev", &"next", &"mode_0", &"mode_1", &"easy", &"normal", &"hard", &"choose", &"arcade"])
			var entry: Rect2 = menu.hit_rect(&"arcade")
			await _page(main, &"hub", [&"back", &"daily", &"endless", &"colors", &"playtest"])
			t.check(menu.button_at(entry.get_center()), &"", "double tap does not open Playtest")
			var playtest: Rect2 = menu.hit_rect(&"playtest")
			for page in [&"daily", &"endless"]:
				var launch_from: Rect2 = menu.hit_rect(page)
				await _page(main, page, [&"back", &"start_run"])
				t.check(launch_from.intersects(menu.hit_rect(&"start_run")), false, "detail always precedes launch")
				await _page(main, &"hub", [&"back", &"daily", &"endless", &"colors", &"playtest"])
			main.color_index = 2
			await _page(main, &"colors", [&"back", &"color_0", &"color_1", &"color_2"])
			t.check(menu.hit_rect(&"equip"), Rect2(), "unearned preview cannot equip")
			var win := Encounter.new()
			win.ticks = 9000
			win.outcome = Encounter.Outcome.WON
			for ch in 3:
				main.progress.record_clear(ch, 1, win, true)
			main.color_index = 1
			await _page(main, &"colors", [&"back", &"color_0", &"color_1", &"color_2", &"equip"])
			await _page(main, &"playtest", [&"back", &"toggle_notes", &"view_notes", &"erase_notes"])
			var erase: Rect2 = menu.hit_rect(&"erase_notes")
			t.check(menu.button_at(playtest.get_center()), &"", "opening Playtest cannot opt in")
			await _page(main, &"erase", [&"cancel", &"confirm_erase"])
			t.check(menu.hit_rect(&"confirm_erase").intersects(erase), false, "clear requires a separate target")
			await _page(main, &"notes", [&"back"])
			main.notes.start()
			for i in 21:
				main.notes.begin(&"endless", 0, 1, 1, 1)
				win.last_damage_source = &"carriage_battery"
				main.notes.finish(&"lost", win, 99999, 12000)
				main.notes.followup(&"retry")
			main.note_index = 19
			await _page(main, &"notes", [&"back", &"older"])
			main.note_index = 1
			await _page(main, &"notes", [&"back", &"older", &"newer"])
			main.note_index = 0
			await _page(main, &"notes", [&"back", &"newer"])
	main.free()


func test_challenge_hud_pause_and_loss_hold() -> void:
	var main: Node = await t.start_flight()
	var hud: CanvasLayer = main.hud
	var menu: Control = hud.menu
	hud.fit(Rect2(0, 30, 360, 594), 1.25)
	main.run_spec = RunSpec.daily(20500)
	hud.refresh(main)
	t.check(hud.stage_label.text, "DAILY", "challenge replaces stage")
	main.run_spec = RunSpec.endless(1, 0)
	main.lap = 123456
	main.screen = Main.Screen.LAUNCH
	hud.refresh(main)
	await t.process_frame
	t.check(hud.stage_label.text.begins_with("LAP "), true, "lap replaces stage")
	t.check(hud.stage_label.global_position.x + hud.stage_label.get_minimum_size().x + 4 <= hud.pause_rect().position.x,
		true, "long lap clears Pause")
	t.tick_main(main, Main.LOST_HOLD_TICKS - 1)
	t.check(menu.modulate.a, 1.0, "lap card has settled")
	t.tick_main(main, 1)
	t.check(menu.modulate.a, 1.0, "loss hold timer cannot restart the lap card fade")
	main.paused = true
	hud.refresh(main)
	_buttons(menu, [&"end_run"])
	var end: Rect2 = menu.hit_rect(&"end_run")
	t.check(end.intersects(hud.resume_rect()), false, "end is separate from resume")
	main.confirming_end = true
	hud.refresh(main)
	_buttons(menu, [&"cancel", &"confirm_end"])
	t.check(hud.resume_button.visible, false, "confirmation hides resume")
	for action in [&"cancel", &"confirm_end"]:
		t.check(menu.hit_rect(action).intersects(end), false, "end cannot double tap")
		t.check(menu.hit_rect(action).intersects(hud.resume_rect()), false, "resume cannot confirm")
	main.paused = false
	main.confirming_end = false
	main.screen = Main.Screen.LOST
	main.state_ticks = 47
	main.clear_result = {"accepted": true, "laps": 1, "step": 0, "new_best": true}
	hud.refresh(main)
	t.check(menu.button_at(menu.hit_rect(&"retry").get_center()), &"", "hold protects last lethal frame")
	main.state_ticks = 48
	hud.refresh(main)
	_buttons(menu, [&"retry", &"arcade"])
	await t.process_frame
	main.screen = Main.Screen.CLEAR
	main.run_spec = RunSpec.daily(20500)
	hud.refresh(main)
	_buttons(menu, [&"replay", &"arcade"])
	t.check(menu.hit_rect(&"next"), Rect2(), "no story advance")
	await t.process_frame
	main.sfx.stop_all()
	main.free()


func test_real_arcade_taps_never_confirm_on_release_over_another_button() -> void:
	var main: Node = await t.start_main(ProgressStore.memory())
	var menu: Control = main.hud.menu
	main.hud.fit(Rect2(0, 30, 360, 594), 1.25)
	for action in [&"arcade", &"playtest", &"toggle_notes", &"back", &"endless", &"start_run"]:
		t.tap(0, menu.hit_rect(action).get_center())
	t.check([main.notes.enabled, main.screen], [true, Main.Screen.LAUNCH], "real taps opt in and launch")
	t.tap(0, main.hud.pause_rect().get_center())
	t.tap(0, menu.hit_rect(&"end_run").get_center())
	t.touch(0, menu.hit_rect(&"cancel").get_center(), true)
	t.touch(0, menu.hit_rect(&"confirm_end").get_center(), false)
	t.check([main.confirming_end, main.notes.rows.size()], [true, 0], "sliding across cannot quit")
	var confirm: Vector2 = menu.hit_rect(&"confirm_end").get_center()
	t.tap(0, confirm)
	t.tap(0, confirm)
	t.check([main.arcade_page, main.notes.totals.quit], [&"hub", 1], "a second tap in the footer does nothing")
	for action in [&"playtest", &"erase_notes", &"confirm_erase"]:
		t.tap(0, menu.hit_rect(action).get_center())
	t.check([main.arcade_page, main.notes.enabled, main.notes.rows.size()], [&"playtest", false, 0],
		"explicit clear closes confirmation and stops recording")
	main.sfx.stop_all()
	await t.process_frame
	main.free()
