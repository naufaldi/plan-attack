extends RefCounted
## Illustrated pages for the optional map log. No run state is changed here.

const Art := preload("res://pixel_art.gd")
const Sprites := preload("res://campaign_art.gd")
const FONT: Font = preload("res://art/orbit_relay.ttf")
const PORTRAITS: Texture2D = preload("res://art/logbook.png")
const FIGHTERS: Texture2D = preload("res://art/fighters.png")
const VIPER: Texture2D = preload("res://art/viper.png")
const DRONES: Texture2D = preload("res://art/variants.png")
const IVORY := Color("ffeed0")
const TEXT := Color("cedde6")
const MINT := Color("64f8cc")
const AMBER := Color("ffc56d")
const LINE := Color("284657")
const COLORS := [MINT, AMBER, Color("d4aaff"), Color("ff9379")]
## What the map and the clear screen say about each chapter.
const STORY := [
	{
		"title": "LAUNCH RAIL", "order": "OPEN THE RAIL.", "need": "THE FLEET IS RUNNING OUT OF AIR.",
		"pilot": "MY SISTER NELL IS ON SABLE-4.",
		"clear": ["TWO BLINKS FROM SABLE-4.", "NELL IS SAFE. IRI BLINKS BACK."],
		"card": "SCRAP BELT", "pill": "NOW OPEN", "hook": "SOMEONE CUT THE SEAL BY HAND.",
	},
	{
		"title": "SCRAP BELT", "order": "CLEAR THE BELT.", "need": "SHEAR HOLDS THE SIGNED ORDER.",
		"pilot": "I FLY AHEAD. FIVE SHIPS FOLLOW.",
		"clear": ["THE ORDER NAMED FOUR SHIPS.", "IT LEFT SABLE-4 BEHIND.", "NELL CUT THE SEAL TO STOP IT."],
		"card": "RELAY CROWN", "pill": "NOW OPEN", "hook": "WITH NO SEAL, DIRECTIVE 4",
		"follow_up": "MARKED ALL FIVE AS ATTACKERS.",
	},
	{
		"title": "RELAY CROWN",
		"order": "ONE BLINK. SLIP THROUGH THE RING GAP.",
		"need": "TWO BLINKS. CORE OPENS. SHOTS STILL HIT.",
		"pilot": "SEND NELL'S NEW ORDER FOR ALL FIVE.",
		"clear": ["NELL'S ORDER REACHED THE GUARDS.", "THEY ESCORTED ALL FIVE SHIPS HOME."],
		"card": "SOLAR FURNACE", "pill": "NOW OPEN", "hook": "THE ESCORTS NEVER DOCKED.",
	},
]
const ROUTE := [
	"FIVE SHIPS NEED AIR. NELL BLINKS A CABIN LIGHT TWICE ON SABLE-4. IRI LIFTS OFF.",
	"THE AIR PUMPS FALL SILENT. SKIFFS DIVERT THEIR POWER TO THE RAIL GUNS.",
	"THE EVAC ORDER LOST ITS SEAL. DIRECTIVE 4 NOW MARKS ALL FIVE SHIPS HOSTILE.",
	"DEADBOLT HAS NO CREW TO REASON WITH. AT 2:00 ITS GUNS GO LIVE.",
	"THE SORTER SHEAR FOUND A SIGNED COPY. SOMEONE CUT THE SEAL BY HAND.",
]
const SCRAP_ROUTE := [
	"DEAD SHIPS DRIFT HERE. A WRECK STOPS THEIR SHOTS, AND YOURS. FLY IN ITS SHADE.",
	"THE BELT EATS EVERYTHING. MAGPIES CARRY OFF ANY CELL YOU DO NOT CATCH.",
	"WINCHES DRAG THE WRECKS ABOUT. THE SHADE YOU TRUST MAY BE GONE BY THE NEXT SHOT.",
	"SHEAR SORTS SCRAP FROM SHIPS. IT KEPT THE SIGNED ORDER AND WILL NOT GIVE IT UP.",
	"THE ORDER SENT FOUR SHIPS AND LEFT SABLE-4. NELL CUT THE SEAL TO STOP IT.",
]
const CROWN_ROUTE := [
	"THE CROWN SENDS DIRECTIVE 4 TO EVERY GUN. ITS GATES LIGHT, HOLD, THEN GO DARK.",
	"ECHOES REPEAT WHAT THE LAST GUN DID. SILENCE THE GUN AND THE ECHO HAS NOTHING TO SAY.",
	"NELL DID NOT KNOW: AN ORDER WITH NO SEAL READS AS AN ATTACK. SHE WANTS TO PUT IT RIGHT.",
	"ONE BLINK. FIND THE GAP IN THE RING. TWO BLINKS. AIM AT THE CORE AND DODGE THE LAST RING.",
	"ALL FIVE TRANSPORTS ARE HOME. THE ESCORTS' LAST SIGNAL CAME FROM THE FURNACE.",
]
const ROUTES := [ROUTE, SCRAP_ROUTE, CROWN_ROUTE]
const CREW := [
	["IRI VALE", "IRI AND HER SISTER NELL FIXED THE BERTH LIGHTS. TWO BLINKS WERE THEIR CODE FOR SAFE."],
	["MK-IV GUN CORE", "ONE CORE STILL WORKS. IRI BOLTS IT INTO YOUR SHIP. THE OTHER TWO RIDE DARK UNDER SABLE-4."],
	["LATCH", "FIVE HULL, SLOW TO DODGE. SPEAR FIRES STRAIGHT. SLUG LEANS TOWARD A TARGET AND PUNCHES ON INTO THE NEXT."],
	["RAIL SWEEPER", "FOUR HULL. BUILT TO CLEAR DEBRIS OFF THE TRACKS. TWIN FIRES BOTH BARRELS TOGETHER. RAPID ALTERNATES THEM."],
	["VIPER", "THREE HULL, FASTEST OF ALL. IT RACED MEDICINE BETWEEN SHIPS. BURST FIRES FOUR AND RESTS. SPREAD FANS THREE."],
]

const FIRST_THREAT := &"foe_scout"
const THREAT_COLS := 5
const SHIPS: Texture2D = preload("res://art/enemies.png")
const TOWERS: Texture2D = preload("res://art/towers.png")
const ORE: Texture2D = preload("res://art/asteroids.png")
const MARKS: Texture2D = preload("res://art/boss_marks.png")
const CLAMPS: Texture2D = preload("res://art/clamps.png")
const DRIVE: Texture2D = preload("res://art/drive.png")
const PANEL := Color("071427")
const ALERT := Color("ff9477")
const PAPER := Color("102639")
const GRID := Color("0c2032")

## The same key routes a tap, selects the portrait and looks up the profile.
## HP names refer to the stage resource used by the active map.
const THREATS := {
	&"foe_scout": {
		"name": "SCOUT", "source": "RAM", "role": "SPOTTER",
		"hp": &"scout_health", "sheet": SHIPS, "frame": Vector2i(0, 0),
		"story": "THIS DRONE ONCE COUNTED SHIPS AT BERTH NINE.",
		"attack": "DIVES OR CROSSES THE RAIL IN A STRAIGHT LINE.",
		"counter": "FIRE AHEAD OF IT. ONE SLUG TAKES IT OUT.",
	},
	&"foe_weaver": {
		"name": "WEAVER", "source": "RAM", "role": "DECOY",
		"hp": &"scout_health", "sheet": DRONES, "frame": Vector2i(1, 0),
		"story": "A LOOSE STABILIZER KEEPS ITS OLD SURVEY LENS SWINGING.",
		"attack": "SWINGS FROM SIDE TO SIDE AS IT DIVES.",
		"counter": "HOLD THE MIDDLE OF ITS ARC. LET IT CROSS YOUR FIRE.",
	},
	&"foe_bulwark": {
		"name": "BULWARK", "source": "RAM", "role": "SHIELD",
		"hp": &"bulwark_health", "sheet": DRONES, "frame": Vector2i(0, 1),
		"story": "THE YARD CREW PLATED A TUG TO SHIELD THE CONVOY.",
		"attack": "DRIFTS DOWN SLOWLY AND SHIELDS THE GUN BEHIND IT.",
		"counter": "BREAK IT, OR SHOOT PAST ITS EDGE AT THE GUN BEHIND.",
	},
	&"foe_skiff": {
		"name": "SUPPLY SKIFF", "source": "RAM", "role": "COURIER",
		"hp": &"skiff_health", "sheet": SHIPS, "frame": Vector2i(0, 3),
		"story": "IT CARRIES POWER STOLEN FROM THE CONVOY AIR PUMPS.",
		"attack": "CROSSES FROM THE LEFT WITH A GUN CELL ON BOARD.",
		"counter": "LEAD THE SKIFF. CATCH THE CELL WHEN IT LIGHTS UP.",
	},
	&"foe_escort": {
		"name": "ESCORT SKIFF", "source": "RAM", "role": "COURIER",
		"hp": &"skiff_health", "sheet": DRONES, "frame": Vector2i(0, 4),
		"story": "THE GATE SCANS ITS CARGO TWICE BEFORE LETTING IT PASS.",
		"attack": "STOPS FOR A SCAN, THEN DIVES WITH THE SECOND CELL.",
		"counter": "LINE UP EARLY. BREAK IT WHILE IT HANGS STILL.",
	},
	&"foe_sentry": {
		"name": "SENTRY", "source": "SHOT", "role": "PICKET",
		"hp": &"sentry_health", "sheet": SHIPS, "frame": Vector2i(0, 1),
		"story": "ITS RANGEFINDER ONCE GUIDED FREIGHTERS INTO PORT.",
		"attack": "ONE BARREL GLOWS AND LOCKS A SHOT ON YOUR POSITION.",
		"counter": "MOVE AFTER THE FLASH. THE SHOT CANNOT TURN.",
	},
	&"foe_twin": {
		"name": "TWIN ARC", "source": "SHOT", "role": "PICKET",
		"hp": &"twin_sentry_health", "sheet": DRONES, "frame": Vector2i(0, 2),
		"story": "TWO SALVAGE LASERS SHARE A SINGLE RANGEFINDER.",
		"attack": "FIRST PAIR CLOSES ON YOU. THE NEXT PAIR OPENS WIDE.",
		"counter": "TAKE ONE SHORT STEP AFTER EACH FLASH.",
	},
	&"foe_battery": {
		"name": "BATTERY", "source": "BEAM", "role": "BEAM GUN",
		"hp": &"battery_health", "sheet": SHIPS, "frame": Vector2i(0, 2),
		"story": "DEADBOLT FEEDS THIS GUN FROM THE RAIL CAPACITORS.",
		"attack": "ITS BARREL CHARGES, THEN FIRES STRAIGHT DOWN.",
		"counter": "LEAVE THE BARREL LINE. RETURN AFTER THE BEAM FADES.",
	},
	&"foe_carriage": {
		"name": "CARRIAGE", "source": "BEAM", "role": "RAIL GUN",
		"hp": &"battery_health", "sheet": DRONES, "frame": Vector2i(0, 3),
		"story": "THE GUN RIDES A MOTOR ONCE USED TO MOVE CARGO.",
		"attack": "SLIDES SIDEWAYS AND STOPS BEFORE EACH BEAM.",
		"counter": "WATCH WHERE IT STOPS. DODGE TO THE OPEN SIDE.",
	},
	&"foe_turret": {
		"name": "RAIL TURRET", "source": "SHOT", "role": "MOUNT",
		"hp": &"rail_turret_health", "sheet": TOWERS, "frame": Vector2i(16, 0),
		"story": "A THREE-BORE MINING RIG IS BOLTED TO THE TRACK.",
		"attack": "LOCKS ON, THEN FIRES THREE BARRELS IN A SWEEP.",
		"counter": "LEAVE THE CENTER LINE. WAIT FOR THE LAST BARREL.",
	},
	&"foe_siege": {
		"name": "SIEGE TOWER", "source": "SHELL", "role": "HEAVY MOUNT",
		"hp": &"siege_health", "sheet": TOWERS, "frame": Vector2i(10, 1),
		"story": "ITS BORE USED TO PUNCH HOLES IN THE SCRAP BELT.",
		"attack": "FIRES A HEAVY SHELL. CONTACT STILL COSTS ONE HULL.",
		"counter": "DODGE WHEN THE BORE GLOWS. THE SHELL FLIES STRAIGHT.",
	},
	&"foe_small": {
		"name": "SMALL ASTEROID", "source": "RAM", "role": "DEBRIS",
		"hp": &"small_asteroid_health", "sheet": ORE, "frame": Vector2i(12, 0),
		"story": "A CHIP OF IRON ORE KNOCKED LOOSE BY THE RAIL GUNS.",
		"attack": "DRIFTS DIAGONALLY. CONTACT COSTS A HULL POINT.",
		"counter": "CLEAR IT WITH ONE SLUG OR PASS BEHIND IT.",
	},
	&"foe_large": {
		"name": "LARGE ASTEROID", "source": "RAM", "role": "DEBRIS",
		"hp": &"large_asteroid_health", "sheet": ORE, "frame": Vector2i(3, 1),
		"story": "HOT SEAMS RUN THROUGH THIS CHUNK OF THE SCRAP BELT.",
		"attack": "CRACKS UNDER FIRE. BREAKS INTO TWO SMALLER ROCKS.",
		"counter": "SHOOT EARLY. WATCH BOTH FRAGMENTS DRIFT APART.",
	},
	&"foe_clamp": {
		"name": "DEADBOLT CLAMP", "source": "BEAM", "role": "BOSS 1",
		"hp": &"clamp_health", "sheet": MARKS, "frame": Vector2i(0, 0),
		"story": "TWO JAWS HOLD THE FIVE SHIPS ON THE LAUNCH RAIL.",
		"attack": "THE JAWS TAKE TURNS FIRING STRAIGHT DOWN.",
		"counter": "FOCUS ON ONE JAW. MOVE WHEN ITS BARREL GLOWS.",
	},
	&"foe_drive": {
		"name": "DEADBOLT DRIVE", "source": "SHOT", "role": "BOSS 1",
		"hp": &"drive_health", "sheet": MARKS, "frame": Vector2i(1, 0),
		"story": "IRI NEEDS ONE GAP IN THE BLOCKADE TO GET NELL OUT.",
		"attack": "THE SHUTTERS LIGHT UP BEFORE EACH WALL OF SHOTS.",
		"counter": "SLIP THROUGH THE GAP. FIRE AT THE OPEN CORE.",
	},
}


const SCRAP_NEW := {
	&"foe_wreck": {
		"name": "WRECK", "source": "RAM", "role": "COVER", "solid": true, "sprite": &"hull",
		"story": "HULLS NOBODY CAME BACK FOR. NO GUN CAN BREAK ONE.",
		"attack": "DRIFTS DOWN. STOPS EVERY SHOT AND EVERY BEAM.",
		"counter": "HOLD IN ITS SHADE. LEAVE BEFORE IT REACHES YOU.",
	},
	&"foe_winch": {
		"name": "WINCH", "source": "RAM", "role": "WRECKER", "hp": &"winch_health", "sprite": &"winch",
		"story": "IT CLEARED THE LANES ONCE. NOW IT CLEARS YOUR COVER.",
		"attack": "ITS SPOOL GLOWS, THEN IT DRAGS THE NEAREST WRECK.",
		"counter": "BREAK IT WHILE THE SPOOL GLOWS. THE WRECK STAYS PUT.",
	},
	&"foe_magpie": {
		"name": "MAGPIE", "source": "RAM", "role": "THIEF", "hp": &"magpie_health", "sprite": &"magpie_0",
		"story": "IT NESTS IN ENGINE BELLS AND LIKES THINGS THAT GLOW.",
		"attack": "GRABS A LOOSE GUN CELL AND CLIMBS AWAY WITH IT.",
		"counter": "SHOOT IT BEFORE IT LEAVES. IT DROPS THE CELL.",
	},
	&"foe_cutter": {
		"name": "SHEAR CUTTER", "source": "BEAM", "role": "BOSS 2", "hp": &"shear_arm_health", "sprite": &"cutter_1",
		"story": "TWO HEADS THAT SPLIT FREIGHTERS FROM BOW TO STERN.",
		"attack": "SWEEPS A BEAM ACROSS THE WHOLE LANE.",
		"counter": "GET UNDER THE SLAB AND STAY THERE UNTIL IT PASSES.",
	},
	&"foe_hopper": {
		"name": "SHEAR HOPPER", "source": "SHOT", "role": "BOSS 2", "hp": &"shear_core_health", "sprite": &"hopper_shut",
		"story": "THE SIGNED ORDER IS IN HERE, FILED UNDER SCRAP.",
		"attack": "DROPS SCRAP BLOCKS AND FIRES AIMED PAIRS.",
		"counter": "SHOOT A BLOCK BACK UP. IT JAMS THE JAWS WIDE OPEN.",
	},
}
const CROWN_NEW := {
	&"foe_echo": {
		"name": "ECHO", "source": "SHOT", "role": "REPEATER", "hp": &"echo_health", "sprite": &"echo_0",
		"story": "BUILT TO PASS A DISTRESS CALL FROM SHIP TO SHIP.",
		"attack": "REPEATS THE LAST GUN, AT THE SPOT THAT GUN AIMED FOR.",
		"counter": "DO NOT GO BACK THERE. BREAK THE GUN TO SILENCE IT.",
	},
	&"foe_warden": {
		"name": "WARDEN", "source": "RAM", "role": "SHIELD", "hp": &"warden_health", "sprite": &"warden",
		"story": "A LIFEBOAT GUARD WITH NO LIFEBOATS LEFT TO GUARD.",
		"attack": "ITS LINE SHIELDS ONE GUN FROM ALL YOUR FIRE.",
		"counter": "FOLLOW THE LINE BACK. BREAK THE WARDEN FIRST.",
	},
	&"foe_gate": {
		"name": "RELAY GATE", "source": "ARC", "role": "BARRIER", "solid": true, "sprite": &"mast_1",
		"story": "THE RING PASSES ITS ORDERS FROM MAST TO MAST.",
		"attack": "LAMPS FLICKER, THE ARC HOLDS, THEN IT GOES DARK.",
		"counter": "FLY UP THROUGH IT WHILE IT IS DARK.",
	},
	&"foe_transmitter": {
		"name": "TRANSMITTER", "source": "SHOT", "role": "BOSS 3", "hp": &"transmitter_health", "sprite": &"transmitter_1",
		"story": "THREE VOICES, ONE ORDER: STOP ALL FIVE SHIPS.",
		"attack": "ONE SINGS AT A TIME. IT FIRES A FAN OF THREE.",
		"counter": "ONLY THE LIT ONE CAN BE HURT. FOLLOW IT ROUND.",
	},
	&"foe_crown": {
		"name": "CHOIRMASTER", "source": "SHOT", "role": "BOSS 3", "hp": &"choir_core_health", "sprite": &"choir_open",
		"story": "IT LEARNED THE CONVOY CODE. IT NEVER ASKED WHAT FOR.",
		"attack": "ONE BLINK IS A RING OF SHOTS WITH A SINGLE GAP.",
		"counter": "TWO BLINKS OPEN THE CORE. DODGE THE LAST RING.",
	},
}
## Lines that differ once a familiar drone turns up somewhere else.
const SCRAP_NOTES := {
	&"foe_scout": {"story": "IT COUNTS WRECKS NOW. THE NUMBER ONLY GOES UP.", "attack": "DIVES DOWN THE LANES BETWEEN WRECKS."},
	&"foe_weaver": {"story": "THE BELT KNOCKED ITS SURVEY LENS LOOSE AGAIN."},
	&"foe_skiff": {"story": "IT HAULS GUN CELLS TO SHEAR. MAGPIES TRAIL IT."},
	&"foe_escort": {"story": "THE SECOND CELL RIDES HERE, WITH TWO THIEVES WAITING."},
	&"foe_sentry": {"story": "IT GUARDS A LANE THAT NO SHIP HAS USED IN YEARS.", "counter": "MOVE AFTER THE FLASH, OR LET A WRECK TAKE THE SHOT."},
	&"foe_twin": {"story": "SALVAGE LASERS, BACK WHERE THEY WERE BUILT TO WORK."},
	&"foe_battery": {"story": "SHEAR USES IT TO CUT WHAT THE WINCHES BRING.", "counter": "PUT A WRECK BETWEEN YOU AND THE BEAM."},
	&"foe_small": {"story": "SLAG FROM THE SORTING FLOOR, STILL WARM."},
	&"foe_large": {"story": "ORE THE BELT PULLED IN AND SHEAR HAS YET TO SORT."},
}
const CROWN_NOTES := {
	&"foe_scout": {"story": "IT REPORTS TO THE CROWN TWICE A SECOND."},
	&"foe_weaver": {"story": "ITS SWING KEEPS IT IN VIEW OF TWO MASTS AT ONCE."},
	&"foe_skiff": {"story": "A COURIER WITH SPARE POWER FOR THE RING."},
	&"foe_escort": {"story": "THE LAST CELL ON THE ROUTE COMES DOWN BEHIND TWO GATES."},
	&"foe_sentry": {"story": "WHERE ONE STANDS, AN ECHO IS LISTENING.", "counter": "MOVE AFTER THE FLASH. THEN KEEP AWAY FROM THAT SPOT."},
	&"foe_twin": {"story": "IT WAITS FOR A GATE TO CROWD YOU, THEN FIRES."},
	&"foe_turret": {"story": "ONCE IT HELD THE RING TOGETHER. NOW IT HOLDS THE DOOR."},
	&"foe_carriage": {"story": "IT RIDES THE RING BETWEEN ONE GATE AND THE NEXT."},
	&"foe_siege": {"story": "THE CROWN KEEPS ONE LOADED FOR ANYTHING WITH NO SEAL."},
}
const SCRAP_ROSTER: Array[StringName] = [
	&"foe_scout", &"foe_weaver", &"foe_skiff", &"foe_escort", &"foe_sentry", &"foe_twin", &"foe_battery",
	&"foe_small", &"foe_large", &"foe_wreck", &"foe_winch", &"foe_magpie", &"foe_cutter", &"foe_hopper",
]
const CROWN_ROSTER: Array[StringName] = [
	&"foe_scout", &"foe_weaver", &"foe_skiff", &"foe_escort", &"foe_sentry", &"foe_twin", &"foe_small",
	&"foe_turret", &"foe_carriage", &"foe_siege", &"foe_echo", &"foe_warden", &"foe_gate",
	&"foe_transmitter", &"foe_crown",
]

static var _rosters: Array[Dictionary] = []


const LOSS_TIPS := {
	&"scout": ["SCOUT", "SLIDE BESIDE ITS FLIGHT PATH."],
	&"weaver": ["WEAVER", "WAIT FOR THE TURN, THEN SLIP PAST."],
	&"bulwark": ["BULWARK", "GIVE ITS WIDE HULL SOME ROOM."],
	&"skiff": ["SKIFF", "FIRE FROM BELOW. LEAVE ROOM TO TURN."],
	&"escort": ["ESCORT", "MOVE ASIDE BEFORE IT DIVES."],
	&"sentry": ["SENTRY", "SLIDE SIDEWAYS WHEN THE BARREL FLASHES."],
	&"twin_sentry": ["TWIN ARC", "WHEN BOTH BARRELS GLOW, SLIP PAST THE PAIR."],
	&"battery": ["BATTERY", "MOVE OUT FROM UNDER THE GLOWING BARREL."],
	&"carriage_battery": ["CARRIAGE", "WHEN THE GUN STOPS SLIDING, MOVE TO ONE SIDE."],
	&"turret": ["RAIL TURRET", "STAY WIDE FOR ALL THREE SHOTS."],
	&"siege_tower": ["SIEGE TOWER", "KEEP SOME SPACE BELOW THE TOWER."],
	&"heavy_shell": ["HEAVY SHELL", "MOVE SIDEWAYS AS THE BARREL FLASHES."],
	&"clamp": ["DEADBOLT CLAMP", "DODGE THE GLOWING JAW. RETURN AFTER THE BEAM."],
	&"wall": ["DEADBOLT DRIVE", "DROP BACK TO FIND THE GAP BETWEEN SHOTS."],
	&"large": ["LARGE ASTEROID", "LEAVE ROOM FOR THE SPLIT."],
	&"small": ["ROCK FRAGMENT", "SLIDE AWAY FROM THE DRIFTING ROCK."],
	&"slab": ["WRECK SLAB", "TAKE THE OPEN SIDE OF THE SLAB."],
	&"block": ["WRECK BLOCK", "SHOOT THE BLOCK BACK UP."],
	&"girder": ["GIRDER", "MOVE CLEAR OF THE LONG EDGE."],
	&"hull": ["HULL WRECK", "FLY AROUND THE WRECK."],
	&"winch": ["WINCH", "KEEP CLEAR OF THE HANGING LOAD."],
	&"magpie": ["MAGPIE", "SLIP BESIDE IT AS IT DIVES."],
	&"sweep": ["SHEAR BEAM", "TAKE COVER BEHIND THE SLAB."],
	&"hopper": ["HOPPER", "STEER THROUGH A GAP IN THE SHOTS."],
	&"gate": ["ARC GATE", "WAIT FOR THE ARC TO GO DARK."],
	&"warden": ["WARDEN", "MOVE ASIDE AND FIRE AT THE WARDEN."],
	&"echo": ["ECHO", "STAY CLEAR OF THE SPOT THE LAST GUN AIMED AT."],
	&"song": ["TRANSMITTER", "SLIDE AS THE TRANSMITTER FIRES."],
	&"ring": ["CHOIR RING", "AIM FOR THE GAP IN THE RING."],
}


## Match the cause to the same picture the player can find in the Field Log.
## Several attacks have a different name from the gun that fired them.
const ATTACKERS := {
	&"twin_sentry": &"foe_twin", &"carriage_battery": &"foe_carriage",
	&"heavy_shell": &"foe_siege", &"siege_tower": &"foe_siege", &"wall": &"foe_drive",
	&"slab": &"foe_wreck", &"block": &"foe_wreck", &"girder": &"foe_wreck", &"hull": &"foe_wreck",
	&"sweep": &"foe_cutter", &"song": &"foe_transmitter", &"ring": &"foe_crown",
	&"solar_flare": &"foe_sun_lamp", &"pale_admiral": &"foe_admiral", &"anchor_pulse": &"foe_anchor",
}


static func loss_tip(chapter: int, source: StringName) -> Array:
	var view := ChapterCatalog.presentation(chapter)
	if view != null and view.tips.has(source):
		return view.tips[source]
	return LOSS_TIPS.get(source, ["IMPACT", "TRY A SHORT SIDEWAYS SWIPE."])


static func loss_threat(chapter: int, source: StringName, during_boss: bool) -> StringName:
	var action: StringName = ATTACKERS.get(source, StringName("foe_" + String(source)))
	if source == &"solar_flare" and during_boss:
		action = &"foe_heliostat"
	return action if roster(chapter).has(action) else &""


static func draw_loss_portrait(canvas: Control, chapter: int, source: StringName, during_boss: bool, box: Rect2) -> bool:
	var action := loss_threat(chapter, source, during_boss)
	if action == &"":
		return false
	# The log groups all wreckage together. Show the piece that actually hit.
	if action == &"foe_wreck":
		Sprites.draw_clipped(canvas, source, box.get_center().round(), box)
	else:
		_portrait(canvas, chapter, action, box, false)
	return true


## Keep a two-part dodge together at the pause, or split it near the middle.
static func loss_lines(text: String, width: float) -> PackedStringArray:
	if Art.text_width(FONT, text, 13) <= width:
		return PackedStringArray([text])
	var best := INF
	var lines := PackedStringArray()
	for i in text.length():
		if text[i] != " ":
			continue
		var left := text.left(i)
		var right := text.substr(i + 1)
		var a := Art.text_width(FONT, left, 13)
		var b := Art.text_width(FONT, right, 13)
		if maxf(a, b) > width:
			continue
		var cost := absf(a - b)
		if left.ends_with(".") or left.ends_with(","):
			return PackedStringArray([left, right])
		if cost < best:
			best = cost
			lines = PackedStringArray([left, right])
	return lines if not lines.is_empty() else _wrap(text, 13, width)


static func story(chapter: int) -> Dictionary:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		return view.story
	return STORY[chapter]


static func routes(chapter: int) -> Array:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		return view.routes
	return ROUTES[chapter]


## Only the threats a chapter really sends, in the order they matter.
static func roster(chapter: int) -> Dictionary:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		return view.roster
	if _rosters.is_empty():
		_rosters = [THREATS, _collect(SCRAP_ROSTER, SCRAP_NEW, SCRAP_NOTES), _collect(CROWN_ROSTER, CROWN_NEW, CROWN_NOTES)]
	return _rosters[chapter]


static func _collect(order: Array[StringName], fresh: Dictionary, notes: Dictionary) -> Dictionary:
	var out := {}
	for action in order:
		var entry: Dictionary = (fresh[action] if fresh.has(action) else THREATS[action]).duplicate()
		entry.merge(notes.get(action, {}), true)
		out[action] = entry
	return out


static func draw_page(canvas: Control, bounds: Rect2, stage: LaunchRail,
		tab: int, selected: int, cleared: bool) -> void:
	# Draw at the original pixel size. Leave room for the extra recorder after rescue.
	var count := CREW.size() if tab == 1 else (5 if cleared else 4)
	var step := floorf(bounds.size.y / count)
	for i in count:
		var row := Rect2(bounds.position + Vector2(0, i * step), Vector2(bounds.size.x, step))
		var focus := tab == 0 and i == selected
		var ink: Color = COLORS[i] if tab == 0 and i < 4 else AMBER
		if focus:
			Art.fill_cut(canvas, row.grow(-1.0), 6, Color("103047"))
			canvas.draw_rect(Rect2(row.position.x, row.position.y + 7, 3, row.size.y - 14), ink)
		elif i > 0 and (tab != 0 or i != selected + 1):
			canvas.draw_rect(Rect2(row.position, Vector2(row.size.x, 1)), LINE)
		var image_x := 41.0 if tab != 1 or i < 2 else 53.0
		var image_center := Vector2(row.position.x + image_x, roundf(row.get_center().y))
		var text_x := row.position.x + image_x * 2
		var label := ""
		var body := ""
		var stamp := ""
		match tab:
			0:
				if stage.chapter == 0:
					Art.frame(canvas, PORTRAITS, Vector2i(64, 64), i if i < 4 else 5, 0, Vector2(32, 32), image_center)
				else:
					_draw_vista(canvas, stage.chapter, i, image_center)
				label = stage.sector_names[i] if i < 4 else story(stage.chapter).card
				body = routes(stage.chapter)[i]
				stamp = stage.sector_labels[i] if i < 4 else ("OPEN" if stage.chapter + 1 < ChapterCatalog.count() else "HOME")
			1:
				label = CREW[i][0]
				body = CREW[i][1]
				if i < 2:
					Art.frame(canvas, PORTRAITS, Vector2i(64, 64), 4 if i == 0 else 6, 0,
						Vector2(32, 32), image_center)
					if i == 0:
						stamp = "PILOT"
						ink = MINT
				else:
					Art.frame_clipped(canvas, VIPER if i == 4 else FIGHTERS, Vector2i(112, 96), 2, 5 if i == 3 else 1,
						Vector2(56, 44), image_center, row)
		var copy := Rect2(text_x, row.position.y + 4, row.end.x - text_x - 6, step - 8)
		_draw_entry(canvas, copy, label, body, stamp, ink)


## A window onto one sector: its own sky with what waits there.
static func _draw_vista(canvas: Control, chapter: int, row: int, at: Vector2) -> void:
	var window := Rect2(at - Vector2(32, 32), Vector2(64, 64))
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		view.portrait(canvas, view.route_icons[row], window, true)
		return
	var name := "scrap" if chapter == 1 else "crown"
	Art.fill_cut(canvas, window.grow(1), 5, LINE)
	var focus: Vector2 = [[Vector2(66, -46), Vector2(0, 0), Vector2(0, -10), Vector2(-20, 10), Vector2(0, 40)],
		[Vector2(-70, 84), Vector2(0, -90), Vector2(0, 0), Vector2(0, -164), Vector2(0, 0)]][chapter - 1][row]
	Sprites.draw_clipped(canvas, StringName("%s_sky_%d" % [name, mini(row, 3)]), at - focus, window)
	var props: Array = [
		[[&"slab", Vector2(6, 14)], [&"magpie_1", Vector2(0, 4)], [&"winch", Vector2(0, 0)], [&"cutter_1", Vector2(0, -2)], [&"recorder", Vector2(0, 0)]],
		[[&"mast_1", Vector2(-20, 6)], [&"echo_1", Vector2(0, 2)], [&"mast_0", Vector2(20, 6)], [&"choir_shut", Vector2(0, 6)], [&"freighter", Vector2(0, 6)]],
	][chapter - 1][row]
	Sprites.draw_clipped(canvas, props[0], at + props[1], window)
	if chapter == 2 and row == 0:
		canvas.draw_rect(Rect2(at + Vector2(-12, 4), Vector2(44, 4)), ALERT)
		canvas.draw_rect(Rect2(at + Vector2(-12, 5), Vector2(44, 2)), IVORY)


static func _draw_entry(canvas: Control, box: Rect2, title: String, body: String, stamp: String, ink: Color) -> void:
	var stamp_w := Art.text_width(FONT, stamp, 11) + 6.0 if not stamp.is_empty() else 0.0
	var size := Art.fit_size(FONT, title, 14, box.size.x - stamp_w)
	var text_size := 13
	var lines := PackedStringArray()
	while text_size >= 9:
		lines = _wrap(body, text_size, box.size.x)
		if 20 + lines.size() * (text_size + 2) <= box.size.y or text_size == 9:
			break
		text_size -= 1
	var total := 20 + lines.size() * (text_size + 2)
	var y := roundf(box.get_center().y - total / 2.0)
	Art.text_in(canvas, FONT, title, Rect2(box.position.x, y, box.size.x - stamp_w, 16), size, ink, false)
	if stamp_w > 0:
		Art.text_in(canvas, FONT, stamp, Rect2(box.end.x - stamp_w, y, stamp_w, 16), 11, IVORY)
	y += 20.0
	for line in lines:
		Art.text_in(canvas, FONT, line, Rect2(box.position.x, y, box.size.x, text_size + 2), text_size, TEXT, false)
		y += text_size + 2


static func _wrap(text: String, size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var current := ""
	for word in text.split(" "):
		var next := word if current.is_empty() else current + " " + word
		if not current.is_empty() and Art.text_width(FONT, next, size) > width:
			lines.append(current)
			current = word
		else:
			current = next
	lines.append(current)
	return lines


## Keep the targets edge-to-edge, with the outlines inset. At larger font
## densities a fourth row uses the extra space on tall handsets.
static func threat_rects(bounds: Rect2, min_touch: float, chapter := 0) -> Dictionary:
	var threats := roster(chapter)
	var cols := clampi(int(bounds.size.x / maxf(min_touch, 1)), 1, THREAT_COLS)
	var rows := ceili(float(threats.size()) / cols)
	var pitch := floorf(bounds.size.x / cols)
	var height := maxf(ceilf(min_touch), minf(66.0, floorf(bounds.size.y * 0.405 / rows)))
	height = maxf(height, 59.0)
	var origin := bounds.position + Vector2(floorf((bounds.size.x - cols * pitch) * 0.5), 0)
	var rects := {}
	var i := 0
	for action: StringName in threats:
		var offset := Vector2((i % cols) * pitch, floori(float(i) / cols) * height)
		rects[action] = Rect2(origin + offset, Vector2(pitch, height))
		i += 1
	return rects


static func threat_stats(stage: LaunchRail, action: StringName) -> Vector2i:
	var view := ChapterCatalog.presentation(stage.chapter)
	if view != null:
		return view.threat_stats(stage, action)
	var damage := stage.heavy_shell_damage if action == &"foe_siege" else LaunchRail.STANDARD_DAMAGE
	var entry: Dictionary = roster(stage.chapter)[action]
	# A wreck and a gate have no health to quote. Zero means nothing breaks it.
	return Vector2i(0 if entry.get("solid", false) else int(stage.get(entry.hp)), damage)


## A turret that turns its sweep around needs a different answer.
static func threat_counter(stage: LaunchRail, action: StringName) -> String:
	var view := ChapterCatalog.presentation(stage.chapter)
	if view != null:
		return view.threat_counter(stage, action)
	if action == &"foe_turret" and stage.rail_turret_alternates:
		return "SEE WHICH SIDE FIRES FIRST. THE NEXT SWEEP TURNS BACK."
	return roster(stage.chapter)[action].counter


static func _portrait(canvas: Control, chapter: int, action: StringName, box: Rect2, detailed: bool) -> void:
	var view := ChapterCatalog.presentation(chapter)
	if view != null:
		view.portrait(canvas, action, box, detailed)
		return
	var pos := box.get_center().round()
	var data: Dictionary = roster(chapter)[action]
	if data.has("sprite"):
		Sprites.draw_clipped(canvas, data.sprite, pos, box)
	elif detailed and action == &"foe_clamp":
		Art.frame_clipped(canvas, CLAMPS, Vector2i(120, 96), 3, 0, Vector2(60, 48), pos, box)
	elif detailed and action == &"foe_drive":
		Art.frame_clipped(canvas, DRIVE, Vector2i(96, 96), 1, 0, Vector2(48, 48), pos, box)
	else:
		var frame: Vector2i = data.frame
		Art.frame_clipped(canvas, data.sheet, Vector2i(64, 64), frame.x, frame.y,
			Vector2(32, 32), pos, box)


## `ring` is the slot the selection mark is passing over, and `fresh` runs to 1 as
## a newly picked profile comes up. `drift` moves the profile only, never a slot.
static func draw_threats(canvas: Control, page: Rect2, stage: LaunchRail, selected: StringName,
		slots: Dictionary, ring: Rect2, fresh: float, drift: Vector2) -> void:
	var bottom := page.position.y
	var ordinal := 0
	var number := 0
	for action: StringName in roster(stage.chapter):
		ordinal += 1
		var slot: Rect2 = slots[action]
		bottom = maxf(bottom, slot.end.y)
		var tile := slot.grow(-1)
		var lit := action == selected
		if lit:
			number = ordinal
		Art.fill_cut(canvas, tile, 4, Color("174237") if lit else GRID)
		_portrait(canvas, stage.chapter, action, tile.grow(-1), false)
		if not lit:
			Art.stroke_cut(canvas, tile.grow(-1), 4, LINE, 1)
	var mark := ring.grow(-1)
	Art.stroke_cut(canvas, mark.grow(-1), 4, MINT, 2)
	canvas.draw_rect(Rect2(mark.get_center().x - 7.0, mark.end.y - 4, 14, 3), MINT)
	var panel := Rect2(page.position + Vector2(2, bottom + 9 - page.position.y) + drift, Vector2(page.size.x - 4, page.end.y - bottom - 9))
	_draw_profile(canvas, panel, stage, selected, number)
	if fresh < 1.0:
		canvas.draw_rect(panel, Color(PANEL, 0.8 * (1.0 - fresh)))


static func _draw_profile(canvas: Control, box: Rect2, stage: LaunchRail, action: StringName,
		number: int) -> void:
	var entry: Dictionary = roster(stage.chapter)[action]
	var stats := threat_stats(stage, action)
	var damage_color := ALERT if stats.y >= 2 else AMBER
	var top := box.position.y
	var x := box.position.x
	var width := box.size.x
	var header := clampf(floorf(box.size.y * 0.36), 76, 104)
	var portrait := Rect2(x, top, header, header)
	Art.fill_cut(canvas, portrait, 7, PAPER)
	# Crosshairs on the specimen plate stay outside the live playfield.
	for i in range(1, 4):
		var d := floorf(header * i * 0.25)
		canvas.draw_rect(Rect2(x + d, top + 4, 1, header - 8), Color("1a3646"))
		canvas.draw_rect(Rect2(x + 4, top + d, header - 8, 1), Color("1a3646"))
	_portrait(canvas, stage.chapter, action, portrait, true)
	var right := x + header + 10
	var space := box.end.x - right
	var label := "%02d/%02d  %s" % [number, roster(stage.chapter).size(), entry.role]
	Art.text_in(canvas, FONT, label, Rect2(right, top + 2, space, 16), 11, MINT, false)
	Art.text_in(canvas, FONT, entry.name, Rect2(right, top + 17, space, header - 49),
		Art.fit_size(FONT, entry.name, 19, space), IVORY, false)
	var hp_width := floorf(space * 0.42)
	var hp_box := Rect2(right, top + header - 28, hp_width, 26)
	var dmg_box := Rect2(right + hp_width + 5, hp_box.position.y, space - hp_width - 5, 26)
	Art.fill_cut(canvas, hp_box, 4, Color("123c3b"))
	Art.fill_cut(canvas, dmg_box, 4, Color("46252a") if stats.y >= 2 else Color("322b27"))
	Art.text_in(canvas, FONT, "%d HP" % stats.x if stats.x > 0 else "SOLID", hp_box, 12, MINT)
	var hit := "%d DMG/%s" % [stats.y, entry.source]
	Art.text_in(canvas, FONT, hit, dmg_box, Art.fit_size(FONT, hit, 12, dmg_box.size.x - 6), damage_color)
	var rows_top := top + header + 4.0
	var story_h := floorf((box.end.y - rows_top) * 0.27)
	var tactic_h := floorf((box.end.y - rows_top - story_h) * 0.5)
	_draw_copy(canvas, Rect2(x + 1, rows_top, width - 2, story_h), entry.story, TEXT)
	var y := rows_top + story_h
	for cue in ["PATTERN", "COUNTER"]:
		var is_attack: bool = cue == "PATTERN"
		canvas.draw_rect(Rect2(x, y, width, 1), LINE)
		Art.text_in(canvas, FONT, cue, Rect2(x, y, 76, tactic_h), 11, damage_color if is_attack else MINT, false)
		_draw_copy(canvas, Rect2(x + 77, y, width - 78, tactic_h),
			entry.attack if is_attack else threat_counter(stage, action), IVORY)
		y += tactic_h


static func _draw_copy(canvas: Control, box: Rect2, copy: String, ink: Color) -> void:
	var size := 13
	var lines := _wrap(copy, size, box.size.x)
	while size > 10 and lines.size() * (size + 2) > box.size.y - 2:
		size -= 1
		lines = _wrap(copy, size, box.size.x)
	var y := roundf(box.get_center().y - lines.size() * (size + 2) / 2.0)
	for line in lines:
		Art.text_in(canvas, FONT, line, Rect2(box.position.x, y, box.size.x, size + 2), size, ink, false)
		y += size + 2
