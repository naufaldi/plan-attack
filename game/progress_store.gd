class_name ProgressStore
extends "res://record_store.gd"
## T32. Read on startup and again at dispatch, never from the simulation loop.

const PATH := "user://progress.json"


func _init(path: String = PATH) -> void:
	super(path, "BreakOrbitProgress" if path == PATH else "")


static func memory(available: bool = true) -> ProgressStore:
	var store := ProgressStore.new("")
	store._memory = true
	store._available = available
	return store


func load_progress() -> Dictionary:
	return _restore(Progress, "progress")


func save_progress(progress: Progress) -> Dictionary:
	var latest := load_progress()
	progress.merge(latest.progress)
	# Never replace a future save or one we couldn't read. Corrupt copies
	# can be repaired by a subsequent legitimate dispatch.
	if latest.status in ["newer", "unavailable"]:
		return {"ok": false, "status": latest.status}
	var text := JSON.stringify(progress.to_data())
	var previous := JSON.stringify(latest.progress.to_data()) if latest.progress.chapters_cleared else text
	var ok := _publish(text, previous)
	return {"ok": ok, "status": "saved" if ok else "unavailable"}
