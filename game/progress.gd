class_name Progress
extends RefCounted
## T32. Only completed chapters have rows, with one optional record per difficulty.
## No equipment or live encounter state crosses the save boundary.

const VERSION := 1
const CHAPTERS := 6
const LEVELS := 3
const MAX_TICKS := 2147483647
const UNTOUCHED := 1
const FULLY_CHARGED := 2
const STOCK_GUNS := 4
const ALL_MEDALS := UNTOUCHED | FULLY_CHARGED | STOCK_GUNS

var _rows: Array = []
var chapters_cleared: int:
	get:
		return _rows.size()


func is_open(chapter: int) -> bool:
	return chapter >= 0 and chapter < CHAPTERS and chapter <= chapters_cleared


func record_for(chapter: int, level: int) -> Dictionary:
	if chapter >= 0 and chapter < chapters_cleared and level >= 0 and level < LEVELS:
		var record: Variant = _rows[chapter][level]
		if record != null:
			return record.duplicate()
	return {"best_ticks": 0, "medals": 0}


## Main owns the CLEAR transition and knows whether a shortcut was used.
func record_clear(chapter: int, level: int, run: Encounter, eligible: bool) -> Dictionary:
	var result := {"accepted": false, "new_best": false, "new_medals": 0}
	if not eligible or not is_open(chapter) or level < 0 or level >= LEVELS \
			or run == null or run.outcome != Encounter.Outcome.WON \
			or run.ticks <= 0 or run.ticks > MAX_TICKS or run.rank < 1 or run.rank > 3 \
			or run.max_hull <= 0 or run.hull < 0 or run.hull > run.max_hull:
		return result
	# Hull never regenerates. A simultaneous lethal hit still counts as a win.
	var medals := UNTOUCHED if run.hull == run.max_hull else 0
	if run.rank == 3:
		medals |= FULLY_CHARGED
	elif run.rank == 1:
		medals |= STOCK_GUNS
	var old := record_for(chapter, level)
	result.accepted = true
	result.new_best = old.best_ticks == 0 or run.ticks < old.best_ticks
	result.new_medals = medals & ~int(old.medals)
	_include(chapter, level, run.ticks, medals)
	return result


func _include(chapter: int, level: int, ticks: int, medals: int) -> void:
	if chapter == chapters_cleared:
		_rows.append([null, null, null])
	var old: Variant = _rows[chapter][level]
	if old != null:
		ticks = mini(ticks, old.best_ticks)
		medals |= int(old.medals)
	_rows[chapter][level] = {"best_ticks": ticks, "medals": medals}


func merge(other: Progress) -> void:
	for chapter in other.chapters_cleared:
		for level in LEVELS:
			var record: Variant = other._rows[chapter][level]
			if record != null:
				_include(chapter, level, record.best_ticks, record.medals)


func to_data() -> Dictionary:
	return {"version": VERSION, "chapters_cleared": chapters_cleared, "records": _rows.duplicate(true)}


## Godot parses JSON numbers as floats. Check before converting to avoid coercion.
static func _integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and value >= low and value <= high and value == int(value)


static func from_data(data: Variant) -> Progress:
	if not data is Dictionary or data.size() != 3 or not _integer(data.get("version"), VERSION, VERSION) \
			or not _integer(data.get("chapters_cleared"), 0, CHAPTERS) \
			or not data.get("records") is Array or data.records.size() != data.chapters_cleared:
		return null
	var progress := Progress.new()
	for chapter in data.records.size():
		var row: Variant = data.records[chapter]
		if not row is Array or row.size() != LEVELS:
			return null
		for level in LEVELS:
			var record: Variant = row[level]
			if record == null:
				continue
			if not record is Dictionary or record.size() != 2 \
					or not _integer(record.get("best_ticks"), 1, MAX_TICKS) \
					or not _integer(record.get("medals"), 0, ALL_MEDALS):
				return null
			progress._include(chapter, level, int(record.best_ticks), int(record.medals))
		if progress.chapters_cleared <= chapter:
			return null # A gap would unlock an uncleared route.
	return progress
