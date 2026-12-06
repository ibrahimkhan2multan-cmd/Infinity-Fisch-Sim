extends SceneTree
## Builds the free DLC packs.
##   godot --headless --path game -s res://tests/dlc_build.gd -- <dlc source dir> <output dir>
## Every folder <src>/<id>/ holds pack.json {"name","version","desc"} and a res/ folder that mirrors
## the game's res:// tree. Writes <out>/<id>_v<version>.pck for each and <out>/manifest.json.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		print("usage: -- <dlc source dir> <output dir>")
		quit(2)
		return
	var src := args[0].simplify_path()
	var out := args[1].simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var packs: Array = []
	var sd := DirAccess.open(src)
	if sd == null:
		print("cannot open ", src)
		quit(2)
		return
	var ids := Array(sd.get_directories())
	ids.sort()
	for id: String in ids:
		var meta_text := FileAccess.get_file_as_string("%s/%s/pack.json" % [src, id])
		var meta = JSON.parse_string(meta_text)
		if not (meta is Dictionary):
			print("skip %s (no pack.json)" % id)
			continue
		var version := int(meta.get("version", 1))
		var file_name := "%s_v%d.pck" % [id, version]
		var pck := PCKPacker.new()
		if pck.pck_start("%s/%s" % [out, file_name]) != OK:
			print("cannot write ", file_name)
			quit(1)
			return
		var count := _add_tree(pck, "%s/%s/res" % [src, id], "res://")
		pck.flush()
		var full := "%s/%s" % [out, file_name]
		var f := FileAccess.open(full, FileAccess.READ)
		var size := f.get_length()
		f = null
		packs.append({"id": id, "name": String(meta.get("name", id)), "desc": String(meta.get("desc", "")), "version": version,
			"api": int(meta.get("api", 1)), "size": size, "sha256": FileAccess.get_sha256(full), "file": file_name})
		print("built %s: %d files, %d bytes" % [file_name, count, size])
	var mf := FileAccess.open("%s/manifest.json" % out, FileAccess.WRITE)
	mf.store_string(JSON.stringify({"packs": packs}, "  "))
	mf = null
	print("manifest with %d pack(s)" % packs.size())
	quit(0)


func _add_tree(pck: PCKPacker, disk: String, res_prefix: String) -> int:
	var n := 0
	var d := DirAccess.open(disk)
	if d == null:
		return 0
	for f in d.get_files():
		pck.add_file(res_prefix + f, "%s/%s" % [disk, f])
		n += 1
	for sub in d.get_directories():
		n += _add_tree(pck, "%s/%s" % [disk, sub], "%s%s/" % [res_prefix, sub])
	return n
