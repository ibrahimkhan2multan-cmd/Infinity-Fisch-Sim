class_name GameSession
extends Node
## One play session: builds the world, the HUD / touch controls / panels, wires
## world interactions to panels, and owns rest, ferry travel and pause.

signal quit_to_menu

var world: GameWorld
var hud: Hud
var touch: TouchControls
var panels: Dictionary = {}          ## name -> PanelBase

var _ui_layer: CanvasLayer
var _panel_layer: CanvasLayer
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _open: PanelBase = null
var _busy := false                   ## true during fades (rest / ferry)
var _resume_clock := true


## Builds everything. `progress` receives (fraction, text) for the loading screen.
func start(progress: Callable = Callable()) -> void:
	world = GameWorld.new()
	world.name = "World"
	add_child(world)
	if progress.is_valid():
		world.build_progress.connect(progress)
	await world.build_async()
	_build_ui()
	Game.in_game = true
	Clock.running = true
	Save.autosave_enabled = true
	Settings.apply()
	var info := Save.save_info()
	var away := Util.now() - float(info.get("saved_at", Util.now()))
	if info.size() > 0 and away > 90.0:
		hud.toast("Welcome back! Your facilities kept working for %s." % Util.duration(minf(away, 43200.0)), "good")
	elif Game.play_time < 5.0:
		hud.toast("Welcome to Driftwood Village! Walk to the water's edge and hold CAST.", "info")
	if Game.perk_points_free() > 0:
		hud.toast("You have %d perk points to spend: Pause menu -> Perks." % Game.perk_points_free(), "rare")


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 5
	add_child(_ui_layer)
	hud = Hud.new()
	_ui_layer.add_child(hud)
	touch = TouchControls.new()
	touch.theme = UI.theme()
	_ui_layer.add_child(touch)
	touch.bind(world.player)
	hud.bind(world.player, touch)
	hud.nav = world.nav
	_panel_layer = CanvasLayer.new()
	_panel_layer.layer = 10
	add_child(_panel_layer)
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 30
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade)

	panels["inventory"] = PanelInventory.new()
	panels["collection"] = PanelCollection.new()
	panels["tackle"] = PanelShop.new().setup("tackle")
	panels["general"] = PanelShop.new().setup("general")
	panels["market"] = PanelMarket.new()
	panels["hatchery"] = PanelHatchery.new()
	panels["kitchen"] = PanelKitchen.new()
	panels["factory"] = PanelFactory.new()
	panels["guild"] = PanelGuild.new()
	panels["perks"] = PanelPerks.new()
	panels["atlantis"] = PanelAtlantis.new()
	panels["battle"] = PanelBattle.new()
	panels["rebirth"] = PanelRebirth.new()
	var ferry := PanelFerry.new()
	ferry.destinations = world.destinations
	ferry.travel_requested.connect(_travel)
	ferry.navigate_requested.connect(_on_navigate)
	panels["ferry"] = ferry
	panels["settings"] = PanelSettings.new()
	panels["mystery"] = PanelMystery.new()
	var pause := PanelPause.new()
	pause.settings_requested.connect(func(): open_panel("settings"))
	pause.journal_requested.connect(func(): _open_mystery("journal"))
	pause.perks_requested.connect(func(): open_panel("perks"))
	pause.rebirth_requested.connect(func(): open_panel("rebirth"))
	pause.menu_requested.connect(_quit_to_menu)
	panels["pause"] = pause
	for k in panels:
		var p: PanelBase = panels[k]
		_panel_layer.add_child(p)
		p.closed.connect(_on_panel_closed.bind(p))

	world.interacted.connect(_on_interacted)
	touch.use_pressed.connect(func(): world.interact(world.player.nearest))
	touch.pause_pressed.connect(func(): open_panel("pause"))
	touch.bag_pressed.connect(func(): open_panel("inventory"))
	touch.dex_pressed.connect(func(): open_panel("collection"))
	get_tree().root.go_back_requested.connect(_on_back)
	var on_level := func(_l): Settings.vibrate(150)
	Game.level_up.connect(on_level)
	tree_exiting.connect(func(): Game.level_up.disconnect(on_level))


func _on_back() -> void:
	if _open != null:
		_open.close_panel()
	else:
		open_panel("pause")


func _unhandled_input(event: InputEvent) -> void:
	if world == null or hud == null:
		return
	if event.is_action_pressed("pause"):
		_on_back()
	elif event.is_action_pressed("inventory") and _open == null:
		open_panel("inventory")


# ---- panels --------------------------------------------------------------------

func open_panel(name: String, tab := 0) -> void:
	if _busy or not panels.has(name):
		return
	if _open != null and _open != panels[name]:
		_open.close_panel()
	var p: PanelBase = panels[name]
	var player := world.player
	if player.fishing.state != FishingController.State.IDLE:
		player.fishing.cancel()
	_open = p
	touch.enabled = false
	player.movement_enabled = false
	player.look_locked = true
	if name == "pause":
		_resume_clock = Clock.running
		Clock.running = false
		Save.save_game(true)
	Settings.set_menu_mode(name != "settings")
	p.open_panel(tab)


func _open_mystery(mode: String, target := "") -> void:
	(panels["mystery"] as PanelMystery).show_mode(mode, target)
	open_panel("mystery")


func _on_panel_closed(p: PanelBase) -> void:
	if _open != p:
		return
	_open = null
	Settings.set_menu_mode(false)
	if p == panels["pause"]:
		Clock.running = _resume_clock
	touch.enabled = true
	world.player.movement_enabled = true
	world.player.look_locked = false


func is_panel_open() -> bool:
	return _open != null


# ---- world interactions -----------------------------------------------------------

func _on_interacted(action: String, data: Dictionary) -> void:
	match action:
		"shop_tackle": open_panel("tackle")
		"shop_general": open_panel("general")
		"guild": open_panel("guild")
		"market": open_panel("market")
		"kitchen": open_panel("kitchen")
		"hatchery": open_panel("hatchery")
		"factory": open_panel("factory")
		"crate": open_panel("guild", 2)
		"ferry": open_panel("ferry")
		"board": _board(str(data.get("dock", "")))
		"dock": _dock(str(data.get("dock", "")))
		"stone": _open_mystery("stone", str(data.get("id", "")))
		"hermit": _open_mystery("hermit")
		"star_stone": _open_mystery("star_stone", str(data.get("id", "")))
		"astra": _open_mystery("astra")
		"maren": _open_mystery("maren")
		"altar": _open_mystery("altar")
		"atlantis_enter": _atlantis_enter()
		"atlantis_exit": _atlantis_exit()
		"atlantis_tech": open_panel("atlantis")
		"atlantis_boss": open_panel("battle")
		"hollow_enter": _hollow_enter()
		"hollow_exit": _hollow_exit()
		"hollow_stone": _open_mystery("hollow_stone", str(data.get("id", "")))
		"hollow_warden": _open_mystery("hollow_warden")
		"hollow_seal": _open_mystery("hollow_seal")
		"hollow_vault":
			var hc := Hollow.claim_reward()
			if hc != "":
				hud.toast(hc, "rare")
			world.realm.apply_state()
		"star_vault":
			var tc := StarMystery.claim_reward()
			if tc != "":
				hud.toast(tc, "rare")
			world.pois.apply_mystery_state()
		"keyhole":
			var r := Mystery.try_place(str(data.get("id", "")))
			if str(r["text"]) != "":
				hud.toast(str(r["text"]), "good" if bool(r["ok"]) else "bad")
			world.pois.apply_mystery_state()
		"vault":
			var t := Mystery.claim_reward()
			if t != "":
				hud.toast(t, "rare")
			world.pois.apply_mystery_state()
		"rest": _rest()
		"talk":
			var lines: Array = data.get("lines", [])
			if not lines.is_empty():
				var i := int(data.get("i", 0))
				hud.toast("%s: %s" % [data.get("who", ""), lines[i % lines.size()]], "info")
				data["i"] = i + 1
		"chest":
			var msg := Game.open_chest(str(data.get("id", "")), str(data.get("kind", "coins")), PoiBuilder.CHESTS.size())
			if msg != "":
				hud.toast(msg, "good")
				world.pois.apply_chest_state()
		_:
			push_warning("Unhandled interaction: " + action)


func _fade_to(alpha: float, duration: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, duration)
	await tw.finished


func _rest() -> void:
	if _busy:
		return
	_busy = true
	touch.enabled = false
	world.player.movement_enabled = false
	await _fade_to(1.0, 0.6)
	Clock.skip_to_morning()
	Save.save_game(true)
	await get_tree().create_timer(0.5).timeout
	await _fade_to(0.0, 0.6)
	hud.toast("You slept until morning. Game saved.", "good")
	touch.enabled = true
	world.player.movement_enabled = true
	_busy = false


# ---- the Hollow Deep: tunnel cinematics ------------------------------------------------

## Shakes the camera for `seconds` (a rumble). Returns the tween so the caller can await it.
func _camera_shake(seconds: float, amp: float) -> Tween:
	var cam := world.player.camera
	var tw := create_tween()
	tw.tween_method(func(f: float):
		var k := amp * (1.0 - f)
		cam.h_offset = randf_range(-k, k)
		cam.v_offset = randf_range(-k, k), 0.0, 1.0, seconds)
	tw.tween_callback(func():
		cam.h_offset = 0.0
		cam.v_offset = 0.0)
	return tw


## A big title in the middle of the screen that fades in and out.
func _title_card(text: String, sub_text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 80
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(box)
	for pair in [[text, 56, Color("9affe0")], [sub_text, 24, Color("d8e8f0")]]:
		var l := Label.new()
		l.text = pair[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", pair[1])
		l.add_theme_color_override("font_color", pair[2])
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.9)
	tw.tween_interval(1.8)
	tw.tween_property(box, "modulate:a", 0.0, 1.0)
	tw.tween_callback(layer.queue_free)


func _hollow_enter() -> void:
	if _busy:
		return
	if not Hollow.has_permit():
		var loc: DataTypes.Location = Data.locations[Hollow.PERMIT]
		hud.toast("The tunnel is closed to you. It needs the %s permit (level %d, %s) from the Fishing Guild." % [loc.name, loc.level_req, Util.money(loc.cost)], "bad")
		Sfx.play("error")
		return
	_busy = true
	touch.enabled = false
	var player := world.player
	player.movement_enabled = false
	if player.fishing.state != FishingController.State.IDLE:
		player.fishing.cancel()
	var first := not Hollow.entered()
	if first:
		hud.toast("Cold air breathes out of the dark. You step into the tunnel...", "info")
		Sfx.play("cine_rise")
		await _fade_to(0.55, 1.4)
		# the mountain shakes and rocks fall behind you
		var seal := world.get_node_or_null("SealBoulders") as Node3D
		Sfx.play("cine_boom")
		var shake: Tween = _camera_shake(2.6, 0.22)
		if seal != null:
			seal.visible = true
			var i := 0
			for b in seal.get_children():
				var rest_y: float = (b as Node3D).position.y
				(b as Node3D).position.y = rest_y + 18.0
				var tw := create_tween()
				tw.tween_interval(0.12 * float(i))
				tw.tween_property(b, "position:y", rest_y, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				i += 1
		await shake.finished
		Sfx.play("thunder", 0.9)
		hud.toast("The way back is sealed by fallen rock!", "bad")
		await get_tree().create_timer(1.2).timeout
	await _fade_to(1.0, 1.0)
	Hollow.enter()
	var ap := Hollow.ARRIVAL_POS
	player.teleport(Vector3(ap.x, Terrain.height_at(ap.x, ap.y) + 1.5, ap.y), PI)
	await get_tree().create_timer(0.8).timeout
	if first:
		_title_card("THE HOLLOW DEEP", "Find a way out.")
		Sfx.play("cine_reveal")
	await _fade_to(0.0, 1.4)
	if first:
		hud.toast("Speak to the Warden on this island. The Mystery Journal (Pause menu) keeps track.", "info")
	Save.save_game(true)
	touch.enabled = true
	player.movement_enabled = true
	_busy = false


func _atlantis_enter() -> void:
	if _busy:
		return
	if not Atlantis.has_permit():
		var loc: DataTypes.Location = Data.locations[Atlantis.PERMIT]
		hud.toast("The portal is dormant. It needs the %s permit (level %d, %s) from the Fishing Guild." % [loc.name, loc.level_req, Util.money(loc.cost)], "bad")
		Sfx.play("error")
		return
	_busy = true
	touch.enabled = false
	var player := world.player
	player.movement_enabled = false
	if player.fishing.state != FishingController.State.IDLE:
		player.fishing.cancel()
	var first := not Atlantis.entered()
	Sfx.play("cine_rise")
	hud.toast("The portal hums and the world turns to water...", "info")
	await _fade_to(1.0, 1.2)
	Atlantis.enter()
	var ap := Atlantis.ARRIVAL_POS
	player.teleport(Vector3(ap.x, Terrain.height_at(ap.x, ap.y) + 1.5, ap.y), PI)
	await get_tree().create_timer(0.8).timeout
	if first:
		_title_card("SUNKEN ATLANTIS", "A city under glass.")
		Sfx.play("cine_reveal")
	await _fade_to(0.0, 1.4)
	if first:
		hud.toast("Speak to the Archivist for Atlantean technology. Four districts, four seas, new fish.", "info")
	Save.save_game(true)
	touch.enabled = true
	player.movement_enabled = true
	_busy = false


func _atlantis_exit() -> void:
	if _busy:
		return
	_busy = true
	touch.enabled = false
	var player := world.player
	player.movement_enabled = false
	if player.fishing.state != FishingController.State.IDLE:
		player.fishing.cancel()
	Sfx.play("cine_rise")
	await _fade_to(1.0, 1.0)
	Atlantis.leave()
	var vp := Atlantis.PORTAL_POS
	var face := (Terrain.VILLAGE + Vector2(0, 6) - vp).normalized()
	var out := vp + face * 5.5
	player.teleport(Vector3(out.x, Terrain.height_at(out.x, out.y) + 1.5, out.y), atan2(face.x, face.y))
	await get_tree().create_timer(0.7).timeout
	await _fade_to(0.0, 1.2)
	hud.toast("Back in Driftwood Village.", "good")
	Save.save_game(true)
	touch.enabled = true
	player.movement_enabled = true
	_busy = false


func _hollow_exit() -> void:
	if _busy:
		return
	if not Hollow.seal_open():
		hud.toast("Fallen rock blocks the tunnel. Break the Seal first.", "bad")
		Sfx.play("error")
		return
	_busy = true
	touch.enabled = false
	var player := world.player
	player.movement_enabled = false
	if player.fishing.state != FishingController.State.IDLE:
		player.fishing.cancel()
	await _fade_to(1.0, 1.0)
	Hollow.leave()
	var seal := world.get_node_or_null("SealBoulders") as Node3D
	if seal != null:
		seal.visible = false
	var fr := Hollow.mouth_front()
	player.teleport(Vector3(fr.x, Terrain.height_at(fr.x, fr.y) + 1.5, fr.y), atan2(Hollow.home_dir().x, Hollow.home_dir().y))
	await get_tree().create_timer(0.7).timeout
	await _fade_to(0.0, 1.2)
	hud.toast("Daylight. You are back on Hollowmaw Isle.", "good")
	Save.save_game(true)
	touch.enabled = true
	player.movement_enabled = true
	_busy = false


func _on_navigate(dest_id: String) -> void:
	var at := str(Game.flags.get("boat_at", "home"))
	var bname := String(world.destinations.get(at, {}).get("name", at))
	hud.toast("Course set. Board your boat at the %s dock and follow the golden line." % bname, "info")


func _board(dock: String) -> void:
	var bd: Dictionary = world.village.boat_berths.get(dock, {})
	if bd.is_empty() or not Game.owns_boat() or _busy or world.player.fishing.state != FishingController.State.IDLE:
		return
	world.player.start_boating(bd["pos"], float(bd["yaw"]))
	world.village.apply_boats(true)
	hud.toast("All aboard! Joystick steers, RUN is full speed. Press USE at a dock to park.", "info")


## Park the boat at a dock: needs that island's permit, then you step onto its pier.
func _dock(dock: String) -> void:
	var bd: Dictionary = world.village.boat_berths.get(dock, {})
	var d: Dictionary = world.destinations.get(dock, {})
	if bd.is_empty() or _busy or not world.player.boating:
		return
	var permit: String = d.get("permit", "")
	if permit != "" and not Game.has_permit(permit):
		var loc: DataTypes.Location = Data.locations.get(permit)
		hud.toast("You need the %s permit to dock here (Fishing Guild)." % (loc.name if loc != null else permit), "bad")
		Sfx.play("error")
		return
	Game.flags["boat_at"] = dock
	if str(Game.flags.get("nav", "")) == dock:
		Game.flags["nav"] = ""
		hud.toast("You arrived at %s." % String(d.get("name", dock)), "good")
	else:
		hud.toast("Boat parked at %s." % String(d.get("name", dock)), "info")
	world.player.stop_boating(bd["deck"], float(bd["yaw"]) + PI)
	world.village.apply_boats(false)
	Save.save_game(true)


func _travel(dest_id: String) -> void:
	if _busy:
		return
	var d: Dictionary = world.destinations.get(dest_id, {})
	if d.is_empty():
		return
	var permit: String = d.get("permit", "")
	var fare := Game.ferry_fare(int(d.get("fare", 0)))
	if permit != "" and not Game.has_permit(permit):
		hud.toast("You need that island's fishing permit first (Fishing Guild).", "bad")
		return
	if fare > 0 and not Game.spend(fare):
		return
	_busy = true
	touch.enabled = false
	world.player.movement_enabled = false
	Sfx.play("ferry")
	await _fade_to(1.0, 0.7)
	world.travel_to(dest_id)
	await get_tree().create_timer(0.6).timeout
	await _fade_to(0.0, 0.7)
	hud.toast("Welcome to %s." % String(d["name"]), "info")
	Save.save_game(true)
	touch.enabled = true
	world.player.movement_enabled = true
	_busy = false


func _quit_to_menu() -> void:
	Save.save_game(true)
	Game.in_game = false
	Clock.running = false
	Save.autosave_enabled = false
	touch.release_all()
	quit_to_menu.emit()
