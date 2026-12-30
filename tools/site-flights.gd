extends SceneTree
## Redraw the chapter gallery in build/flight for review. Requires a display.
## Normal campaign runs with in-memory saves and the test suite's steering inputs.

const PILOTS := preload("res://test/campaign_tests.gd").ROUTE_PILOTS
const SHOTS := [
	{ "fighter": 1, "gun": 0, "tick": 7461 },
	{ "fighter": 0, "gun": 1, "tick": 7454 },
	{ "fighter": 2, "gun": 1, "tick": 8613 },
	{ "fighter": 1, "gun": 1, "tick": 7263 },
	{ "fighter": 0, "gun": 0, "tick": 7454 },
	{ "fighter": 2, "gun": 0, "tick": 7820 },
]
const SIZE := Vector2i(360, 640)


func _initialize() -> void:
	var out := ProjectSettings.globalize_path("res://../build/flight").simplify_path()
	if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(out) != OK:
		printerr("Capture needs a display and a writable build/flight directory.")
		quit(1)
		return
	root.size = SIZE
	await process_frame
	var main: Main = load("res://main.tscn").instantiate()
	main.progress_store = ProgressStore.memory()
	main.arcade_store = ArcadeStore.memory()
	root.add_child(main)
	main.set_physics_process(false)
	AudioServer.set_bus_mute(0, true)
	var result := 0
	for chapter in SHOTS.size():
		var shot: Dictionary = SHOTS[chapter]
		main._enter_fighter()
		main._select_fighter(shot.fighter)
		main._select_mode(shot.gun)
		main._begin_attempt(RunSpec.campaign(chapter, shot.fighter, shot.gun, Main.NORMAL), false, false)
		var pilot: RefCounted = PILOTS[chapter].new()
		if "collects" in pilot:
			pilot.collects = true
		if "collect" in pilot:
			pilot.collect = true
		var enc := main.encounter
		while main.screen == Main.Screen.PLAYING and enc.ticks < shot.tick:
			main._drag = pilot.boss_drag(enc, 0) if chapter == 0 and enc.ticks >= 7200 else pilot.drag(enc)
			main.advance_tick()
		if main.screen != Main.Screen.PLAYING or enc.ticks != shot.tick:
			printerr(enc.stage.title, " ended before the gallery frame at tick ", shot.tick)
			result = 1
			break
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var file := out.path_join(enc.stage.title.to_lower().replace(" ", "-") + ".webp")
		if image.get_size() != SIZE or image.save_webp(file, false) != OK:
			printerr("Could not save 360 × 640 image at ", file)
			result = 1
			break
		print(enc.stage.title, " at tick ", enc.ticks, " -> ", file)
	main.sfx.stop_all()
	main.free()
	# Let the mixer release its last voices, as in the test runner.
	await create_timer(0.15).timeout
	quit(result)
