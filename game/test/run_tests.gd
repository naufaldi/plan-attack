extends SceneTree
## Runs every test_ method below and exits 1 if any check or script fails.


class ErrorCounter extends Logger:
	var errors := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			errors += 1


var checks := 0
var failures := 0


func _initialize() -> void:
	var log_errors := ErrorCounter.new()
	OS.add_logger(log_errors)
	for method in get_method_list():
		if method.name.begins_with("test_"):
			print(method.name)
			await call(method.name)
	OS.remove_logger(log_errors)
	print("%d checks, %d failed, %d errors" % [checks, failures, log_errors.errors])
	quit(1 if checks == 0 or failures > 0 or log_errors.errors > 0 else 0)


func check(actual: Variant, expected: Variant, label: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("  FAIL %s: expected %s, got %s" % [label, expected, actual])


func test_each_step_is_one_tick() -> void:
	var encounter := Encounter.new()
	check(encounter.ticks, 0, "a new run starts at tick 0")
	for i in 3:
		encounter.step(Vector2.ZERO)
	check(encounter.ticks, 3, "three steps are three ticks")


func test_main_steps_once_per_physics_tick() -> void:
	check(Engine.physics_ticks_per_second, 60, "ticks a second")
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var before: int = main.encounter.ticks
	for i in 60:
		await physics_frame
	check(main.encounter.ticks - before, 60, "one second of play")
	main.free()


func test_every_phone_gets_the_same_arena() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	# Phone screen in pixels, then where the 360x640 arena must land on it.
	var phones: Dictionary[Vector2i, Rect2] = {
		Vector2i(720, 1280): Rect2(0, 0, 720, 1280),
		Vector2i(720, 1600): Rect2(0, 160, 720, 1280),
		Vector2i(1080, 2400): Rect2(0, 240, 1080, 1920),
	}
	for screen in phones:
		root.size = screen
		await process_frame
		var arena: Node2D = main.get_node("Arena")
		var to_screen := root.get_final_transform() * arena.get_global_transform_with_canvas()
		check(to_screen * Rect2(0, 0, 360, 640), phones[screen], "arena on %s" % screen)
		check(root.get_final_transform() * root.get_visible_rect(), Rect2(Vector2.ZERO, screen), "scenery fills %s" % screen)
	main.free()


## A stage whose target sits above the start and fires only at the given ticks.
func stage_firing_at(shot_ticks: Array[int]) -> LaunchRail:
	var stage := LaunchRail.new()
	stage.start = Vector2(180, 520)
	stage.target_position = Vector2(180, 400)
	stage.target_health = 1000
	stage.enemy_shot_speed = 120
	stage.enemy_shot_ticks = PackedInt32Array(shot_ticks)
	return stage


func step_until(encounter: Encounter, tick: int) -> void:
	while encounter.ticks < tick:
		encounter.step(Vector2.ZERO)


func test_reversing_at_an_edge_moves_latch_at_once() -> void:
	# Push 100 units past the edge, then where 10 units back must leave the ship.
	var edges: Dictionary[Vector2, Vector2] = {
		Vector2(-252, 0): Vector2(38, 520),
		Vector2(252, 0): Vector2(322, 520),
		Vector2(0, -400): Vector2(180, 230),
		Vector2(0, 150): Vector2(180, 560),
	}
	for push in edges:
		var encounter := Encounter.new()
		encounter.step(push)
		encounter.step(-push.normalized() * 10)
		check(encounter.ship, edges[push], "10 back after pushing %s" % push)


func test_latch_fires_every_twelve_ticks_for_two_damage() -> void:
	var stage := stage_firing_at([])
	stage.target_health = 5
	var encounter := Encounter.new(stage)
	step_until(encounter, 9)
	check(encounter.target_health, 5, "the first shot is still in the air")
	step_until(encounter, 24)
	check(encounter.target_health, 1, "two shots landed")
	step_until(encounter, 36)
	check(encounter.target_health, 0, "the third destroys it")
	step_until(encounter, 60)
	check(encounter.friendly_shots.size() > 1, true, "shots now fly past where it was")


func test_a_shot_beside_the_target_flies_on() -> void:
	var stage := stage_firing_at([])
	for offset: float in [18.0, 19.0]:
		stage.start = Vector2(180 + offset, 520)
		var encounter := Encounter.new(stage)
		step_until(encounter, 30)
		check(encounter.target_health < 1000, offset == 18.0, "aimed %s off center" % offset)


func test_a_destroyed_target_stops_firing_but_its_shot_flies_on() -> void:
	var stage := stage_firing_at([5, 40])
	stage.target_health = 2
	var encounter := Encounter.new(stage)
	step_until(encounter, 41)
	check(encounter.target_health, 0, "target destroyed")
	check(encounter.enemy_shots.size(), 1, "only the first shot is in the air")
	step_until(encounter, 70)
	check(encounter.hull, 2, "the shot already fired still hits")


func test_center_hits_within_a_second_cost_one_hull_point() -> void:
	# Shots reach the center 54 ticks after they are fired.
	var cases: Dictionary[Array, int] = {
		[1, 1]: 2,
		[1, 30]: 2,
		[1, 59]: 2,
		[1, 70]: 1,
	}
	for shot_ticks: Array in cases:
		var typed: Array[int] = []
		typed.assign(shot_ticks)
		var encounter := Encounter.new(stage_firing_at(typed))
		step_until(encounter, 160)
		check(encounter.hull, cases[shot_ticks], "hull after shots at %s" % [shot_ticks])


func test_only_the_center_can_be_hit() -> void:
	# The shot falls straight down x 180. Its edge meets the center within 13 units.
	for side: float in [-1.0, 1.0]:
		for case: Array in [[12.0, 2], [13.0, 3], [20.0, 3]]:
			var encounter := Encounter.new(stage_firing_at([1]))
			step_until(encounter, 1)
			encounter.step(Vector2(side * case[0], 0))
			step_until(encounter, 160)
			check(encounter.hull, case[1], "hull with the shot %s off center" % (side * case[0]))


func test_touching_the_target_is_harmless() -> void:
	var stage := stage_firing_at([])
	stage.target_position = stage.start
	var encounter := Encounter.new(stage)
	step_until(encounter, 120)
	check(encounter.hull, 3, "hull while sitting on the target")


func test_the_third_hit_ends_the_run() -> void:
	var encounter := Encounter.new(stage_firing_at([1, 101, 201, 301]))
	step_until(encounter, 200)
	check(encounter.outcome, Encounter.Outcome.RUNNING, "still flying with one hull point")
	for i in 200:
		encounter.step(Vector2.ZERO)
	check(encounter.hull, 0, "no hull left")
	check(encounter.outcome, Encounter.Outcome.LOST, "the run is lost")
	var ended := encounter.ticks
	encounter.step(Vector2(10, 0))
	check(encounter.ticks, ended, "a lost run no longer moves")


func start_main() -> Node:
	root.size = Vector2i(720, 1280)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	return main


## Touches are in screen pixels, two for each unit on this 720-pixel-wide phone.
func touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at * 2
	event.pressed = down
	root.push_input(event)


func drag(finger: int, to: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = to * 2
	event.relative = by * 2
	root.push_input(event)
	await physics_frame
	await physics_frame


func test_a_thumb_steers_and_regrips_without_a_jump() -> void:
	var main: Node = await start_main()
	touch(0, Vector2(60, 600), true)
	await drag(0, Vector2(60, 600), Vector2.ZERO)
	check(main.encounter.ship, Vector2(180, 520), "touching down doesn't move Latch")
	touch(0, Vector2(60, 600), false)
	var fired: int = main.encounter.friendly_shots.size()
	for i in 30:
		await physics_frame
	check(main.encounter.ship, Vector2(180, 520), "lifting doesn't move Latch")
	check(main.encounter.friendly_shots.size() > fired, true, "Latch still fires")

	for edge: Array in [[-400.0, 28.0, 38.0], [600.0, 332.0, 322.0]]:
		touch(0, Vector2(180, 600), true)
		await drag(0, Vector2(180, 600), Vector2(edge[0], 0))
		check(main.encounter.ship, Vector2(edge[1], 520), "at the edge")
		touch(0, Vector2(180, 600), false)
		touch(0, Vector2(300, 400), true)
		await drag(0, Vector2(300, 400), Vector2.ZERO)
		check(main.encounter.ship, Vector2(edge[1], 520), "regripping doesn't move Latch")
		await drag(0, Vector2(300, 400), Vector2(signf(-edge[0]) * 10, 0))
		check(main.encounter.ship, Vector2(edge[2], 520), "the new grip steers")
		touch(0, Vector2(300, 400), false)
	main.free()


func test_a_second_finger_never_takes_over() -> void:
	var main: Node = await start_main()
	touch(0, Vector2(100, 600), true)
	touch(1, Vector2(300, 500), true)
	await drag(1, Vector2(300, 480), Vector2(0, -20))
	check(main.encounter.ship, Vector2(180, 520), "the second finger doesn't steer")
	await drag(0, Vector2(110, 600), Vector2(10, 0))
	check(main.encounter.ship, Vector2(190, 520), "the first still does")
	touch(0, Vector2(110, 600), false)
	await drag(1, Vector2(300, 460), Vector2(0, -20))
	check(main.encounter.ship, Vector2(190, 520), "the second doesn't take over")
	touch(0, Vector2(50, 600), true)
	await drag(0, Vector2(55, 600), Vector2(5, 0))
	check(main.encounter.ship, Vector2(195, 520), "a new touch steers")
	main.free()


func test_an_interruption_freezes_the_run_until_resume() -> void:
	var main: Node = await start_main()
	while main.encounter.enemy_shots.is_empty():
		await physics_frame
	touch(0, Vector2(100, 600), true)
	await drag(0, Vector2(100, 600), Vector2(-5, 0))
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var frozen := [main.encounter.ticks, main.encounter.ship, main.encounter.enemy_shots[0].position]
	main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await drag(0, Vector2(150, 600), Vector2(50, 0))
	for i in 30:
		await physics_frame
	check([main.encounter.ticks, main.encounter.ship, main.encounter.enemy_shots[0].position], frozen,
			"nothing moves after returning")

	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(1, resume, true)
	touch(1, Vector2(20, 600), false)
	await drag(1, resume, Vector2.ZERO)
	check(main.paused, true, "sliding off Resume doesn't resume")
	touch(1, resume, true)
	touch(1, resume, false)
	await drag(0, Vector2(200, 600), Vector2(50, 0))
	check(main.encounter.ticks > frozen[0], true, "Resume continues the run")
	check(main.encounter.ship, frozen[1], "the thumb held through the pause has to touch again")
	main.free()


func test_pause_works_beside_a_steering_thumb_and_from_back() -> void:
	var main: Node = await start_main()
	touch(0, Vector2(100, 600), true)
	var pause: Vector2 = main.hud.pause_rect().get_center()
	touch(1, pause, true)
	await process_frame
	check(main.paused, true, "Pause works while the thumb is down")
	check(main.hud.resume_button.is_visible_in_tree(), true, "Resume is on screen")
	touch(1, pause, false)
	touch(0, Vector2(100, 600), false)

	var resume: Vector2 = main.hud.resume_rect().get_center()
	touch(0, resume, true)
	check(main.paused, true, "Resume waits for the finger to lift")
	touch(0, resume, false)
	check(main.paused, false, "resumed")
	touch(0, pause, true)
	await drag(0, pause + Vector2(-50, 0), Vector2(-50, 0))
	check(main.encounter.ship, Vector2(180, 520), "a touch that starts on Pause never steers")
	touch(0, pause, false)
	touch(0, resume, true)
	touch(0, resume, false)

	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(main.paused, true, "Back pauses")
	main.free()


func test_the_hud_is_reachable_and_clear_of_deadbolt() -> void:
	var main: Node = await start_main()
	for screen: Vector2i in [Vector2i(720, 1280), Vector2i(720, 1600), Vector2i(1080, 2400)]:
		root.size = screen
		await process_frame
		await process_frame
		var view := root.get_visible_rect()
		for button: Rect2 in [main.hud.pause_rect(), main.hud.resume_rect()]:
			check(button.size.x >= 48 and button.size.y >= 48, true, "button size on %s" % screen)
			check(view.encloses(button), true, "button on screen on %s" % screen)
		var status: Rect2 = main.hud.get_node("Safe/Status").get_global_rect()
		check(status.intersects(main.hud.pause_rect()), false, "status beside Pause on %s" % screen)
		var arena_top: float = main.get_node("Arena").position.y
		check(maxf(status.end.y, main.hud.pause_rect().end.y) <= arena_top + 60, true, "above the clamps on %s" % screen)
	# A 1080x2400 screen shows three pixels a unit. A 100-pixel cutout ends at y 33.3.
	var safe: Rect2 = main.hud.safe_rect(root.get_visible_rect(), root.get_final_transform(), Rect2(0, 100, 1080, 2300))
	check(safe.is_equal_approx(Rect2(0, 100 / 3.0, 360, 2300 / 3.0)), true, "the cutout is left out, got %s" % safe)
	main.free()


func test_a_cutout_never_pushes_the_hud_onto_the_clamps() -> void:
	var main: Node = await start_main()
	# Deadbolt's parts from TRD T9 and the lowest place Latch can be, on a
	# 720x1280 phone whose cutout is 48, 56, 58, 96 or 136 pixels tall.
	var keep_clear: Array[Rect2] = [
		Rect2(58, 60, 64, 80), Rect2(238, 60, 64, 80), Rect2(144, 82, 72, 56), Rect2(0, 542, 360, 56),
	]
	for cutout: float in [24.0, 28.0, 29.0, 48.0, 68.0]:
		var area := Rect2(0, cutout, 360, 640 - cutout)
		main.hud.fit(area, 1.0)
		await process_frame
		for part: Control in [main.hud.get_node("Safe/Status"), main.hud.pause_button]:
			var rect := part.get_global_rect()
			check(area.encloses(rect), true, "%s is clear of a %s cutout" % [part.name, cutout])
			for box in keep_clear:
				check(rect.intersects(box), false, "%s covers %s with a %s cutout" % [part.name, box, cutout])
	main.free()


func test_buttons_stay_48_dp_when_the_display_is_enlarged() -> void:
	var main: Node = await start_main()
	# 720 pixels wide at 400 dpi: 48 dp is 120 pixels, or 60 units.
	main.hud.fit(Rect2(0, 0, 360, 640), 1.25)
	await process_frame
	touch(0, main.hud.pause_button.get_global_rect().get_center() + Vector2(-29, 0), true)
	check(main.paused, true, "Pause takes a touch 29 units from its center")
	touch(0, Vector2.ZERO, false)
	var below: Vector2 = main.hud.resume_button.get_global_rect().get_center() + Vector2(0, 29)
	touch(0, below, true)
	touch(0, below, false)
	check(main.paused, false, "Resume takes a touch 29 units from its center")
	for button: Rect2 in [main.hud.pause_rect(), main.hud.resume_rect()]:
		check(button.size.x >= 60 and button.size.y >= 60, true, "touch size")
		check(Rect2(0, 0, 360, 640).encloses(button), true, "touch area on screen")
	main.free()
