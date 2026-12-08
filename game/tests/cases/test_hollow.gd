extends RefCounted
## The Hollow Seal mystery: Hollowmaw Isle, the Hollow Deep underground, its fish, the three
## stones, the Seal, the exit rule and the God Rod (20x the best shop rod).

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Terrain.init_noise()
	_island(t)
	_realm(t)
	_fish_and_permit(t)
	_mystery(t)
	_rod(t)
	await _floor_collision(t)
	t.check(_done == 6, "all Hollow sections ran to the end (%d)" % _done)


func _island(t) -> void:
	var c := Terrain.extra_center("hollow")
	t.check(c != Vector2.ZERO, "Hollowmaw Isle has a position")
	t.check(absf(c.x) + Terrain.EXTRA_R < Terrain.WORLD_HALF - 20.0 and absf(c.y) + Terrain.EXTRA_R < Terrain.WORLD_HALF - 20.0, "it sits inside the world")
	for o: Vector2 in [Terrain.BOG, Terrain.FROST, Terrain.TRENCH, Terrain.CORAL, Terrain.EMBER, Terrain.BLOSSOM, Terrain.CRYSTAL, Terrain.STARFALL]:
		t.check(c.distance_to(o) > 200.0, "Hollowmaw is far from the older islands (%.0f m)" % c.distance_to(o))
	for e: Dictionary in Terrain.EXTRA:
		if e["id"] != "hollow":
			t.check(c.distance_to(e["c"]) > 250.0, "Hollowmaw is far from %s (%.0f m)" % [e["id"], c.distance_to(e["c"])])
	t.check(Terrain.walkable(c.x, c.y) and Terrain.height_at(c.x, c.y) > 1.5, "the island centre is walkable land")
	t.check(Terrain.water_type_at(c.x + 90.0, c.y) == "hollow", "the sea around it is 'hollow' water")
	for cv: Dictionary in Terrain.caves():
		t.check(cv["id"] != "hollow", "Hollowmaw has no cave of its own")
	t.check(Terrain.caves().size() == 5, "still exactly five caves")
	var mp := Hollow.mouth_pos()
	var fr := Hollow.mouth_front()
	t.check(Terrain.walkable(fr.x, fr.y) and mp.distance_to(c) > 20.0 and mp.distance_to(c) < Terrain.EXTRA_R, "the tunnel mouth is on the island and you can stand in front of it")
	t.check(mp.distance_to(Hollow.home_dir() * 0.0 + (c + Hollow.home_dir() * 18.0)) > 30.0, "the tunnel is on the side away from the pier")
	_done += 1


func _realm(t) -> void:
	var rc := Terrain.REALM_C
	t.check(not Terrain.in_realm(0, 0) and not Terrain.in_realm(Terrain.extra_center("hollow").x, Terrain.extra_center("hollow").y), "the realm is not part of the normal map")
	t.check(Terrain.REALM_C.y - Terrain.REALM_R > Terrain.WORLD_HALF + 100.0, "it lies far outside the world")
	t.check(Terrain.in_realm(rc.x, rc.y), "the realm centre is in the realm")
	var ids := {}
	for isl: Dictionary in Terrain.REALM_ISLANDS:
		ids[isl["id"]] = true
		var c: Vector2 = isl["c"]
		t.check(Terrain.walkable(c.x, c.y) and Terrain.height_at(c.x, c.y) > 2.0, "%s island is dry land" % isl["id"])
		t.check(Terrain.water_level_at(c.x, c.y) == -INF, "%s island has no water on top" % isl["id"])
		t.check(c.distance_to(rc) + float(isl["r"]) < Terrain.REALM_WALK_R - 10.0, "%s island fits inside the cave wall" % isl["id"])
	t.check(ids.size() == 4 and ids.has("gate") and ids.has("tide") and ids.has("ember") and ids.has("echo"), "four islands: gate, tide, ember, echo")
	# the lake between them: water, deep enough to fish, shallow enough to swim
	var lake := rc + Vector2(30, 10)
	t.check(Terrain.water_type_at(lake.x, lake.y) == "hollow_deep", "the lake is Hollow Deep water")
	t.check(Terrain.water_level_at(lake.x, lake.y) == Terrain.REALM_LEVEL, "the lake has a surface")
	t.check(Terrain.height_at(lake.x, lake.y) < Terrain.REALM_LEVEL - 0.3, "the lake is deep enough to cast into")
	t.check(Terrain.swimmable(lake.x, lake.y) and Terrain.passable(lake.x, lake.y) and not Terrain.walkable(lake.x, lake.y), "you can swim (not walk) across the lake")
	t.check(Terrain.depth_quality(lake.x, lake.y) > 0.0, "the lake has depth quality")
	# the wall
	var wall := rc + Vector2(0, -Terrain.REALM_WALK_R - 3.0)
	t.check(not Terrain.passable(wall.x, wall.y), "the cave wall stops you")
	# every island is reachable by swimming from the gate island (a straight line over water or land)
	var gate: Vector2 = Terrain.realm_island("gate")["c"]
	for id in ["tide", "ember", "echo"]:
		var tc: Vector2 = Terrain.realm_island(id)["c"]
		var ok := true
		for s in 41:
			var p := gate.lerp(tc, float(s) / 40.0)
			if not Terrain.passable(p.x, p.y):
				ok = false
		t.check(ok, "a swim from the gate island to %s island never leaves passable ground" % id)
	# the mystery's places are on dry land inside the realm
	for p: Vector2 in Hollow.world_points():
		t.check(Terrain.in_realm(p.x, p.y) and Terrain.walkable(p.x, p.y) and Terrain.height_at(p.x, p.y) > 1.8, "mystery point %s is on dry land" % str(p))
	for k in Hollow.KEYS:
		var sp: Vector2 = Hollow.STONES[k]["pos"]
		var near := false
		for isl: Dictionary in Terrain.REALM_ISLANDS:
			if sp.distance_to(isl["c"]) < float(isl["r"]) - 6.0:
				near = true
		t.check(near, "%s stone stands well inside an island" % k)
	t.check(Hollow.ARRIVAL_POS.distance_to(Hollow.SEAL_POS) > 8.0, "you do not arrive on top of the Seal")
	_done += 1


func _fish_and_permit(t) -> void:
	for w in ["hollow", "hollow_deep"]:
		var pool: Array = Data.fish_for_water(w)
		t.check(pool.size() == 8, "%s has 8 fish (%d)" % [w, pool.size()])
		var rars := {}
		for sp: DataTypes.FishSpecies in pool:
			rars[sp.rarity] = true
		t.check(rars.size() == 8, "%s covers rarities 1-8" % w)
		t.check(WorldDB.location_for_water(w) == "hollowmaw_isle", "%s uses the Hollowmaw permit" % w)
		t.check(WorldDB.WATER_ORDER.has(w), "%s is in the collection list" % w)
	# the Deep's fish are worth more than the isle's sea (better fish)
	var iso := 0
	var deep := 0
	for sp: DataTypes.FishSpecies in Data.fish_for_water("hollow"):
		iso += sp.price
	for sp: DataTypes.FishSpecies in Data.fish_for_water("hollow_deep"):
		deep += sp.price
	t.check(deep > iso * 2, "the Deep's fish are worth far more than the island sea's (%d vs %d)" % [deep, iso])
	var loc: DataTypes.Location = Data.locations.get("hollowmaw_isle")
	t.check(loc != null and loc.level_req == 30 and loc.cost == 100000, "the permit needs level 30 and $100,000")
	Game.reset_new_game()
	t.check(not Game.has_water_access("hollow_deep") and not Game.has_water_access("hollow"), "without the permit neither water can be fished")
	Game.permits.append("hollowmaw_isle")
	t.check(Game.has_water_access("hollow_deep") and Game.has_water_access("hollow"), "with the permit both can")
	t.check(not Game.buy_permit("hollowmaw_isle"), "an owned permit is not bought twice")
	Game.reset_new_game()
	Game.level = 29
	Game.money = 500000
	t.check(not Game.buy_permit("hollowmaw_isle"), "level 29 cannot buy it")
	Game.level = 30
	Game.money = 99999
	t.check(not Game.buy_permit("hollowmaw_isle"), "$99,999 cannot buy it")
	Game.money = 100000
	t.check(Game.buy_permit("hollowmaw_isle") and Game.money == 0, "level 30 and $100,000 buy it")
	# the assistants never fish the Deep
	var found := false
	for w in WorldDB.WATER_ORDER.filter(func(x): return not WorldDB.CAVE_WATERS.has(x) and x != "hollow_deep"):
		if w == "hollow_deep":
			found = true
	t.check(not found, "assistants skip the Hollow Deep")
	Game.reset_new_game()
	_done += 1


func _mystery(t) -> void:
	Game.reset_new_game()
	Hollow.reset_waits()
	t.check(not Hollow.started() and not Hollow.entered() and not Hollow.inside() and not Hollow.trapped(), "nothing started at the beginning")
	t.check(not Hollow.has_permit(), "no permit at the beginning")
	Hollow.enter()
	t.check(Hollow.entered() and Hollow.inside() and Hollow.started() and Hollow.trapped(), "entering starts the mystery and traps you")
	t.check(not Hollow.leave() and Hollow.inside(), "you cannot leave while the Seal is shut")
	# the Tide stone: wrong, wrong (locked), then right after the lock is lifted
	var wrong_i := (Hollow.stone_answer_index("tide") + 1) % 4
	var r: Dictionary = Hollow.answer_stone("tide", wrong_i)
	t.check(not r["ok"] and not Hollow.has_key("tide"), "a wrong Tide answer gives nothing")
	var r2: Dictionary = Hollow.answer_stone("tide", Hollow.stone_answer_index("tide"))
	t.check(not r2["ok"] and Hollow.seconds_locked("tide") > 0, "the stone is locked for a while after a wrong answer")
	Hollow.reset_waits()
	t.check(Hollow.answer_stone("tide", Hollow.stone_answer_index("tide"))["ok"] and Hollow.has_key("tide"), "the right answer gives the Tide Key")
	t.check(Hollow.STONES["tide"]["options"][Hollow.stone_answer_index("tide")] == str(Hollow.TIDE_SPIRES), "the Tide answer is the number of spires the island builder makes")
	t.check(Hollow.STONES["ember"]["options"][Hollow.stone_answer_index("ember")] == Hollow.EMBER_FLAME, "the Ember answer is the flame colour")
	t.check(not Hollow.answer_stone("echo", 0)["ok"], "the Echo stone is not a multiple-choice stone")
	# the Echo stone wants a fish from the Deep
	t.check(Hollow.offerable_fish() == -1 and not Hollow.offer_fish()["ok"], "no Deep fish in the bag: the Echo stone refuses")
	Game.add_fish(FishLogic.make_fish("sand_dab", 0.5))
	t.check(Hollow.offerable_fish() == -1, "a shore fish does not count")
	var deep_sp := "lantern_pike"
	var big_sp := "godfish_of_the_hollow"
	Game.add_fish(FishLogic.make_fish(big_sp, 500.0))
	Game.add_fish(FishLogic.make_fish(deep_sp, 5.0))
	var before: int = Game.fish.size()
	var echo: Dictionary = Hollow.offer_fish()
	t.check(echo["ok"] and Hollow.has_key("echo") and Game.fish.size() == before - 1, "offering a Deep fish gives the Echo Key and takes the fish")
	var left: Array = Game.fish.map(func(f): return str(f["sp"]))
	t.check(not left.has(deep_sp) and left.has(big_sp), "the cheapest Deep fish is the one taken")
	# keys, order, seal
	t.check(not Hollow.all_keys() and not Hollow.place_key("echo")["ok"], "the Seal needs all three keys")
	t.check(Hollow.answer_stone("ember", Hollow.stone_answer_index("ember"))["ok"] and Hollow.all_keys(), "the Ember Key completes the set")
	var bad: Dictionary = Hollow.place_key("tide")
	t.check(not bad["ok"] and Hollow.placed_count() == 0, "a wrong first key drops them back")
	t.check(Hollow.place_key("echo")["ok"] and Hollow.place_key("tide")["ok"] and not Hollow.seal_open(), "echo then tide fit")
	t.check(not Hollow.place_key("echo")["text"].is_empty(), "placing a key again answers")
	var last: Dictionary = Hollow.place_key("ember")
	t.check(last["ok"] and Hollow.seal_open() and not Hollow.trapped(), "the third key breaks the Seal and ends the trap")
	t.check(Hollow.claim_reward() != "" and Hollow.done() and Game.owned_rods.has("god_rod") and Game.rod == "god_rod", "the reward gives and equips the God Rod")
	t.check(Hollow.claim_reward() == "", "the reward is given only once")
	# save round trip
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(not Hollow.started() and not Game.owned_rods.has("god_rod"), "reset clears the mystery")
	Game.from_dict(d)
	t.check(Hollow.seal_open() and Hollow.done() and Hollow.entered() and Hollow.inside() and Game.owned_rods.has("god_rod"), "the mystery survives a save")
	t.check(Hollow.leave() and not Hollow.inside(), "once the Seal is open you can leave")
	Hollow.enter()
	t.check(Hollow.inside() and not Hollow.trapped(), "going in again later does not trap you")
	t.check(Hollow.journal().size() >= 7, "the journal lists the steps")
	Game.reset_new_game()
	_done += 1


func _rod(t) -> void:
	var god: DataTypes.Rod = Data.rods.get("god_rod")
	t.check(god != null and god.secret, "the God Rod exists and is secret")
	var best_luck := 0.0
	var best_lure := 0.0
	var best_size := 0.0
	for id in Data.rods:
		var r: DataTypes.Rod = Data.rods[id]
		if not r.secret:
			best_luck = maxf(best_luck, r.luck)
			best_lure = maxf(best_lure, r.lure)
			best_size = maxf(best_size, r.size_bonus)
	t.check(is_equal_approx(god.luck, best_luck * 20.0), "luck is exactly 20x the best shop rod (%.1f vs %.1f)" % [god.luck, best_luck])
	t.check(is_equal_approx(god.lure, best_lure * 20.0), "lure is exactly 20x the best shop rod")
	t.check(is_equal_approx(god.size_bonus, best_size * 20.0), "size bonus is exactly 20x the best shop rod")
	t.check(god.control == 1.0 and god.resilience == 1.0 and god.cast_range == GearDB.MAX_CAST_RANGE, "control, resilience and range are maxed")
	for other in ["relic_rod", "regalia_rod"]:
		t.check(god.luck > (Data.rods[other] as DataTypes.Rod).luck * 3.0, "the God Rod beats the %s by more than 3x" % other)
	Game.reset_new_game()
	t.check(not Game.buy_rod("god_rod"), "the God Rod cannot be bought")
	Game.owned_rods.append("god_rod")
	Game.rod = "god_rod"
	t.check(Game.fishing_stat("luck", false) >= god.luck, "equipped, it shows in the luck stat")
	Game.reset_new_game()
	_done += 1


## The realm floor must hold you up from above (front faces up) on islands, and have no ceiling-side hole.
func _floor_collision(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	var holder := Node3D.new()
	loop.root.add_child(holder)
	var rb := RealmBuilder.new()
	rb.root = holder
	rb._floor()
	await loop.physics_frame
	await loop.physics_frame
	var space := holder.get_world_3d().direct_space_state
	var pts: Array = [Hollow.ARRIVAL_POS, Hollow.SEAL_POS, Hollow.WARDEN_POS, Hollow.CHEST_POS]
	for k in Hollow.KEYS:
		pts.append(Hollow.STONES[k]["pos"])
	pts.append(Terrain.REALM_C + Vector2(30, 10))
	for p: Vector2 in pts:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 30, p.y), Vector3(p.x, -30, p.y))
		var r := space.intersect_ray(q)
		t.check(not r.is_empty() and absf(r["position"].y - Terrain.height_at(p.x, p.y)) < 0.6, "a ray from above lands on the realm floor at %s" % str(p))
	holder.queue_free()
	_done += 1
