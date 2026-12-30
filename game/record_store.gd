extends RefCounted
## Transport shared by the two independent save schemas. Read on entry and
## before a write, never from the simulation loop.

const MAX_BYTES := 4096

var _path: String
var _memory := false
var _available := true
var _snapshot := ""
var _web := false
var _mirror: Object


func _init(path: String, bridge: String) -> void:
	_path = path
	_web = not bridge.is_empty() and OS.has_feature("web")
	if _web:
		_mirror = JavaScriptBridge.get_interface(bridge)


## Merge in priority order. A newer synchronous Web choice must win over the
## tab's older copy in user://. A future version or failed read blocks writes.
func _restore(schema: GDScript, key: String, ascii_only := false) -> Dictionary:
	var record: RefCounted = schema.new()
	var snapshots := []
	if _memory:
		snapshots.append(_snapshot if _available else null)
	else:
		snapshots.append(_read(_path + ".bak"))
		snapshots.append(_read(_path))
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
			if (version is int or version is float) and version > schema.VERSION:
				status = "newer"
				continue
		var copy: RefCounted = schema.from_data(data)
		if copy != null and (not ascii_only or snapshot.to_utf8_buffer().size() == snapshot.length()):
			record.merge(copy)
			found = true
		elif status == "fresh":
			status = "corrupt"
	if found and status in ["fresh", "corrupt"]:
		# Campaign recovery refers to the primary file. Arcade reports the
		# newest color source, which on the web is the synchronous mirror.
		var primary := 1 if _web and key == "progress" else -1
		status = "recovered" if status == "corrupt" or snapshots[primary] == "" else "loaded"
	return {key: record, "status": status, "ok": status in ["fresh", "loaded", "recovered"]}


## The iframe can close before user:// syncs to IndexedDB. Mirror the
## merged text synchronously too. Simultaneous writers are not atomic.
func _publish(text: String, backup: String) -> bool:
	if _memory:
		_snapshot = text
		return true
	var mirrored: bool = _web and _mirror != null and _mirror.write(text) == true
	var stored := _replace(_path + ".bak", backup) and _replace(_path, text)
	return mirrored if _web else stored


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
