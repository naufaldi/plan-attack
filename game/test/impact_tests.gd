extends RefCounted

var t: SceneTree

const Arena := preload("res://arena_view.gd")


func _hit(x: int, target := 7) -> Dictionary:
	return {"type": &"shot_hit", "volley": 13, "group": 1, "target_id": target, "at": Vector2(x, 98)}


func test_contacts_group_only_on_same_target_and_expire() -> void:
	var arena := Arena.new()
	var run := Encounter.new()
	var events: Array[Dictionary] = [_hit(164), _hit(196), _hit(208, 8),
		{"type": &"shot_blocked", "at": Vector2(75, 76)}]
	var enemies := run.enemies.size()
	var before := events.duplicate(true)
	arena.consume(events, run)
	t.check(events, before, "presentation did not rewrite the rules events")
	t.check([run.ticks, run.rank, run.enemies.size()], [0, 1, enemies], "no simulation step or damage")
	t.check(arena.effects.size(), 3, "block, pair and independent hit")
	var pair: Dictionary = arena.effects[1]
	t.check([pair.kind, pair.first, pair.second, pair.pos], [&"spark_joined", Vector2(164, 98),
		Vector2(196, 98), Vector2(180, 98)], "pair starts at both contacts and joins in between")
	t.check([arena.effects[0].kind, arena.effects[2].kind, arena.effects[2].pos],
		[&"ping", &"spark", Vector2(208, 98)], "a blocked shot never becomes damage")
	for tick in 12:
		arena.advance_effects()
		if tick == 6 or tick == 8:
			t.check(arena.effects.size(), 2 if tick == 6 else 1, "block then single expire")
	t.check(arena.effects.size(), 0, "paired spark clears at 12")
	arena.free()


func test_opening_and_break_survive_dense_impacts() -> void:
	var arena := Arena.new()
	var run := Encounter.new()
	var events: Array[Dictionary] = [{"type": &"drive_open"}, {"type": &"drive_open"},
		{"type": &"arm_broken", "at": Vector2(72, 118)}, {"type": &"hull_hit", "at": run.ship}]
	arena.consume(events, run)
	t.check(arena.effects.size(), 3, "one opening per tick")
	t.check(arena.effects[0].pos, run.stage.drive_position, "Deadbolt without an event position")
	events.clear()
	for i in 120:
		events.append({"type": &"shot_blocked", "at": Vector2(i, 55)})
	arena.consume(events, run)
	t.check(arena.effects.size(), Arena.MAX_EFFECTS, "hard limit")
	for i in Arena.OPEN_TICKS - 1:
		arena.advance_effects()
	t.check(arena.effects.map(func(fx): return fx.kind), [&"opening", &"clamp_break", &"hull_hit"],
		"opening, broken part and damage retained")
	arena.advance_effects()
	t.check(arena.effects[0].kind, &"clamp_break", "release ends before broken armor")
	arena.reset_effects()
	run.boss = BossShear.new(run.stage)
	arena.consume([{"type": &"hopper_open"}], run)
	t.check(arena.effects.size(), 0, "feeding does not expose the core")
	arena.consume([{"type": &"hopper_jammed", "at": Vector2(10, 10)}], run)
	t.check(arena.effects[0].pos, run.stage.shear_core_position, "jam reveals the core away from the mouth")
	arena.free()


func test_rank_three_warning_and_opening_voices_survive_and_freeze() -> void:
	var main: Node = await t.start_flight(1, 3)
	var audio: Node = main.sfx
	var arena: Node = main.arena
	audio.stop_all()
	audio.start_run()
	var events: Array[Dictionary] = [{"type": &"boss_warning"}, {"type": &"boss_warning"},
		{"type": &"arm_broken", "at": Vector2(42, 140)}, {"type": &"drive_open"}]
	arena.consume(events, main.encounter)
	audio.play_events(events)
	t.check(audio._warnings.next, 1, "one warning for simultaneous locks")
	arena.consume([_hit(165), _hit(195)] as Array[Dictionary], main.encounter)
	events = [_hit(165), _hit(195, 8)]
	audio.play_events(events)
	t.check(audio._effects.players.any(func(v): return v.stream == audio._streams[&"hit"]), true, "split targets sound single")
	for i in 10:
		events = [{"type": &"volley_fired", "style": &"twin", "rank": 3},
			{"type": &"shield_block"}, {"type": &"shot_blocked"}, _hit(165), _hit(195)]
		audio.play_events(events)
	t.check([audio._shots.players.size(), audio._warnings.players.size(), audio._effects.players.size()],
		[3, 4, 5], "fixed pools")
	for cue in [&"warn", &"clamp_break", &"drive_open", &"hit_pair", &"shot_twin3"]:
		t.check(audio._players.any(func(v): return v.playing and v.stream == audio._streams[cue]), true, str(cue))
	var snapshot: Array = arena.effects.duplicate(true)
	main._pause()
	t.tick_main(main, 30)
	t.check(arena.effects, snapshot, "pause does not consume a presentation tick")
	t.check(audio._music.stream_paused and audio._players.all(func(v): return not v.playing or v.stream_paused),
		true, "music and active cues freeze together")
	arena.queue_redraw()
	await t.process_frame
	main.free()


func test_skipped_areas_of_the_atlases_are_empty_or_hidden() -> void:
	t.check(Arena.TEX_HORIZONS.get_image().detect_alpha(), Image.ALPHA_NONE, "sky covers the stars")
	var trusses := Arena.TEX_TRUSSES.get_image()
	for band: Rect2 in Arena.TRUSS_BANDS:
		trusses.fill_rect(Rect2i(band), Color.TRANSPARENT)
	t.check(trusses.get_used_rect().has_area(), false, "truss bands cover every painted pixel")
	var size := Arena.ORDNANCE_FRAME
	for sheet: Texture2D in [Arena.TEX_ORDNANCE, Arena.TEX_MODES, Arena.TEX_VIPER_SHOTS]:
		var image := sheet.get_image()
		for row in image.get_height() / size.y:
			var bounds := Rect2i(Arena._shot_bounds(sheet, row))
			for col in image.get_width() / size.x:
				var frame := image.get_region(Rect2i(Vector2i(col, row) * size, size))
				t.check(bounds.encloses(frame.get_used_rect()), true,
						"%s %d,%d keeps the whole shot" % [sheet.resource_path, col, row])


func test_paint_preserves_silhouettes_and_keylines() -> void:
	ShipColors._sheets.clear()
	for source: Texture2D in [ShipColors.HULLS, ShipColors.DART, ShipColors.BAY]:
		t.check(ShipColors.sheet(source, -1), source, "invalid id falls back to stock")
		t.check(ShipColors.sheet(source, 0), source, "stock reuses original art")
		t.check(ShipColors._sheets.has(source), false, "stock needs no palette scan")
		var stock := source.get_image().get_data().to_int32_array()
		var ember := ShipColors.sheet(source, 1).get_image().get_data().to_int32_array()
		var aurora := ShipColors.sheet(source, 2).get_image().get_data().to_int32_array()
		var outline := ShipColors._pixel("03070f")
		var distinct := 0
		var changed_outline := false
		for i in stock.size():
			if stock[i] == ember[i] and stock[i] == aurora[i]:
				continue
			if stock[i] == outline or (stock[i] >> 24) != (ember[i] >> 24) or (stock[i] >> 24) != (aurora[i] >> 24):
				changed_outline = true
			if stock[i] != ember[i] and stock[i] != aurora[i] and ember[i] != aurora[i]:
				distinct += 1
		t.check(changed_outline, false, "all banks retain the same outline and transparency")
		t.check(distinct > 5000, true, "each finish repaints substantial armor across the sheet")


func test_live_hud_updates_and_loss_reveal_without_menu_input() -> void:
	var main: Main = await t.start_flight(1)
	var hud: Node = main.hud
	var menu: Node = hud.menu
	for glyph in ",+'%":
		t.check(menu.FONT.has_char(glyph.unicode_at(0)), true, "bundled glyph " + glyph)
	var run := main.encounter
	run.hull -= 1
	run.rank = 2
	t.tick_main(main)
	t.check([hud.pips[run.hull].texture, hud.gun_label.text], [hud._pip_empty, "GUN 2"], "live HUD")
	t.check([hud._pip_heat[run.hull], hud._gun_heat], [hud.PIP_COOL_TICKS, hud.GUN_COOL_TICKS],
		"simultaneous hull loss and cell pickup")
	t.tick_main(main, maxi(hud.PIP_COOL_TICKS, hud.GUN_COOL_TICKS))
	t.check([hud.pips[run.hull].modulate, hud.gun_label.modulate], [Color.WHITE, Color.WHITE], "cues settle")
	run.hull = 0
	run.outcome = Encounter.Outcome.LOST
	main._enter_lost()
	t.tick_main(main, Main.LOST_HOLD_TICKS - 1)
	t.check(menu.lost_ready, false, "loss still holds the lethal hit")
	t.tick_main(main)
	t.check(menu.lost_ready, true, "one clock tick reveals the result")
	t.check(menu.button_at(menu.hit_rect(&"retry").get_center()), &"retry", "retry is interactive on reveal")
	main.free()
