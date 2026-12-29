class_name RelayCrown
extends LaunchRail
## Chapter 3. Relay gates ride the ring and light on a beat, Echoes repeat the last
## gun, and Wardens cover them. Choirmaster waits at the end.

## A gate's arc from one wall to the other, or to a mast short of the middle.
const FULL := Vector2(0.0, 360.0)
const LEFT := Vector2(0.0, 196.0)
const RIGHT := Vector2(164.0, 360.0)


func _init() -> void:
	chapter = 2
	boss = &"choirmaster"
	title = "RELAY CROWN"
	boss_title = "CHOIRMASTER"
	sector_names = PackedStringArray(["LOWER RING", "CHORUS LINE", "SIGNAL GATE", "CROWN MAST"])
	spawns = schedule(1)


func make_boss() -> BossFight:
	return BossChoirmaster.new(self)


func schedule(level: int) -> Array[Dictionary]:
	match level:
		0:
			return _easy()
		2:
			return _hard()
		_:
			return _normal()


## The mast that stands inside the arena carries a half-gate. A full gate's masts are
## in the walls. A gate enters at y 0 and reaches the starting height 650 ticks later.
static func _gate(tick: int, span: Vector2, warnings: Array[int]) -> Dictionary:
	var mast := span.y if span == LEFT else span.x
	return {"tick": tick, "kind": &"gate", "move": &"gate", "x": mast, "y": 0.0, "span": span,
		"warnings": PackedInt32Array(warnings)}


static func _normal() -> Array[Dictionary]:
	return [
		# Lower Ring. One gate alone, dark when it reaches you. Then a sentry.
		_gate(0, FULL, [120, 300, 480]),
		{"tick": 210, "kind": &"scout", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 210, "kind": &"scout", "move": &"drop", "x": 270.0, "y": 0.0},
		{"tick": 480, "kind": &"sentry", "move": &"hover", "x": 240.0, "y": 150.0, "leave_tick": 880, "flashes": PackedInt32Array([640, 760])},
		# The next one is lit when it arrives, but only on the left.
		_gate(760, LEFT, [900, 1080, 1345]),
		{"tick": 960, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		# Chorus Line. The first skiff passes beyond the half-gate.
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		{"tick": 1500, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 250.0, "y": 0.0},
		# 0:30. A sentry, and an Echo that fires where the sentry aimed.
		{"tick": 1800, "kind": &"sentry", "move": &"hover", "x": 96.0, "y": 150.0, "leave_tick": 2420, "flashes": PackedInt32Array([1960, 2160, 2330])},
		{"tick": 1860, "kind": &"echo", "move": &"hover", "x": 268.0, "y": 136.0, "leave_tick": 2460, "flashes": PackedInt32Array([2015, 2215, 2385])},
		{"tick": 2040, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2250, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 180.0, "y": 0.0},
		# A full gate that is live when it reaches the bottom. Cross it early.
		_gate(2460, FULL, [2600, 2780, 3045]),
		{"tick": 2520, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 2990, "flashes": PackedInt32Array([2710, 2890])},
		{"tick": 2820, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 60.0, "y": -12.0, "vx": 20.0, "vy": 120.0},
		# 0:52. A Warden keeps a Rail Turret whole.
		{"tick": 3110, "kind": &"warden", "move": &"hover", "x": 210.0, "y": 104.0, "leave_tick": 3860},
		{"tick": 3120, "kind": &"turret", "move": &"rail_anchor", "x": 292.0, "y": -19.0, "warnings": PackedInt32Array([3230, 3390, 3550])},
		{"tick": 3300, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 3440, "kind": &"sentry", "move": &"hover", "x": 90.0, "y": 150.0, "leave_tick": 3860, "flashes": PackedInt32Array([3650, 3770])},
		{"tick": 3600, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 200.0, "y": 0.0},
		# Signal Gate. A gate, then a beam, then a gate.
		_gate(3800, FULL, [3900, 4110, 4350]),
		{"tick": 3900, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 300.0, "y": 130.0, "leave_tick": 4780, "warnings": PackedInt32Array([4010, 4250, 4490, 4700]), "rail_xs": PackedFloat32Array([240.0, 170.0, 110.0, 180.0])},
		{"tick": 4080, "kind": &"scout", "move": &"drop", "x": 100.0, "y": 0.0},
		_gate(4200, RIGHT, [4590, 4795]),
		{"tick": 4420, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		# 1:20. The second skiff comes down behind two staggered half-gates.
		_gate(4800, LEFT, [5000, 5210, 5420]),
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		_gate(5040, RIGHT, [5105, 5315, 5640]),
		{"tick": 5240, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 5420, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 5840, "flashes": PackedInt32Array([5530, 5585, 5750])},
		# 1:38. A siege tower, its Echo and a Warden.
		{"tick": 5880, "kind": &"turret", "variant": &"siege_tower", "move": &"rail_anchor", "x": 116.0, "y": -24.0, "warnings": PackedInt32Array([5960, 6150, 6340])},
		{"tick": 5900, "kind": &"echo", "move": &"hover", "x": 274.0, "y": 136.0, "leave_tick": 6580, "flashes": PackedInt32Array([6060, 6250, 6440])},
		{"tick": 5930, "kind": &"warden", "move": &"hover", "x": 196.0, "y": 104.0, "leave_tick": 6580},
		{"tick": 6060, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 270.0, "y": 0.0},
		{"tick": 6300, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 230.0, "y": 0.0},
	]


## Fewer guns. Every full gate is dark when it reaches the starting height.
static func _easy() -> Array[Dictionary]:
	return [
		_gate(0, FULL, [120, 330]),
		{"tick": 210, "kind": &"scout", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 480, "kind": &"sentry", "move": &"hover", "x": 240.0, "y": 150.0, "leave_tick": 880, "flashes": PackedInt32Array([660])},
		_gate(760, LEFT, [900, 1120, 1340]),
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		{"tick": 1500, "kind": &"scout", "move": &"drop", "x": 250.0, "y": 0.0},
		{"tick": 1800, "kind": &"sentry", "move": &"hover", "x": 96.0, "y": 150.0, "leave_tick": 2420, "flashes": PackedInt32Array([1970, 2220])},
		{"tick": 1860, "kind": &"echo", "move": &"hover", "x": 268.0, "y": 136.0, "leave_tick": 2460, "flashes": PackedInt32Array([2050, 2310])},
		{"tick": 2040, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		_gate(2460, FULL, [2620, 2860]),
		{"tick": 2520, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 2990, "flashes": PackedInt32Array([2760])},
		{"tick": 3110, "kind": &"warden", "move": &"hover", "x": 210.0, "y": 104.0, "leave_tick": 3860},
		{"tick": 3120, "kind": &"turret", "move": &"rail_anchor", "x": 292.0, "y": -19.0, "warnings": PackedInt32Array([3250, 3480])},
		{"tick": 3300, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 3600, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 200.0, "y": 0.0},
		_gate(3800, FULL, [3920, 4200]),
		{"tick": 3900, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 260.0, "y": 130.0, "leave_tick": 4780, "warnings": PackedInt32Array([4060, 4340, 4640]), "rail_xs": PackedFloat32Array([220.0, 170.0, 120.0])},
		{"tick": 4080, "kind": &"scout", "move": &"drop", "x": 100.0, "y": 0.0},
		_gate(4200, RIGHT, [4500, 4780]),
		_gate(4800, LEFT, [5020, 5300]),
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		_gate(5040, RIGHT, [5180, 5660]),
		{"tick": 5240, "kind": &"scout", "move": &"drop", "x": 80.0, "y": 0.0},
		{"tick": 5380, "kind": &"sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 5840, "flashes": PackedInt32Array([5550])},
		{"tick": 5880, "kind": &"turret", "variant": &"siege_tower", "move": &"rail_anchor", "x": 116.0, "y": -24.0, "warnings": PackedInt32Array([5970, 6230])},
		{"tick": 5900, "kind": &"echo", "move": &"hover", "x": 274.0, "y": 136.0, "leave_tick": 6580, "flashes": PackedInt32Array([6100, 6360])},
		{"tick": 5930, "kind": &"warden", "move": &"hover", "x": 196.0, "y": 104.0, "leave_tick": 6580},
		{"tick": 6150, "kind": &"scout", "move": &"drop", "x": 270.0, "y": 0.0},
	]


## Gates come on a faster beat, and an Echo answers almost every gun.
static func _hard() -> Array[Dictionary]:
	return [
		_gate(0, FULL, [110, 270, 430, 590]),
		{"tick": 210, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 210, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 270.0, "y": 0.0},
		{"tick": 370, "kind": &"sentry", "move": &"hover", "x": 240.0, "y": 150.0, "leave_tick": 880, "flashes": PackedInt32Array([530, 690, 780])},
		_gate(760, LEFT, [860, 1020, 1180, 1345]),
		{"tick": 940, "kind": &"scout", "move": &"cross_left", "x": 20.0, "y": 0.0},
		{"tick": 1060, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 1200, "kind": &"skiff", "move": &"skiff_cross", "x": -24.0, "y": 160.0},
		{"tick": 1400, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 1500, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 250.0, "y": 0.0},
		{"tick": 1800, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 96.0, "y": 150.0, "leave_tick": 2420, "flashes": PackedInt32Array([1925, 2050, 2175, 2300])},
		{"tick": 1850, "kind": &"echo", "move": &"hover", "x": 268.0, "y": 136.0, "leave_tick": 2460, "flashes": PackedInt32Array([1975, 2100, 2225, 2350])},
		{"tick": 2040, "kind": &"scout", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 2250, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 180.0, "y": 0.0},
		_gate(2460, FULL, [2570, 2740, 2895, 3050]),
		{"tick": 2520, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 3040, "flashes": PackedInt32Array([2675, 2840, 2995])},
		{"tick": 2820, "kind": &"asteroid", "variant": &"small", "move": &"drift", "x": 60.0, "y": -12.0, "vx": 20.0, "vy": 120.0},
		{"tick": 3110, "kind": &"warden", "move": &"hover", "x": 210.0, "y": 104.0, "leave_tick": 3860},
		{"tick": 3120, "kind": &"turret", "move": &"rail_anchor", "x": 292.0, "y": -19.0, "warnings": PackedInt32Array([3210, 3334, 3456])},
		{"tick": 3180, "kind": &"echo", "move": &"hover", "x": 90.0, "y": 136.0, "leave_tick": 3860, "flashes": PackedInt32Array([3282, 3406, 3528])},
		{"tick": 3300, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 180.0, "y": 0.0},
		{"tick": 3480, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 3600, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 200.0, "y": 0.0},
		_gate(3800, FULL, [3890, 4080, 4262, 4370]),
		{"tick": 3900, "kind": &"battery", "variant": &"carriage_battery", "move": &"hover", "x": 300.0, "y": 130.0, "leave_tick": 4780, "warnings": PackedInt32Array([3995, 4180, 4470, 4660]), "rail_xs": PackedFloat32Array([240.0, 170.0, 110.0, 180.0])},
		{"tick": 4040, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 100.0, "y": 0.0},
		_gate(4200, RIGHT, [4555, 4790]),
		{"tick": 4300, "kind": &"scout", "move": &"drop", "x": 240.0, "y": 0.0},
		{"tick": 4420, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		_gate(4800, LEFT, [4960, 5160, 5420]),
		{"tick": 4860, "kind": &"skiff", "variant": &"escort", "move": &"skiff_down", "x": 300.0, "y": -24.0},
		{"tick": 4950, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		_gate(5040, RIGHT, [5060, 5260, 5640]),
		{"tick": 5160, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 90.0, "y": 0.0},
		{"tick": 5240, "kind": &"sentry", "variant": &"twin_sentry", "move": &"hover", "x": 180.0, "y": 150.0, "leave_tick": 5840, "flashes": PackedInt32Array([5360, 5520, 5575, 5740, 5790])},
		{"tick": 5880, "kind": &"turret", "variant": &"siege_tower", "move": &"rail_anchor", "x": 116.0, "y": -24.0, "warnings": PackedInt32Array([5960, 6105, 6250, 6395])},
		{"tick": 5900, "kind": &"echo", "move": &"hover", "x": 274.0, "y": 136.0, "leave_tick": 6580, "flashes": PackedInt32Array([6045, 6190, 6335, 6480])},
		{"tick": 5930, "kind": &"warden", "move": &"hover", "x": 196.0, "y": 104.0, "leave_tick": 6580},
		{"tick": 6010, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 270.0, "y": 0.0},
		{"tick": 6170, "kind": &"scout", "move": &"cross_right", "x": 340.0, "y": 0.0},
		{"tick": 6300, "kind": &"scout", "variant": &"weaver", "move": &"drop", "x": 230.0, "y": 0.0},
	]
