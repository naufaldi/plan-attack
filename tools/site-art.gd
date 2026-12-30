extends SceneTree
## site.ps1 uses the same source pixels as the game. Keep unused frames off the wire.
const FRAMES := {
	"hero_craft": Rect2i(448, 0, 224, 576),
	"hero_shots": Rect2i(0, 896, 96, 224),
	"rail": Rect2i(112, 0, 112, 544),
}


func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var art := ProjectSettings.globalize_path("res://art/")
	var sky := Image.load_from_file(art.path_join("horizons.png"))
	var frames := {
		"planet": sky.get_region(Rect2i(0, 440, 170, 500)),
		"ringed": sky.get_region(Rect2i(440, 340, 280, 250)),
	}
	for name in FRAMES:
		var sheet := Image.load_from_file(art.path_join(name + ".png"))
		frames[name] = sheet.get_region(FRAMES[name])
	for name in frames:
		if frames[name].save_webp(out.path_join(name + ".webp"), false) != OK:
			printerr("Cannot save site art ", name)
			quit(1)
			return
	# Export the rotation once. The static page only has to choose the UTC day.
	var rotation := []
	for day in RunSpec.DAILY_V1.size():
		var flight := RunSpec.daily(day)
		var ship := Main.FIGHTERS[flight.fighter_index]
		rotation.append({
			"index": flight.fighter_index, "fighter": ship.title,
			"gun": ship.mode_title(flight.gun), "pattern": flight.pattern_name(),
		})
	print("DAILY=" + JSON.stringify(rotation))
	quit()
