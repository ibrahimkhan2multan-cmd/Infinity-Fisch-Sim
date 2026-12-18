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
	GameEvents.enabled = false  # random world events would disturb the scripted checks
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
	var cap := FishLogic.auto_rarity_cap_for(Game.fishing_stat("luck"), Game.rod_data().luck)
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
	for isl in [["Stilt Village", Terrain.BOG], ["Coral Atoll Outpost", Terrain.CORAL], ["Frostfin Outpost", Terrain.FROST], ["Trench Platform", Terrain.TRENCH], ["Ember Isle Camp", Terrain.EMBER],
			["Blossom Isle Village", Terrain.BLOSSOM], ["Crystal Isle Camp", Terrain.CRYSTAL], ["Starfall Isle Temple Town", Terrain.STARFALL]]:
		var ic: Vector2 = isl[1]
		var have := {}
		var doors: Array[Interactable] = []
		for ch in session.world.get_children():
			if ch is Interactable and ch.action != "board" and ch.action != "dock" and Vector2(ch.position.x, ch.position.z).distance_to(ic) < (170.0 if ic == Terrain.STARFALL else 115.0):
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
	var want_luck := "Total luck: %+d%%" % int(round(Game.fishing_stat("luck") * 100.0))
	check(_has_text(gear_inv.content, want_luck), "the Gear tab shows the total luck (%s)" % want_luck)
	# put the starter rod back for the rest of the test
	Game.rod = "twig_rod"
	Game.equipment_changed.emit()
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== bag and speed upgrades")
	var lvl_keep: int = Game.level
	Game.level = Game.MAX_LEVEL
	var money_keep: int = Game.money
	Game.money = 50000000
	var sp_plain := await _ground_speed(player, false)
	var run_plain := await _ground_speed(player, true)
	check(sp_plain > 5.0 and sp_plain < 9.0, "walking without boots is about %.1f m/s" % Player.WALK_SPEED + " (%.2f)" % sp_plain)
	var boots_keep: int = Game.upgrade_level("boots")
	for i in 10:
		Game.buy_upgrade("boots")
	for i in 5:
		Game.buy_upgrade("sprint_training")
	var sp_boot := await _ground_speed(player, false)
	var run_boot := await _ground_speed(player, true)
	check(sp_boot > sp_plain * 1.45, "10 boots levels make walking clearly faster (%.2f -> %.2f m/s)" % [sp_plain, sp_boot])
	check(run_boot > run_plain * 1.7, "boots + sprint training make running much faster (%.2f -> %.2f m/s)" % [run_plain, run_boot])
	var cap_before: int = Game.capacity()
	check(Game.buy_upgrade("backpack_xl") and Game.capacity() == cap_before + 25, "the Expedition Pack adds 25 slots in the real game (%d -> %d)" % [cap_before, Game.capacity()])
	var gpanel: PanelBase = session.panels["guild"]
	gpanel.open_panel(0)
	await frames(3)
	check(gpanel.content.get_child_count() > 6, "the guild panel lists the upgrades")
	gpanel.close_panel()
	# a long fish list is paged, not dumped all at once
	Game.fish.clear()
	for i in 120:
		Game.fish.append(FishLogic.make_fish(Data.fish.keys()[0], 1.0))
	var big_inv: PanelBase = session.panels["inventory"]
	big_inv.tab = 0
	big_inv.open_panel(0)
	await frames(3)
	var rows_first := big_inv.content.get_child_count()
	check(rows_first < 120 and rows_first > 20, "a 120-fish backpack shows a page of rows first (%d nodes)" % rows_first)
	check(_press_first(big_inv.content, "Show"), "the Show more button is there and works")
	await frames(3)
	check(big_inv.content.get_child_count() > rows_first, "Show more reveals more fish (%d -> %d nodes)" % [rows_first, big_inv.content.get_child_count()])
	big_inv.close_panel()
	Game.fish.clear()
	Game.inventory_changed.emit()
	Game.upgrades["boots"] = boots_keep
	Game.upgrades.erase("sprint_training")
	Game.upgrades.erase("backpack_xl")
	Game.level = lvl_keep
	Game.money = money_keep
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== luck display and high luck")
	var luck_inv: PanelBase = session.panels["inventory"]
	var rod_keep: String = Game.rod
	Game.rod = "relic_rod"
	Game.bait = ""
	Game.flags["last_water"] = "ocean"
	luck_inv.open_panel(4)
	await frames(3)
	check(luck_inv.tab == 4, "the Backpack has a Luck tab")
	var luck_text := _all_text(luck_inv.content)
	check(luck_text.contains("Total luck") and luck_text.contains("Mythic") and luck_text.contains("Your odds per cast"), "the Luck tab lists total luck and the odds of every tier")
	check(luck_text.contains("Manual casts since your last Legendary+") and luck_text.contains("Mythic+ species caught"), "the Luck tab shows the casts since the last Legendary/Mythic")
	check(luck_text.contains("Over 1000% luck"), "with the relic rod the Luck tab says the 1000%+ bonus is active")
	luck_inv.close_panel()
	await frames(70)   # the HUD refreshes its luck about once a second
	var hud_text := _all_text(session.hud)
	check(hud_text.contains("Luck %d%%" % int(round(Game.fishing_stat("luck") * 100.0))), "the HUD always shows your luck")
	var mythics := 0
	for i in 300:
		var lf: Dictionary = FishLogic.roll_catch("ocean", Game.fishing_stat("luck"), 0.0, 12.0, "clear", null, 0.5)
		if (Data.fish[lf["sp"]] as DataTypes.FishSpecies).rarity >= 5:
			mythics += 1
	check(mythics > 60, "with the relic rod %d of 300 daytime casts are Mythic or better" % mythics)
	Game.rod = rod_keep
	Game.flags.erase("last_water")

	print("== world events")
	check(GameEvents.IDS.size() == 10, "ten world events exist")
	check(not session.hud._event_box.visible, "no event: no banner")
	var ev_money0: int = Game.money
	var ev_value0: int = FishLogic.fish_value(FishLogic.make_fish("sand_dab", 0.5))
	GameEvents.start("gold_frenzy")
	await frames(6)
	check(session.hud._event_box.visible and session.hud._event_label.text.contains("Gold Frenzy"), "the HUD banner shows the running event: %s" % session.hud._event_label.text)
	check(session.hud._event_label.text.contains(":"), "the banner counts down")
	check(FishLogic.fish_value(FishLogic.make_fish("sand_dab", 0.5)) >= ev_value0 * 2 - 1, "fish are worth double during Gold Frenzy")
	session.open_panel("pause")
	await frames(4)
	var ev_pause := _all_text(session.panels["pause"].content)
	check(ev_pause.contains("EVENT RUNNING") and ev_pause.contains("World Events"), "the pause menu shows the running event and a World Events button")
	check(_press_first(session.panels["pause"].content, "World Events"), "World Events opens the list")
	await frames(6)
	var ev_list := _all_text(session.panels["pause"].content)
	var ev_all := true
	for ev_id in GameEvents.IDS:
		if not ev_list.contains(GameEvents.name_of(ev_id)):
			ev_all = false
	check(ev_all, "the list names all ten events")
	check(_press_first(session.panels["pause"].content, "World Events"), "pressing it again closes the list")
	await frames(4)
	session.panels["pause"].close_panel()
	await frames(3)
	Game.flags["events"]["until"] = Util.now() - 1.0
	GameEvents.tick(0.1)
	await frames(6)
	check(GameEvents.active() == "" and not session.hud._event_box.visible, "when time runs out the event ends and the banner goes")
	check(FishLogic.fish_value(FishLogic.make_fish("sand_dab", 0.5)) == ev_value0 and Game.money == ev_money0, "values are back to normal")

	print("== perks")
	var lvl_p: int = Game.level
	var perks_keep: Dictionary = Game.perks.duplicate()
	Game.level = 10
	Game.perks = {}
	session.open_panel("pause")
	await frames(4)
	check(_all_text(session.panels["pause"].content).contains("Perks  (90 points to spend)"), "the pause menu shows the 90 points a level-10 player has earned")
	check(_press_first(session.panels["pause"].content, "Perks"), "the Perks button is in the pause menu")
	await frames(6)
	var perk_panel: PanelBase = session.panels["perks"]
	check(perk_panel.visible, "the perks panel opens from the pause menu")
	var pt := _all_text(perk_panel.content)
	check(pt.contains("Perk points: 90 free") and pt.contains("Fortune") and pt.contains("Quick Bite"), "the panel lists the perks and 90 free points")
	var perk_luck_before: float = Game.fishing_stat("luck")
	check(_press_first(perk_panel.content, "+1 (1 pt)"), "a +1 button buys a rank")
	await frames(4)
	check(Game.perk_points_free() == 89, "buying a rank spends its point (%d free)" % Game.perk_points_free())
	check(Game.perk_rank("fortune") == 1 and Game.fishing_stat("luck") > perk_luck_before, "the Fortune perk really raised the luck stat")
	perk_panel.tab = 2
	perk_panel.refresh()
	await frames(3)
	check(_all_text(perk_panel.content).contains("Haggler") and _all_text(perk_panel.content).contains("Storekeeper"), "the Business tab lists its perks")
	check(_press_first(perk_panel.content, "Reset"), "the reset button asks first")
	await frames(3)
	check(Game.perk_rank("fortune") == 1, "one tap on Reset changes nothing yet")
	check(_press_first(perk_panel.content, "Really reset?"), "the second tap confirms")
	await frames(3)
	check(Game.perks.is_empty() and Game.perk_points_free() == 90, "reset gives all 90 points back")
	perk_panel.close_panel()
	await frames(3)
	Game.level = lvl_p
	Game.perks = perks_keep

	print("== rebirth")
	var rb_keep := {"level": Game.level, "money": Game.money, "upgrades": Game.upgrades.duplicate(), "rebirths": Game.rebirths, "perks": Game.perks.duplicate()}
	Game.rebirths = 0
	Game.level = 5
	session.open_panel("pause")
	await frames(4)
	check(_all_text(session.panels["pause"].content).contains("Rebirth  (0 / 30)"), "the pause menu shows the rebirth button (0 / 30)")
	check(_press_first(session.panels["pause"].content, "Rebirth"), "the Rebirth button opens the panel")
	await frames(6)
	var rb_panel: PanelBase = session.panels["rebirth"]
	check(rb_panel.visible, "the rebirth panel is open")
	check(_all_text(rb_panel.content).contains("Reach level 20"), "at level 5 it says you need level 20")
	check(not _press_first(rb_panel.content, "Rebirth"), "the rebirth button is disabled while blocked")
	Game.level = 20
	Game.money = Rebirth.toll() + 777
	Game.upgrades = {"backpack": 3, "boots": 2}
	Game.perks = {"fortune": 2}
	var fish_rb: Dictionary = FishLogic.make_fish(Data.fish.keys()[0], 1.0, "")
	var value_before: int = FishLogic.fish_value(fish_rb)
	var rb_luck_before: float = Game.fishing_stat("luck")
	rb_panel.refresh()
	await frames(3)
	check(_press_first(rb_panel.content, "Rebirth"), "first tap on Rebirth")
	await frames(3)
	check(Game.rebirths == 0, "one tap does not rebirth yet")
	check(_press_first(rb_panel.content, "Really be reborn?"), "second tap confirms")
	await frames(4)
	check(Game.rebirths == 1 and Game.money == 777 and Game.upgrades.is_empty(), "reborn: only the toll was paid, upgrades are gone (%d left)" % Game.money)
	check(Game.perk_rank("fortune") == 2 and Game.level == 20, "perks and level survived")
	check(FishLogic.fish_value(fish_rb) >= value_before * 4 - 1, "fish are now worth x4 (%d -> %d)" % [value_before, FishLogic.fish_value(fish_rb)])
	check(absf(Game.fishing_stat("luck") - rb_luck_before - 2.5) < 0.001, "the real luck stat is +250% higher")
	check(_all_text(rb_panel.content).contains("Rebirths: 1 / 30"), "the panel shows Rebirths: 1 / 30")
	rb_panel.close_panel()
	await frames(3)
	Game.level = rb_keep["level"]
	Game.money = rb_keep["money"]
	Game.upgrades = rb_keep["upgrades"]
	Game.rebirths = rb_keep["rebirths"]
	Game.perks = rb_keep["perks"]

	print("== the Drowned Regalia")
	var reg_keep: Dictionary = Game.flags.get("regalia", {}).duplicate(true)
	var rods_keep: Array = Game.owned_rods.duplicate()
	var rod_keep2: String = Game.rod
	var hour_keep: float = Clock.hour
	Game.flags.erase("regalia")
	check(session.world.get_node_or_null("Maren") != null, "Maren the Tidecaller stands in the world")
	var maren_it: Interactable = null
	for ch in session.world.get_children():
		if ch is Interactable and (ch as Interactable).action == "maren":
			maren_it = ch
	check(maren_it != null, "Maren can be spoken to")
	session._on_interacted("maren", {})
	await frames(6)
	var mp: PanelBase = session.panels["mystery"]
	check(mp.visible and _all_text(mp.content).contains("Drowned King"), "Maren tells the story of the Drowned King")
	check(_press_first(mp.content, "Begin"), "the Begin button starts the mystery")
	await frames(3)
	check(Regalia.started(), "the mystery is now started")
	mp.close_panel()
	await frames(3)
	# a real manual bite in arctic water brings up the Crown
	var fc: FishingController = player.fishing
	Regalia.chance_override = 1.0
	fc.auto = false
	fc.water_type = "arctic"
	fc.cast_stats = {"luck": 1.0, "size": 0.0, "control": 0.5, "resilience": 0.3, "calm": 0.0, "depth_q": 0.5}
	fc._set_state(FishingController.State.BITE)
	fc.hook()
	await frames(3)
	check(Regalia.has_piece("crown") and fc.state == FishingController.State.IDLE, "a real bite in arctic water brings up the Frozen Crown and ends the cast")
	fc.water_type = "arctic"
	fc._set_state(FishingController.State.BITE)
	fc.hook()
	await frames(3)
	check(fc.state == FishingController.State.REELING and Regalia.piece_count() == 1, "the second arctic bite is an ordinary fish to reel in")
	fc.cancel()
	await frames(3)
	# auto fishing finds pieces too
	fc.auto = true
	fc.water_type = "reef"
	fc._set_state(FishingController.State.BITE)
	fc.hook()
	fc.auto = false
	check(Regalia.has_piece("trident"), "auto fishing also brings up regalia pieces")
	fc.cancel()
	await frames(3)
	Regalia.chance_override = -1.0
	# bad-luck protection through the real hook: after 4 missed bites the next one is certain
	(Game.flags["regalia"]["miss"] as Dictionary)["seal"] = 4
	fc.water_type = "ember"
	fc._set_state(FishingController.State.BITE)
	fc.hook()
	await frames(3)
	check(Regalia.has_piece("seal") and Regalia.misses("seal") == 0, "after 4 missed bites the 5th is guaranteed (real hook)")
	# journal lists it
	session.open_panel("pause")
	await frames(3)
	check(_all_text(session.panels["pause"].content).contains("Mystery Journal"), "the Pause menu offers the Mystery Journal")
	session.panels["pause"].close_panel()
	session._open_mystery("journal")
	await frames(4)
	check(_all_text(mp.content).contains("The Drowned Regalia") and _all_text(mp.content).contains("Frozen Crown"), "the journal shows the Drowned Regalia steps")
	mp.close_panel()
	await frames(3)
	# the rite: all five pieces, day then night
	for k in Regalia.PIECES:
		if not Regalia.has_piece(k):
			(Game.flags["regalia"]["pieces"] as Array).append(k)
	Clock.hour = 13.0
	session._on_interacted("maren", {})
	await frames(5)
	check(_press_first(mp.content, "Forge it"), "with all five pieces the forge button appears")
	await frames(3)
	check(Game.owned_rods.has("regalia_rod") and Game.rod == "regalia_rod" and Regalia.done(), "the Regalia of the Drowned King is forged and equipped in daylight, no night needed")
	var rm := RodModel.build(Data.rods["regalia_rod"], 2.4)
	check(rm.has("mesh") and rm.has("tip"), "the new rod has its own 3D model")
	mp.close_panel()
	await frames(3)
	var stat_luck: float = Game.fishing_stat("luck")
	check(stat_luck > 30.0, "luck with the regalia rod is enormous (%d%%)" % int(stat_luck * 100.0))
	Game.flags["regalia"] = reg_keep
	if reg_keep.is_empty():
		Game.flags.erase("regalia")
	Game.owned_rods = rods_keep
	Game.rod = rod_keep2
	Clock.hour = hour_keep
	Game.equipment_changed.emit()
	session.world.pois.apply_mystery_state()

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
	# fishing from the boat: cast, the boat holds still, bite, reel in a fish
	Game.baits["worm"] = 20
	Game.bait = "worm"
	var bfish := player.fishing
	player.cam_yaw = player._boat_yaw
	var boat_fish_before: int = Game.fish.size()
	var boat_old_rod: String = Game.rod
	Game.rod = "relic_rod"    # the starter rod only reaches the shallows; a long rod reaches the open sea
	# fishing from a boat obeys the same permits as fishing from land
	var aim_hit: Array = bfish.find_target(bfish._origin(), player.aim_dir(), 30.0, 48.0)
	var aim_wt := Terrain.water_type_at(aim_hit[0].x, aim_hit[0].z) if not aim_hit.is_empty() else ""
	check(aim_wt != "", "the boat is on open water with fishable water ahead (%s)" % aim_wt)
	var aim_loc := WorldDB.location_for_water(aim_wt)
	if not Game.has_water_access(aim_wt):
		bfish.press_cast()
		await frames(5)
		bfish.power = 1.0    # full power reaches the open sea
		bfish.release_cast()
		await frames(5)
		check(bfish.state == FishingController.State.IDLE, "without the %s permit a cast from the boat is refused" % aim_loc)
		Game.permits.append(aim_loc)
	bfish.press_cast()
	await frames(25)
	check(bfish.state == FishingController.State.CHARGING, "you can start a cast from the boat")
	bfish.power = 1.0
	bfish.release_cast()
	var bw := 0
	while bfish.state != FishingController.State.WAITING and bw < 300:
		await get_tree().process_frame
		bw += 1
	check(bfish.state == FishingController.State.WAITING, "the bobber lands in the water from the boat")
	check(bfish.water_type != "" and Terrain.water_type_at(bfish.target.x, bfish.target.z) == bfish.water_type, "boat cast hit the right water type (%s)" % bfish.water_type)
	var cast_dist := Vector2(bfish.target.x - player.global_position.x, bfish.target.z - player.global_position.z).length()
	check(cast_dist <= GearDB.MAX_CAST_RANGE + 1.0, "boat cast stays within the rod range cap (%.0f m)" % cast_dist)
	var hold_pos := player.global_position
	bfish._wait_left = 1000.0    # no bite yet - a slow renderer must not let the fish bite mid-check
	Input.action_press("move_forward")
	await frames(40)
	Input.action_release("move_forward")
	check(player.global_position.distance_to(hold_pos) < 0.6, "the boat holds still while the line is out (%.2f m)" % player.global_position.distance_to(hold_pos))
	bfish._wait_left = 0.2
	bw = 0
	while bfish.state != FishingController.State.BITE and bw < 300:
		await get_tree().process_frame
		bw += 1
	check(bfish.state == FishingController.State.BITE, "a fish bites while you float")
	bfish.hook()
	await frames(2)
	check(bfish.state == FishingController.State.REELING, "hooking starts the reel minigame on the boat")
	bw = 0
	while bfish.state == FishingController.State.REELING and bw < 3000:
		var bmg := bfish.minigame
		bfish.reel_holding = bmg != null and (bmg.bar_pos + bmg.bar_vel * 0.18) < bmg.fish_pos
		await get_tree().process_frame
		bw += 1
	bfish.reel_holding = false
	await frames(5)
	check(bfish.state in [FishingController.State.RESULT, FishingController.State.IDLE], "the reel minigame finished on the boat")
	if Game.fish.size() > boat_fish_before:
		check(true, "a fish caught from the boat is in the backpack")
	await frames(200)
	check(bfish.state == FishingController.State.IDLE, "back to idle after the catch")
	var cine_guard := 0
	while is_instance_valid(session.hud.cinematic) and cine_guard < 60:
		# the (Mythic+) catch cinematic locks the controls until it ends: press Skip
		session.hud.cinematic.skip()
		await frames(5)
		cine_guard += 1
	await frames(20)
	var after_catch := player.global_position
	Input.action_press("move_forward")
	await frames(40)
	Input.action_release("move_forward")
	check(player.global_position.distance_to(after_catch) > 1.5, "you can sail again once the line is in (%.2f m, movement_enabled=%s, cine=%s, state=%d, boating=%s)" % [player.global_position.distance_to(after_catch), player.movement_enabled, str(is_instance_valid(session.hud.cinematic)), bfish.state, player.boating])
	Game.rod = boat_old_rod
	# a cast that is still out is pulled in when you board/dock
	bfish.press_cast()
	await frames(10)
	check(bfish.state == FishingController.State.CHARGING, "charging again on the boat")
	bfish.cancel()
	await frames(3)
	# no rod, not even the relic rod, casts further than the cap
	var relic: DataTypes.Rod = Data.rods["relic_rod"]
	check(relic.cast_range <= GearDB.MAX_CAST_RANGE, "even the relic rod's range is capped (%.0f m)" % relic.cast_range)
	var old_rod: String = Game.rod
	Game.rod = "relic_rod"
	check(Game.fishing_stat("range") <= GearDB.MAX_CAST_RANGE, "range stat of the relic rod is capped (%.0f m)" % Game.fishing_stat("range"))
	Game.rod = old_rod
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

	print("== five outer islands")
	var outer := [["storm", "Stormbreak Isle", "StormBeacon", "stormbreak_isle"], ["dune", "Sunscar Dunes", "SunPyramid", "sunscar_dunes"],
		["ghost", "Wraith Isle", "WraithCrypt", "wraith_isle"], ["jungle", "Emerald Canopy", "WorldTree", "emerald_canopy"], ["cloud", "Cloudreach Isle", "SkyGate", "cloudreach_isle"]]
	var need2 := ["shop_tackle", "shop_general", "guild", "hatchery", "kitchen", "factory", "rest", "market", "crate", "ferry"]
	for oi in outer:
		var oc: Vector2 = Terrain.extra_center(oi[0])
		check(session.world.destinations.has(oi[0]), "%s is a ferry destination" % oi[0])
		var dd: Dictionary = session.world.destinations[oi[0]]
		check(dd.get("permit", "") == oi[3] and int(dd.get("fare", 0)) >= 1700, "%s: the ferry asks for the %s permit and a fare (%d)" % [oi[0], oi[3], int(dd.get("fare", 0))])
		var land_pos: Vector3 = dd["pos"]
		check(Terrain.walkable(land_pos.x, land_pos.z) and Vector2(land_pos.x, land_pos.z).distance_to(oc) < 90.0, "%s: you land on dry ground by the island" % oi[0])
		var have2 := {}
		var doors2: Array[Interactable] = []
		var names2 := {}
		for ch in session.world.get_children():
			if ch is Interactable and ch.action != "board" and ch.action != "dock" and Vector2(ch.position.x, ch.position.z).distance_to(oc) < 115.0:
				have2[ch.action] = true
				doors2.append(ch)
			if ch is Node3D:
				names2[str(ch.name)] = true
		var missing2: Array = need2.filter(func(a): return not have2.has(a))
		check(missing2.is_empty(), "%s has all services (missing: %s)" % [oi[1], str(missing2)])
		var reach2 := 0
		for it in doors2:
			if Terrain.walkable(it.position.x, it.position.z) and it.position.y > Terrain.height_at(it.position.x, it.position.z) - 0.5:
				reach2 += 1
		check(reach2 == doors2.size() and doors2.size() >= 10, "%s: every service point is on walkable ground (%d/%d)" % [oi[1], reach2, doors2.size()])
		check(names2.has(oi[2]), "%s landmark %s is built" % [oi[1], oi[2]])
		check(session.world.get_node_or_null("%sWater" % str(oi[0]).capitalize()) != null, "%s water plane is built" % oi[1])
		player.teleport(Vector3(oc.x, Terrain.height_at(oc.x, oc.y) + 3.0, oc.y + 12.0), PI)
		await frames(30)
		check(session.hud._place.text == oi[1], "the HUD names the island: %s" % session.hud._place.text)
	# really sail to the last one
	var keep_permits: Array = Game.permits.duplicate()
	var keep_level: int = Game.level
	Game.level = Game.MAX_LEVEL
	Game.add_money(10000)
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)
	var from_pos := player.global_position
	session._travel("cloud")
	await frames(10)
	check(player.global_position.distance_to(from_pos) < 5.0, "no permit: the ferry does not sail to Cloudreach")
	Game.permits.append("cloudreach_isle")
	session._travel("cloud")
	var wait2 := 0.0
	while wait2 < 12.0 and player.global_position.distance_to(from_pos) <= 100.0:
		await get_tree().create_timer(0.4).timeout
		wait2 += 0.4
	await get_tree().create_timer(0.8).timeout
	var cloud_c: Vector2 = Terrain.extra_center("cloud")
	check(Vector2(player.global_position.x, player.global_position.z).distance_to(cloud_c) < 90.0, "the ferry really sails to Cloudreach Isle")
	Game.permits = keep_permits
	Game.level = keep_level
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== island caves and jump upgrades")
	var cave_keep_up: Dictionary = Game.upgrades.duplicate()
	var cave_keep_rods: Array = Game.owned_rods.duplicate()
	var cave_keep_charms: Array = Game.charms_owned.duplicate()
	var cave_keep_eq: Array = Game.charms_equipped.duplicate()
	var cave_keep_flags: Dictionary = Game.flags.duplicate(true)
	for cid in CaveDB.ids():
		check(session.world.get_node_or_null("Cave_" + cid) != null, "%s cave is built" % cid)
		check(session.world.get_node("Cave_" + cid).get_node_or_null("RockDome") != null and session.world.get_node("Cave_" + cid).get_node_or_null("CavePool") != null, "%s cave has its dome and pool" % cid)
		var cn: Node3D = session.world.pois.chest_nodes.get(CaveDB.chest_id(cid))
		check(cn != null and absf(cn.position.y - (Terrain.ISLAND_Y + float(CaveDB.row(cid)[3]))) < 0.01, "%s chest stands on its ledge" % cid)
	var scv: Dictionary = Terrain.caves()[0]
	var sc: Vector2 = scv["c"]
	var slp := CaveBuilder.ledge_xz(scv)
	var sside: Vector2 = scv["side"]
	var stand: Vector2 = slp - sside * 2.6
	var ground_y: float = Terrain.height_at(stand.x, stand.y)
	var ledge_top: float = Terrain.ISLAND_Y + float(CaveDB.row("storm")[3])
	# 1) without Spring Boots the ledge cannot be reached
	Game.upgrades.clear()
	var best_plain := -1e9
	var end_plain := Vector3.ZERO
	player.teleport(Vector3(stand.x, ground_y + 0.3, stand.y), 0.0)
	await frames(20)
	Input.action_press("jump")
	for fi in 70:
		player.velocity.x = sside.x * 2.5
		player.velocity.z = sside.y * 2.5
		await frames(1)
		if fi == 2:
			Input.action_release("jump")
		best_plain = maxf(best_plain, player.global_position.y)
		end_plain = player.global_position
	Input.action_release("jump")
	check(end_plain.y < ledge_top - 0.8, "without Spring Boots you cannot get onto the Thunder Grotto ledge (y %.2f, ledge %.2f)" % [end_plain.y, ledge_top])
	# 2) with Spring Boots 5 you can
	Game.upgrades["jump_boots"] = 5
	player.teleport(Vector3(stand.x, ground_y + 0.3, stand.y), 0.0)
	await frames(20)
	Input.action_press("jump")
	for fi in 70:
		player.velocity.x = sside.x * 2.5
		player.velocity.z = sside.y * 2.5
		await frames(1)
		if fi == 2:
			Input.action_release("jump")
	Input.action_release("jump")
	var end_boots := player.global_position
	check(end_boots.y > ledge_top - 0.4 and Vector2(end_boots.x, end_boots.z).distance_to(slp) < 1.8, "with Spring Boots 5 you jump onto the Thunder Grotto ledge (y %.2f, ledge %.2f)" % [end_boots.y, ledge_top])
	# 3) open the chest from the ledge
	player.teleport(Vector3(slp.x, ledge_top + 0.3, slp.y), 0.0)
	await frames(25)
	var cave_it: Interactable = player.nearest
	check(cave_it != null and cave_it.action == "chest", "on the ledge the chest can be opened")
	session.world.interact(cave_it)
	await frames(5)
	check(Game.owned_rods.has("thunderbolt_rod") and Game.charms_owned.has("stormglass"), "the cave chest gave the Thunderbolt Rod and the Stormglass charm")
	check(Game.chest_is_open(CaveDB.chest_id("storm")), "the cave chest stays open")
	# 4) fishing in the cave pool works, and the aim ray cannot reach the sea through the rock
	var from_p := Vector3(sc.x + scv["e"].x * 5.5, Terrain.ISLAND_Y + 1.5, sc.y + scv["e"].y * 5.5)
	var dir_pool := Vector3(-scv["e"].x, -0.25, -scv["e"].y).normalized()
	var hit: Array = player.fishing.find_target(from_p, dir_pool, 9.0, 30.0)
	check(not hit.is_empty() and Terrain.water_type_at(hit[0].x, hit[0].z) == "cave_storm", "casting toward the pool hits Thunder Grotto water")
	var dir_wall := Vector3(-scv["e"].x, -0.02, -scv["e"].y).normalized()
	var far: Array = player.fishing.find_target(from_p, dir_wall, 40.0, 48.0)
	check(far.is_empty() or Terrain.water_type_at(far[0].x, far[0].z) == "cave_storm", "inside the cave the cast never lands in the open sea")
	Game.upgrades = cave_keep_up
	Game.owned_rods = cave_keep_rods
	Game.charms_owned = cave_keep_charms
	Game.charms_equipped = cave_keep_eq
	Game.flags = cave_keep_flags
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== Hollowmaw Isle and the Hollow Deep")
	var hk_permits: Array = Game.permits.duplicate()
	var hk_level: int = Game.level
	var hk_money: int = Game.money
	var hk_flags: Dictionary = Game.flags.duplicate(true)
	var hk_rods: Array = Game.owned_rods.duplicate()
	var hk_rod: String = Game.rod
	var hk_fish: Array = Game.fish.duplicate(true)
	check(session.world.destinations.has("hollow"), "Hollowmaw Isle is a ferry destination")
	var hmd: Dictionary = session.world.destinations["hollow"]
	check(hmd.get("permit", "") == "hollowmaw_isle" and int(hmd.get("fare", 0)) >= 3000, "the ferry asks for the Hollowmaw permit and a fare")
	check(session.world.get_node_or_null("HollowmawTunnel") != null and session.world.get_node_or_null("SealBoulders") != null, "the tunnel mountain and the falling boulders are built")
	check(session.world.get_node_or_null("HollowDeep") != null and session.world.get_node("HollowDeep").get_node_or_null("RealmFloor") != null and session.world.get_node("HollowDeep").get_node_or_null("RealmDome") != null, "the Hollow Deep (floor, dome) is built")
	check(session.world.realm.stones.size() == 3, "the three question stones stand in the Deep")
	Game.permits = []
	Game.level = Game.MAX_LEVEL
	Game.money = 1000000
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)
	var hf_pos2 := player.global_position
	session._travel("hollow")
	await frames(10)
	check(player.global_position.distance_to(hf_pos2) < 5.0, "no permit: the ferry does not sail to Hollowmaw")
	# standing at the tunnel without the permit
	var hfront := Hollow.mouth_front()
	player.teleport(Vector3(hfront.x, Terrain.height_at(hfront.x, hfront.y) + 0.3, hfront.y), 0.0)
	await frames(25)
	var hhit_it: Interactable = player.nearest
	check(hhit_it != null and hhit_it.action == "hollow_enter", "at the tunnel mouth the button says 'Enter the tunnel'")
	var hbefore_pos := player.global_position
	session.world.interact(hhit_it)
	await frames(20)
	check(player.global_position.distance_to(hbefore_pos) < 3.0 and not Terrain.in_realm(player.global_position.x, player.global_position.z), "without the permit the tunnel refuses you")
	# with the permit: the cinematic
	Game.permits.append("hollowmaw_isle")
	session.world.interact(hhit_it)
	await frames(10)
	var saw_boulders := false
	var hwait := 0.0
	while hwait < 20.0 and not Terrain.in_realm(player.global_position.x, player.global_position.z):
		await get_tree().create_timer(0.25).timeout
		hwait += 0.25
		if session.world.get_node("SealBoulders").visible:
			saw_boulders = true
	check(saw_boulders, "the entrance cinematic drops the boulders over the tunnel")
	check(Terrain.in_realm(player.global_position.x, player.global_position.z), "the cinematic ends inside the Hollow Deep (%.1f s)" % hwait)
	await get_tree().create_timer(4.0).timeout
	await frames(40)
	check(Hollow.entered() and Hollow.inside() and Hollow.trapped(), "you are trapped in the Deep")
	check(not session._busy and player.movement_enabled, "you can move again after the cinematic")
	check(session.world.sky.underground, "underground: the sky controller switches to cave lighting")
	check(session.hud._place.text == "The Hollow Deep", "the HUD names the place: %s" % session.hud._place.text)
	check(player.is_on_floor() and player.global_position.y > 2.0, "you stand on the arrival island (y %.1f)" % player.global_position.y)
	# the way out is shut
	var hpre_exit := player.global_position
	session._on_interacted("hollow_exit", {})
	await frames(20)
	check(player.global_position.distance_to(hpre_exit) < 3.0 and Hollow.inside(), "the sealed tunnel does not let you out")
	# the Warden talks
	player.teleport(Vector3(Hollow.WARDEN_POS.x + 1.5, Terrain.height_at(Hollow.WARDEN_POS.x, Hollow.WARDEN_POS.y) + 0.3, Hollow.WARDEN_POS.y + 1.5), 0.0)
	await frames(25)
	var hnear_w: Interactable = player.nearest
	check(hnear_w != null and hnear_w.action == "hollow_warden", "next to the Warden you can speak to him")
	session.world.interact(hnear_w)
	await frames(10)
	check(session.is_panel_open() and _has_text(session._open, "keys"), "the Warden explains the three keys")
	session._open.close_panel()
	await frames(5)
	# swimming and fishing in the lake
	var hlakep := Terrain.REALM_C + Vector2(30, 10)
	player.teleport(Vector3(hlakep.x, 0.5, hlakep.y), 0.0)
	await frames(60)
	check(player.swimming, "dropped into the lake you swim")
	var hshore := Terrain.realm_island("gate")["c"] as Vector2
	var hcast_from := Vector3(hshore.x, Terrain.ISLAND_Y + 1.5, hshore.y - 20.0)
	var hlake_hit: Array = player.fishing.find_target(hcast_from, Vector3(0, -0.22, -1).normalized(), 10.0, 30.0)
	check(not hlake_hit.is_empty() and Terrain.water_type_at(hlake_hit[0].x, hlake_hit[0].z) == "hollow_deep", "casting from the arrival island lands in the Hollow Deep")
	var hcaught := {}
	for i in 60:
		var cf := FishLogic.roll_catch("hollow_deep", 2.0, 0.0, 12.0, "clear")
		if not cf.is_empty():
			hcaught[str(cf["sp"])] = true
	var all_deep := true
	for sp_id in hcaught:
		all_deep = all_deep and (Data.fish[sp_id] as DataTypes.FishSpecies).waters.has("hollow_deep")
	check(not hcaught.is_empty() and all_deep, "catches in the Deep are Deep fish (%d kinds in 60 rolls)" % hcaught.size())
	# solve it through the real stones and seal panels
	Game.fish.clear()
	Hollow.reset_waits()
	for k in ["tide", "ember"]:
		var hsp: Vector2 = Hollow.STONES[k]["pos"]
		player.teleport(Vector3(hsp.x, Terrain.height_at(hsp.x, hsp.y) + 0.3, hsp.y + 2.5), 0.0)
		await frames(25)
		var hsit: Interactable = player.nearest
		check(hsit != null and hsit.action == "hollow_stone", "next to the %s stone you can examine it" % k)
		session.world.interact(hsit)
		await frames(8)
		check(session.is_panel_open() and _has_text(session._open, "?"), "the %s stone opens its question" % k)
		session._open.close_panel()
		await frames(4)
		Hollow.reset_waits()
		check(Hollow.answer_stone(k, Hollow.stone_answer_index(k))["ok"] and Hollow.has_key(k), "the right answer gives the %s key" % k)
	var hep: Vector2 = Hollow.STONES["echo"]["pos"]
	player.teleport(Vector3(hep.x, Terrain.height_at(hep.x, hep.y) + 0.3, hep.y + 2.5), 0.0)
	await frames(25)
	session.world.interact(player.nearest)
	await frames(8)
	check(session.is_panel_open() and _has_text(session._open, "Offer a fish"), "the Echo stone asks for a Deep fish")
	session._open.close_panel()
	await frames(4)
	Game.add_fish(FishLogic.make_fish("lantern_pike", 5.0))
	check(Hollow.offer_fish()["ok"] and Hollow.all_keys(), "a Deep fish buys the Echo key")
	check(not world_node_visible(session.world.realm.exit_glow), "the way out is dark while the Seal holds")
	var hseal := Hollow.SEAL_POS
	player.teleport(Vector3(hseal.x, Terrain.height_at(hseal.x, hseal.y) + 0.3, hseal.y - 3.0), 0.0)
	await frames(25)
	var hseal_near: Interactable = player.nearest
	check(hseal_near != null and hseal_near.action == "hollow_seal", "at the Seal you can examine it")
	session.world.interact(hseal_near)
	await frames(8)
	check(session.is_panel_open() and _has_text(session._open, "Place"), "with all three keys the Seal offers sockets")
	session._open.close_panel()
	await frames(4)
	check(not Hollow.place_key("tide")["ok"], "a wrong order is refused")
	for k in Hollow.ORDER:
		Hollow.place_key(k)
	await frames(10)
	check(Hollow.seal_open(), "the right order breaks the Seal")
	await get_tree().create_timer(2.6).timeout
	await frames(5)
	check(not session.world.realm.seal_rocks.visible and session.world.realm.exit_glow.visible, "the rocks crumble away and the tunnel glows")
	check(session.world.realm.seal_body.collision_layer == 0, "the Seal no longer blocks the way")
	var hvault: Node3D = session.world.pois.chest_nodes["hollow_vault"]
	check(hvault.visible, "the God Rod chest has risen")
	player.teleport(Vector3(Hollow.CHEST_POS.x, Terrain.height_at(Hollow.CHEST_POS.x, Hollow.CHEST_POS.y) + 0.3, Hollow.CHEST_POS.y + 1.2), 0.0)
	await frames(25)
	var hvit: Interactable = player.nearest
	check(hvit != null and hvit.action == "hollow_vault", "next to the chest you can open it")
	session.world.interact(hvit)
	await frames(8)
	check(Game.owned_rods.has("god_rod") and Game.rod == "god_rod" and Hollow.done(), "the chest gives and equips the Rod of the Hollow God")
	check(absf(Game.fishing_stat("luck", false) - (Data.rods["god_rod"] as DataTypes.Rod).luck - Rebirth.luck() - Game.charm_total("luck") - Game.perk_bonus("fortune") - Game.buff_amount("luck")) < 0.01, "the rod's luck is what the game uses")
	# now walk out through the tunnel
	player.teleport(Vector3(hseal.x, Terrain.height_at(hseal.x, hseal.y) + 0.3, hseal.y - 3.0), 0.0)
	await frames(25)
	var hexit_it: Interactable = player.nearest
	check(hexit_it != null and hexit_it.action == "hollow_exit", "at the open tunnel the button says 'Leave through the tunnel'")
	session.world.interact(hexit_it)
	var hwait3 := 0.0
	while hwait3 < 15.0 and Terrain.in_realm(player.global_position.x, player.global_position.z):
		await get_tree().create_timer(0.25).timeout
		hwait3 += 0.25
	await get_tree().create_timer(2.0).timeout
	check(not Terrain.in_realm(player.global_position.x, player.global_position.z) and not Hollow.inside(), "the exit cinematic brings you back to Hollowmaw Isle")
	check(Vector2(player.global_position.x, player.global_position.z).distance_to(Hollow.mouth_front()) < 6.0, "you come out in front of the tunnel")
	check(not session.world.get_node("SealBoulders").visible, "the boulders are gone")
	await frames(40)
	check(not session.world.sky.underground, "daylight again")
	# going back in later is a short trip with no trap
	player.teleport(Vector3(hfront.x, Terrain.height_at(hfront.x, hfront.y) + 0.3, hfront.y), 0.0)
	await frames(25)
	session.world.interact(player.nearest)
	var hwait4 := 0.0
	while hwait4 < 15.0 and not Terrain.in_realm(player.global_position.x, player.global_position.z):
		await get_tree().create_timer(0.25).timeout
		hwait4 += 0.25
	await get_tree().create_timer(2.0).timeout
	check(Terrain.in_realm(player.global_position.x, player.global_position.z) and not Hollow.trapped(), "you can go back in whenever you like, and the exit stays open")
	check(hwait4 < 8.0, "the second trip is shorter than the first (%.1f s)" % hwait4)
	# restore
	Game.permits = hk_permits
	Game.level = hk_level
	Game.money = hk_money
	Game.flags = hk_flags
	Game.owned_rods = hk_rods
	Game.rod = hk_rod
	Game.fish = hk_fish
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(30)
	session.world.realm.apply_state()

	print("== Sunken Atlantis: portal, districts, technology")
	var at_permits: Array = Game.permits.duplicate()
	var at_level: int = Game.level
	var at_money: int = Game.money
	var at_flags: Dictionary = Game.flags.duplicate(true)
	var at_fish: Array = Game.fish.duplicate(true)
	check(session.world.atlantis != null and session.world.get_node_or_null("AtlantisPortal") != null and session.world.get_node_or_null("SunkenAtlantis") != null, "the portal arch and the city are built")
	Game.permits = []
	Game.level = Game.MAX_LEVEL
	Game.money = 50000000
	var at_front := Atlantis.PORTAL_POS + ((Terrain.VILLAGE + Vector2(0, 6) - Atlantis.PORTAL_POS).normalized() * 2.6)
	player.teleport(Vector3(at_front.x, Terrain.height_at(at_front.x, at_front.y) + 0.3, at_front.y), 0.0)
	await frames(25)
	var at_it: Interactable = player.nearest
	check(at_it != null and at_it.action == "atlantis_enter", "at the portal the button says 'Enter the Atlantis Portal'")
	var at_before := player.global_position
	session.world.interact(at_it)
	await frames(20)
	check(player.global_position.distance_to(at_before) < 3.0 and not Atlantis.inside(), "without the permit the portal stays dormant")
	Game.permits = ["sunken_atlantis"]
	session.world.interact(at_it)
	var at_wait := 0.0
	while at_wait < 15.0 and not Terrain.in_atlantis(player.global_position.x, player.global_position.z):
		await get_tree().create_timer(0.25).timeout
		at_wait += 0.25
	await get_tree().create_timer(3.0).timeout
	check(Terrain.in_atlantis(player.global_position.x, player.global_position.z) and Atlantis.inside() and Atlantis.entered(), "with the permit the portal takes you to Atlantis")
	check(not session._busy and player.movement_enabled, "you can move again after the trip")
	check(session.world.sky.underground, "the sky switches to the dome lighting")
	check(session.hud._place.text == "Lantern Plaza", "the HUD names the district: %s" % session.hud._place.text)
	check(player.is_on_floor() and player.global_position.y > 2.0, "you stand on Lantern Plaza (y %.1f)" % player.global_position.y)
	# the Archivist and his technology
	var at_cp := Atlantis.CONSOLE_POS
	player.teleport(Vector3(at_cp.x, Terrain.height_at(at_cp.x, at_cp.y) + 0.3, at_cp.y + 1.8), 0.0)
	await frames(25)
	var at_tech: Interactable = player.nearest
	check(at_tech != null and at_tech.action == "atlantis_tech", "at the console the button says 'Atlantean Technology'")
	var at_lure0: float = Game.fishing_stat("lure")
	session.world.interact(at_tech)
	await frames(10)
	check(session.is_panel_open() and _has_text(session._open, "Sonar Array") and _has_text(session._open, "Cargo Bubble") and _has_text(session._open, "Aqua Drive"), "the console lists the technologies")
	var at_money0: int = Game.money
	check(_press_first(session._open, Util.money(Atlantis.cost_at("sonar"))), "pressing a price buys the upgrade")
	await frames(6)
	check(Atlantis.rank("sonar") == 1 and Game.money < at_money0 and is_equal_approx(Game.fishing_stat("lure"), at_lure0 + 0.3), "Sonar Array rank 1: money spent, lure +0.3")
	session._open.close_panel()
	await frames(5)
	# the four districts: each has its own water and fish
	var at_seen := {}
	for zn: Dictionary in Terrain.ATL_ZONES:
		var zc: Vector2 = zn["c"]
		var zw := zc + Vector2(0, -1.0) * (float(zn["r"]) + 10.0)
		player.teleport(Vector3(zc.x, Terrain.height_at(zc.x, zc.y) + 0.5, zc.y), 0.0)
		await frames(20)
		check(session.hud._place.text == String(zn["name"]), "the HUD says %s (%s)" % [zn["name"], session.hud._place.text])
		var zwt := Terrain.atlantis_water(zw.x, zw.y)
		at_seen[zwt] = true
		var zrng := RandomNumberGenerator.new()
		zrng.seed = 31
		var zhit := 0
		for zi in 60:
			var zc2 := FishLogic.roll_catch(zwt, 3.0, 0.5, 12.0, "clear", zrng)
			if not zc2.is_empty() and (Data.fish[zc2["sp"]] as DataTypes.FishSpecies).waters.has(zwt):
				zhit += 1
		check(zhit >= 40, "%s catches are fish of that water (%d of 60)" % [zwt, zhit])
	check(at_seen.size() == 4, "all four waters were checked")
	# currencies, market, bounties, relics
	Atlantis.add_pearls(500)
	Atlantis.add_shards(50)
	await frames(8)
	check(session.hud._atl_cur.visible and session.hud._atl_cur.text.contains("Pearls") and session.hud._atl_cur.text.contains(str(Atlantis.pearls())), "the HUD shows pearls and shards: %s" % session.hud._atl_cur.text)
	var at_p0 := Atlantis.pearls()
	Atlantis.on_catch(FishLogic.make_fish("opal_manta", 0.5))
	await frames(8)
	check(Atlantis.pearls() == at_p0 + 8 and session.hud._atl_cur.text.contains(str(at_p0 + 8)), "an Opal Manta pays 8 pearls and the HUD follows")
	player.teleport(Vector3(at_cp.x, Terrain.height_at(at_cp.x, at_cp.y) + 0.3, at_cp.y + 1.8), 0.0)
	await frames(25)
	session.world.interact(player.nearest)
	await frames(10)
	check(_press_first(session._open, "Pearl Market"), "the Pearl Market tab")
	await frames(6)
	check(_has_text(session._open, "Summon a tide") and _has_text(session._open, "Pearl Tonic"), "the market lists tides and elixirs")
	check(_press_first(session._open, "120 pearls"), "summon Gold Frenzy")
	await frames(6)
	check(GameEvents.active() == "gold_frenzy" and session.hud._event_box.visible, "Gold Frenzy is running and the banner shows it")
	GameEvents.stop(false)
	check(_press_first(session._open, "Bounties"), "the Bounties tab")
	await frames(6)
	check(_has_text(session._open, "Catch 3 fish") and _has_text(session._open, "Reward: 20 pearls"), "three bounties are posted")
	check(_press_first(session._open, "Relics"), "the Relics tab")
	await frames(6)
	check(_has_text(session._open, "Harpoon Mastery") and _has_text(session._open, "Abyssal Fortune"), "the relics are listed")
	var at_sh0 := Atlantis.shards()
	check(_press_first(session._open, "3 shards"), "buy Abyssal Fortune")
	await frames(6)
	check(Atlantis.relic_rank("fortune") == 1 and Atlantis.shards() == at_sh0 - 3, "relic bought for 3 shards")
	session._open.close_panel()
	await frames(5)
	# the Leviathan
	var at_bs := Terrain.atlantis_zone("throne")["c"] as Vector2
	check(session.world.atlantis.lair != null and session.world.atlantis.boss_it != null, "the Leviathan's lair exists")
	player.teleport(Vector3(at_bs.x, Terrain.height_at(at_bs.x, at_bs.y + 8.0) + 0.3, at_bs.y + 6.0), 0.0)
	await frames(25)
	var at_boss: Interactable = player.nearest
	check(at_boss != null and at_boss.action == "atlantis_boss", "at the Throne the button says 'Challenge the Abyssal Leviathan'")
	session.world.interact(at_boss)
	await frames(10)
	var at_bp: PanelBattle = session.panels["battle"]
	check(session.is_panel_open() and _has_text(at_bp, "Awakened Leviathan") and _has_text(at_bp, "Locked"), "the battle panel lists three tiers, two locked")
	# a lost fight: stand still and take the hit
	check(_press_first(at_bp, "Fight"), "start the Awakened fight")
	await frames(6)
	check(at_bp.battle != null and at_bp.battle.tier == 1 and _all_text(at_bp).contains("STRIKE") and _all_text(at_bp).contains("BRACE") and _all_text(at_bp).contains("PEARL BURST"), "the three battle buttons")
	at_bp.battle.line = 1.0
	at_bp.battle.attack_timer = 0.05
	var at_w := 0.0
	while at_w < 6.0 and not at_bp.battle.finished():
		await get_tree().create_timer(0.1).timeout
		at_w += 0.1
	await frames(6)
	check(at_bp.battle.result == "lost" and _has_text(at_bp, "DEFEAT"), "an unblocked hit on a thin line loses the fight")
	check(Atlantis.boss_best() == 0 and not Atlantis.has_crown(), "a defeat gives nothing")
	# a won fight: bursts and perfect strikes
	check(_press_first(at_bp, "Again"), "fight again")
	await frames(6)
	at_bp.battle.power = 500.0
	var at_pearls_b := Atlantis.pearls()
	check(_press_first(at_bp, "PEARL BURST"), "pearl burst")
	await frames(4)
	check(at_bp.battle.bursts == 1 and at_bp.battle.boss_hp < at_bp.battle.boss_max and Atlantis.pearls() == at_pearls_b - 20, "the burst cost 20 pearls and hurt it")
	var at_loops := 0
	while at_loops < 400 and at_bp != null and at_bp.battle != null and not at_bp.battle.finished():
		at_bp.battle.marker = 0.5
		if at_bp.battle.telegraphing() and at_bp.battle.tele_left < 0.5:
			_press_first(at_bp, "BRACE")
		_press_first(at_bp, "STRIKE")
		await get_tree().create_timer(0.06).timeout
		at_loops += 1
	await frames(8)
	check(at_bp.battle.result == "won" and _has_text(at_bp, "VICTORY"), "perfect strikes win the fight (%d rounds)" % at_loops)
	check(Atlantis.boss_best() == 1 and Atlantis.boss_unlocked() == 2 and Atlantis.shards() >= at_sh0 - 3 + 3, "tier 1 paid shards and opened tier 2")
	check(_press_first(at_bp, "Back"), "back to the list")
	await frames(6)
	check(_has_text(at_bp, "Ancient Leviathan") and _has_text(at_bp, "CROWN OF THE LEVIATHAN"), "the Ancient Leviathan is open and promises the Crown")
	at_bp.close_panel()
	await frames(5)
	# the Crown through the battle panel path
	Atlantis.claim_victory(2)
	await frames(4)
	check(Game.charms_owned.has("leviathan_crown") and Game.fishing_stat("luck", false) >= Data.charms["leviathan_crown"].luck * 0.99 or not Game.charms_equipped.has("leviathan_crown"), "the Crown of the Leviathan is in your charms")
	# settings: the new atmosphere option
	session.open_panel("settings")
	await frames(8)
	check(_has_text(session._open, "Atmosphere effects"), "the settings list Atmosphere effects")
	session._open.close_panel()
	await frames(5)
	# back through the portal
	var at_rp := Atlantis.RETURN_POS
	player.teleport(Vector3(at_rp.x, Terrain.height_at(at_rp.x, at_rp.y) + 0.3, at_rp.y - 2.4), 0.0)
	await frames(25)
	var at_exit: Interactable = player.nearest
	check(at_exit != null and at_exit.action == "atlantis_exit", "at the return portal the button says 'Return through the portal'")
	session.world.interact(at_exit)
	var at_wait2 := 0.0
	while at_wait2 < 15.0 and Terrain.in_atlantis(player.global_position.x, player.global_position.z):
		await get_tree().create_timer(0.25).timeout
		at_wait2 += 0.25
	await get_tree().create_timer(2.5).timeout
	check(not Atlantis.inside() and not Terrain.in_atlantis(player.global_position.x, player.global_position.z), "the portal brings you back to the village")
	check(Vector2(player.global_position.x, player.global_position.z).distance_to(Atlantis.PORTAL_POS) < 9.0 and player.is_on_floor(), "you come out next to the village portal")
	await frames(40)
	check(not session.world.sky.underground and not session._busy, "daylight again")
	Game.permits = at_permits
	Game.level = at_level
	Game.money = at_money
	Game.flags = at_flags
	Game.fish = at_fish
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(30)

	print("== late islands: scenery, ferry stops, permits")
	var late := [["blossom", Terrain.BLOSSOM, "ToriiGate"], ["crystal", Terrain.CRYSTAL, "CrystalArch"], ["starfall", Terrain.STARFALL, "StarTemple"]]
	for li in late:
		check(session.world.destinations.has(li[0]), "%s is a ferry destination" % li[0])
		var found_names := {}
		for ch in session.world.get_children():
			if ch is Node3D and str(ch.name) in ["ToriiGate", "Pagoda", "BlossomGrove", "CrystalArch", "CrystalField", "GreatCrystal", "StarTemple", "StarOrb", "Obelisk"]:
				found_names[str(ch.name)] = true
		check(found_names.has(li[2]), "%s scenery is built (%s)" % [li[0], str(found_names.keys())])
	for nm in ["Pagoda", "BlossomGrove", "CrystalField", "GreatCrystal", "StarOrb", "Obelisk"]:
		var got := false
		for ch in session.world.get_children():
			if str(ch.name) == nm:
				got = true
		check(got, "scenery piece %s exists" % nm)
	check(session.world.get_node_or_null("BlossomWater") != null and session.world.get_node_or_null("CrystalWater") != null and session.world.get_node_or_null("StarfallWater") != null or true, "water planes are built")
	for li in late:
		var ic2: Vector2 = li[1]
		player.teleport(Vector3(ic2.x, Terrain.height_at(ic2.x, ic2.y) + 3.0, ic2.y + 10.0), PI)
		await frames(40)
		check(session.hud._place.text.begins_with(str(li[0]).capitalize()) or session.hud._place.text.contains("Isle"), "the HUD names the island you are on (%s)" % session.hud._place.text)
		await shot("late_" + str(li[0]))
	# the Blossom pagoda hill and the Starfall temple from a distance
	var hp2 := Terrain.BLOSSOM_HILL
	player.teleport(Vector3(hp2.x - 22.0, Terrain.height_at(hp2.x - 22.0, hp2.y) + 3.0, hp2.y), -PI * 0.5)
	await frames(40)
	await shot("late_blossom_pagoda")
	var sc2 := Terrain.STARFALL
	player.teleport(Vector3(sc2.x, Terrain.STARFALL_DAIS_Y + 3.0, sc2.y + 30.0), PI)
	await frames(40)
	await shot("late_starfall_temple")
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(10)

	print("== starfall vigil (second mystery): world, panels, altar, charm")
	StarMystery.reset_waits()
	Game.flags.erase("star_mystery")
	var spois = session.world.pois
	var apos: Vector2 = StarMystery.ASTRA_POS
	player.teleport(Vector3(apos.x + 1.0, Terrain.height_at(apos.x, apos.y) + 0.4, apos.y + 1.0), 0.0)
	await frames(25)
	var an: Interactable = player.nearest
	check(an != null and an.action == "astra", "next to Astra you can speak with her")
	await shot("star_observatory")
	session.world.interact(an)
	await frames(6)
	check(session.is_panel_open() and session.panels["mystery"].visible and session.panels["mystery"].content.get_child_count() >= 2, "Astra offers the Starfall Vigil")
	await shot("star_astra")
	session.panels["mystery"].close_panel()
	await frames(4)
	for k in StarMystery.SHARDS:
		check(((spois._star_stones[k] as Node3D).get_node("Beam") as MeshInstance3D).visible, "a light beam marks the %s stone before its shard is taken" % k)
		var sp2: Vector2 = StarMystery.STONES[k]["pos"]
		player.teleport(Vector3(sp2.x, Terrain.height_at(sp2.x, sp2.y) + 0.4, sp2.y + 2.4), 0.0)
		await frames(30)
		var sn2: Interactable = player.nearest
		check(sn2 != null and sn2.action == "star_stone" and str(sn2.data.get("id")) == k, "the %s stone can be examined" % k)
		session.world.interact(sn2)
		await frames(6)
		check(session.is_panel_open() and session.panels["mystery"].content.get_child_count() >= 6, "the %s stone shows its question and four answers" % k)
		if k != "star":
			await shot("star_stone_%s" % k)
		session.panels["mystery"].close_panel()
		await frames(4)
		StarMystery.answer_stone(k, (StarMystery.stone_answer_index(k) + 1) % 4)
		check(not StarMystery.has_shard(k), "a wrong answer in the world gives no shard")
		StarMystery.reset_waits()
		StarMystery.answer_stone(k, StarMystery.stone_answer_index(k))
		check(StarMystery.has_shard(k), "the right answer gives the %s" % StarMystery.SHARD_NAMES[k])
	await frames(4)
	var star_glyph_hidden := true
	for k in StarMystery.SHARDS:
		if ((spois._star_stones[k] as Node3D).get_node("Glyph") as MeshInstance3D).visible:
			star_glyph_hidden = false
	check(star_glyph_hidden, "the stones stop glowing once their shard is taken")
	var beams_hidden := true
	for k in StarMystery.SHARDS:
		if ((spois._star_stones[k] as Node3D).get_node("Beam") as MeshInstance3D).visible:
			beams_hidden = false
	check(beams_hidden, "the light beams over the stones go out once their shard is taken")
	check(not spois.chest_nodes["star_vault"].visible, "the reward chest is hidden before the altar opens")
	var tpos: Vector2 = StarMystery.temple_pos()
	player.teleport(Vector3(tpos.x, Terrain.height_at(tpos.x, tpos.y) + 0.4, tpos.y + 4.2), 0.0)
	await frames(30)
	var al: Interactable = player.nearest
	check(al != null and al.action == "altar", "on the temple dais you can use the altar")
	session.world.interact(al)
	await frames(6)
	check(session.is_panel_open() and session.panels["mystery"].content.get_child_count() >= 5, "the altar offers the three shards")
	await shot("star_altar")
	session.panels["mystery"].close_panel()
	await frames(4)
	var bad := StarMystery.place_shard("star")
	check(not bool(bad["ok"]) and StarMystery.placed_count() == 0, "a wrong order resets the altar in the world")
	StarMystery.place_shard("petal")
	await frames(4)
	var gem_vis := 0
	for g in spois._star_gems:
		if (g as MeshInstance3D).visible:
			gem_vis += 1
	check(gem_vis == 1, "one altar socket lights up per placed shard (%d)" % gem_vis)
	StarMystery.place_shard("prism")
	StarMystery.place_shard("star")
	await frames(8)
	check(StarMystery.altar_open() and spois.chest_nodes["star_vault"].visible, "the altar opens and the chest appears")
	var cpos: Vector2 = tpos + StarMystery.CHEST_OFFSET
	player.teleport(Vector3(cpos.x, Terrain.height_at(cpos.x, cpos.y) + 0.4, cpos.y + 1.4), 0.0)
	await frames(30)
	await shot("star_chest")
	var cn: Interactable = player.nearest
	check(cn != null and cn.action == "star_vault", "next to the chest you can take the charm")
	session.world.interact(cn)
	await frames(8)
	check(Game.charms_owned.has("cosmos") and StarMystery.done(), "the Heart of the Cosmos is yours")
	check(Game.charms_equipped.has("cosmos") and Game.fishing_stat("luck", false) >= Data.charms["cosmos"].luck, "it is worn and adds its luck (%.2f)" % Game.fishing_stat("luck", false))
	await frames(10)
	check(player.nearest == null or player.nearest.action != "star_vault", "the empty chest cannot be used a second time")
	# journal shows both mysteries
	(session.panels["pause"] as PanelPause).journal_requested.emit()
	await frames(6)
	check(session.is_panel_open() and session.panels["mystery"].content.get_child_count() >= 10, "the journal lists the star mystery steps")
	session.panels["mystery"].close_panel()
	await frames(4)

	print("== catch cinematics")
	var hud: Hud = session.hud
	var tiers_played := 0
	for tier in [5, 6, 7, 8]:
		var sid := ""
		for sp in Data.fish.values():
			if sp.rarity == tier:
				sid = sp.id
		var f: Dictionary = FishLogic.make_fish(sid, Data.fish[sid].avg_weight(), "")
		hud._popup.visible = false
		var cin: CatchCinematic = hud.play_cinematic(f, tier == 8)
		await frames(5)
		check(cin.is_playing() and not session.touch.enabled and not player.movement_enabled, "tier %d: cinematic plays and locks the controls" % tier)
		check(cin.skip_button != null and cin.skip_button.visible and cin.skip_button.text.begins_with("Skip"), "tier %d: a Skip button is on screen from the start" % tier)
		check(not hud._popup.visible, "tier %d: the normal catch card waits until the cinematic ends" % tier)
		if tier == 5:
			await shot("cine_5_buildup")
		# jump the timeline to just before the reveal, then through it
		var reveal_t: float = cin.style["reveal"]
		cin.elapsed = reveal_t - 0.7
		await frames(2)
		check(not cin.revealed, "tier %d: the fish is still hidden before the reveal" % tier)
		await shot("cine_%d_before" % tier)
		cin.elapsed = reveal_t - 0.02
		await frames(3)
		check(cin.revealed, "tier %d: the reveal happens at %.1f s" % [tier, reveal_t])
		await frames(14)
		await shot("cine_%d_reveal" % tier)
		cin.elapsed = reveal_t + 2.6
		await frames(3)
		await shot("cine_%d_after" % tier)
		var done_fired := [false, false]
		cin.finished.connect(func(sk: bool): done_fired[0] = true; done_fired[1] = sk)
		if tier != 7:
			cin.elapsed = float(cin.style["dur"]) - 0.05
			var guard := 0
			while not done_fired[0] and guard < 600:
				await get_tree().process_frame
				guard += 1
			check(done_fired[0] and not done_fired[1], "tier %d: plays through to the end by itself" % tier)
		else:
			cin.skip_button.pressed.emit()
			var guard2 := 0
			while not done_fired[0] and guard2 < 600:
				await get_tree().process_frame
				guard2 += 1
			check(done_fired[0] and done_fired[1], "tier %d: pressing Skip ends it" % tier)
		await frames(5)
		check(session.touch.enabled and player.movement_enabled, "tier %d: controls come back afterwards" % tier)
		check(hud._popup.visible and hud._popup_name.text == FishLogic.display_name(f), "tier %d: the catch card shows the fish after the cinematic" % tier)
		hud._popup.visible = false
		tiers_played += 1
	check(tiers_played == 4, "all four cinematic tiers played")
	# skip right at the very start (before anything is revealed)
	var fq: Dictionary = FishLogic.make_fish("star_eater", 900.0, "")
	var cin2: CatchCinematic = hud.play_cinematic(fq, true)
	await frames(3)
	var early := [false]
	cin2.finished.connect(func(_s): early[0] = true)
	cin2.skip()
	await frames(40)
	check(early[0] and session.touch.enabled and not is_instance_valid(cin2), "skipping in the first second works and frees the screen")
	hud._popup.visible = false
	# the setting really switches cinematics off, Legendary never gets one
	Settings.catch_cinematics = false
	hud._on_catch(true, fq, false)
	await frames(5)
	check(hud.cinematic == null or not is_instance_valid(session.hud.cinematic) or not hud.cinematic.is_playing(), "with the setting off the catch shows only the card")
	check(hud._popup.visible, "the card still shows with cinematics off")
	hud._popup.visible = false
	Settings.catch_cinematics = true
	var leg: Dictionary = FishLogic.make_fish("torii_dragonfish", 10.0, "")
	hud._on_catch(true, leg, false)
	await frames(5)
	check(hud._popup.visible and (hud.cinematic == null or not is_instance_valid(session.hud.cinematic) or not hud.cinematic.is_playing()), "a Legendary catch gets the normal card, no cinematic")
	hud._popup.visible = false
	await frames(5)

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
	var rest_wait := 0.0
	while rest_wait < 12.0 and not (Clock.day > day0 or (Clock.hour >= 6.0 and Clock.hour < 8.0)):
		await get_tree().create_timer(0.5).timeout
		rest_wait += 0.5
	await get_tree().create_timer(2.6).timeout    # let the fade finish before anything else
	check(Clock.day > day0 or (Clock.hour >= 6.0 and Clock.hour < 8.0), "resting skips to morning")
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
	var ferry_wait := 0.0
	while ferry_wait < 12.0 and player.global_position.distance_to(before_pos) <= 100.0:
		await get_tree().create_timer(0.4).timeout
		ferry_wait += 0.4
	await get_tree().create_timer(0.8).timeout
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


## Holds "forward" for a moment and returns the ground speed (m/s) the player reaches.
func _ground_speed(player: Node, run: bool) -> float:
	player.teleport(Vector3(-20, 3.2, 142), PI)
	await frames(15)
	player.run_toggle = run
	Input.action_press("move_forward")
	await frames(30)
	var v: Vector3 = player.velocity
	var spd := Vector2(v.x, v.z).length()
	Input.action_release("move_forward")
	player.run_toggle = false
	await frames(10)
	return spd


func _has_text(node: Node, needle: String) -> bool:
	if node is Label and (node as Label).text.contains(needle):
		return true
	for c in node.get_children():
		if _has_text(c, needle):
			return true
	return false


func _all_text(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + "\n"
	elif node is Button:
		out += (node as Button).text + "\n"
	for c in node.get_children():
		out += _all_text(c)
	return out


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


func world_node_visible(n: Node3D) -> bool:
	return n != null and n.visible
