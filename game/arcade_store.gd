class_name ArcadeStore
extends RefCounted
## T38. Reuse T32's bounded file reads and verified temporary replacement.
## The campaign schema, paths and Web interface stay independent.

const PATH := "user://arcade.json"
const MAX_BYTES := ProgressStore.MAX_BYTES

var _path: String
var _memory := false
var _available := true
var _snapshot := ""
var _web := false
var _mirror: Object


func _init(path: String = PATH) -> void:
	_path = path
	_web = path == PATH and OS.has_feature("web")
	if _web:
		_mirror = JavaScriptBridge.get_interface("BreakOrbitArcade")


static func memory(available: bool = true) -> ArcadeStore:
	var store := ArcadeStore.new("")
	store._memory = true
	store._available = available
	return store


func load_records() -> Dictionary:
	var records := ArcadeRecords.new()
	var snapshots := []
	if _memory:
		snapshots.append(_snapshot if _available else null)
	else:
		# Merge in color priority order. The synchronous mirror sees newer
		# choices than this tab's private user:// view of IndexedDB.
		snapshots.append(ProgressStore._read(_path + ".bak"))
		snapshots.append(ProgressStore._read(_path))
		if _web:
			snapshots.append(_mirror.read() if _mirror != null else null)
	var status := "fresh"
	var found := false
	for snapshot: Variant in snapshots:
		if not snapshot is String:
			if status != "newer":
				status = "unavailable"
			continue
		if snapshot.is_empty():
			continue
		var json := JSON.new()
		var data: Variant = null
		if snapshot.length() <= MAX_BYTES and json.parse(snapshot) == OK:
			data = json.data
		if data is Dictionary:
			var version: Variant = data.get("version")
			if (version is int or version is float) and version > ArcadeRecords.VERSION:
				status = "newer"
				continue
		var copy := ArcadeRecords.from_data(data)
		if copy != null and snapshot.to_utf8_buffer().size() == snapshot.length():
			records.merge(copy)
			found = true
		elif status == "fresh":
			status = "corrupt"
	if found and status in ["fresh", "corrupt"]:
		status = "recovered" if status == "corrupt" or snapshots.back() == "" else "loaded"
	return {"records": records, "status": status, "ok": status in ["fresh", "loaded", "recovered"]}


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
	var ok := true
	if _memory:
		_snapshot = text
	else:
		# localStorage is synchronous but cannot serialize simultaneous writers.
		if _web:
			ok = _mirror.write(text) == true
		var backup := text if latest.status in ["fresh", "corrupt"] else JSON.stringify(latest.records.to_data())
		var stored := ProgressStore._replace(_path + ".bak", backup) and ProgressStore._replace(_path, text)
		if not _web:
			ok = stored
	return {"records": records, "ok": ok, "status": "saved" if ok else "unavailable"}
