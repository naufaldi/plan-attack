extends RefCounted
## All stores here are memory-only or rooted in an automatically removed directory.

var t: SceneTree


class Mirror extends RefCounted:
	var text := ""
	var writable := true

	func read() -> String:
		return text

	func write(value: String) -> bool:
		if writable:
			text = value
		return writable


func _won(ticks: int = 9000, rank: int = 1) -> Encounter:
	var run := Encounter.new()
	run.outcome = Encounter.Outcome.WON
	run.ticks = ticks
	run.rank = rank
	return run


func test_dispatch_compares_against_a_clear_in_another_tab() -> void:
	var store := ProgressStore.memory()
	var main: Node = await t.start_main(store)
	main._choose()
	main._launch()
	t.tick_main(main, Main.LAUNCH_TICKS)
	# The other tab clears the same chapter while this run is still flying.
	var earlier := Progress.new()
	earlier.record_clear(0, Main.NORMAL, _won(8400), true)
	store.save_progress(earlier)
	main.encounter.ticks = 9100
	main.encounter.outcome = Encounter.Outcome.WON
	main._enter_victory()
	t.tick_main(main, Main.VICTORY_TICKS)
	t.check([main.clear_result.new_best, main.clear_result.new_medals], [false, 0],
		"the later, slower dispatch announces no duplicate awards")
	t.check(main.clear_result.first_clear, false, "a replay cannot announce another unlock")
	t.check(main.progress.record_for(0, Main.NORMAL).best_ticks, 8400, "the map shows the other tab's best")
	t.check(main.is_open(1), true, "the next chapter is still playable")
	main.sfx.stop_all()
	await t.process_frame
	main.free()


func test_progress_records() -> void:
	var p := Progress.new()
	var run := _won()
	t.check(p.is_open(0), true, "fresh Launch Rail")
	t.check(p.is_open(-1), false, "negative chapter")
	t.check(p.is_open(1), false, "next locked")
	t.check(p.record_clear(1, 1, run, true).accepted, false, "no skipping")
	t.check(p.record_clear(0, 1, run, false).accepted, false, "debug")
	for outcome in [Encounter.Outcome.RUNNING, Encounter.Outcome.LOST]:
		run.outcome = outcome
		t.check(p.record_clear(0, 1, run, true).accepted, false, "unfinished")
	t.check(p.chapters_cleared, 0, "no unlock")
	t.check(p.record_clear(0, 1, _won(0), true).accepted, false, "no zero time")
	t.check(p.record_clear(0, 1, _won(), true), {"accepted": true, "new_best": true,
		"new_medals": Progress.UNTOUCHED | Progress.STOCK_GUNS}, "first clear")
	t.check(p.record_clear(0, 1, _won(), true), {"accepted": true, "new_best": false,
		"new_medals": 0}, "duplicate")
	run = _won(9500, 3)
	run.hull = 0
	t.check(p.record_clear(0, 1, run, true).new_medals, Progress.FULLY_CHARGED, "slower clear")
	t.check(p.record_for(0, 1), {"best_ticks": 9000, "medals": 7}, "union and minimum")
	t.check(p.record_for(0, 2), {"best_ticks": 0, "medals": 0}, "difficulty isolation")
	t.check(p.record_clear(0, 2, run, true).new_medals, Progress.FULLY_CHARGED, "lethal trade")
	for chapter in range(1, 6):
		t.check(p.record_clear(chapter, 0, _won(), true).accepted, true, "next dispatch")
	t.check(p.is_open(6), false, "no seventh chapter")
	t.check(p.record_clear(0, 1, _won(8000, 2), true).new_best, true, "faster replay")
	t.check(p.chapters_cleared, 6, "replay keeps finale")
	t.check(p.record_for(0, 1), {"best_ticks": 8000, "medals": 7}, "replay keeps medals")
	var restored := Progress.from_data(JSON.parse_string(JSON.stringify(p.to_data())))
	t.check(restored.to_data(), p.to_data(), "JSON round trip")


func test_progress_validation() -> void:
	var p := Progress.new()
	p.record_clear(0, 1, _won(), true)
	for invalid in [null, [], {}, false, "1"]:
		t.check(Progress.from_data(invalid), null, "bad root")
	for key in ["version", "chapters_cleared", "records"]:
		var missing := p.to_data()
		missing.erase(key)
		t.check(Progress.from_data(missing), null, "missing " + key)
	for count in [-1, 0, 1.5, 2, 7, "1", true]:
		var data := p.to_data()
		data.chapters_cleared = count
		t.check(Progress.from_data(data), null, "count and rows must agree")
	for row in [null, {}, [null, null, null], [null], [null, true, null]]:
		var data := p.to_data()
		data.records[0] = row
		t.check(Progress.from_data(data), null, "invalid row")
	for key in ["best_ticks", "medals"]:
		for value in [null, true, "1", 1.5, -1, INF, NAN, 2147483648, 0 if key == "best_ticks" else 8]:
			var data := p.to_data()
			data.records[0][1][key] = value
			t.check(Progress.from_data(data), null, "invalid " + key)
	var extra := p.to_data()
	extra.fighter = "viper"
	t.check(Progress.from_data(extra), null, "no session fields")
	t.check(p.record_for(0, 1).best_ticks, 9000, "serialized records are detached")


func _put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_progress_storage() -> void:
	var dir := DirAccess.create_temp("orbit")
	var path := dir.get_current_dir().path_join("profile.json")
	var store := ProgressStore.new(path)
	t.check(store.load_progress().status, "fresh", "missing save")
	var p := Progress.new()
	p.record_clear(0, 1, _won(), true)
	t.check(store.save_progress(p).ok, true, "first write")
	var previous := p.to_data()
	p.record_clear(1, 2, _won(), true)
	t.check(store.save_progress(p).ok, true, "second write")
	t.check(ProgressStore.new(path).load_progress().progress.to_data(), p.to_data(), "cold read")
	for bad in ["", "{", "[]", "x".repeat(4097)]:
		_put(path, bad)
		var loaded := store.load_progress()
		t.check(loaded.status, "recovered", "bad primary")
		t.check(loaded.progress.to_data(), previous, "backup survives")
	_put(path + ".bak", "{")
	t.check(store.load_progress().status, "corrupt", "no valid copies")
	t.check(store.save_progress(p).ok, true, "repair after a valid dispatch")
	for future in [path, path + ".bak"]:
		_put(future, '{"version":2,"unknown":true}')
		t.check(store.load_progress().status, "newer", "unsupported version")
		t.check(store.save_progress(p).ok, false, "no downgrade")
		t.check(FileAccess.get_file_as_string(future), '{"version":2,"unknown":true}', "untouched")
		_put(future, JSON.stringify(p.to_data()))
	t.check(dir.make_dir("profile.json.tmp"), OK, "block publishing primary")
	p.record_clear(2, 0, _won(), true)
	t.check(store.save_progress(p).ok, false, "failed publish")
	t.check(store.load_progress().progress.chapters_cleared, 2, "old dispatch intact")
	t.check(p.chapters_cleared, 3, "session remains usable")


func test_progress_memory() -> void:
	var store := ProgressStore.memory()
	var p := Progress.new()
	p.record_clear(0, 0, _won(), true)
	t.check(store.save_progress(p).ok, true, "in-memory write")
	p.record_clear(1, 0, _won(), true)
	t.check(store.load_progress().progress.chapters_cleared, 1, "cold read independent")
	var blocked := ProgressStore.memory(false)
	t.check(blocked.load_progress().ok, false, "warning on load")
	t.check(blocked.save_progress(p).ok, false, "warning on save")
	t.check(p.chapters_cleared, 2, "memory retained")


func test_progress_stale_tabs() -> void:
	var dir := DirAccess.create_temp("orbit")
	var mirror := Mirror.new()
	var first := ProgressStore.new(dir.get_current_dir().path_join("a"))
	var second := ProgressStore.new(dir.get_current_dir().path_join("b"))
	for store in [first, second]:
		store._web = true
		store._mirror = mirror
	var a: Progress = first.load_progress().progress
	var b: Progress = second.load_progress().progress
	a.record_clear(0, 1, _won(), true)
	a.record_clear(1, 2, _won(), true)
	t.check(first.save_progress(a).ok, true, "publish immediately")
	t.check(first.load_progress().status, "loaded", "primary available")
	t.check(second.load_progress().status, "recovered", "mirror only before sync")
	t.check(second.load_progress().progress.to_data(), a.to_data(), "reload before file sync")
	b.record_clear(0, 1, _won(9200, 3), true)
	t.check(second.save_progress(b).ok, true, "save stale tab")
	var joined: Progress = first.load_progress().progress
	t.check(joined.record_for(0, 1), {"best_ticks": 9000, "medals": 7}, "merge across tabs")
	t.check(joined.chapters_cleared, 2, "stale tab keeps unlocks")
	mirror.writable = false
	t.check(first.save_progress(a).ok, false, "blocked mirror warns")
	mirror.text = '{"version":2}'
	t.check(first.save_progress(a).ok, false, "future mirror preserved")
	t.check(mirror.text, '{"version":2}', "future mirror untouched")
