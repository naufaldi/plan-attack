class_name ChapterCatalog
extends RefCounted
## Append in save ID order. Original chapter art and copy live in the shared views.
const STAGES: Array[GDScript] = [
	preload("res://launch_rail.gd"),
	preload("res://scrap_belt.gd"),
	preload("res://relay_crown.gd"),
	preload("res://chapters/solar_furnace/stage.gd"),
	preload("res://chapters/ghost_fleet/stage.gd"),
	preload("res://chapters/event_horizon/stage.gd"),
]
const VIEWS: Dictionary[int, GDScript] = {
	3: preload("res://chapters/solar_furnace/view.gd"),
	4: preload("res://chapters/ghost_fleet/view.gd"),
	5: preload("res://chapters/event_horizon/view.gd"),
}
static var _presentations: Dictionary[int, ChapterView] = {}


static func count() -> int:
	return STAGES.size()


static func stage(index: int) -> LaunchRail:
	if index < 0 or index >= count():
		return null
	return STAGES[index].new()


static func presentation(index: int) -> ChapterView:
	if not VIEWS.has(index):
		return null
	if not _presentations.has(index):
		_presentations[index] = VIEWS[index].new()
	return _presentations[index]
