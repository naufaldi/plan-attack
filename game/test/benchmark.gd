extends SceneTree
## Run separately from the rule tests. Time the same input on all six approaches,
## excluding stage setup, rendering and the cost of deciding where to fly.

const TICKS := 6600
const SAMPLES := 7
const EXPECTED := [
	[6600, 993, 58, 551], [6600, 986, 49, 551], [6600, 991, 36, 551],
	[6600, 986, 47, 551], [6600, 997, 42, 551], [6600, 997, 57, 551],
]


func _initialize() -> void:
	await process_frame
	if "--traces" in OS.get_cmdline_user_args():
		_replay()
		quit()
		return
	var rendering := "--frames" in OS.get_cmdline_user_args()
	if rendering and DisplayServer.get_name() == "headless":
		printerr("The frame benchmark needs a display. Remove --headless.")
		quit(1)
		return
	var started := Time.get_ticks_usec()
	var main: Main = load("res://main.tscn").instantiate()
	main.progress_store = ProgressStore.memory()
	root.add_child(main)
	main.set_physics_process(false)
	print("Cold scene load + ready (us) ", Time.get_ticks_usec() - started)
	if rendering:
		var valid := await _frames(main)
		main.free()
		await create_timer(0.25).timeout # Give the audio thread time to release the music.
		quit(0 if valid else 1)
		return
	var drag := PackedVector2Array()
	for i in TICKS:
		drag.append(Vector2(3.0 if (i + 48) % 192 < 96 else -3.0, 0.0))
	var totals: Array[int] = []
	for sample in SAMPLES + 1:
		var elapsed := 0
		var results := []
		for chapter in ChapterCatalog.count():
			var run := Encounter.new(Main.DIFFICULTIES[1].build_stage(chapter), Main.SWEEPER)
			run.hull = 1000 # Count damage without cutting a run short.
			run.rank = 3
			started = Time.get_ticks_usec()
			for delta in drag:
				run.step(delta)
			elapsed += Time.get_ticks_usec() - started
			results.append([run.ticks, run.hull, run.next_enemy_id, run.next_volley])
		if results != EXPECTED:
			printerr("Different simulation outcome ", results)
			quit(1)
			return
		if sample == 0:
			print("Warm-up [tick, hull, next enemy, next volley] ", results)
		else:
			totals.append(elapsed)
	totals.sort()
	print("Six approaches (us) ", totals, " median ", totals[SAMPLES / 2])
	main.free()
	quit()


## Run with a display and --resolution 360x640. Advance exactly one tick per
## frame so a slow machine still renders the same 30 seconds of Launch Rail.
func _frames(main: Main) -> bool:
	for i in 45 + 20 + Main.LAUNCH_TICKS:
		if i == 45:
			main._choose()
		elif i == 65:
			main._launch()
		main.advance_tick()
		await RenderingServer.frame_post_draw
	var frame_times := PackedInt64Array()
	var advance_times := PackedInt64Array()
	var slow := 0
	var start := Time.get_ticks_usec()
	var last := start
	for i in 1800:
		var before := Time.get_ticks_usec()
		main.advance_tick()
		advance_times.append(Time.get_ticks_usec() - before)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_times.append(now - last)
		if now - last > 33000:
			slow += 1
		last = now
	frame_times.sort()
	advance_times.sort()
	var run := main.encounter
	var state := [run.ticks, run.hull, run.rank, run.next_volley]
	print(RenderingServer.get_video_adapter_name(), " fps cap ", Engine.max_fps)
	print("Flight state at frame 1800 ", state)
	print("FPS ", 1800.0 * 1000000.0 / (last - start), " frames above 33ms ", slow, " of 1800")
	print("p95 frame and advance (us) ", [frame_times[1710], advance_times[1710]])
	return state == [1800, 2, 2, 151]


## Compare the same 108 deterministic flights across two builds. Include the
## boss and the exact positions in each event. This case is never timed.
func _replay() -> void:
	for chapter in ChapterCatalog.count():
		for level in Main.DIFFICULTIES.size():
			for fighter in Main.FIGHTERS:
				for mode in 2:
					var run := Encounter.new(Main.DIFFICULTIES[level].build_stage(chapter), fighter, mode)
					run.hull = 1000
					run.rank = 3
					var trace := PackedInt64Array()
					for i in 10200:
						var x := 3.0 if (i + 48) % 192 < 96 else -3.0
						var y := 2.0 if (i + 270) % 360 < 180 else -2.0
						run.step(Vector2(x, y))
						trace.append(hash([run.ship, run.hull, run.rank, run.phase, run.immune_ticks,
							run.enemies.size(), run.friendly_shots.size(), run.enemy_shots.size(), run.events]))
						if run.outcome != Encounter.Outcome.RUNNING:
							break
					print(chapter, " ", level, " ", fighter.id, " ", mode, " ", run.ticks, " ", run.hull, " ", hash(trace))
