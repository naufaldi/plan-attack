class_name Fighter
extends Resource
## One craft: its hull, top speed, gun patterns and hangar text. Rules never
## branch on which fighter they hold: a shot is (x offset, damage, spark group).
## Mode 0 keeps the original tables and default arguments.

@export var id: StringName = &"latch"
@export var title: String = "LATCH"
## Hangar text (R37): role, what it is good and bad at, and one tip per gun.
@export var role: String = "HEAVY"
@export var strength: String = "SURVIVES THE MOST HITS"
@export var weakness: String = "SLOW TO DODGE"
@export var mode_tips: PackedStringArray = PackedStringArray(["ONE HEAVY SHOT. LINE IT UP.", "HITS ONE TARGET, THEN THE NEXT."])
## Hull points at launch and top speed as a share of LaunchRail.top_speed (R53).
@export var max_hull := 5
@export var speed_percent := 85
## How wide each gun reaches, out of five. A rating for the hangar bar only (R54).
@export var coverage: PackedInt32Array = PackedInt32Array([1, 2])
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
## Degrees from straight up for each mode 1 shot, positive to the right. An
## empty table fires them all straight ahead.
@export var alt_angles1 := PackedFloat32Array()
@export var alt_angles2 := PackedFloat32Array()
@export var alt_angles3 := PackedFloat32Array()
## Mode labels and ids. Shared by the fighter screen, sound cues and view art.
@export var mode_ids: PackedStringArray = PackedStringArray(["spear", "slug"])
@export var mode_titles: PackedStringArray = PackedStringArray(["SPEAR", "SLUG"])
## Forward fire interval in ticks for each mode, index 0 then 1.
@export var forward_intervals: PackedInt32Array = PackedInt32Array([12, 18])
## Rounds in one trigger pull and the ticks between them. The forward interval
## runs from the first round of a pull to the first round of the next.
@export var burst_rounds: PackedInt32Array = PackedInt32Array([1, 1])
@export var burst_gap_ticks: PackedInt32Array = PackedInt32Array([0, 0])
## Light targets a round can carry on through before it stops.
@export var pierce: PackedInt32Array = PackedInt32Array([0, 0])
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


## Which round of a trigger pull leaves the gun `age` ticks into the run, or -1.
## The clock is the only state, so no round is ever left pending.
func burst_round(gun_mode: int, age: int) -> int:
	if age < 0:
		return -1
	var index := clampi(gun_mode, 0, 1)
	var beat := age % forward_interval(index)
	var gap := maxi(burst_gap_ticks[index], 1)
	if beat % gap != 0 or beat / gap >= maxi(burst_rounds[index], 1):
		return -1
	return beat / gap


func pierce_count(gun_mode: int) -> int:
	return maxi(pierce[clampi(gun_mode, 0, 1)], 0)


## Bar steps out of five. 85, 100 and 120 percent read as 3, 4 and 5.
func speed_rating() -> int:
	return clampi(roundi(speed_percent / 25.0), 1, 5)


func coverage_rating(gun_mode: int) -> int:
	return clampi(coverage[clampi(gun_mode, 0, 1)], 1, 5)


## Damage one trigger pull puts straight ahead at rank 1. Angled shots don't count.
func firepower(gun_mode: int) -> int:
	var angles := forward_angles(1, gun_mode)
	var total := 0
	var shots := forward_shots(1, gun_mode)
	for i in shots.size():
		if angles.is_empty() or is_zero_approx(angles[i]):
			total += int(roundf(shots[i].y))
	return total * maxi(burst_rounds[clampi(gun_mode, 0, 1)], 1)


## The gun's real numbers for the hangar, such as "2 DAMAGE  5 A SECOND".
func fire_line(gun_mode: int) -> String:
	var index := clampi(gun_mode, 0, 1)
	var parts := PackedStringArray()
	for shot in forward_shots(1, index):
		parts.append(str(int(roundf(shot.y))))
	var damage := "+".join(parts)
	if burst_rounds[index] > 1:
		damage = "%dx%s" % [burst_rounds[index], damage]
	var pace := "%.1f" % (60.0 / forward_interval(index))
	return "%s DAMAGE, %s TIMES A SECOND" % [damage, pace.trim_suffix(".0")]


func mode_tip(gun_mode: int) -> String:
	return mode_tips[clampi(gun_mode, 0, 1)]


func forward_angles(gun_rank: int, gun_mode: int = 0) -> PackedFloat32Array:
	if clampi(gun_mode, 0, 1) == 0:
		return PackedFloat32Array()
	match gun_rank:
		1:
			return alt_angles1
		2:
			return alt_angles2
		_:
			return alt_angles3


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
