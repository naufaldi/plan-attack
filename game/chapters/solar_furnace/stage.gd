extends LaunchRail

const Rules = preload("rules.gd")
const Heliostat = preload("boss.gd")

var charge_ticks := 100
var core_health := 86
var shade_width := 112.0


func _init() -> void:
	chapter = 3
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


## One overhead lamp per bank. Give each courier a quiet stretch to drop its
## cell before the next sweep. Cinders descend from the rim between pulses.
func schedule(level: int) -> Array[Dictionary]:
	var banks: Array
	var pairs: Array
	match level:
		0:
			banks = [[210, 810], [1790, 2310, 2840, 3420], [4030, 4490], [5390, 5880, 6320]]
			pairs = [[475, 68], [2040, 268], [3090, 92], [4250, 258], [5630, 80]]
		2:
			banks = [[150, 530, 884], [1680, 2000, 2310, 2620, 2930, 3240, 3560],
				[3990, 4250, 4510], [5320, 5580, 5840, 6100, 6360]]
			pairs = [[330, 60], [710, 278], [1500, 144], [1840, 264], [2130, 78],
				[2440, 250], [2770, 66], [3070, 292], [3390, 76], [3790, 218],
				[4150, 58], [4420, 282], [5080, 128], [5480, 290], [5740, 72],
				[6000, 270], [6250, 94]]
		_:
			banks = [[180, 630, 972], [1740, 2160, 2570, 2980, 3390], [4020, 4440],
				[5360, 5680, 6010, 6330]]
			pairs = [[395, 78], [840, 254], [1900, 260], [2350, 76], [2740, 264],
				[3170, 68], [3690, 228], [4220, 70], [5080, 120], [5540, 256], [6150, 78]]
	var result: Array[Dictionary] = []
	for i in banks.size():
		result.append({"kind": &"sun_lamp", "move": &"hover", "x": 180, "y": 112,
			"tick": [0, 1540, 3900, 5210][i], "leave_tick": [1180, 3840, 4740, 6599][i],
			"warnings": PackedInt32Array(banks[i])})
	for pair in pairs:
		for j in 2:
			result.append({"kind": &"cinder", "move": &"drop", "tick": pair[0] + 38 * j,
				"x": pair[1] if j == 0 else 360 - pair[1]})
	for courier in [[1200, 54], [4860, 306]]:
		result.append({"tick": courier[0], "kind": &"skiff", "move": &"skiff_down",
			"x": courier[1], "y": -24})
	return result
