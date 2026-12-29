extends LaunchRail

const Rules = preload("rules.gd")
const Anchor = preload("boss.gd")

var needle_health := 5
var stabilizer_health := 36
var anchor_health := 84
var pulse_speed := 205.0
var cycle_ticks := 192
var lock_ticks := 48


func _init() -> void:
	chapter = 5
	boss = &"anchor"
	title = "EVENT HORIZON"
	boss_title = "THE ANCHOR"
	sector_names = PackedStringArray(["DRIFT RIM", "WELL FIELD", "TIDAL PATH", "ANCHOR CORE"])
	spawns = schedule(1)


func make_rules() -> ChapterRules:
	return Rules.new()


func make_boss() -> BossFight:
	return Anchor.new(self)


func apply_chapter_difficulty(difficulty: Difficulty) -> void:
	var hp := difficulty.health_percent / 100.0
	needle_health = roundi(needle_health * hp)
	stabilizer_health = roundi(stabilizer_health * hp)
	anchor_health = roundi(anchor_health * hp)
	pulse_speed *= difficulty.shot_speed_percent / 100.0
	cycle_ticks = roundi(cycle_ticks * difficulty.pace_percent / 100.0)
	lock_ticks = roundi(lock_ticks * difficulty.pace_percent / 100.0)


func schedule(level: int) -> Array[Dictionary]:
	# Each row is an entry time, a gun lane and absolute lock times.
	# Clear the two supply lanes before the next group enters.
	var guns: Array
	var flights: Array
	match level:
		0:
			guns = [
				[230, 245, 420, 710], [1720, 90, 1940, 2180], [2680, 254, 2910, 3240],
				[3820, 105, 4020, 4340], [5260, 235, 5500, 5740], [5960, 92, 6160, 6410]]
			flights = [
				[90, 110], [720, 186], [1030, 70], [1830, 240], [2350, 178], [2850, 108],
				[3340, 180, 285], [4010, 240], [4490, 164], [5420, 98], [5970, 210, 286], [6290, 180]]
		2:
			guns = [
				[160, 245, 330, 515, 700, 920], [1540, 92, 1720, 1880, 2050, 2200],
				[2250, 260, 2420, 2580, 2760], [2780, 122, 2950, 3110, 3290, 3450],
				[3450, 264, 3610, 3750, 3920], [3930, 76, 4100, 4250, 4400, 4570],
				[5120, 244, 5290, 5450, 5620, 5780], [5790, 98, 5950, 6100, 6250, 6390]]
			flights = [
				[65, 110], [365, 78, 174], [620, 170, 284], [875, 88, 215], [1070, 152],
				[1610, 205, 284], [1820, 176], [2010, 92, 270], [2250, 180], [2480, 74, 182],
				[2700, 132, 235], [2890, 190, 294], [3130, 85, 235], [3350, 140],
				[3540, 72, 202], [3760, 158, 278], [3950, 80, 180], [4140, 146, 262],
				[4370, 82, 210], [4580, 130, 270], [5190, 96, 189], [5380, 150, 282],
				[5570, 80, 183], [5770, 184, 292], [5960, 70, 175], [6160, 134, 249], [6340, 184]]
		_:
			guns = [
				[200, 245, 390, 610, 850], [1650, 90, 1850, 2070, 2280],
				[2360, 255, 2550, 2760, 2970], [3100, 116, 3290, 3500, 3710],
				[3830, 256, 4020, 4250, 4480], [5220, 232, 5400, 5590, 5800],
				[5830, 88, 6020, 6200, 6420]]
			flights = [
				[80, 110], [460, 180], [750, 82, 230], [1030, 160], [1700, 218, 288],
				[2030, 112], [2340, 180, 266], [2710, 90], [3010, 176], [3300, 160, 278],
				[3610, 80, 198], [3930, 174], [4170, 86, 217], [4520, 135, 270],
				[5270, 104], [5500, 130, 260], [5760, 180], [5990, 158, 280], [6280, 96, 189]]
	var entries: Array[Dictionary] = []
	for row: Array in guns:
		entries.append({"tick": row[0], "kind": &"sentry", "move": &"hover", "x": row[1],
			"y": 136, "flashes": PackedInt32Array(row.slice(2)), "leave_tick": row.back() + 100})
	for row: Array in flights:
		for x: int in row.slice(1):
			entries.append({"tick": row[0], "kind": &"needle", "move": &"chapter",
				"x": x, "y": -16, "leave_tick": row[0] + 224})
	for tick in [1200, 4860]:
		entries.append({"tick": tick, "kind": &"skiff", "move": &"skiff_down",
			"x": 286 if tick == 1200 else 74, "y": -24})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tick < b.tick)
	return entries
