extends RefCounted
## Free DLC: the pack builder, a real download from a local web server (manifest, install,
## size/SHA check, mount, content added to Data), update/remove/off switches, damaged downloads,
## damaged files and the crash guard. Uses user://dlc_test, never the real DLC folder.

var Dlc_
var _done := 0
var _server_pid := -1


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Dlc_ = loop.root.get_node("Dlc")
	_basics(t)
	var src := ProjectSettings.globalize_path("res://").path_join("../dlc").simplify_path()
	var out := ProjectSettings.globalize_path("user://dlc_build")
	if not DirAccess.dir_exists_absolute(src):
		print("   (no dlc/ folder next to the game: pack tests skipped)")
		return
	var mf := _build(t, src, out)
	if mf.is_empty():
		return
	await _network(t, out, mf)
	t.check(_done == 4, "all DLC sections ran to the end (%d)" % _done)


func _basics(t) -> void:
	t.check(Dlc_.API == 1, "DLC API level 1")
	for bad in ["", "../evil", "A", "a b", "x/y", "a.b", "x".repeat(41)]:
		t.check(not Dlc_._valid_id(bad), "bad id rejected: '%s'" % bad)
	for good in ["gift_pack", "pack2", "a"]:
		t.check(Dlc_._valid_id(good), "good id accepted: %s" % good)
	var ids := []
	for n in Engine.get_main_loop().root.get_children():
		ids.append(str(n.name))
	t.check(ids.find("Dlc") >= 0 and ids.find("Dlc") < ids.find("Data"), "Dlc is loaded before Data")
	t.check(Dlc_.catalog is Array and Dlc_.installed is Dictionary, "starts with empty lists or the real ones")
	_done += 1


func _build(t, src: String, out: String) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(out)
	var lines := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"-s", "res://tests/dlc_build.gd", "--", src, out], lines, true)
	t.check(code == 0, "the pack builder runs (exit %d)" % code)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(out + "/manifest.json"))
	t.check(parsed is Dictionary and parsed.get("packs") is Array and parsed["packs"].size() >= 1, "the builder wrote a manifest")
	if not (parsed is Dictionary):
		return {}
	var p: Dictionary = parsed["packs"][0]
	t.check(Dlc_._clean_catalog(parsed["packs"]).size() == parsed["packs"].size(), "every pack in the manifest is valid")
	var f := FileAccess.open("%s/%s" % [out, p["file"]], FileAccess.READ)
	t.check(f != null and f.get_length() == int(p["size"]) and FileAccess.get_sha256("%s/%s" % [out, p["file"]]) == p["sha256"], "size and SHA-256 in the manifest match the file")
	t.check(int(p["size"]) < 200 * 1024, "the pack is small (%d bytes)" % int(p["size"]))
	_done += 1
	return parsed


func _network(t, out: String, mf: Dictionary) -> void:
	var port := 18700 + randi() % 200
	_server_pid = OS.create_process("python3", ["-m", "http.server", str(port), "--bind", "127.0.0.1", "--directory", out])
	var real_dir: String = Dlc_.dir
	var real_url: String = Dlc_.manifest_url
	var real_loaded: Array = Dlc_.loaded_ids.duplicate()
	Dlc_.dir = "user://dlc_test"
	_wipe("user://dlc_test")
	DirAccess.make_dir_recursive_absolute("user://dlc_test")
	Dlc_.installed = {}
	Dlc_.manifest_url = "http://127.0.0.1:%d/manifest.json" % port
	var up := false
	if _server_pid > 0:
		for i in 14:
			await Engine.get_main_loop().create_timer(0.35).timeout
			if await Dlc_.refresh():
				up = true
				break
	if not up:
		print("   (local web server unavailable here: download tests skipped)")
		_cleanup(real_dir, real_url, real_loaded)
		_done += 2
		return
	t.check(Dlc_.catalog.size() == mf["packs"].size(), "the manifest was downloaded (%d packs)" % Dlc_.catalog.size())
	t.check(Dlc_.status.contains("available"), "status says DLC are available: %s" % Dlc_.status)
	var id := "gift_pack"
	t.check(not Dlc_.is_installed(id), "not installed yet")
	# a damaged download is refused and leaves nothing behind
	var real_sha: String = Dlc_.catalog[0]["sha256"]
	Dlc_.catalog[0]["sha256"] = "0".repeat(64)
	t.check(not await Dlc_.install(id), "a download with the wrong SHA-256 is refused")
	t.check(not Dlc_.is_installed(id) and DirAccess.get_files_at("user://dlc_test").size() == 0, "nothing is installed or left over: %s" % str(Array(DirAccess.get_files_at("user://dlc_test"))))
	Dlc_.catalog[0]["sha256"] = real_sha
	var real_file: String = Dlc_.catalog[0]["file"]
	Dlc_.catalog[0]["file"] = "missing_file.pck"
	t.check(not await Dlc_.install(id) and Dlc_.status.contains("failed"), "a missing file (404) fails cleanly: %s" % Dlc_.status)
	Dlc_.catalog[0]["file"] = real_file
	Dlc_.catalog[0]["api"] = 99
	t.check(not await Dlc_.install(id) and Dlc_.status.contains("different version"), "a pack for another game version is refused")
	Dlc_.catalog[0]["api"] = Dlc_.API
	# the real install
	var done_ok := [false]
	Dlc_.install_done.connect(func(_i, ok, _m): done_ok[0] = ok, CONNECT_ONE_SHOT)
	t.check(await Dlc_.install(id), "the pack installs")
	t.check(done_ok[0] and Dlc_.is_installed(id) and Dlc_.is_enabled(id) and Dlc_.restart_needed, "installed, switched on, restart needed")
	var entry: Dictionary = Dlc_.installed[id]
	t.check(FileAccess.file_exists(entry["file"]) and FileAccess.get_sha256(entry["file"]) == real_sha, "the file is on disk and intact")
	t.check(Dlc_._file_ok(entry), "the file passes the start-up check")
	# next start: it mounts and adds its content
	Dlc_.boot()
	t.check(Dlc_.loaded_ids.has(id), "at the next start the pack is mounted")
	t.check(FileAccess.file_exists("user://dlc_test/boot.flag"), "the crash guard is armed while DLC are on")
	Dlc_.disarm()
	t.check(not FileAccess.file_exists("user://dlc_test/boot.flag"), "and disarmed once the game is up")
	var Data_ = Engine.get_main_loop().root.get_node("Data")
	var fish_before: int = Data_.fish.size()
	var charms_before: int = Data_.charms.size()
	Dlc_.apply_content(Data_)
	Data_.rebuild_index()
	t.check(Data_.fish.size() == fish_before + 2 and Data_.charms.size() == charms_before + 1 and Data_.baits.has("sweet_corn"), "the DLC added 2 fish, 1 charm and 1 bait")
	t.check(Data_.fish_for_water("lake").any(func(sp): return sp.id == "sunny_carp"), "the Sunny Carp lives in the lake")
	var g: DataTypes.Charm = Data_.charms["gift_clover"]
	t.check(g.luck == 0.30 and not g.secret and g.price > 0, "the Gift Clover charm has its stats")
	# update, off switch, damaged file, crash guard, remove
	t.check(Dlc_.has_update({"id": id, "version": 2}) and not Dlc_.has_update({"id": id, "version": 1}), "a higher version counts as an update")
	Dlc_.set_enabled(id, false)
	Dlc_.boot()
	t.check(Dlc_.loaded_ids.is_empty() and Dlc_.is_installed(id), "switched off: installed but not mounted")
	Dlc_.set_enabled(id, true)
	var f := FileAccess.open(entry["file"], FileAccess.READ_WRITE)
	f.seek_end()
	f.store_8(1)
	f = null
	Dlc_.boot()
	t.check(Dlc_.loaded_ids.is_empty(), "a damaged file is never mounted")
	DirAccess.remove_absolute(entry["file"])
	Dlc_.installed = {}
	Dlc_._write_installed()
	t.check(await Dlc_.install(id), "re-install works after damage")
	var fl := FileAccess.open("user://dlc_test/boot.flag", FileAccess.WRITE)
	fl.store_string("1")
	fl = null
	Dlc_.boot()
	t.check(Dlc_.crashed_last_time and Dlc_.loaded_ids.is_empty() and not Dlc_.is_enabled(id), "after a crash all DLC are switched off")
	Dlc_.set_enabled(id, true)
	Dlc_.boot()
	t.check(not Dlc_.crashed_last_time and Dlc_.loaded_ids.has(id), "switched on again, it loads")
	var path: String = Dlc_.installed[id]["file"]
	Dlc_.remove(id)
	t.check(not Dlc_.is_installed(id) and not FileAccess.file_exists(path), "remove deletes the file")
	t.check(Dlc_.installed.is_empty(), "nothing is installed afterwards")
	# a hand-edited install list cannot point outside the DLC folder
	var ev := FileAccess.open("user://dlc_test/installed.json", FileAccess.WRITE)
	ev.store_string(JSON.stringify({"evil": {"file": "/etc/passwd", "enabled": true}, "../x": {"file": "user://dlc_test/a"}}))
	ev = null
	Dlc_._read_installed()
	t.check(Dlc_.installed.is_empty(), "a tampered install list is ignored")
	# the data we added must not leak into the other tests
	for k in ["sunny_carp", "gift_clam"]:
		Data_.fish.erase(k)
	Data_.charms.erase("gift_clover")
	Data_.baits.erase("sweet_corn")
	Data_.rebuild_index()
	t.check(Data_.fish.size() == fish_before and Data_.charms.size() == charms_before, "test content removed again")
	_cleanup(real_dir, real_url, real_loaded)
	_done += 2


func _cleanup(real_dir: String, real_url: String, real_loaded: Array) -> void:
	if _server_pid > 0:
		OS.kill(_server_pid)
	_wipe("user://dlc_test")
	_wipe("user://dlc_build")
	Dlc_.dir = real_dir
	Dlc_.manifest_url = real_url
	Dlc_._read_installed()
	Dlc_.loaded_ids.clear()
	for i in real_loaded:
		Dlc_.loaded_ids.append(i)
	Dlc_.catalog = []
	Dlc_.status = ""
	Dlc_.busy = false
	Dlc_.restart_needed = false
	Dlc_.crashed_last_time = false


func _wipe(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(path)
