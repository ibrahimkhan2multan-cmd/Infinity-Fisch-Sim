extends Node
## End-to-end playthrough of the real main scene using simulated touch input.
##   godot --headless --path game res://tests/e2e_play.tscn
## With a rendering driver and `-- /some/dir` it also writes screenshots.
## Exit code 1 if any check fails.

var checks := 0
var failures: Array[String] = []
var shots_dir := ""
var main: Node
var session: GameSession


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		print("  FAIL: ", msg)
	else:
		print("  ok:   ", msg)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name: String) -> void:
	if shots_dir == "":
		return
	await frames(3)
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	img.save_png("%s/%s.png" % [shots_dir, name])


func touch(pos: Vector2, pressed: bool, idx := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = pressed
	get_viewport().push_input(e, true)  # already in viewport coordinates


func drag(pos: Vector2, rel: Vector2, idx := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = rel
	get_viewport().push_input(e, true)  # already in viewport coordinates


func _ready() -> void:
	# software rendering (screenshot runs) is much slower than headless
	get_tree().create_timer(300.0 if OS.get_cmdline_user_args().is_empty() else 900.0).timeout.connect(func():
		print("WATCHDOG: e2e timed out")
		get_tree().quit(2))
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		shots_dir = args[0]
		DirAccess.make_dir_recursive_absolute(shots_dir)
	_run()


func _run() -> void:
	await get_tree().process_frame
	# clean slate: no leftover save from a previous run
	Save.delete_save()
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	get_tree().root.add_child(main)
	await frames(5)

	print("== main menu")
	var menu := _find(main, "MainMenu")
	check(menu != null, "main menu is shown")
	await shot("01_menu")
	menu.new_game.emit()

	print("== loading + world build")
	var waited := 0
	while not Game.in_game and waited < 600:
		await get_tree().process_frame
		waited += 1
	check(Game.in_game, "world built and game running (%d frames)" % waited)
	session = main.get_node("Session")
	check(session != null and session.world != null, "session + world exist")
	await frames(10)
	var player: Player = session.world.player
	await shot("02_hud_village")

	print("== joystick moves the player")
	var start := player.global_position
	var cam_pos := Vector2(200, 560)
	touch(cam_pos, true, 1)
	await frames(2)
	drag(cam_pos + Vector2(0, -80), Vector2(0, -80), 1)
	await frames(45)
	var moved := player.global_position.distance_to(start)
	check(moved > 1.5, "dragging the joystick walks the player (moved %.1f m)" % moved)
	await shot("03_walking")
	touch(cam_pos + Vector2(0, -80), false, 1)
	await frames(5)
	check(session.touch.joystick_vector() == Vector2.ZERO, "releasing the stick stops movement")

	print("== camera drag")
	var yaw0 := player.cam_yaw
	touch(Vector2(900, 300), true, 2)
	drag(Vector2(960, 300), Vector2(60, 0), 2)
	touch(Vector2(960, 300), false, 2)
	await frames(2)
	check(absf(player.cam_yaw - yaw0) > 0.01, "dragging the right side turns the camera")

	print("== swimming: walk from the bank into the lake")
	var bank := Vector3(30, 6.2, -26)
	player.teleport(bank, 0.0)    # facing -Z, towards the lake centre
	player.cam_yaw = 0.0
	await frames(20)
	check(not player.swimming, "standing on the bank is not swimming")
	var stick := Vector2(200, 560)
	touch(stick, true, 1)
	await frames(2)
	drag(stick + Vector2(0, -80), Vector2(0, -80), 1)
	var w := 0
	while not player.swimming and w < 900:
		await get_tree().process_frame
		w += 1
	check(player.swimming, "walking into deep water starts swimming (%d frames)" % w)
	await frames(30)
	await shot("03b_swimming")
	var lvl := Terrain.water_level_at(player.global_position.x, player.global_position.z)
	check(lvl != -INF and absf(player.global_position.y - (lvl - 1.0)) < 0.8,
		"swimmer floats at the surface (y %.2f, water %.2f)" % [player.global_position.y, lvl])
	var z0 := player.global_position.z
	w = 0
	while player.global_position.z > Terrain.LAKE_C.y + 4.0 and w < 1500:
		await get_tree().process_frame
		w += 1
	check(player.global_position.z < z0 - 5.0 and Terrain.passable(player.global_position.x, player.global_position.z),
		"keeps swimming across the lake (z %.1f -> %.1f)" % [z0, player.global_position.z])
	touch(stick + Vector2(0, -80), false, 1)
	await frames(5)
	player.teleport(Vector3(30, 6.2, -26), 0.0)
	await frames(10)
	check(not player.swimming, "back on the bank the swim state ends")

	print("== no one-way traps: swim into the steep east bank and climb out")
	player.teleport(Vector3(46, 0.6, -70), 0.0)
	player.cam_yaw = -PI * 0.5   # joystick forward = +X, towards the bank
	await frames(20)
	touch(stick, true, 1)
	await frames(2)
	drag(stick + Vector2(0, -80), Vector2(0, -80), 1)
	w = 0
	var out := false
	while w < 1500:
		await get_tree().process_frame
		w += 1
		var gp := player.global_position
		if not player.swimming and player.is_on_floor() and Terrain.water_level_at(gp.x, gp.z) == -INF and gp.x > 52.0:
			out = true
			break
	touch(stick + Vector2(0, -80), false, 1)
	check(out, "climbs out of the lake onto the cliff-like bank (x %.1f, y %.1f, %d frames)" % [player.global_position.x, player.global_position.y, w])
	player.cam_yaw = 0.0

	print("== fishing from the pier with touch buttons")
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)
	var btn := session.touch.action_btn
	var c := btn.center()
	var fishing := player.fishing
	# give plenty of bait and a quick bite so the run is short
	Game.baits["worm"] = 20
	Game.bait = "worm"
	touch(c, true, 3)
	await frames(3)
	check(fishing.state == FishingController.State.CHARGING, "holding CAST starts charging")
	await frames(20)
	await shot("04_charging")
	fishing.message.connect(func(t: String, k: String): print("    [msg] ", t))
	print("    aim=", player.aim_dir(), " pos=", player.global_position, " power=", fishing.power, " range=", Game.fishing_stat("range"))
	touch(c, false, 3)
	await frames(3)
	check(fishing.state == FishingController.State.CASTING or fishing.state == FishingController.State.WAITING,
		"releasing CAST throws the line")
	waited = 0
	while fishing.state != FishingController.State.WAITING and waited < 200:
		await get_tree().process_frame
		waited += 1
	check(fishing.state == FishingController.State.WAITING, "bobber landed in water")
	check(fishing.water_type != "", "cast hit a water type: " + fishing.water_type)
	fishing._wait_left = 0.2
	waited = 0
	while fishing.state != FishingController.State.BITE and waited < 200:
		await get_tree().process_frame
		waited += 1
	check(fishing.state == FishingController.State.BITE, "a fish bites")
	await shot("05_bite")
	var fish_before: int = Game.fish.size()
	touch(c, true, 3)
	await frames(2)
	check(fishing.state == FishingController.State.REELING, "tapping HOOK starts the reel minigame")
	# hold / release like a player would, using the real button
	var t := 0
	while fishing.state == FishingController.State.REELING and t < 3000:
		var mg := fishing.minigame
		var want_hold := mg != null and (mg.bar_pos + mg.bar_vel * 0.18) < mg.fish_pos
		if want_hold != session.touch.action_btn.is_down:
			if want_hold:
				touch(c, true, 3)
			else:
				touch(c, false, 3)
		if t == 120:
			await shot("06_reeling")
		await get_tree().process_frame
		t += 1
	touch(c, false, 3)
	await frames(3)
	var caught: bool = Game.fish.size() > fish_before or Game.stats.get("caught", 0) > 0 or fishing.state == FishingController.State.RESULT
	check(fishing.state in [FishingController.State.RESULT, FishingController.State.IDLE],
		"reel minigame finished (state %d, frames %d)" % [fishing.state, t])
	if caught:
		check(Game.fish.size() > fish_before, "the catch is in the backpack")
		await shot("07_catch_popup")
	else:
		print("  (fish escaped this time - minigame is skill based; not a failure)")
	await frames(200)

	print("== auto fishing")
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)
	Game.fish.clear()
	var auto_rarities: Array[int] = []
	var auto_cb := func(ok: bool, f: Dictionary, _new: bool):
		if ok and not f.is_empty():
			auto_rarities.append(Data.fish[f["sp"]].rarity)
	fishing.catch_finished.connect(auto_cb)
	var ab := session.touch.auto_btn
	touch(ab.center(), true, 4)
	await frames(2)
	touch(ab.center(), false, 4)
	await frames(2)
	check(fishing.auto, "tapping AUTO starts auto fishing")
	check(ab.text == "STOP", "the AUTO button turns into STOP")
	Engine.time_scale = 3.0
	waited = 0
	while auto_rarities.size() < 2 and waited < 9000:
		await get_tree().process_frame
		waited += 1
	Engine.time_scale = 1.0
	check(auto_rarities.size() >= 1, "auto fishing catches fish by itself (%d catches, %d frames)" % [auto_rarities.size(), waited])
	var cap := FishLogic.auto_rarity_cap(Game.fishing_stat("luck"))
	var over := auto_rarities.filter(func(r): return r > cap)
	check(over.is_empty(), "auto catches never exceed the rarity cap %d: %s" % [cap, str(auto_rarities)])
	check(Game.fish.size() >= 1, "auto-caught fish land in the backpack")
	touch(ab.center(), true, 4)
	await frames(2)
	touch(ab.center(), false, 4)
	await frames(3)
	check(not fishing.auto and fishing.state == FishingController.State.IDLE, "tapping STOP ends auto fishing")
	# walking away also ends it
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(5)
	fishing.set_auto(true)
	check(fishing.auto, "auto fishing can be restarted")
	touch(Vector2(200, 560), true, 5)
	await frames(2)
	drag(Vector2(200, 480), Vector2(0, -80), 5)
	await frames(6)
	touch(Vector2(200, 480), false, 5)
	check(not fishing.auto, "moving the joystick cancels auto fishing")
	fishing.catch_finished.disconnect(auto_cb)
	await frames(60)

	print("== treasure chest in the world")
	var chest_pos := Vector3(32, Terrain.height_at(32.0, 25.0) + 0.2, 28.5)
	player.teleport(chest_pos, 0.0)
	await frames(25)
	var near_it: Interactable = player.nearest
	check(near_it != null and near_it.action == "chest", "standing by a chest offers 'Open treasure chest'")
	var money_before: int = Game.money
	session.world.interact(near_it)
	await frames(5)
	check(Game.chest_is_open("c01") and Game.money > money_before, "opening the chest pays out (+$%d)" % (Game.money - money_before))
	check(not session.world.pois.chest_nodes["c01"].get_node("Beam").visible, "the light beam disappears once opened")
	await shot("chest_opened")
	for poi in [["farm", Vector3(85, 0, 38), PI], ["lighthouse", Vector3(70, 0, 80), PI], ["camp", Vector3(126, 0, -62), 0.0], ["ruins", Vector3(-84, 0, -11), 0.0]]:
		var pp: Vector3 = poi[1]
		player.teleport(Vector3(pp.x, Terrain.height_at(pp.x, pp.z) + 0.3, pp.z), poi[2])
		await frames(40)
		await shot("poi_" + poi[0])
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== every island has every shop")
	var need := ["shop_tackle", "shop_general", "guild", "hatchery", "kitchen", "factory", "rest", "market", "crate", "ferry"]
	for isl in [["Stilt Village", Terrain.BOG], ["Coral Atoll Outpost", Terrain.CORAL], ["Frostfin Outpost", Terrain.FROST], ["Trench Platform", Terrain.TRENCH], ["Ember Isle Camp", Terrain.EMBER]]:
		var ic: Vector2 = isl[1]
		var have := {}
		var doors: Array[Interactable] = []
		for ch in session.world.get_children():
			if ch is Interactable and ch.action != "board" and ch.action != "dock" and Vector2(ch.position.x, ch.position.z).distance_to(ic) < 85.0:
				have[ch.action] = true
				doors.append(ch)
		var missing: Array = need.filter(func(a): return not have.has(a))
		check(missing.is_empty(), "%s has all services (missing: %s)" % [isl[0], str(missing)])
		# walk to each door: it must stand on dry, walkable ground and be offered by the player's sensor
		var reachable := 0
		for it in doors:
			if Terrain.walkable(it.position.x, it.position.z) and it.position.y > Terrain.height_at(it.position.x, it.position.z) - 0.5:
				reachable += 1
		check(reachable == doors.size(), "%s: every service point is on walkable ground (%d/%d)" % [isl[0], reachable, doors.size()])
		var tk: Interactable = null
		for it in doors:
			if it.action == "shop_tackle":
				tk = it
		if tk != null:
			player.teleport(Vector3(tk.position.x, Terrain.height_at(tk.position.x, tk.position.z) + 0.3, tk.position.z), 0.0)
			await frames(25)
			var ni: Interactable = player.nearest
			check(ni != null and ni.action == "shop_tackle", "%s: standing at the tackle shop door offers the shop" % isl[0])
			session.world.interact(ni)
			await frames(6)
			check(session.is_panel_open(), "%s: the tackle shop panel opens" % isl[0])
			(session.panels["tackle"] as PanelBase).close_panel()
			await frames(6)
		player.teleport(Vector3(ic.x, Terrain.height_at(ic.x, ic.y) + 3.0, ic.y + 8.0), PI)
		await frames(40)
		await shot("island_" + str(isl[0]).to_lower().replace(" ", "_"))
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== Longer Pier extends every pier")
	var vb = session.world.village
	var segs: Array = vb.pier_ext
	var piers_hit := {}
	for e in segs:
		var rt: Node3D = e["root"]
		piers_hit[str((rt.position * Vector3(1, 0, 1)).snappedf(0.1))] = true
	check(segs.size() > Data.upgrades["pier"].max_level, "lake and island docks have extension segments too (%d segments)" % segs.size())
	var was: int = Game.upgrade_level("pier")
	var before_walk := 0
	for e in segs:
		var rt2: Node3D = e["root"]
		var mid := rt2.global_position + Vector3(0, 0, 0)
		var f := Vector3(sin(rt2.rotation.y), 0, cos(rt2.rotation.y)) * 8.0
		if Terrain.walkable(mid.x + f.x, mid.z + f.z) and Terrain.on_walk_zone(mid.x + f.x, mid.z + f.z):
			before_walk += 1
	Game.upgrades["pier"] = 0
	vb.apply_pier_upgrades()
	var visible_0 := 0
	for e in segs:
		if (e["root"] as Node3D).visible:
			visible_0 += 1
	check(visible_0 == 0, "at level 0 no extension is visible")
	Game.upgrades["pier"] = 4
	vb.apply_pier_upgrades()
	var ok_walk := 0
	var deeper := 0
	for e in segs:
		var rt3: Node3D = e["root"]
		var f3 := Vector3(sin(rt3.rotation.y), 0, cos(rt3.rotation.y)) * 8.0
		var cx: float = rt3.position.x + f3.x
		var cz: float = rt3.position.z + f3.z
		if rt3.visible and Terrain.on_walk_zone(cx, cz):
			ok_walk += 1
		if Terrain.depth_quality(cx + f3.x * 0.1, cz + f3.z * 0.1) >= 0.0:
			deeper += 1
	check(ok_walk == segs.size(), "at level 4 every extension is visible and walkable (%d/%d)" % [ok_walk, segs.size()])
	Game.upgrades["pier"] = 1
	vb.apply_pier_upgrades()
	var vis1 := 0
	for e in segs:
		if (e["root"] as Node3D).visible:
			vis1 += 1
	check(vis1 > 0 and vis1 < segs.size(), "level 1 shows only the first segment of each pier (%d of %d)" % [vis1, segs.size()])
	Game.upgrades["pier"] = was
	vb.apply_pier_upgrades()

	print("== island mystery in the world")
	Mystery.reset_waits()
	var pois = session.world.pois
	# the hermit
	var hp: Vector2 = Mystery.HERMIT_POS
	player.teleport(Vector3(hp.x + 1.0, Terrain.height_at(hp.x, hp.y) + 0.4, hp.y + 1.0), 0.0)
	await frames(25)
	var hn: Interactable = player.nearest
	check(hn != null and hn.action == "hermit", "next to Hermit Orrin you can speak with him")
	session.world.interact(hn)
	await frames(6)
	check(session.is_panel_open() and session.panels["mystery"].visible, "speaking opens the mystery panel")
	check(session.panels["mystery"].content.get_child_count() >= 2, "the hermit offers to begin")
	await shot("mystery_hermit")
	session.panels["mystery"].close_panel()
	await frames(4)
	# each rune stone, answered through the same path the buttons use
	for k in Mystery.KEYS:
		var sp: Vector2 = Mystery.STONES[k]["pos"]
		player.teleport(Vector3(sp.x, Terrain.height_at(sp.x, sp.y) + 0.4, sp.y + 2.4), 0.0)
		await frames(25)
		var sn: Interactable = player.nearest
		check(sn != null and sn.action == "stone" and str(sn.data.get("id")) == k, "the %s stone can be examined" % k)
		session.world.interact(sn)
		await frames(6)
		check(session.is_panel_open() and session.panels["mystery"].content.get_child_count() >= 6, "the %s stone shows its question and four answers" % k)
		if k == "sun":
			await shot("mystery_stone")
		session.panels["mystery"].close_panel()
		await frames(4)
		Mystery.answer_stone(k, (Mystery.stone_answer_index(k) + 1) % 4)
		check(not Mystery.has_key(k), "a wrong answer in the world gives no key")
		Mystery.reset_waits()
		Mystery.answer_stone(k, Mystery.stone_answer_index(k))
		check(Mystery.has_key(k), "the right answer gives the %s key" % k)
	await frames(4)
	# keyholes are hidden until the hermit's verses are solved
	check(not pois._holes["ruins"].visible, "keyholes are hidden before the verses are solved")
	for k in Mystery.KEYS:
		Mystery.answer_hermit(k, Mystery.hermit_answer_index(k))
	await frames(4)
	check(pois._holes["ruins"].visible and pois._holes["farm"].visible, "keyholes appear after the verses")
	for h in ["lighthouse", "ruins", "camp"]:
		var hpos: Vector2 = Mystery.HOLES[h]["pos"]
		player.teleport(Vector3(hpos.x, Terrain.height_at(hpos.x, hpos.y) + 0.4, hpos.y + 1.2), 0.0)
		await frames(25)
		var kh: Interactable = player.nearest
		check(kh != null and kh.action == "keyhole" and str(kh.data.get("id")) == h, "the %s keyhole can be used" % h)
		session.world.interact(kh)
		await frames(4)
	check(Mystery.vault_open() and pois.chest_nodes["vault"].visible, "a vault rises after the third key")
	await frames(10)
	var vp: Vector2 = Mystery.VAULT_POS
	player.teleport(Vector3(vp.x, Terrain.height_at(vp.x, vp.y) + 0.4, vp.y + 1.4), 0.0)
	await frames(25)
	await shot("mystery_vault")
	var vn: Interactable = player.nearest
	check(vn != null and vn.action == "vault", "next to the vault you can open it")
	session.world.interact(vn)
	await frames(5)
	check(Game.rod == "relic_rod" and Game.owned_rods.has("relic_rod"), "opening the vault gives and equips the relic rod")
	check(Mystery.done(), "mystery solved")
	var gear_inv: PanelBase = session.panels["inventory"]
	gear_inv.tab = 1
	gear_inv.refresh()
	await frames(3)
	check(gear_inv.content.get_child_count() > 3, "Gear tab shows the relic rod")
	# put the starter rod back for the rest of the test
	Game.rod = "twig_rod"
	Game.equipment_changed.emit()
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== boat: buy, board, sail, dock, course line")
	Game.money = maxi(Game.money, 5000)
	Game.flags.erase("boat")
	Game.flags["boat_at"] = "home"
	var money0: int = Game.money
	var vb2 = session.world.village
	check(not Game.owns_boat(), "no boat before buying")
	check(Game.buy_boat() and Game.owns_boat() and money0 - Game.money == 2000, "the boat costs 2000")
	vb2.apply_boats()
	await frames(3)
	check(vb2.boat_berths.size() == session.world.destinations.size(), "every dock has a berth (%d)" % vb2.boat_berths.size())
	var home_b: Dictionary = vb2.boat_berths["home"]
	check((home_b["node"] as Node3D).visible, "the moored boat appears once you own one")
	player.teleport(home_b["deck"], 0.0)
	await frames(30)
	var bn: Interactable = player.nearest
	check(bn != null and bn.action == "board", "next to the boat you can board it")
	var shore_pos: Vector3 = player.global_position
	session.world.interact(bn)
	await frames(5)
	check(player.boating and not (home_b["node"] as Node3D).visible, "boarding starts sailing and un-moors the boat")
	var save_pos: Array = player.get_save_position()
	check(Vector2(save_pos[0], save_pos[2]).distance_to(Vector2(home_b["pos"].x, home_b["pos"].z)) > 2.0, "while sailing, the saved position stays on land")
	# sail forward
	var p_start := player.global_position
	Input.action_press("move_forward")
	await frames(120)
	Input.action_release("move_forward")
	var sailed := Vector2(player.global_position.x - p_start.x, player.global_position.z - p_start.z).length()
	check(sailed > 8.0, "the boat sails forward (%.1f m)" % sailed)
	check(Terrain.height_at(player.global_position.x, player.global_position.z) < -1.0 and absf(player.global_position.y - 0.2) < 1.0, "the boat floats on the sea")
	# casting is blocked while sailing
	player.fishing.press_cast()
	check(player.fishing.state == FishingController.State.IDLE, "you cannot cast while sailing")
	# the shore stops the boat: steer straight at the Mangrove Bog island
	var bog_dir := (Terrain.BOG - Vector2(-20, 100)).normalized()
	var start2 := Terrain.BOG - bog_dir * 110.0
	player.global_position = Vector3(start2.x, 0.2, start2.y)
	player.velocity = Vector3.ZERO
	player.cam_yaw = atan2(-bog_dir.x, -bog_dir.y)
	player._boat_yaw = player.cam_yaw
	Engine.time_scale = 2.0
	Input.action_press("move_forward")
	await frames(420)
	Input.action_release("move_forward")
	Engine.time_scale = 1.0
	var boat_xz := Vector2(player.global_position.x, player.global_position.z)
	check(boat_xz.distance_to(Terrain.BOG) > 25.0 and Terrain.height_at(boat_xz.x, boat_xz.y) < -0.3, "the boat stops at the shore (%.0f m from the island centre)" % boat_xz.distance_to(Terrain.BOG))
	check(boat_xz.distance_to(Terrain.BOG) < 90.0, "and it did sail towards the island")
	# course line
	Game.flags["nav"] = "ember"
	await frames(6)
	check(session.world.nav.active and session.world.nav._mm.visible_instance_count > 0, "a golden line is drawn towards the chosen island")
	check(session.world.nav.status.begins_with("Ember Isle Camp"), "the course text names the island (%s)" % session.world.nav.status)
	# docking needs the island's permit
	var emb: Dictionary = vb2.boat_berths["ember"]
	player.global_position = emb["pos"] + Vector3(0, 0.2, 0)
	player.velocity = Vector3.ZERO
	await frames(25)
	var dn: Interactable = player.nearest
	check(dn != null and dn.action == "dock" and dn.prompt == "Dock the boat here", "near a dock you can park the boat")
	Game.permits.erase("ember_isle")
	session.world.interact(dn)
	await frames(4)
	check(player.boating, "without the Ember Isle permit you cannot dock")
	Game.permits.append("ember_isle")
	session.world.interact(dn)
	await frames(10)
	check(not player.boating and Game.flags.get("boat_at") == "ember", "with the permit the boat docks at Ember Isle")
	check(player.global_position.distance_to(emb["deck"]) < 6.0, "you step onto the pier")
	check(str(Game.flags.get("nav", "")) == "", "arriving clears the course line")
	check((emb["node"] as Node3D).visible and not (home_b["node"] as Node3D).visible, "the boat is now parked at Ember Isle")
	# the free ferry also works from the boat and ends sailing
	player.start_boating(emb["pos"], emb["yaw"])
	await frames(3)
	session.world.travel_to("home")
	await frames(5)
	check(not player.boating, "an instant ferry trip ends sailing")
	# ferry panel: navigate + instant buttons for boat owners
	var fp: PanelFerry = session.panels["ferry"]
	fp.open_panel(0)
	await frames(5)
	var texts: Array = []
	var stack: Array = [fp.content]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is Button:
			texts.append((nd as Button).text)
		stack.append_array(nd.get_children())
	check(texts.has("Navigate") and texts.has("Instant"), "the ferry panel offers Navigate and Instant for boat owners")
	fp.close_panel()
	await frames(3)
	Game.flags["nav"] = ""
	Game.flags["boat_at"] = "home"
	vb2.apply_boats()
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== panels")
	for name in ["inventory", "collection", "tackle", "general", "market", "hatchery", "kitchen", "factory", "guild", "ferry", "settings", "pause"]:
		session.open_panel(name)
		await frames(4)
		var p: PanelBase = session.panels[name]
		check(p.visible and p.content.get_child_count() > 0, "panel '%s' opens with content" % name)
		check(not session.touch.enabled, "touch controls are disabled while '%s' is open" % name)
		await shot("panel_" + name)
		p.close_panel()
		await frames(2)
		check(session.touch.enabled, "touch controls return after closing '%s'" % name)

	print("== buying through the UI path")
	Game.money = 5000
	var ing_before: int = 0
	for k in Game.ingredients:
		ing_before += int(Game.ingredients[k])
	var general: PanelShop = session.panels["general"]
	session.open_panel("general")
	await frames(3)
	var pressed := _press_first(general.content, "$")
	check(pressed, "found a buy button in the general store")
	await frames(3)
	var ing_after: int = 0
	for k in Game.ingredients:
		ing_after += int(Game.ingredients[k])
	check(ing_after > ing_before and Game.money < 5000, "pressing a shop button really buys and charges money")
	general.close_panel()
	await frames(2)

	print("== charms through the UI")
	Game.money = 5000
	var tackle: PanelShop = session.panels["tackle"]
	session.open_panel("tackle")
	await frames(2)
	tackle.tab = 2
	tackle.refresh()
	await frames(3)
	var charms_before: int = Game.charms_owned.size()
	var luck_before: float = Game.fishing_stat("luck")
	check(_press_first(tackle.content, "$"), "found a buy button on the Charms tab")
	await frames(3)
	check(Game.charms_owned.size() == charms_before + 1, "pressing Buy on a charm really buys it")
	check(Game.fishing_stat("luck") > luck_before or Game.fishing_stat("calm") > 0.0, "the bought charm is active")
	await shot("panel_charms")
	tackle.close_panel()
	await frames(2)
	session.open_panel("inventory")
	await frames(3)
	var inv: PanelBase = session.panels["inventory"]
	inv.tab = 1   # Gear
	inv.refresh()
	await frames(3)
	check(inv.content.get_child_count() > 3, "Gear tab lists rods, bait and charms")
	await shot("panel_inventory_charms")
	inv.close_panel()
	await frames(2)

	print("== rest, save and reload")
	var day0: int = Clock.day
	session._rest()
	await get_tree().create_timer(2.6).timeout
	check(Clock.day > day0 or Clock.hour == 6.0, "resting skips to morning")
	check(Save.has_save(), "resting writes a save file")
	var money_saved: int = Game.money
	var level_saved: int = Game.level
	Game.money = 1
	check(Save.load_game(), "save loads")
	check(Game.money == money_saved and Game.level == level_saved, "money and level survive the save round-trip")

	print("== ferry travel")
	Game.add_money(2000)
	Game.level = maxi(Game.level, 10)
	if not Game.permits.has("mangrove"):
		Game.permits.append("mangrove")
	var before_pos := player.global_position
	session._travel("bog")
	await get_tree().create_timer(2.4).timeout
	check(player.global_position.distance_to(before_pos) > 100.0, "ferry moved the player to the island")
	await shot("08_island")

	print("== back to the main menu")
	session._quit_to_menu()
	await frames(5)
	check(not Game.in_game, "leaving the session stops the game loop")
	check(_find(main, "MainMenu") != null, "main menu is back")

	print("== rejoin where you left off (island pier)")
	# go back to the island, stand on its pier, leave and Continue
	await main._begin(false)
	await frames(10)
	var sess2: GameSession = main._session
	check(sess2 != null and sess2.world.player != null, "Continue rebuilds the world")
	var bog_c := Terrain.BOG
	var d_after: float = Vector2(sess2.world.player.global_position.x, sess2.world.player.global_position.z).distance_to(bog_c)
	check(d_after < 90.0, "after Continue you are still on the island you left (%.0f m from its centre)" % d_after)
	var bd: Dictionary = sess2.world.destinations["bog"]
	var bp: Vector3 = bd["pos"]
	var hd := (Vector2(-20, 100) - bog_c).normalized()
	var pier_pt := Vector2(bp.x, bp.z) + hd * 9.5
	sess2.world.player.teleport(Vector3(pier_pt.x, 2.6, pier_pt.y), 0.0)
	await frames(40)
	check(Terrain.on_walk_zone(sess2.world.player.global_position.x, sess2.world.player.global_position.z), "standing on the island pier")
	sess2._quit_to_menu()
	await frames(5)
	await main._begin(false)
	await frames(10)
	var p3: Vector3 = main._session.world.player.global_position
	check(Vector2(p3.x, p3.z).distance_to(Vector2(pier_pt.x, pier_pt.y)) < 3.0, "rejoining puts you back on that island pier (%.1f, %.1f)" % [p3.x, p3.z])
	main._session._quit_to_menu()
	await frames(5)

	print("")
	print("E2E checks: %d  failures: %d" % [checks, failures.size()])
	for m in failures:
		print("  - ", m)
	Save.delete_save()
	get_tree().quit(1 if failures.size() > 0 else 0)


func _find(node: Node, cls: String) -> Node:
	for c in node.get_children():
		if c.get_script() != null and (c.get_script() as GDScript).get_global_name() == cls:
			return c
	return null


## Emulates a tap on the first enabled button whose text contains `needle`.
func _press_first(node: Node, needle: String) -> bool:
	if node is Button and not (node as Button).disabled and (node as Button).text.contains(needle):
		(node as Button).pressed.emit()
		return true
	for c in node.get_children():
		if _press_first(c, needle):
			return true
	return false
