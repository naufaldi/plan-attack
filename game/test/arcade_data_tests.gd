extends RefCounted
## T38. No test uses the player's files or live Web storage.

var t: SceneTree


class Mirror extends RefCounted:
	var shared: Dictionary
	var writable := true

	func _init(data: Dictionary) -> void:
		shared = data

	func read() -> Variant:
		return shared.text

	func write(text: String) -> bool:
		if writable:
			shared.text = text
		return writable


func _campaign() -> Progress:
	return Progress.from_data(JSON.parse_string('{"version":1,"chapters_cleared":3,"records":[[null,{"best_ticks":100,"medals":5},null],[{"best_ticks":90,"medals":0},null,null],[null,null,{"best_ticks":110,"medals":2}]]}'))


func test_arcade_campaign_projections() -> void:
	var old := _campaign()
	var records := ArcadeRecords.new()
	var original := old.to_data()
	for bits in 8:
		t.check(ArcadeRecords.grade({"best_ticks": 1, "medals": bits}),
			["C", "B", "B", "A", "B", "A", "A", "S"][bits], "distinct medal bits")
	t.check(ArcadeRecords.grade(old.record_for(0, 2)), "-", "uncleared difficulty")
	t.check(ArcadeRecords.grade(old.record_for(0, 1)), "A", "legacy grade")
	for id in [-1, 1, 2, 3]:
		t.check(records.equip(id, Progress.new()), false, "reject unearned or unknown")
	t.check(ArcadeRecords.unlocked(0, null), true, "stock fallback")
	t.check(ArcadeRecords.unlocked(1, null), false, "no verified campaign")
	t.check(records.equip(2, old), true, "retroactive Aurora")
	t.check(records.equip(2, Progress.new()), false, "locked")
	t.check(records.color, 2, "refusal leaves selection alone")
	records.record_daily(7, 120)
	records.record_endless(1, 0)
	t.check(old.to_data(), original, "unaltered campaign")
	var run := Encounter.new()
	run.outcome = Encounter.Outcome.WON
	run.rank = 3
	run.ticks = 200
	old.record_clear(0, 1, run, true)
	t.check(ArcadeRecords.grade(old.record_for(0, 1)), "S", "slower complementary clear")
	var first := Progress.new()
	first.record_clear(0, 1, run, true)
	t.check(ArcadeRecords.unlocked(1, first), true, "Ember at one")
	t.check(ArcadeRecords.unlocked(2, first), false, "Aurora requires three")


func test_arcade_best_order_and_rollback() -> void:
	var r := ArcadeRecords.new()
	for day in [10, 9, 4, 5, 6, 8, 7, 11]:
		t.check(r.record_daily(day, 100), true, "new retained day")
	t.check(r.daily_best(4), 0, "oldest evicted")
	t.check(r.record_daily(3, 1), false, "rollback outside window")
	t.check(r.record_daily(5, 90), true, "rollback inside window")
	for ticks in [0, -1, 90, 100, Progress.MAX_TICKS + 1]:
		t.check(r.record_daily(5, ticks), false, "invalid, tie or slower")
	t.check(r.to_data().daily, [[5, 90], [6, 100], [7, 100], [8, 100], [9, 100], [10, 100], [11, 100]],
		"seven distinct dates in order")
	for pair in [[0, 0], [-1, 1], [0, 6], [ArcadeRecords.MAX_LAPS + 1, 0]]:
		t.check(r.record_endless(pair[0], pair[1]), false, "impossible distance")
	for pair in [[0, 1], [0, 5], [1, 0], [1, 1], [1, 5], [2, 0]]:
		t.check(r.record_endless(pair[0], pair[1]), true, "greater distance")
		t.check(r.record_endless(pair[0], pair[1]), false, "tie")
	t.check(r.record_endless(1, 5), false, "lethal lap outranks previous boss")
	t.check(r.record_endless(ArcadeRecords.MAX_LAPS, 5), true, "maximum laps")
	t.check(r.record_daily(ArcadeRecords.MAX_DAY, Progress.MAX_TICKS), true, "maximum day and time")
	var store := ArcadeStore.memory()
	t.check(store.save_records(r).ok, true, "memory write")
	t.check(store.load_records().records.to_data(), r.to_data(), "maximum values round trip")
	var blocked := ArcadeStore.memory(false)
	t.check(blocked.load_records().ok, false, "unavailable")
	t.check(blocked.save_records(r).ok, false, "session only")
	t.check(r.step, 5, "session survives")


func test_arcade_schema() -> void:
	var base := ArcadeRecords.new().to_data()
	for change in [{"extra": 1}, {"version": 2}, {"version": true}, {"color": 3}, {"color": -1},
			{"color": 1.2}, {"laps": INF}, {"laps": NAN}, {"laps": 0}, {"step": 1},
			{"laps": 1, "step": 6}, {"daily": {}}, {"daily": [[1, 2], [1, 1]]},
			{"daily": [[1, 2, 3]]}, {"daily": [[1, 0]]}, {"daily": [[-1, 1]]},
			{"daily": [[1, 1.5]]}, {"daily": [[1, "2"]]}, {"daily": [[1, INF]]},
			{"daily": [[ArcadeRecords.MAX_DAY + 1, 1]]}, {"daily": [[1, Progress.MAX_TICKS + 1]]},
			{"daily": [[1,1], [2,1], [3,1], [4,1], [5,1], [6,1], [7,1], [8,1]]}]:
		t.check(ArcadeRecords.from_data(base.merged(change, true)), null, "reject invalid schema")
	base.erase("color")
	t.check(ArcadeRecords.from_data(base), null, "missing key")


func _put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_arcade_files() -> void:
	var dir := DirAccess.create_temp("arcade")
	var path := dir.get_current_dir().path_join("arcade.json")
	var store := ArcadeStore.new(path)
	t.check(store.load_records().status, "fresh", "missing")
	var r := ArcadeRecords.new()
	r.equip(1, _campaign())
	r.record_daily(5, 90)
	t.check(store.save_records(r, true).ok, true, "first write")
	var previous := r.to_data()
	r.equip(2, _campaign())
	r.record_daily(5, 80)
	t.check(store.save_records(r, true).ok, true, "second write")
	t.check(ArcadeStore.new(path).load_records().records.to_data(), r.to_data(), "primary wins on restart")
	for bad in ["", "{", "[]", "x".repeat(4097)]:
		_put(path, bad)
		var loaded := store.load_records()
		t.check(loaded.status, "recovered", "recover")
		t.check(loaded.records.to_data(), previous, "verified backup")
	_put(path + ".bak", "{")
	t.check(store.load_records().ok, false, "no valid copies")
	t.check(store.save_records(r).ok, true, "repair corrupt data")
	t.check(store.load_records().records.color, 0, "PB cannot re-equip stale color after corruption")
	for future in [path, path + ".bak"]:
		_put(future, '{"version":2}')
		t.check(store.save_records(r).ok, false, "no downgrade")
		t.check(FileAccess.get_file_as_string(future), '{"version":2}', "preserved")
		_put(future, JSON.stringify(r.to_data()))
	t.check(dir.make_dir("arcade.json.tmp"), OK, "block primary")
	r.record_daily(5, 70)
	t.check(store.save_records(r).ok, false, "failed publish")
	t.check(store.load_records().records.daily_best(5), 80, "previous intact")
	t.check(r.daily_best(5), 70, "session intact")
	t.check(dir.make_dir("unreadable"), OK, "block read")
	t.check(ArcadeStore.new(dir.get_current_dir().path_join("unreadable")).save_records(r).ok,
		false, "unreadable target")


func test_arcade_sequential_tabs() -> void:
	var dir := DirAccess.create_temp("tabs")
	var shared := {"text": ""}
	var first := ArcadeStore.new(dir.get_current_dir().path_join("a"))
	var second := ArcadeStore.new(dir.get_current_dir().path_join("b"))
	for store in [first, second]:
		store._web = true
		store._mirror = Mirror.new(shared)
	var a: ArcadeRecords = first.load_records().records
	var b: ArcadeRecords = second.load_records().records
	a.equip(1, _campaign())
	a.record_daily(4, 80)
	t.check(first.save_records(a, true).ok, true, "first equip")
	b.equip(2, _campaign())
	b.record_daily(4, 100)
	b.record_endless(1, 0)
	t.check(second.save_records(b, true).records.color, 2, "deliberate stale equip wins")
	t.check(first.load_records().records.color, 2, "mirror beats primary and backup")
	a.record_daily(5, 90)
	t.check(first.save_records(a).records.color, 2, "stale PB preserves choice")
	var joined: ArcadeRecords = second.load_records().records
	t.check(joined.to_data(), {"version": 1, "daily": [[4, 80], [5, 90]], "laps": 1, "step": 0,
		"color": 2}, "merge distances and times")
	a.equip(0, _campaign())
	first.save_records(a, true)
	b.record_endless(2, 1)
	t.check(second.save_records(b).records.color, 0, "explicit stock also wins")
	second._mirror.writable = false
	t.check(second.save_records(b).ok, false, "blocked mirror")
	for bad in [null, '{"version":2}']:
		shared.text = bad
		t.check(first.save_records(a).ok, false, "blocked or future mirror")
		t.check(shared.text, bad, "untouched")
