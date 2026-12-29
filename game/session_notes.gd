class_name SessionNotes
extends RefCounted
## One opt-in session. Main supplies eligible attempt boundaries only.
## Keep scalar snapshots, never an Encounter, input history or arbitrary labels.

const MAX_ROWS := 20
const LIMIT := 2147483647
const EMPTY_TOTALS := {"lost": 0, "clear": 0, "quit": 0, "retry": 0, "replay": 0, "map": 0, "arcade": 0}
const ZONES := [
	["HIGH LEFT", "HIGH MID", "HIGH RIGHT"],
	["MID LEFT", "CENTER", "MID RIGHT"],
	["LOW LEFT", "LOW MID", "LOW RIGHT"],
]
## Keep this independent of presentation resources and their localized tips.
const SOURCES := [
	&"scout", &"weaver", &"bulwark", &"skiff", &"escort", &"sentry", &"twin_sentry",
	&"battery", &"carriage_battery", &"turret", &"siege_tower", &"heavy_shell", &"clamp", &"wall",
	&"large", &"small", &"slab", &"block", &"girder", &"hull", &"winch", &"magpie", &"sweep",
	&"hopper", &"gate", &"warden", &"echo", &"song", &"ring", &"solar_flare", &"cinder",
	&"needle", &"corsair", &"pale_admiral", &"auger", &"anchor_pulse",
]

var enabled := false
var rows: Array = []
var totals: Dictionary = EMPTY_TOTALS.duplicate()
var _attempt: Dictionary = {}
var _awaiting_choice := false


func start() -> void:
	enabled = true


func stop() -> void:
	enabled = false
	_attempt.clear()
	_awaiting_choice = false


func clear() -> void:
	stop()
	rows.clear()
	totals = EMPTY_TOTALS.duplicate()


func begin(mode: StringName, chapter: int, fighter_index: int, gun: int, level: int) -> void:
	if not enabled or not _attempt.is_empty():
		return
	_awaiting_choice = false
	if mode not in [&"campaign", &"daily", &"endless"]:
		return
	_attempt = {
		"mode": mode, "chapter": clampi(chapter, 0, 5) if mode == &"campaign" else 0,
		"fighter_index": clampi(fighter_index, 0, 2), "gun": clampi(gun, 0, 1),
		"level": clampi(level, 0, 2),
	}


func finish(outcome: StringName, e: Encounter, lap: int = 1, prior_ticks: int = 0) -> void:
	if not enabled or _attempt.is_empty() or e == null or outcome not in [&"lost", &"clear", &"quit"]:
		return
	var endless: bool = _attempt.mode == &"endless"
	if endless and outcome == &"clear":
		return
	var lost := outcome == &"lost"
	var row := _attempt
	_attempt = {}
	row.lap = clampi(lap, 1, LIMIT) if endless else 1
	if row.lap > 1:
		row.level = 2
	row.step = clampi(e.sector_index() + 1, 1, 4) if e.phase <= Encounter.Phase.CALM else 5
	row.ticks = clampi(e.ticks, 0, LIMIT)
	if row.lap > 1:
		row.ticks += clampi(prior_ticks, 0, LIMIT - row.ticks)
	row.rank = clampi(e.rank, 1, 3)
	row.zone = _zone(e.ship) if lost else "-"
	row.cause = e.last_damage_source if lost and e.last_damage_source in SOURCES else &""
	row.outcome = outcome
	row.followup = &""
	if rows.size() == MAX_ROWS:
		rows.pop_front()
	rows.append(row)
	_count(outcome)
	_awaiting_choice = outcome != &"quit"


func followup(action: StringName) -> void:
	if not enabled or not _awaiting_choice:
		return
	if action == &"next":
		action = &"map"
	if action not in [&"retry", &"replay", &"map", &"arcade"]:
		return
	rows.back().followup = action
	_count(action)
	_awaiting_choice = false


func _count(key: StringName) -> void:
	if totals[key] < LIMIT:
		totals[key] += 1


static func _zone(ship: Vector2) -> String:
	if not ship.is_finite():
		return "-"
	var cell := ship.clamp(Vector2.ZERO, Encounter.ARENA) / Encounter.ARENA * 3.0
	return ZONES[mini(int(cell.y), 2)][mini(int(cell.x), 2)]
