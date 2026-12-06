class_name PanelDlc
extends PanelBase
## Free DLC: check for packs, download, switch on/off, remove. Works from the main menu and the pause menu.

func _init() -> void:
	super()
	title = "Free DLC"
	live = false


func _ready() -> void:
	super()
	Dlc.changed.connect(func(): if visible: refresh())


func _populate(_t: int) -> void:
	add_note("Free extra content (new fish, charms, baits ...) downloaded from the internet. DLC are small. "
		+ "After installing, close the game and open it again to use them.", UI.C_TEXT)
	if Dlc.crashed_last_time:
		add_note("The game crashed last time while DLC were on, so all DLC were switched off. Update or remove the one that causes it, then switch the others on again.", UI.C_BAD)
	if Dlc.status != "":
		add_note(Dlc.status + ("  " + Dlc.progress_text() if Dlc.progress_text() != "" else ""), UI.C_GOLD)
	if Dlc.restart_needed:
		add_note("Restart needed: close the game and open it again.", UI.C_GOOD)
	add_row("Check for DLC", "Looks on the internet for new free DLC.",
		[["Checking ..." if Dlc.busy else "Check now", func():
			Dlc.refresh(), not Dlc.busy, UI.C_GOOD]])
	add_header("Available")
	if Dlc.catalog.is_empty():
		add_note("Nothing listed yet. Tap \"Check now\".", UI.C_DIM)
	for p: Dictionary in Dlc.catalog:
		var id: String = p["id"]
		var sub := "%s  ·  %.1f KB  ·  v%d" % [p["desc"], float(p["size"]) / 1024.0, int(p["version"])]
		var label := "Install"
		var ok := not Dlc.busy
		if int(p["api"]) != Dlc.API:
			label = "Needs a newer game"
			ok = false
		elif Dlc.has_update(p):
			label = "Update"
		elif Dlc.is_installed(id):
			label = "Installed"
			ok = false
		add_row(p["name"], sub, [[label, func():
			Dlc.install(id), ok, UI.C_GOOD]])
	add_header("On this phone")
	if Dlc.installed.is_empty():
		add_note("No DLC installed.", UI.C_DIM)
	for id: String in Dlc.installed:
		var e: Dictionary = Dlc.installed[id]
		var on := Dlc.is_enabled(id)
		var state := ("ON" if Dlc.loaded_ids.has(id) else "on at next start") if on else "OFF"
		add_row(String(e.get("name", id)), "v%d  ·  %s" % [int(e.get("version", 1)), state],
			[["Turn off" if on else "Turn on", func():
				Dlc.set_enabled(id, not on), not Dlc.busy, UI.C_ACCENT],
			["Remove", func():
				Dlc.remove(id), not Dlc.busy, UI.C_BAD]])
