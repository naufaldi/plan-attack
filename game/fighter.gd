class_name Fighter
extends Resource
## One craft's gun patterns and its line of text. Rules never branch on which
## fighter they hold: a shot is (x offset, damage, spark group). Mode 0 keeps
## the original tables and default arguments.

@export var id: StringName = &"latch"
@export var title: String = "LATCH"
@export var line: String = "ONE HEAVY SHOT. LINE IT UP."
## Mode 0 forward shots for ranks 1, 2 and 3. Each entry is (x offset from the
## fighter's center, damage, spark group). Shots in one volley with the same
## non-negative group join their hit sparks when they land on the same target.
@export var rank1: PackedVector3Array = PackedVector3Array([Vector3(0, 2, 0)])
@export var rank2: PackedVector3Array = PackedVector3Array([Vector3(0, 2, 0)])
@export var rank3: PackedVector3Array = PackedVector3Array([Vector3(-4, 2, 0), Vector3(4, 2, 1)])
## Mode 1 forward shots. `alt_rank*` is the first forward volley. `alt_rank*_b`
## is the next volley when the mode alternates sides. Empty `_b` repeats `_a`.
@export var alt_rank1: PackedVector3Array = PackedVector3Array([Vector3(0, 3, 0)])
@export var alt_rank2: PackedVector3Array = PackedVector3Array([Vector3(0, 3, 0)])
@export var alt_rank3: PackedVector3Array = PackedVector3Array([Vector3(-5, 3, 0), Vector3(5, 3, 1)])
@export var alt_rank1_b: PackedVector3Array = PackedVector3Array()
@export var alt_rank2_b: PackedVector3Array = PackedVector3Array()
@export var alt_rank3_b: PackedVector3Array = PackedVector3Array()
## Mode labels and ids. Shared by the fighter screen, sound cues and view art.
@export var mode_ids: PackedStringArray = PackedStringArray(["spear", "slug"])
@export var mode_titles: PackedStringArray = PackedStringArray(["SPEAR", "SLUG"])
## Forward fire interval in ticks for each mode, index 0 then 1.
@export var forward_intervals: PackedInt32Array = PackedInt32Array([12, 18])
## How far to either side the forward volley can aim on release, in arena units.
@export var aim_widths := PackedFloat32Array([0.0, 0.0])
## Art data for the placeholder shapes; the view draws from these values.
@export var shape: StringName = &"latch"
@export var hull_color: Color = Color("efe2c2")
@export var accent_color: Color = Color("e8873a")


func mode_count() -> int:
	return 2


func mode_title(gun_mode: int) -> String:
	var index: int = clampi(gun_mode, 0, 1)
	if index < mode_titles.size():
		return mode_titles[index]
	return ""


func mode_id(gun_mode: int) -> StringName:
	var index: int = clampi(gun_mode, 0, 1)
	if index < mode_ids.size():
		return StringName(mode_ids[index])
	return &""


func forward_interval(gun_mode: int = 0) -> int:
	var index: int = clampi(gun_mode, 0, 1)
	if index < forward_intervals.size() and forward_intervals[index] > 0:
		return forward_intervals[index]
	return 12


func aim_width(gun_mode: int) -> float:
	var index := clampi(gun_mode, 0, 1)
	return aim_widths[index] if index < aim_widths.size() else 0.0


func alternates_forward(gun_mode: int) -> bool:
	return clampi(gun_mode, 0, 1) == 1 and not alt_rank1_b.is_empty()


func forward_shots(gun_rank: int, gun_mode: int = 0, parity: int = 0) -> PackedVector3Array:
	if clampi(gun_mode, 0, 1) == 0:
		match gun_rank:
			1:
				return rank1
			2:
				return rank2
			_:
				return rank3
	var odd: bool = parity % 2 == 1 and alternates_forward(gun_mode)
	match gun_rank:
		1:
			return alt_rank1_b if odd and not alt_rank1_b.is_empty() else alt_rank1
		2:
			return alt_rank2_b if odd and not alt_rank2_b.is_empty() else alt_rank2
		_:
			return alt_rank3_b if odd and not alt_rank3_b.is_empty() else alt_rank3
