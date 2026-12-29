extends LaunchRail

const Rules = preload("rules.gd")
const Anchor = preload("boss.gd")

var auger_health := 5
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
	auger_health = roundi(auger_health * hp)
	stabilizer_health = roundi(stabilizer_health * hp)
	anchor_health = roundi(anchor_health * hp)
	pulse_speed *= difficulty.shot_speed_percent / 100.0
	cycle_ticks = roundi(cycle_ticks * difficulty.pace_percent / 100.0)
	lock_ticks = roundi(lock_ticks * difficulty.pace_percent / 100.0)


func schedule(level: int) -> Array[Dictionary]:
	# Stagger opposite banks so focusing one gun leaves the other time
	# to lock through a well. Finish each bank's locks before its partner's.
	# Flight rows are [tick, lane ...]. Leave the skiff approaches open.
	var guns: Array
	var flights: Array
	match level:
		0:
			guns = [
				[230, 245, 420, 600], [275, 100, 700, 905],
				[1720, 90, 1900, 2110], [1760, 254, 2230, 2480],
				[2680, 254, 2860, 3070], [3000, 104, 3210, 3490],
				[3900, 105, 4080, 4290], [3945, 250, 4390, 4540],
				[5260, 235, 5440, 5650], [5610, 92, 5770, 5990],
				[6060, 236, 6240, 6410]]
			flights = [
				[90, 110], [355, 80], [690, 260], [910, 80, 245], [1080, 142],
				[1640, 230], [1890, 160], [2200, 92], [2410, 175, 284],
				[2700, 105], [2930, 180], [3200, 205, 290], [3500, 86], [3750, 284],
				[4030, 245], [4330, 80], [4560, 170, 280],
				[5320, 98], [5630, 266], [5900, 96, 282], [6180, 154], [6350, 252]]
		2:
			guns = [
				[160, 245, 310, 415], [190, 82, 495, 645, 760, 930],
				[1540, 92, 1700, 1810], [1585, 260, 1890, 2040, 2160],
				[2220, 254, 2370, 2490], [2270, 104, 2560, 2700, 2820],
				[2870, 122, 3020, 3120, 3220], [2930, 264, 3300, 3430, 3590],
				[3660, 264, 3810, 3910], [3750, 76, 3990, 4130, 4260],
				[4180, 235, 4330, 4440, 4570],
				[5120, 244, 5270, 5370], [5210, 100, 5450, 5570, 5700],
				[5770, 98, 5920, 6030], [5860, 244, 6100, 6210, 6310, 6420]]
			flights = [
				[65, 110], [380, 78, 224], [570, 284], [655, 142], [875, 88, 215], [1070, 152],
				[1610, 205, 284], [1820, 176], [2010, 92, 270], [2190, 180], [2400, 74, 182],
				[2570, 230], [2700, 132, 235], [2890, 190, 294], [3130, 85, 235], [3350, 95, 245],
				[3540, 72, 202], [3760, 158, 278], [3975, 90, 254], [4140, 146, 262],
				[4370, 82, 210], [4580, 130, 270], [5140, 82], [5240, 186], [5380, 150, 282],
				[5570, 80, 183], [5770, 184, 292], [5960, 70, 175], [6160, 134, 249], [6360, 88, 232]]
		_:
			guns = [
				[200, 245, 350, 480], [235, 86, 550, 740, 940],
				[1650, 90, 1800, 1930], [1715, 255, 2010, 2210],
				[2360, 255, 2510, 2650], [2400, 100, 2730, 2920],
				[3100, 116, 3250, 3390], [3200, 264, 3470, 3660],
				[3900, 256, 4050, 4180], [3965, 92, 4260, 4400, 4540],
				[5220, 232, 5370, 5500], [5270, 88, 5580, 5740],
				[5880, 88, 6090, 6160], [5915, 262, 6240, 6420]]
			flights = [
				[80, 110], [410, 174], [605, 260], [760, 82, 230], [1010, 82, 184],
				[1660, 218, 288], [1910, 112], [2080, 176], [2200, 80, 252],
				[2490, 142], [2640, 92, 225], [2860, 276], [3020, 176],
				[3300, 160, 278], [3470, 90], [3620, 80, 198], [3780, 252],
				[3980, 174], [4170, 86, 217], [4390, 252], [4600, 135, 270],
				[5270, 104], [5500, 130, 260], [5700, 180], [5860, 254],
				[6040, 82, 188], [6220, 256], [6350, 96, 189]]
	var entries: Array[Dictionary] = []
	for row: Array in guns:
		entries.append({"tick": row[0], "kind": &"sentry", "move": &"hover", "x": row[1],
			"y": 136, "flashes": PackedInt32Array(row.slice(2)), "leave_tick": row.back() + 100})
	for row: Array in flights:
		for x: int in row.slice(1):
			entries.append({"tick": row[0], "kind": &"auger", "move": &"chapter",
				"x": x, "y": -16, "leave_tick": row[0] + 224})
	for tick in [1200, 4860]:
		entries.append({"tick": tick, "kind": &"skiff", "move": &"skiff_down",
			"x": 286 if tick == 1200 else 74, "y": -24})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.tick < b.tick)
	return entries
