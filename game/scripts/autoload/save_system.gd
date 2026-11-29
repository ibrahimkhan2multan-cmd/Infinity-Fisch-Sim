extends Node
## Save / load (autoload "Save"). One JSON file in user://, written atomically
## (temp file + rename) so a crash while saving cannot corrupt progress. The previous
## save is kept as a single ".bak" file (older ones are overwritten, so the saves never
## pile up) and is used automatically if the main file is ever unreadable.
## The game autosaves every 10 seconds, including where you are standing.

signal saved
signal save_failed(reason: String)

const PATH := "user://infinity_fishing_save.json"
const TMP := "user://infinity_fishing_save.tmp"
const BAK := "user://infinity_fishing_save.bak"
const VERSION := 1
const AUTOSAVE_SECONDS := 10.0

var autosave_enabled := false
var _accum := 0.0
## Set by the player node so the world position is stored on save.
var player_provider: Callable = Callable()


func _process(delta: float) -> void:
	if not autosave_enabled:
		return
	_accum += delta
	if _accum >= AUTOSAVE_SECONDS:
		_accum = 0.0
		save_game(true)


func _notification(what: int) -> void:
	# Android: app sent to background / closed.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if autosave_enabled:
			save_game(true)


func has_save() -> bool:
	return FileAccess.file_exists(PATH) or FileAccess.file_exists(BAK)


## Parses one save file; returns {} if it is missing, unreadable or corrupt.
func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary and (parsed as Dictionary).has("game"):
		return parsed
	return {}


## The newest readable save: the main file, else the previous one.
func _read_best() -> Dictionary:
	var d := _read_json(PATH)
	if d.is_empty():
		d = _read_json(BAK)
		if not d.is_empty():
			push_warning("Main save unreadable; using the previous save.")
	return d


func save_game(silent := false) -> bool:
	if player_provider.is_valid():
		Game.player_pos = player_provider.call()
	var data := {
		"version": VERSION,
		"saved_at": Util.now(),
		"game": Game.to_dict(),
		"clock": Clock.to_dict(),
	}
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		save_failed.emit("Could not open save file (error %d)." % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null:
		save_failed.emit("Could not access storage.")
		return false
	if FileAccess.file_exists(PATH):
		# the old save becomes the single backup (replacing the previous backup)
		if FileAccess.file_exists(BAK):
			dir.remove(BAK.get_file())
		dir.rename(PATH.get_file(), BAK.get_file())
	var err := dir.rename(TMP.get_file(), PATH.get_file())
	if err != OK:
		save_failed.emit("Could not finalise save (error %d)." % err)
		return false
	saved.emit()
	if not silent:
		Game.notify.emit("Game saved.", "good")
	return true


## Returns true when a save was loaded into Game/Clock.
func load_game() -> bool:
	var d := _read_best()
	if d.is_empty():
		if has_save():
			push_warning("Save file is corrupt; ignoring it.")
		return false
	Game.from_dict(d.get("game", {}))
	Clock.from_dict(d.get("clock", {}))
	return true


func delete_save() -> void:
	for path in [PATH, BAK, TMP]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func save_info() -> Dictionary:
	var parsed := _read_best()
	if parsed.is_empty():
		return {}
	var g: Dictionary = parsed.get("game", {})
	return {
		"level": int(g.get("level", 1)), "money": int(g.get("money", 0)),
		"day": int(parsed.get("clock", {}).get("day", 1)),
		"saved_at": float(parsed.get("saved_at", 0.0)),
		"play_time": float(g.get("play_time", 0.0)),
	}
