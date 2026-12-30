extends SceneTree
## site.ps1 uses the same source pixels as the game. Keep unused frames off the wire.
const FRAMES := {
	"hero_craft": Rect2i(448, 0, 224, 576),
	"hero_shots": Rect2i(0, 896, 96, 224),
	"rail": Rect2i(112, 0, 112, 544),
	"asteroids": Rect2i(0, 0, 1024, 128),
	"gantries": Rect2i(229, 845, 110, 120),
	"clamps": Rect2i(0, 0, 120, 192),
	"logbook": Rect2i(343, 0, 31, 40),
}


func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var art := ProjectSettings.globalize_path("res://art/")
	var sky := Image.load_from_file(art.path_join("horizons.png"))
	var frames := {
		"planet": sky.get_region(Rect2i(0, 440, 170, 500)),
		"ringed": sky.get_region(Rect2i(440, 340, 280, 250)),
		"launch": sky.get_region(Rect2i(0, 525, 360, 176)),
		"belt": sky.get_region(Rect2i(720, 284, 360, 176)),
		"crown": sky.get_region(Rect2i(1080, 340, 360, 220)),
		"furnace": sky.get_region(Rect2i(1080, 410, 360, 176)),
		"fleet": sky.get_region(Rect2i(720, 510, 360, 176)),
		"horizon": sky.get_region(Rect2i(0, 220, 360, 176)),
	}
	for name in FRAMES:
		var sheet := Image.load_from_file(art.path_join(name + ".png"))
		frames[name] = sheet.get_region(FRAMES[name])
	for name in frames:
		if frames[name].save_webp(out.path_join(name + ".webp"), false) != OK:
			printerr("Cannot save site art ", name)
			quit(1)
			return
	quit()
