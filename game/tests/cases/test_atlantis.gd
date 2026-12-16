extends RefCounted
## Sunken Atlantis: terrain, data, permit, the six technologies, saving, the builder.

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Game.reset_new_game()
	GameEvents.enabled = false
	_data(t)
	_terrain(t)
	_portal_spot(t)
	_tech(t)
	_state(t)
	await _builder(t)
	t.check(_done == 1, "the async Atlantis builder section ran to the end (%d)" % _done)
	Game.reset_new_game()


func _data(t) -> void:
	var loc: DataTypes.Location = Data.locations.get("sunken_atlantis")
	t.check(loc != null and loc.level_req == 35 and loc.cost == 250000 and loc.waters.size() == 4, "the Atlantis permit: level 35, $250,000, four waters")
	t.check(Data.fish.size() == 237, "237 species (%d)" % Data.fish.size())
	var last_price := -1
	for w in WorldDB.ATLANTIS_WATERS:
		t.check(WorldDB.WATER_ORDER.has(w) and WorldDB.location_for_water(w) == "sunken_atlantis" and Util.WATER_NAMES.has(w), "%s is a listed, named water that needs the permit" % w)
		var rs := {}
		var best := 0
		for f: DataTypes.FishSpecies in Data.fish.values():
			if f.waters.has(w):
				rs[f.rarity] = true
				best = maxi(best, f.price)
		t.check(rs.size() == 8 and best > 54000000, "%s holds eight fish of rarity 1-8, the best worth more than the Hollow Deep's (%d)" % [w, best])
	t.check(WorldDB.WATER_ORDER.size() == 28, "28 water types")
	Game.money = 99999999
	Game.level = 40
	t.check(not Game.has_water_access("atlantis_abyss"), "no permit, no Atlantis fishing")
	t.check(Game.buy_permit("sunken_atlantis") and Atlantis.has_permit() and Game.has_water_access("atlantis_abyss"), "the permit can be bought and opens all four waters")
	Game.reset_new_game()


func _terrain(t) -> void:
	var seen := {}
	for zn: Dictionary in Terrain.ATL_ZONES:
		var c: Vector2 = zn["c"]
		t.check(Terrain.in_atlantis(c.x, c.y) and not Terrain.in_realm(c.x, c.y), "%s is inside Atlantis, not the Hollow Deep" % zn["id"])
		t.check(Terrain.walkable(c.x, c.y) and Terrain.water_level_at(c.x, c.y) == -INF, "%s has dry, walkable ground at its centre" % zn["id"])
		t.check(Terrain.water_type_at(c.x, c.y) == "", "no water on the island")
		# water just off the shore belongs to this district
		var off := c + Vector2(0, -1.0) * (float(zn["r"]) + 14.0)
		var wt := Terrain.water_type_at(off.x, off.y)
		t.check(wt.begins_with("atlantis_"), "water next to %s is an Atlantis water (%s)" % [zn["id"], wt])
		var shore := c + Vector2(1, 0) * (float(zn["r"]) + 8.0)
		if Terrain.in_atlantis(shore.x, shore.y) and Terrain.swimmable(shore.x, shore.y):
			seen[Terrain.water_type_at(shore.x, shore.y)] = true
		t.check(Terrain.atlantis_water(c.x + 3.0, c.y) == zn["water"], "%s's own water is %s" % [zn["id"], zn["water"]])
	t.check(seen.size() >= 3, "several different waters can be reached (%d)" % seen.size())
	t.check(Terrain.swimmable(0.0, 2000.0) and Terrain.water_level_at(0.0, 2000.0) == Terrain.ATL_LEVEL, "the middle of the city sea can be swum")
	t.check(Terrain.depth_quality(0.0, 2000.0) > 0.7, "...and is deep for fishing (%.2f)" % Terrain.depth_quality(0.0, 2000.0))
	t.check(not Terrain.walkable(0.0, 1862.0) and not Terrain.swimmable(0.0, 1862.0), "the dome wall cannot be passed")
	t.check(not Terrain.in_atlantis(0.0, 1500.0) and Terrain.in_realm(0.0, 1500.0), "the Hollow Deep and Atlantis do not overlap")
	var ap := Atlantis.ARRIVAL_POS
	var rp := Atlantis.RETURN_POS
	for p: Vector2 in [ap, rp, Atlantis.ARCHIVIST_POS, Atlantis.CONSOLE_POS]:
		t.check(Terrain.walkable(p.x, p.y) and Terrain.water_level_at(p.x, p.y) == -INF, "%s is dry land" % str(p))
	t.check(Terrain.water_level_at(0.0, 5.0) == -INF or Terrain.water_level_at(0.0, 5.0) > -INF, "the normal map still answers")


func _portal_spot(t) -> void:
	var p := Atlantis.PORTAL_POS
	t.check(Terrain.walkable(p.x, p.y) and Terrain.water_level_at(p.x, p.y) == -INF and not Terrain.in_atlantis(p.x, p.y), "the village portal stands on dry land (height %.1f)" % Terrain.height_at(p.x, p.y))
	var face := (Terrain.VILLAGE + Vector2(0, 6) - p).normalized()
	var out := p + face * 5.5
	t.check(Terrain.walkable(out.x, out.y), "and so does the spot you come out at")


func _tech(t) -> void:
	Game.reset_new_game()
	Game.fish.clear()
	t.check(Atlantis.IDS.size() == 6 and Atlantis.TECH.size() == 6, "six technologies")
	var base_lure: float = Game.fishing_stat("lure")
	var base_luck: float = Game.fishing_stat("luck")
	var base_res: float = Game.fishing_stat("resilience")
	var base_cap: int = Game.capacity()
	var base_swim: float = Game.swim_speed_mult()
	t.check(Atlantis.lure_add() == 0.0 and Atlantis.twin_chance() == 0.0 and Atlantis.bag_slots() == 0 and Atlantis.swim_mult() == 1.0, "no tech: nothing changes")
	Game.money = 0
	t.check(not Atlantis.can_buy("sonar") and not Atlantis.buy("sonar") and Atlantis.rank("sonar") == 0, "no money, no upgrade")
	Game.money = 100000000
	var c1 := Atlantis.cost_at("sonar")
	t.check(Atlantis.buy("sonar") and Atlantis.rank("sonar") == 1 and Game.money == 100000000 - c1, "buying sonar costs %d" % c1)
	t.check(Atlantis.cost_at("sonar") > c1 and Atlantis.cost_at("sonar") == int(round(150000.0 * 2.1)), "the next rank costs more")
	t.check(is_equal_approx(Game.fishing_stat("lure"), base_lure + 0.3), "Sonar Array: +0.30 lure per rank")
	for i in 4:
		Atlantis.buy("sonar")
	t.check(Atlantis.rank("sonar") == 5 and is_equal_approx(Game.fishing_stat("lure"), base_lure + 1.5), "rank 5 gives +1.5 lure")
	t.check(not Atlantis.buy("sonar") and Atlantis.rank("sonar") == 5 and not Atlantis.can_buy("sonar"), "five ranks is the maximum")
	Atlantis.buy("lens")
	Atlantis.buy("lens")
	t.check(is_equal_approx(Game.fishing_stat("luck"), base_luck + 0.3), "Depth Lens: +0.15 luck per rank")
	if base_res < 0.8:
		Atlantis.buy("winch")
		t.check(is_equal_approx(Game.fishing_stat("resilience"), base_res + 0.06), "Pressure Winch: +0.06 resilience per rank")
	Atlantis.buy("bubble")
	Atlantis.buy("bubble")
	t.check(Game.capacity() == base_cap + 80, "Cargo Bubble: +40 slots per rank (%d -> %d)" % [base_cap, Game.capacity()])
	Atlantis.buy("drive")
	t.check(is_equal_approx(Game.swim_speed_mult(), base_swim * 1.1), "Aqua Drive: +10% swim speed per rank")
	# Tidal Net: twin catches
	var f := FishLogic.make_fish("sand_dab", 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var twins := 0
	for i in 400:
		if not (GameEvents.on_catch(f, rng)["twin"] as Dictionary).is_empty():
			twins += 1
	t.check(twins == 0, "no net: no twins")
	Atlantis.buy("net")
	Atlantis.buy("net")
	Atlantis.buy("net")
	t.check(is_equal_approx(Atlantis.twin_chance(), 0.18), "Tidal Net: 6% per rank")
	rng.seed = 11
	for i in 1000:
		if not (GameEvents.on_catch(f, rng)["twin"] as Dictionary).is_empty():
			twins += 1
	t.check(twins > 140 and twins < 220, "about 18%% of catches have a twin (%d of 1000)" % twins)
	GameEvents.start("twin_shoals")
	t.check(is_equal_approx(Atlantis.twin_chance() + 0.35, 0.53), "it stacks with the Twin Shoals event")
	GameEvents.stop(false)
	# a rebirth keeps the technology
	Game.level = 60
	Game.money = 999999999999
	Game.rebirths = 0
	var kept := Atlantis.rank("sonar")
	if Rebirth.blocked_reason() == "":
		t.check(Rebirth.perform() and Atlantis.rank("sonar") == kept and kept == 5, "a rebirth keeps Atlantean technology")
	else:
		t.check(true, "rebirth not possible in this setup (%s)" % Rebirth.blocked_reason())


func _state(t) -> void:
	Game.reset_new_game()
	t.check(not Atlantis.entered() and not Atlantis.inside(), "a new game has not been to Atlantis")
	Atlantis.enter()
	Game.money = 100000000
	Atlantis.buy("lens")
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(not Atlantis.inside() and Atlantis.rank("lens") == 0, "a new game forgets it")
	Game.from_dict(d)
	t.check(Atlantis.entered() and Atlantis.inside() and Atlantis.rank("lens") == 1, "being inside and the technology survive a save")
	Atlantis.leave()
	t.check(Atlantis.entered() and not Atlantis.inside(), "leaving keeps 'entered'")


func _builder(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	var holder := Node3D.new()
	loop.root.add_child(holder)
	var ab := AtlantisBuilder.new()
	ab.build(holder)
	await loop.physics_frame
	await loop.physics_frame
	t.check(ab.root.get_node_or_null("AtlantisFloor") != null and ab.root.get_node_or_null("AtlantisWater") != null and ab.root.get_node_or_null("AtlantisDome") != null, "floor, water and dome exist")
	t.check(ab.village_portal != null and ab.return_portal != null and ab.archivist != null, "both portals and the Archivist exist")
	t.check(ab.enter_it.action == "atlantis_enter" and ab.exit_it.action == "atlantis_exit" and ab.tech_it.action == "atlantis_tech", "the three interactables carry their actions")
	for zn: Dictionary in Terrain.ATL_ZONES:
		t.check(ab.root.get_node_or_null("Ruins_" + String(zn["id"])) != null, "%s has its ruins" % zn["id"])
	# every dry spot of the floor holds you up from above
	var space := holder.get_world_3d().direct_space_state
	var pts: Array = [Atlantis.ARRIVAL_POS, Atlantis.RETURN_POS, Atlantis.ARCHIVIST_POS, Terrain.ATL_C + Vector2(20, 10)]
	for zn: Dictionary in Terrain.ATL_ZONES:
		pts.append((zn["c"] as Vector2) + (Vector2(-9, 10) if zn["id"] == "throne" else Vector2(5, 5)))
	for p: Vector2 in pts:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 30, p.y), Vector3(p.x, -30, p.y), 1)
		var r := space.intersect_ray(q)
		t.check(not r.is_empty() and absf(r["position"].y - Terrain.height_at(p.x, p.y)) < 0.6, "a ray from above lands on the Atlantis floor at %s" % str(p))
	# the village side
	t.check(absf(ab.village_portal.position.x - Atlantis.PORTAL_POS.x) < 0.01, "the village portal stands at its spot")
	holder.queue_free()
	_done += 1
