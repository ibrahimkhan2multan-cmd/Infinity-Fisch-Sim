extends Node
## Free DLC packs (autoload "Dlc", must be the FIRST autoload).
##
## A DLC is a small .pck file with extra game content (new fish, charms, baits ...). The
## game downloads it from the GitHub Release "dlc" (manifest.json + one .pck per DLC), checks
## its size and SHA-256, keeps it in user://dlc and mounts it at the next start, BEFORE the
## game data is built. A DLC ships `res://dlc/<id>/dlc.gd` with `func apply(data)`, called
## once while `Data` is built. It can also replace any other file of the game (patch).
##
## Safety: if the game crashed while DLC were switched on, the next start turns them all off
## (they stay installed; the DLC screen explains it and lets you switch them on again).

const API := 1                      ## bump when a change in the game would break old DLC
const RELEASE_URL := "https://github.com/ibrahimkhan2multan-cmd/Infinity-Fisch-Sim/releases/download/dlc/"
const STALL_SECONDS := 25.0

signal changed
signal install_done(id: String, ok: bool, message: String)

var manifest_url := RELEASE_URL + "manifest.json"
var dir := "user://dlc"
var installed: Dictionary = {}      ## id -> {name, version, file, sha256, size, api, enabled}
var catalog: Array = []             ## packs the last manifest offered (cleaned)
var loaded_ids: Array[String] = []  ## packs mounted at this start
var status := ""
var busy := false
var crashed_last_time := false
var restart_needed := false
var _progress := ""


func _init() -> void:
	boot()


## Reads the install list and mounts every switched-on pack. Called once at start.
func boot() -> void:
	loaded_ids.clear()
	crashed_last_time = false
	DirAccess.make_dir_recursive_absolute(dir)
	_read_installed()
	if FileAccess.file_exists(_flag()):
		crashed_last_time = true
		DirAccess.remove_absolute(_flag())
		for id in installed:
			installed[id]["enabled"] = false
		_write_installed()
	for id in installed:
		var e: Dictionary = installed[id]
		if not bool(e.get("enabled", true)) or int(e.get("api", 0)) != API:
			continue
		if not _file_ok(e):
			continue
		if ProjectSettings.load_resource_pack(String(e["file"]), true):
			loaded_ids.append(id)
	if not loaded_ids.is_empty():
		arm()


## Called by Data while it is built: lets every mounted pack add its content.
func apply_content(data: Node) -> void:
	for id in loaded_ids:
		var p := "res://dlc/%s/dlc.gd" % id
		if not ResourceLoader.exists(p):
			continue
		var sc: Script = load(p)
		if sc == null or not sc.can_instantiate():
			continue
		var inst = sc.new()
		if inst.has_method("apply"):
			inst.apply(data)


# ---- crash guard ------------------------------------------------------------------

func _flag() -> String:
	return dir + "/boot.flag"


## While armed, a crash makes the next start switch every DLC off.
func arm() -> void:
	if loaded_ids.is_empty():
		return
	var f := FileAccess.open(_flag(), FileAccess.WRITE)
	if f != null:
		f.store_string("1")


func disarm() -> void:
	if FileAccess.file_exists(_flag()):
		DirAccess.remove_absolute(_flag())


# ---- state on disk ----------------------------------------------------------------

func _read_installed() -> void:
	installed = {}
	var f := FileAccess.open(dir + "/installed.json", FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	for id in parsed:
		var e = parsed[id]
		if e is Dictionary and _valid_id(String(id)) and String(e.get("file", "")).begins_with(dir):
			installed[String(id)] = e


func _write_installed() -> void:
	var f := FileAccess.open(dir + "/installed.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(installed))


func _file_ok(e: Dictionary) -> bool:
	var path := String(e.get("file", ""))
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != int(e.get("size", -1)):
		return false
	return FileAccess.get_sha256(path) == String(e.get("sha256", ""))


static func _valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 40:
		return false
	for c in id:
		if not (c in "abcdefghijklmnopqrstuvwxyz0123456789_"):
			return false
	return true


# ---- queries for the screen -------------------------------------------------------

func is_installed(id: String) -> bool:
	return installed.has(id)


func installed_version(id: String) -> int:
	return int(installed.get(id, {}).get("version", 0))


func has_update(pack: Dictionary) -> bool:
	return is_installed(pack["id"]) and int(pack["version"]) > installed_version(pack["id"])


func is_enabled(id: String) -> bool:
	return bool(installed.get(id, {}).get("enabled", false))


func progress_text() -> String:
	return _progress


# ---- download ---------------------------------------------------------------------

## Fetches the manifest. Fills `catalog` and sets `status`.
func refresh() -> bool:
	if busy:
		return false
	busy = true
	catalog = []
	status = "Checking for DLC ..."
	changed.emit()
	var ok := await _fetch_manifest()
	busy = false
	changed.emit()
	return ok


func _fetch_manifest() -> bool:
	var r := HTTPRequest.new()
	r.timeout = 20.0
	add_child(r)
	if r.request(manifest_url) != OK:
		r.queue_free()
		status = "Could not start the request. Is the internet on?"
		return false
	var res: Array = await r.request_completed
	r.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		status = "Could not reach the DLC server (%s). Check your internet and try again." % _why(int(res[0]), int(res[1]))
		return false
	var parsed = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if not (parsed is Dictionary) or not (parsed.get("packs") is Array):
		status = "The DLC list is damaged. Try again later."
		return false
	catalog = _clean_catalog(parsed["packs"])
	status = "%d DLC available." % catalog.size() if not catalog.is_empty() else "No DLC available yet."
	return true


func _clean_catalog(raw: Array) -> Array:
	var out: Array = []
	for p in raw:
		if not (p is Dictionary):
			continue
		var id := String(p.get("id", ""))
		var sha := String(p.get("sha256", ""))
		var file := String(p.get("file", ""))
		if not _valid_id(id) or sha.length() != 64 or file.is_empty() or int(p.get("size", 0)) <= 0:
			continue
		out.append({"id": id, "name": String(p.get("name", id)).left(60), "desc": String(p.get("desc", "")).left(400),
			"version": int(p.get("version", 1)), "api": int(p.get("api", 0)), "size": int(p.get("size", 0)),
			"sha256": sha.to_lower(), "file": file})
	return out


func _resolve(file: String) -> String:
	if file.begins_with("http://") or file.begins_with("https://"):
		return file
	return manifest_url.get_base_dir() + "/" + file


func _why(result: int, code: int) -> String:
	if result != HTTPRequest.RESULT_SUCCESS:
		return "error %d" % result
	return "HTTP %d" % code


## Downloads, checks and keeps one DLC. The game must be restarted to use it.
func install(id: String) -> bool:
	if busy:
		return false
	var pack := {}
	for p in catalog:
		if p["id"] == id:
			pack = p
	if pack.is_empty():
		return false
	if int(pack["api"]) != API:
		status = "%s needs a different version of the game." % pack["name"]
		install_done.emit(id, false, status)
		changed.emit()
		return false
	busy = true
	status = "Downloading %s ..." % pack["name"]
	changed.emit()
	var ok := await _download(pack)
	busy = false
	_progress = ""
	changed.emit()
	install_done.emit(id, ok, status)
	return ok


func _download(pack: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var final_path := "%s/%s_v%d.pck" % [dir, pack["id"], int(pack["version"])]
	var part := final_path + ".part"
	var r := HTTPRequest.new()
	r.download_file = part
	r.timeout = 0.0
	add_child(r)
	var done := [false, -1, -1]
	r.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		done[0] = true
		done[1] = result
		done[2] = code)
	if r.request(_resolve(String(pack["file"]))) != OK:
		r.queue_free()
		status = "Could not start the download."
		return false
	var last_bytes := -1
	var stalled := 0.0
	while not done[0]:
		await get_tree().create_timer(0.25).timeout
		var got := r.get_downloaded_bytes()
		_progress = "%.1f MB" % (got / 1048576.0)
		if got == last_bytes:
			stalled += 0.25
			if stalled > STALL_SECONDS:
				r.cancel_request()
				r.queue_free()
				DirAccess.remove_absolute(part)
				status = "The download stopped (no data). Check your internet and try again."
				return false
		else:
			stalled = 0.0
			last_bytes = got
		changed.emit()
	r.queue_free()
	if int(done[1]) != HTTPRequest.RESULT_SUCCESS or int(done[2]) != 200:
		DirAccess.remove_absolute(part)
		status = "Download failed (%s)." % _why(int(done[1]), int(done[2]))
		return false
	var f := FileAccess.open(part, FileAccess.READ)
	var size := f.get_length() if f != null else -1
	f = null
	if size != int(pack["size"]) or FileAccess.get_sha256(part) != String(pack["sha256"]):
		DirAccess.remove_absolute(part)
		status = "The downloaded file is damaged or not the expected one. Nothing was installed."
		return false
	if DirAccess.rename_absolute(part, final_path) != OK:
		DirAccess.remove_absolute(part)
		status = "Could not save the file on this phone (storage full?)."
		return false
	var old: String = String(installed.get(pack["id"], {}).get("file", ""))
	installed[pack["id"]] = {"name": pack["name"], "version": int(pack["version"]), "file": final_path,
		"sha256": pack["sha256"], "size": size, "api": int(pack["api"]), "enabled": true}
	_write_installed()
	if old != "" and old != final_path:
		DirAccess.remove_absolute(old)
	restart_needed = true
	status = "%s installed. Close the game and open it again to use it." % pack["name"]
	return true


func set_enabled(id: String, on: bool) -> void:
	if not installed.has(id):
		return
	installed[id]["enabled"] = on
	_write_installed()
	restart_needed = true
	status = "%s will be %s the next time you open the game." % [installed[id]["name"], "on" if on else "off"]
	changed.emit()


func remove(id: String) -> void:
	if not installed.has(id):
		return
	var f := String(installed[id].get("file", ""))
	if f != "":
		DirAccess.remove_absolute(f)
	var nm := String(installed[id].get("name", id))
	installed.erase(id)
	_write_installed()
	restart_needed = true
	status = "%s removed. It is gone after you reopen the game." % nm
	changed.emit()
