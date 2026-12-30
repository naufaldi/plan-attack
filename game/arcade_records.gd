class_name ArcadeRecords
extends RefCounted
## T38. Only the challenge bests and choice of accent are independent of Campaign.

const VERSION := 1
const COLORS := ["STOCK", "EMBER", "AURORA"]
const REQUIRED_CHAPTERS := [0, 1, 3]
const MAX_DAYS := 7
const MAX_DAY := 2932896 # 9999-12-31 UTC
const MAX_LAPS := 2147483647

var color := 0
var laps := -1
var step := 0
var _daily: Dictionary[int, int] = {}


static func grade(record: Dictionary) -> String:
	if record.best_ticks == 0:
		return "-"
	var count := 0
	for medal in [Progress.UNTOUCHED, Progress.FULLY_CHARGED, Progress.STOCK_GUNS]:
		if record.medals & medal:
			count += 1
	return ["C", "B", "A", "S"][count]


static func unlocked(id: int, progress: Progress) -> bool:
	return id == 0 or (id > 0 and id < COLORS.size() and progress != null \
		and progress.chapters_cleared >= REQUIRED_CHAPTERS[id])


func equip(id: int, progress: Progress) -> bool:
	if not unlocked(id, progress):
		return false
	color = id
	return true


func daily_best(day: int) -> int:
	return _daily.get(day, 0)


func record_daily(day: int, ticks: int) -> bool:
	if day < 0 or day > MAX_DAY or ticks <= 0 or ticks > Progress.MAX_TICKS:
		return false
	if _daily.has(day) and ticks >= _daily[day]:
		return false
	_daily[day] = ticks
	if _daily.size() > MAX_DAYS:
		_daily.erase(_daily.keys().min())
	# A clock rollback outside the window cannot set a retained best.
	return _daily.has(day)


static func _distance_valid(completed: int, sector: int) -> bool:
	return completed >= 0 and completed <= MAX_LAPS and sector >= 0 and sector <= 5 \
		and (completed > 0 or sector > 0)


func record_endless(completed: int, sector: int) -> bool:
	if not _distance_valid(completed, sector):
		return false
	if completed < laps or (completed == laps and sector <= step):
		return false
	laps = completed
	step = sector
	return true


func merge(other: ArcadeRecords, take_color: bool = true) -> void:
	for day in other._daily:
		record_daily(day, other._daily[day])
	record_endless(other.laps, other.step)
	if take_color:
		color = other.color


func to_data() -> Dictionary:
	var days := _daily.keys()
	days.sort()
	var daily := []
	for day in days:
		daily.append([day, _daily[day]])
	return {"version": VERSION, "color": color, "daily": daily, "laps": laps, "step": step}


static func from_data(data: Variant) -> ArcadeRecords:
	if not data is Dictionary or data.size() != 5 \
			or not Progress._integer(data.get("version"), VERSION, VERSION) \
			or not Progress._integer(data.get("color"), 0, COLORS.size() - 1) \
			or not Progress._integer(data.get("laps"), -1, MAX_LAPS) \
			or not Progress._integer(data.get("step"), 0, 5) \
			or not data.get("daily") is Array or data.daily.size() > MAX_DAYS:
		return null
	var result := ArcadeRecords.new()
	result.color = int(data.color)
	if not (data.laps == -1 and data.step == 0) \
			and not result.record_endless(int(data.laps), int(data.step)):
		return null
	for pair: Variant in data.daily:
		if not pair is Array or pair.size() != 2 or not Progress._integer(pair[0], 0, MAX_DAY) \
				or not Progress._integer(pair[1], 1, Progress.MAX_TICKS) or result._daily.has(int(pair[0])):
			return null
		result.record_daily(int(pair[0]), int(pair[1]))
	return result
