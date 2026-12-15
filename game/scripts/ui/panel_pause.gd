class_name PanelPause
extends PanelBase
## Pause menu: resume, settings, manual save, back to the main menu.

signal settings_requested
signal menu_requested
signal journal_requested
signal perks_requested
signal rebirth_requested


var _events_view := false


func _init() -> void:
	super()
	title = "Paused"


func _populate(_t: int) -> void:
	var info := "Day %d · %s · Level %d · %s · play time %s" % [Clock.day, Util.clock_text(Clock.hour), Game.level,
		Util.money(Game.money), Util.duration(Game.play_time)]
	add_note(info, UI.C_TEXT)
	var evn := GameEvents.active()
	if evn != "":
		var left := int(ceil(GameEvents.time_left()))
		add_note("EVENT RUNNING: %s (%d:%02d left) - %s" % [GameEvents.name_of(evn), left / 60, left % 60, GameEvents.effect_of(evn)], GameEvents.color_of(evn).lightened(0.2))
	if _events_view:
		add_note("World events start every few minutes while you play (one at a time). Next one in about %d:%02d." % [int(GameEvents.seconds_to_next()) / 60, int(GameEvents.seconds_to_next()) % 60] if evn == "" else "World events start every few minutes while you play (one at a time).")
		for eid in GameEvents.IDS:
			add_row(GameEvents.name_of(eid), "%s - seen %d times" % [GameEvents.DEFS[eid][5], GameEvents.count_of(eid)], [], GameEvents.color_of(eid).lightened(0.2))
	add_note("The game auto-saves every 10 seconds and whenever you leave the app. Facilities keep working while the game is closed.")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	content.add_child(col)
	col.add_child(UI.button("Resume", close_panel, true, Vector2(0, 76), UI.C_GOOD))
	var free := Game.perk_points_free()
	col.add_child(UI.button("Perks  (%d points to spend)" % free if free > 0 else "Perks", func():
		close_panel()
		perks_requested.emit(), true, Vector2(0, 76), UI.C_GOLD if free > 0 else UI.C_ACCENT))
	var rb_ready := Rebirth.blocked_reason() == ""
	col.add_child(UI.button("Rebirth  (ready!)" if rb_ready else "Rebirth  (%d / %d)" % [Rebirth.count(), Rebirth.MAX_REBIRTHS], func():
		close_panel()
		rebirth_requested.emit(), true, Vector2(0, 76), UI.C_GOLD if rb_ready else UI.C_ACCENT))
	if Mystery.started() or StarMystery.started() or Regalia.started() or Hollow.started():
		col.add_child(UI.button("Mystery Journal", func():
			close_panel()
			journal_requested.emit(), true, Vector2(0, 76), UI.C_GOLD))
	col.add_child(UI.button("World Events", func():
		_events_view = not _events_view
		refresh(), true, Vector2(0, 76), UI.C_ACCENT))
	col.add_child(UI.button("Settings", func():
		close_panel()
		settings_requested.emit(), true, Vector2(0, 76)))
	col.add_child(UI.button("Save game now", func(): Save.save_game(), true, Vector2(0, 76)))
	col.add_child(UI.button("Save & quit to main menu", func():
		close_panel()
		menu_requested.emit(), true, Vector2(0, 76), UI.C_BAD))
