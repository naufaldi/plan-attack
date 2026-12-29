extends LaunchRail

const Rules = preload("rules.gd")
const Heliostat = preload("boss.gd")

var charge_ticks := 100
var core_health := 86
var shade_width := 112.0


func _init() -> void:
	chapter = 3
	# Cross above the center of the flight area, then fan out.
	scout_descend_speed = 120.0
	boss = &"heliostat"
	title = "SOLAR FURNACE"
	boss_title = "HELIOSTAT"
	sector_names = PackedStringArray(["EMBER DOCK", "FLARE ARRAY", "SHADOW ARC", "SUN CHAMBER"])
	spawns = schedule(1)


func apply_chapter_difficulty(difficulty: Difficulty) -> void:
	charge_ticks = roundi(charge_ticks * difficulty.pace_percent / 100.0)
	core_health = roundi(core_health * difficulty.health_percent / 100.0)
	shade_width = [128.0, 112.0, 100.0][difficulty.level]


func make_rules() -> ChapterRules:
	return Rules.new()


func make_boss() -> BossFight:
	return Heliostat.new(self)


## Pair entries give the lead tick and column. Flankers peel out toward
## the rim before diving in. Crossings converge between discharges, away
## from the two courier approaches.
func schedule(level: int) -> Array[Dictionary]:
	var banks: Array
	var drops: Array
	var flanks: Array
	var crossings: Array
	match level:
		0:
			banks = [[210, 810], [1790, 2310, 2840, 3420], [4030, 4490], [5390, 5880, 6320]]
			drops = [[475, 68], [2040, 268], [3090, 92], [5630, 80]]
			flanks = [[30, 94], [1010, 100], [2550, 104], [4240, 258], [4660, 270], [6090, 96]]
			crossings = [1540, 3650, 5080]
		2:
			banks = [[150, 530, 884], [1680, 2000, 2310, 2620, 2930, 3240, 3560],
				[3990, 4250, 4510], [5320, 5580, 5840, 6100, 6360]]
			drops = [[330, 60], [710, 278], [1840, 264], [2440, 250], [3070, 292],
				[3790, 218], [4420, 282], [5480, 290], [6000, 270]]
			flanks = [[0, 104], [1020, 100], [2130, 90], [2770, 94], [3390, 96],
				[4150, 98], [4640, 260], [5740, 102], [6250, 94], [6430, 260]]
			crossings = [1480, 1848, 2468, 3190, 3580, 5070, 5310, 6050]
		_:
			banks = [[180, 630, 972], [1740, 2160, 2570, 2980, 3390], [4020, 4440],
				[5360, 5680, 6010, 6330]]
			drops = [[395, 78], [840, 254], [1900, 260], [2740, 264], [3690, 228],
				[4220, 70], [5540, 256]]
			flanks = [[0, 100], [1040, 100], [2350, 102], [3170, 258],
				[4570, 258], [5800, 92], [6390, 262]]
			crossings = [1510, 2040, 2930, 3450, 5070, 6140]
	var result: Array[Dictionary] = []
	for i in banks.size():
		result.append({"kind": &"sun_lamp", "move": &"hover", "x": 180, "y": 112,
			"tick": [0, 1540, 3900, 5210][i], "leave_tick": [1180, 3840, 4740, 6599][i],
			"warnings": PackedInt32Array(banks[i])})
	for pair in drops:
		_pair(result, pair, &"drop", 38)
	for pair in flanks:
		_pair(result, pair, &"flank", 62)
	for tick in crossings:
		result.append({"kind": &"cinder", "move": &"cross_left", "tick": tick})
		result.append({"kind": &"cinder", "move": &"cross_right", "tick": tick + 48})
	for courier in [[1200, 54], [4860, 306]]:
		result.append({"tick": courier[0], "kind": &"skiff", "move": &"skiff_down",
			"x": courier[1], "y": -24})
	return result


func _pair(result: Array[Dictionary], pair: Array, motion: StringName, delay: int) -> void:
	result.append({"kind": &"cinder", "move": motion, "tick": pair[0], "x": pair[1]})
	result.append({"kind": &"cinder", "move": motion, "tick": pair[0] + delay, "x": 360 - pair[1]})
