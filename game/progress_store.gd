class_name ProgressStore
extends RefCounted
## T32. Read on startup and again at dispatch, never from the simulation loop.

const PATH := "user://progress.json"
const MAX_BYTES := 4096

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
		_mirror = JavaScriptBridge.get_interface("BreakOrbitProgress")


static func memory(available: bool = true) -> ProgressStore:
	var store := ProgressStore.new("")
	store._memory = true
	store._available = available
	return store


func load_progress() -> Dictionary:
	var progress := Progress.new()
	var status := "fresh"
	var snapshots: Array = []
	if _memory:
		snapshots.append(_snapshot if _available else null)
	else:
		snapshots.append(_read(_path))
		snapshots.append(_read(_path + ".bak"))
		if _web:
			snapshots.append(_mirror.read() if _mirror != null else null)
	var found := false
	for snapshot: Variant in snapshots:
		if snapshot == null:
			if status != "newer":
				status = "unavailable"
			continue
		if snapshot == "":
			continue
		var json := JSON.new()
		var data: Variant = null
		if snapshot is String and snapshot.length() <= MAX_BYTES and json.parse(snapshot) == OK:
			data = json.data
		if data is Dictionary:
			var version: Variant = data.get("version")
			if (version is int or version is float) and version > Progress.VERSION:
				status = "newer"
				continue
		var copy := Progress.from_data(data)
		if copy != null:
			progress.merge(copy)
			found = true
		elif status == "fresh":
			status = "corrupt"
	if status == "fresh" and found:
		status = "loaded" if snapshots[0] != "" else "recovered"
	elif status == "corrupt" and found:
		status = "recovered"
	return {"progress": progress, "status": status, "ok": status in ["fresh", "loaded", "recovered"]}


func save_progress(progress: Progress) -> Dictionary:
	var latest := load_progress()
	progress.merge(latest.progress)
	# Never replace a future save or one we couldn't read. Corrupt copies
	# can be repaired by a subsequent legitimate dispatch.
	if latest.status in ["newer", "unavailable"]:
		return {"ok": false, "status": latest.status}
	var text := JSON.stringify(progress.to_data())
	if _memory:
		_snapshot = text
		return {"ok": true, "status": "saved"}
	# The iframe may disappear before user:// syncs to IndexedDB. Publish the
	# merged snapshot synchronously too. This handles sequential stale tabs,
	# but localStorage has no atomic compare-and-swap for simultaneous writes.
	var mirrored: bool = not _web or (_mirror != null and _mirror.write(text) == true)
	var previous := JSON.stringify(latest.progress.to_data()) if latest.progress.chapters_cleared else text
	var stored := _replace(_path + ".bak", previous) and _replace(_path, text)
	var ok := mirrored if _web else stored
	return {"ok": ok, "status": "saved" if ok else "unavailable"}


## Null means unreadable, empty string means absent, "!" means malformed.
## The schema contains ASCII keys and numbers only.
static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null if DirAccess.dir_exists_absolute(path) else ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var length := file.get_length()
	if length == 0 or length > MAX_BYTES:
		return "!"
	var bytes := file.get_buffer(length)
	if bytes.size() != length:
		return null
	if bytes.has(0):
		return "!"
	return bytes.get_string_from_ascii()


## Publish only a complete, verified write. Replace the backup first with the
## last known good state so a failed primary rename still leaves a valid file.
static func _replace(path: String, text: String) -> bool:
	var temp := path + ".tmp"
	if DirAccess.dir_exists_absolute(temp):
		return false
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var written := file.store_string(text)
	file.close()
	if not written or _read(temp) != text:
		return false
	return DirAccess.rename_absolute(temp, path) == OK
