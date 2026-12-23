class_name Fighter
extends Resource
## One craft's gun pattern and its line of text. Rules never branch on which
## fighter they hold: a shot is (x offset, damage, spark group).

@export var id: StringName = &"latch"
@export var title: String = "LATCH"
@export var line: String = "ONE HEAVY SHOT. LINE IT UP."
## Forward shots for ranks 1, 2 and 3. Each entry is (x offset from the
## fighter's center, damage, spark group). Shots in one volley with the same
## non-negative group join their hit sparks when they land on the same target.
@export var rank1: PackedVector3Array = PackedVector3Array([Vector3(0, 2, 0)])
@export var rank2: PackedVector3Array = PackedVector3Array([Vector3(0, 2, 0)])
@export var rank3: PackedVector3Array = PackedVector3Array([Vector3(-4, 2, 0), Vector3(4, 2, 1)])
## Art data for the placeholder shapes; the view draws from these values.
@export var shape: StringName = &"latch"
@export var hull_color: Color = Color("efe2c2")
@export var accent_color: Color = Color("e8873a")


func forward_shots(gun_rank: int) -> PackedVector3Array:
	match gun_rank:
		1:
			return rank1
		2:
			return rank2
		_:
			return rank3
