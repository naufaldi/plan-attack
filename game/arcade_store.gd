class_name ArcadeStore
extends "res://record_store.gd"
## T38. Reuse T32's bounded file reads and verified temporary replacement.
## The campaign schema, paths and Web interface stay independent.

const PATH := "user://arcade.json"


func _init(path: String = PATH) -> void:
	super(path, "BreakOrbitArcade" if path == PATH else "")


static func memory(available: bool = true) -> ArcadeStore:
	var store := ArcadeStore.new("")
	store._memory = true
	store._available = available
	return store


func load_records() -> Dictionary:
	return _restore(ArcadeRecords, "records", true)


func save_records(records: ArcadeRecords, equipping: bool = false) -> Dictionary:
	var latest := load_records()
	var blocked: bool = latest.status in ["newer", "unavailable"]
	records.merge(latest.records, not equipping and not blocked)
	if blocked:
		return {"records": records, "ok": false, "status": latest.status}
	var data := records.to_data()
	if ArcadeRecords.from_data(data) == null:
		return {"records": records, "ok": false, "status": "invalid"}
	var text := JSON.stringify(data)
	var backup := text if latest.status in ["fresh", "corrupt"] else JSON.stringify(latest.records.to_data())
	var ok := _publish(text, backup)
	return {"records": records, "ok": ok, "status": "saved" if ok else "unavailable"}
