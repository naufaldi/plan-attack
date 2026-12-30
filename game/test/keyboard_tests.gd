extends RefCounted

var t: SceneTree


func _key(code: Key, down := true, repeat := false, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	event.echo = repeat
	event.ctrl_pressed = ctrl
	t.root.push_input(event)


func _tap(code: Key) -> void:
	_key(code)
	_key(code, false)


func _select(m: Main, action: StringName) -> void:
	for i in m.hud.menu._order.size() + 1:
		if m.hud.navigation.current == action:
			break
		_tap(KEY_RIGHT)
	t.check(m.hud.navigation.current, action, "reachable by arrow keys: %s" % action)
	_tap(KEY_ENTER)


func test_keyboard_hangar_guide_map_and_log() -> void:
	var m: Main = await t.start_main(ProgressStore.memory())
	var nav: Control = m.hud.navigation
	t.check(nav.current, &"choose", "default hangar action")
	_key(KEY_ENTER, true, false, true)
	t.check(m.screen, Main.Screen.FIGHTER, "browser shortcuts never select")
	_tap(KEY_DOWN)
	_tap(KEY_ENTER)
	t.check(m.arcade_page, &"guide", "guide wraps from bottom row")
	t.check("Space" in nav.accessibility_name, true, "guide is announced")
	_select(m, &"motion")
	_tap(KEY_ESCAPE)
	t.check(m.arcade_page, &"", "guide dismisses to hangar")
	t.tick_main(m, 30)
	t.check(m.preview_ticks, 0, "reduced motion stops automatic preview")
	_select(m, &"next")
	t.check(m.fighter_index, 2, "fighter selection")
	_select(m, &"mode_1")
	_select(m, &"easy")
	t.check([m.gun_mode, m.difficulty_index], [1, 0], "keyboard loadout")
	_select(m, &"choose")
	_key(KEY_ENTER, true, true)
	t.check(m.screen, Main.Screen.MAP, "held Enter cannot skip the map")
	_select(m, &"chapter_next")
	t.check(nav._actions.has(&"launch"), false, "locked chapter is never launchable")
	_select(m, &"chapter_prev")
	_select(m, &"log")
	_select(m, &"threats")
	_select(m, &"foe_scout")
	t.check(nav._actions.has(&"launch"), false, "overlay owns keyboard focus")
	_tap(KEY_ESCAPE)
	t.check([m.log_open, m.screen], [false, Main.Screen.MAP], "Escape closes only the overlay")
	t.check(nav.current, &"log", "closing the log restores its opener")
	_select(m, &"launch")
	t.check(m.screen, Main.Screen.LAUNCH, "launch via Enter")
	m.sfx.stop_all()
	await t.process_frame
	m.free()


func test_keyboard_steering_fire_pause_and_retry() -> void:
	var m: Main = await t.start_main(ProgressStore.memory())
	_tap(KEY_ENTER)
	_tap(KEY_KP_ENTER)
	_key(KEY_RIGHT)
	t.tick_main(m, Main.LAUNCH_TICKS)
	var e := m.encounter
	var origin := e.ship
	m.advance_tick()
	t.check(e.ship, origin + Vector2.RIGHT * e.speed_limit(), "held arrow moves at fighter speed")
	t.check(e.events.any(func(event): return event.type == &"volley_fired"), true, "auto fire by default")
	_key(KEY_UP)
	origin = e.ship
	m.advance_tick()
	var delta := e.ship - origin
	t.check(delta.x > 0 and delta.y < 0 and is_equal_approx(delta.length(), e.speed_limit()), true, "diagonal has no speed bonus")
	_key(KEY_UP, false)
	_key(KEY_LEFT)
	origin = e.ship
	m.advance_tick()
	t.check(e.ship, origin, "opposite arrows cancel")
	_key(KEY_LEFT, false)
	_key(KEY_RIGHT, false, false, true)
	_tap(KEY_SPACE)
	_key(KEY_SPACE, true, true)
	t.check(m.hud.gun_label.text, "OFF", "toggle is visible and ignores repeat")
	e.rank = 2
	for tick in 24:
		m.advance_tick()
		t.check(e.events.any(func(event): return event.type == &"volley_fired"), false, "every bank stopped")
	t.check(e.ship, origin, "keyup with modifier stops movement")
	_tap(KEY_SPACE)
	var volleys := 0
	for tick in 24:
		m.advance_tick()
		if e.events.any(func(event): return event.type == &"volley_fired"):
			volleys += 1
	t.check(volleys, 2, "gun resumes at original cadence")
	_key(KEY_LEFT)
	m.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	t.check(m.paused, true, "leaving game pauses")
	_tap(KEY_ENTER)
	m.advance_tick()
	t.check(e.ship, origin, "no stuck arrows after focus loss")
	_tap(KEY_DOWN)
	m.advance_tick()
	t.check(e.ship, origin + Vector2.DOWN * e.speed_limit(), "short press still moves one tick")
	_tap(KEY_P)
	_select(m, &"end_run")
	t.check(m.hud.navigation.current, &"cancel", "safe default for confirmation")
	_tap(KEY_ESCAPE)
	t.check([m.paused, m.confirming_end], [true, false], "Escape cancels")
	_tap(KEY_ESCAPE)
	t.check(m.paused, false, "Escape resumes")
	_tap(KEY_SPACE)
	m._enter_lost()
	_tap(KEY_ENTER)
	t.check(m.screen, Main.Screen.LOST, "retry respects loss hold")
	t.tick_main(m, Main.LOST_HOLD_TICKS)
	_tap(KEY_ENTER)
	t.check([m.screen, m.firing], [Main.Screen.PLAYING, true], "retry resets fire")
	m.sfx.stop_all()
	await t.process_frame
	m.free()


func test_keyboard_arcade_and_pointer_switching() -> void:
	var m: Main = await t.start_main(ProgressStore.memory())
	t.tap(0, m.hud.menu.hit_rect(&"guide").get_center())
	t.check(m.arcade_page, &"guide", "touch opens the same guide")
	t.tap(0, m.hud.menu.hit_rect(&"back").get_center())
	_select(m, &"arcade")
	_select(m, &"daily")
	_select(m, &"start_run")
	t.tick_main(m, Main.LAUNCH_TICKS)
	_tap(KEY_SPACE)
	_key(KEY_UP)
	var origin := m.encounter.ship
	t.touch(0, Vector2(180, 400), true)
	m.advance_tick()
	t.check([m.encounter.ship, m.firing], [origin, true], "pointer owns steering and restores automatic fire")
	t.touch(0, Vector2(180, 400), false)
	_tap(KEY_ESCAPE)
	_select(m, &"end_run")
	_select(m, &"confirm_end")
	t.check(m.arcade_page, &"hub", "end returns to Arcade")
	_tap(KEY_ESCAPE)
	t.check(m.arcade_page, &"", "Back returns to hangar")
	m.sfx.stop_all()
	await t.process_frame
	m.free()
