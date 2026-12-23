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
