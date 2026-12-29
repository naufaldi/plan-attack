class_name ScrapBelt
extends LaunchRail
## Chapter 2. Drifting wrecks stop every shot and beam, Winches drag them about, and
## Magpies carry loose cells away. Shear waits at the end.


func _init() -> void:
	chapter = 1
	boss = &"shear"
	title = "SCRAP BELT"
	boss_title = "SHEAR"
	sector_names = PackedStringArray(["OUTER DRIFT", "BREAKER LANES", "MAGNET YARD", "SORTING FLOOR"])
	spawns = schedule(1)


func make_boss() -> BossFight:
	return BossShear.new(self)


func schedule(level: int) -> Array[Dictionary]:
	match level:
		0:
			return _easy()
		2:
			return _hard()
		_:
			return _normal()


static func _normal() -> Array[Dictionary]:
	return [
		# Outer Drift. Two wrecks go by, then a sentry fires past them.
		{"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 84.0, "vy": 60.0},
		{"tick": 90, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 284.0, "vy": 60.0},
		{"tick": 240, "kind": &"sentry", "move": &"hover", "x": 188.0, "y": 150.0, "leave_tick": 660, "flashes": PackedInt32Array([420, 560])},
		{"tick": 480, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 700, "kind": &"wreck", "variant": &"girder", "move": &"wreck", "x": 250.0, "vy": 60.0},
		{"tick": 740, "kind": &"scout", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 790, "kind": &"scout", "move": &"drop", "x": 130.0, "y": 0.0},
		{"tick": 850, "kind": &"sentry", "move": &"hover", "x": 120.0, "y": 150.0, "leave_tick": 1190, "flashes": PackedInt32Array([1010, 1110])},
		# Breaker Lanes. The first skiff, and a Magpie that wants its cell.
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		{"tick": 1290, "kind": &"magpie", "move": &"magpie", "x": 296.0, "y": 104.0, "leave_tick": 1740},
		{"tick": 1500, "kind": &"scout", "move": &"drop", "x": 300.0, "y": 0.0},
		# 0:30. One Winch alone drags one slab.
		{"tick": 1700, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 104.0, "vy": 56.0},
		{"tick": 1800, "kind": &"winch", "move": &"hover", "x": 292.0, "y": 120.0, "leave_tick": 2200, "warnings": PackedInt32Array([1900, 2060])},
		{"tick": 1980, "kind": &"scout", "move": &"drop", "x": 64.0, "y": 0.0},
		# Scouts thread the lane between two slabs, and a twin-arc fires down it.
		{"tick": 2240, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 68.0, "vy": 60.0},
		{"tick": 2240, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 292.0, "vy": 60.0},
		{"tick": 2320, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2370, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2460, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 2850, "flashes": PackedInt32Array([2590, 2690, 2790])},
		{"tick": 2700, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 60.0, "y": -12.0, "vx": 24.0, "vy": 120.0},
		# 0:52. The battery's beam is cut by whatever drifts under it.
		{"tick": 2930, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 50.0},
		{"tick": 3120, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "leave_tick": 3870, "warnings": PackedInt32Array([3230, 3380, 3530, 3680])},
		{"tick": 3270, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 3400, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 292.0, "vy": 60.0},
		{"tick": 3480, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 60.0, "y": -12.0, "vx": 20.0, "vy": 120.0},
		{"tick": 3620, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		# Magnet Yard. A Winch and a twin-arc take turns: it moves your shade, then the other fires.
		{"tick": 3850, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 210.0, "vy": 54.0},
		{"tick": 3900, "kind": &"winch", "move": &"hover", "x": 58.0, "y": 112.0, "leave_tick": 4720, "warnings": PackedInt32Array([4000, 4270, 4540])},
		{"tick": 3960, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 262.0, "y": 150.0, "leave_tick": 4780, "flashes": PackedInt32Array([4155, 4215, 4425, 4695])},
		{"tick": 4120, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 190.0, "vy": 54.0},
		{"tick": 4240, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 330.0, "y": -12.0, "vx": -26.0, "vy": 125.0},
		{"tick": 4400, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 54.0},
		{"tick": 4590, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		# 1:20. The second skiff, with two Magpies waiting on it.
		{"tick": 4840, "kind": &"magpie", "move": &"magpie", "x": 70.0, "y": 96.0, "leave_tick": 5560},
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		{"tick": 4900, "kind": &"sentry", "move": &"hover", "x": 130.0, "y": 150.0, "leave_tick": 5380, "flashes": PackedInt32Array([5060, 5200, 5310])},
		{"tick": 5000, "kind": &"magpie", "move": &"magpie", "x": 200.0, "y": 90.0, "leave_tick": 5560},
		{"tick": 5080, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 206.0, "vy": 64.0},
		{"tick": 5420, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 5420, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 276.0, "vy": 64.0},
		{"tick": 5470, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 150.0, "y": 150.0, "leave_tick": 5820, "flashes": PackedInt32Array([5570, 5660, 5750])},
		# 1:38. The Winch pulls the shade out from under the battery.
		{"tick": 5720, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 118.0, "vy": 54.0},
		{"tick": 5880, "kind": &"winch", "move": &"hover", "x": 300.0, "y": 112.0, "leave_tick": 6570, "warnings": PackedInt32Array([5990, 6290])},
		{"tick": 5920, "kind": &"battery", "move": &"hover", "x": 118.0, "y": 130.0, "leave_tick": 6570, "warnings": PackedInt32Array([6145, 6440])},
		{"tick": 6040, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 236.0, "y": 0.0},
		{"tick": 6110, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 200.0, "vy": 60.0},
		{"tick": 6230, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 120.0, "y": 0.0},
		{"tick": 6360, "kind": &"scout", "move": &"drop", "x": 290.0, "y": 0.0},
	]


## Fewer guns, and a Winch never shares the sky with a battery.
static func _easy() -> Array[Dictionary]:
	return [
		{"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 84.0, "vy": 56.0},
		{"tick": 90, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 284.0, "vy": 56.0},
		{"tick": 240, "kind": &"sentry", "move": &"hover", "x": 188.0, "y": 150.0, "leave_tick": 660, "flashes": PackedInt32Array([440])},
		{"tick": 480, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 740, "kind": &"scout", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 850, "kind": &"sentry", "move": &"hover", "x": 120.0, "y": 150.0, "leave_tick": 1190, "flashes": PackedInt32Array([1040])},
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		{"tick": 1330, "kind": &"magpie", "move": &"magpie", "x": 296.0, "y": 104.0, "leave_tick": 1740},
		{"tick": 1700, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 104.0, "vy": 56.0},
		{"tick": 1800, "kind": &"winch", "move": &"hover", "x": 292.0, "y": 120.0, "leave_tick": 2200, "warnings": PackedInt32Array([1920])},
		{"tick": 1980, "kind": &"scout", "move": &"drop", "x": 64.0, "y": 0.0},
		{"tick": 2240, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 68.0, "vy": 60.0},
		{"tick": 2240, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 292.0, "vy": 60.0},
		{"tick": 2320, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2460, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 2850, "flashes": PackedInt32Array([2640, 2760])},
		{"tick": 2930, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 50.0},
		{"tick": 3120, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "leave_tick": 3870, "warnings": PackedInt32Array([3250, 3470, 3690])},
		{"tick": 3400, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 292.0, "vy": 60.0},
		{"tick": 3480, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 60.0, "y": -12.0, "vx": 20.0, "vy": 120.0},
		{"tick": 3850, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 210.0, "vy": 54.0},
		{"tick": 3900, "kind": &"winch", "move": &"hover", "x": 58.0, "y": 112.0, "leave_tick": 4720, "warnings": PackedInt32Array([4010, 4390])},
		{"tick": 3960, "kind": &"sentry", "move": &"hover", "x": 262.0, "y": 150.0, "leave_tick": 4780, "flashes": PackedInt32Array([4200, 4580])},
		{"tick": 4250, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 190.0, "vy": 54.0},
		{"tick": 4590, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		{"tick": 4900, "kind": &"sentry", "move": &"hover", "x": 130.0, "y": 150.0, "leave_tick": 5380, "flashes": PackedInt32Array([5090, 5250])},
		{"tick": 5000, "kind": &"magpie", "move": &"magpie", "x": 200.0, "y": 90.0, "leave_tick": 5560},
		{"tick": 5420, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 5420, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 276.0, "vy": 64.0},
		{"tick": 5470, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 150.0, "y": 150.0, "leave_tick": 5820, "flashes": PackedInt32Array([5600, 5720])},
		{"tick": 5720, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 118.0, "vy": 54.0},
		{"tick": 5920, "kind": &"battery", "move": &"hover", "x": 118.0, "y": 130.0, "leave_tick": 6570, "warnings": PackedInt32Array([6060, 6320])},
		{"tick": 6110, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 236.0, "y": 0.0},
		{"tick": 6360, "kind": &"scout", "move": &"drop", "x": 290.0, "y": 0.0},
	]


## The same yard at full speed: shade moves more often and guns fire in the gaps.
static func _hard() -> Array[Dictionary]:
	return [
		{"tick": 0, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 84.0, "vy": 64.0},
		{"tick": 90, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 284.0, "vy": 64.0},
		{"tick": 240, "kind": &"sentry", "move": &"hover", "x": 188.0, "y": 150.0, "leave_tick": 660, "flashes": PackedInt32Array([400, 490, 580])},
		{"tick": 480, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 560, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 700, "kind": &"wreck", "variant": &"girder", "move": &"wreck", "x": 250.0, "vy": 64.0},
		{"tick": 740, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 790, "kind": &"scout", "move": &"drop", "x": 130.0, "y": 0.0},
		{"tick": 850, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 120.0, "y": 150.0, "leave_tick": 1190, "flashes": PackedInt32Array([970, 1050, 1130])},
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		{"tick": 1260, "kind": &"magpie", "move": &"magpie", "x": 296.0, "y": 104.0, "leave_tick": 1740},
		{"tick": 1320, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 1500, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 270.0, "y": 0.0},
		{"tick": 1700, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 104.0, "vy": 56.0},
		{"tick": 1800, "kind": &"winch", "move": &"hover", "x": 292.0, "y": 120.0, "leave_tick": 2200, "warnings": PackedInt32Array([1880, 2030])},
		{"tick": 1940, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 2060, "kind": &"scout", "move": &"drop", "x": 60.0, "y": 0.0},
		{"tick": 2240, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 68.0, "vy": 64.0},
		{"tick": 2240, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 292.0, "vy": 64.0},
		{"tick": 2320, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2370, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2460, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 2850, "flashes": PackedInt32Array([2560, 2630, 2700, 2780])},
		{"tick": 2700, "kind": &"asteroid", "variant": &"large", "move": &"drift", "x": 84.0, "y": -22.0, "vx": 10.0, "vy": 80.0},
		{"tick": 2930, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 50.0},
		{"tick": 3120, "kind": &"battery", "move": &"hover", "x": 180.0, "y": 130.0, "leave_tick": 3870, "warnings": PackedInt32Array([3210, 3380, 3540, 3700])},
		{"tick": 3190, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 292.0, "y": 150.0, "leave_tick": 3870, "flashes": PackedInt32Array([3300, 3465, 3625, 3790])},
		{"tick": 3270, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 3400, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 220.0, "vy": 60.0},
		{"tick": 3480, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 60.0, "y": -12.0, "vx": 20.0, "vy": 120.0},
		{"tick": 3620, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 3850, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 210.0, "vy": 58.0},
		{"tick": 3900, "kind": &"winch", "move": &"hover", "x": 58.0, "y": 112.0, "leave_tick": 4760, "warnings": PackedInt32Array([3980, 4240, 4500])},
		{"tick": 3940, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 262.0, "y": 150.0, "leave_tick": 4780, "flashes": PackedInt32Array([4125, 4180, 4385, 4440, 4650, 4710])},
		{"tick": 4100, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 190.0, "vy": 58.0},
		{"tick": 4240, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 330.0, "y": -12.0, "vx": -26.0, "vy": 125.0},
		{"tick": 4360, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 180.0, "vy": 58.0},
		{"tick": 4560, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 120.0, "y": 0.0},
		{"tick": 4590, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 4840, "kind": &"magpie", "move": &"magpie", "x": 70.0, "y": 96.0, "leave_tick": 5400},
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		{"tick": 4900, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 130.0, "y": 150.0, "leave_tick": 5400, "flashes": PackedInt32Array([5000, 5080, 5160, 5240, 5320])},
		{"tick": 4960, "kind": &"magpie", "move": &"magpie", "x": 200.0, "y": 90.0, "leave_tick": 5400},
		{"tick": 5080, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 206.0, "vy": 64.0},
		{"tick": 5400, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 70.0, "y": 0.0},
		{"tick": 5420, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 276.0, "vy": 64.0},
		{"tick": 5450, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 150.0, "y": 150.0, "leave_tick": 5840, "flashes": PackedInt32Array([5545, 5615, 5685, 5760])},
		{"tick": 5560, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 5720, "kind": &"wreck", "variant": &"slab", "move": &"wreck", "x": 118.0, "vy": 54.0},
		{"tick": 5880, "kind": &"winch", "move": &"hover", "x": 300.0, "y": 112.0, "leave_tick": 6570, "warnings": PackedInt32Array([5970, 6210, 6420])},
		{"tick": 5920, "kind": &"battery", "move": &"hover", "x": 118.0, "y": 130.0, "leave_tick": 6580, "warnings": PackedInt32Array([6115, 6350])},
		{"tick": 6010, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 236.0, "y": 0.0},
		{"tick": 6080, "kind": &"wreck", "variant": &"hull", "move": &"wreck", "x": 200.0, "vy": 60.0},
		{"tick": 6200, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 120.0, "y": 0.0},
		{"tick": 6270, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 6470, "kind": &"scout", "move": &"drop", "x": 290.0, "y": 0.0},
	]
