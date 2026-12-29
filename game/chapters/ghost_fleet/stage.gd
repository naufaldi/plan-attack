extends LaunchRail

const Rules = preload("rules.gd")
const Admiral = preload("boss.gd")

var needle_health := 9
var corsair_health := 16
var admiral_health := 84
var reveal_ticks := 54
var rush_speed := 255.0
var dart_speed := 320.0


func _init() -> void:
	chapter = 4
	title = "GHOST FLEET"
	boss = &"pale_admiral"
	boss_title = "PALE ADMIRAL"
	sector_names = PackedStringArray(["QUIET REACH", "ECHO LINE", "VEIL GATE", "FLAGSHIP BAY"])
	spawns = schedule(1)


func make_rules() -> ChapterRules:
	return Rules.new()


func make_boss() -> BossFight:
	return Admiral.new(self)


func apply_chapter_difficulty(difficulty: Difficulty) -> void:
	needle_health = roundi(needle_health * difficulty.health_percent / 100.0)
	corsair_health = roundi(corsair_health * difficulty.health_percent / 100.0)
	admiral_health = roundi(admiral_health * difficulty.health_percent / 100.0)
	reveal_ticks = roundi(reveal_ticks * difficulty.pace_percent / 100.0)
	rush_speed *= difficulty.shot_speed_percent / 100.0
	dart_speed *= difficulty.shot_speed_percent / 100.0


## Each signed column is a wake. Negative columns carry a gun. Leave the
## approaches to the two couriers open long enough to change lanes for a cell.
func schedule(level: int) -> Array[Dictionary]:
	var waves: Array[Dictionary] = [
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_down", "x": 42, "y": -24},
		{"tick": 4440, "kind": &"skiff", "move": &"skiff_down", "x": 318, "y": -24},
	]
	match level:
		0:
			_line(waves, 30, 340, [70, 272, -94])
			_line(waves, 1580, 310, [-260, 80, 180, -66, 290, -210, 120, -270])
			_line(waves, 3930, 300, [-92, 240])
			_line(waves, 4840, 275, [280, -76, 202, -292, 72, -160])
		1:
			_line(waves, 30, 260, [70, 272, -94, 238])
			_line(waves, 1540, 235, [-260, 80, -180, 66, -290, 210, -120, 270, -50, 220])
			_line(waves, 3900, 220, [-92, -240])
			_line(waves, 4750, 210, [280, -76, -202, 292, -72, -160, 66, -304])
		2:
			_line(waves, 30, 218, [70, 272, -94, 238, -164])
			_line(waves, 1500, 180, [-260, 80, -180, -66, 290, -210, -120, 270, -50, -220, 130, -298, -62])
			_line(waves, 3900, 165, [-92, 240, -154])
			_line(waves, 4700, 156, [-280, 76, -202, -292, 72, -160, -66, 304, -112, -248, -52])
	return waves


func _line(waves: Array[Dictionary], start_tick: int, gap: int, columns: Array) -> void:
	for i in columns.size():
		var tick := start_tick + i * gap
		waves.append({
			"tick": tick, "kind": &"corsair" if columns[i] < 0 else &"needle",
			"move": &"chapter", "x": absi(columns[i]), "y": 0, "leave_tick": tick + gap * 2 - 1,
		})
		# Scouts screen the flanks. At the gate a second escort closes
		# the middle just after the raider has committed to its dive.
		if tick >= 1500 and i % 2 == 0:
			var flank := 48 if absi(columns[i]) > 180 else 312
			waves.append({"tick": tick + 34, "kind": &"scout", "x": flank})
			if tick >= 3900:
				waves.append({"tick": tick + 18, "kind": &"scout", "x": 180})
