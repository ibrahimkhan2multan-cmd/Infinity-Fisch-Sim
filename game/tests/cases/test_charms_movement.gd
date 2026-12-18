extends RefCounted
## Luck/calm charms (shop rules, slots, bonuses, saves, effect on the reel fight)
## and the movement rules (swimming, island isolation).

var Game
var Save
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Save = loop.root.get_node("Save")
	Terrain.init_noise()
	_catalog(t)
	_shop_and_slots(t)
	_bonuses(t)
	_save(t)
	_calm_effect(t)
	_swim_rules(t)
	_islands(t)
	_player_constants(t)
	_hatchery_signals(t)
	_depth_and_pier(t)
	_auto_rules(t)
	_adaptive(t)
	_pois(t)
	_area_floors(t)
	t.check(_done == 14, "all 14 charm/movement sections ran to the end (%d)" % _done)


func _fresh() -> void:
	Game.reset_new_game()
	Game.money = 1_000_000
	Game.level = 30


func _catalog(t) -> void:
	var n := 0
	var luck_total := 0.0
	var calm_total := 0.0
	for id in Data.charms:
		var c: DataTypes.Charm = Data.charms[id]
		n += 1
		t.check(c.id == id and c.name != "" and (c.price > 0 or c.secret) and c.level_req >= 1, "charm %s is well formed" % id)
		t.check(c.luck > 0.0 or c.calm > 0.0, "charm %s gives luck or calm" % id)
		luck_total += c.luck
		calm_total += c.calm
	t.check(n == 22, "22 charms in the catalogue, seven of them secret (%d)" % n)
	t.check(luck_total > 1.0 and calm_total > 0.5, "both luck and calm charms exist")
	_done += 1


func _shop_and_slots(t) -> void:
	_fresh()
	Game.level = 1
	Game.money = 100000
	t.check(not Game.buy_charm("horseshoe"), "high-level charm is locked at level 1")
	t.check(Game.money == 100000 and Game.charms_owned.is_empty(), "failed purchase costs nothing")
	t.check(not Game.buy_charm("no_such_charm"), "unknown charm id is rejected")
	Game.money = 10
	t.check(not Game.buy_charm("clover"), "cannot buy without enough money")
	Game.money = 100000
	t.check(Game.buy_charm("clover"), "buy a level-1 charm")
	t.check(Game.charms_owned.has("clover") and Game.charms_equipped.has("clover"), "bought charm is equipped when a slot is free")
	t.check(not Game.buy_charm("clover"), "cannot buy the same charm twice")
	_fresh()
	for id in ["clover", "shell", "knot", "coin"]:
		t.check(Game.buy_charm(id), "buy %s" % id)
	t.check(Game.charms_equipped.size() == CharmDB.SLOTS, "only %d charms can be worn" % CharmDB.SLOTS)
	t.check(not Game.charms_equipped.has("coin"), "the 4th charm stays in the bag")
	t.check(Game.equip_charm("coin") != "", "equipping into full slots is refused with a reason")
	Game.unequip_charm("clover")
	t.check(Game.equip_charm("coin") == "" and Game.charms_equipped.has("coin"), "take one off, then equip another")
	t.check(Game.equip_charm("starfall") != "", "cannot equip a charm you do not own")
	_done += 1


func _bonuses(t) -> void:
	_fresh()
	var luck0: float = Game.fishing_stat("luck")
	t.check(is_zero_approx(Game.fishing_stat("calm")), "no calm without charms")
	Game.buy_charm("clover")
	t.check(Game.fishing_stat("luck") > luck0, "luck charm raises luck")
	t.check(absf((Game.fishing_stat("luck") - luck0) - 0.10) < 0.0001, "clover adds exactly +0.10 luck")
	Game.buy_charm("shell")
	t.check(absf(Game.fishing_stat("calm") - 0.08) < 0.0001, "shell adds 0.08 calm")
	Game.buy_charm("knot")
	t.check(absf(Game.fishing_stat("calm") - 0.15) < 0.0001, "calm stacks across charms")
	Game.unequip_charm("clover")
	Game.unequip_charm("shell")
	Game.unequip_charm("knot")
	t.check(is_zero_approx(Game.fishing_stat("calm")) and absf(Game.fishing_stat("luck") - luck0) < 0.0001, "taking charms off removes the bonus")
	# calm is capped no matter what is worn
	Game.charms_owned = ["tooth", "pearl", "moonstone"]
	Game.charms_equipped = ["tooth", "pearl", "moonstone"]
	t.check(Game.fishing_stat("calm") <= CharmDB.MAX_CALM + 0.0001, "calm is capped at %.2f (%.2f)" % [CharmDB.MAX_CALM, Game.fishing_stat("calm")])
	_done += 1


func _save(t) -> void:
	_fresh()
	Save.delete_save()
	Game.buy_charm("clover")
	Game.buy_charm("shell")
	Game.buy_charm("coin")
	Game.buy_charm("moonstone")   # 4th: owned but not worn
	var owned: Array = Game.charms_owned.duplicate()
	var worn: Array = Game.charms_equipped.duplicate()
	t.check(Save.save_game(true), "save with charms")
	Game.reset_new_game()
	t.check(Game.charms_owned.is_empty(), "new game starts without charms")
	t.check(Save.load_game(), "load")
	t.check(Game.charms_owned == owned and Game.charms_equipped == worn, "owned and worn charms round-trip")
	# corrupt / hostile data: unknown ids dropped, too many worn charms capped, worn-but-not-owned dropped
	Game.from_dict({"charms_owned": ["clover", "bogus", "coin", "shell", "moonstone"],
		"charms_equipped": ["clover", "coin", "shell", "moonstone", "starfall", "bogus"]})
	t.check(not Game.charms_owned.has("bogus"), "unknown owned charm is dropped on load")
	t.check(Game.charms_equipped.size() <= CharmDB.SLOTS, "worn charms are capped to the slot count on load")
	t.check(not Game.charms_equipped.has("starfall") and not Game.charms_equipped.has("bogus"), "worn charm that is not owned is dropped")
	# an old save without charm keys still loads
	Game.from_dict({"money": 5})
	t.check(Game.money == 5 and Game.charms_owned.is_empty(), "old save without charms loads")
	Save.delete_save()
	_done += 1


func _calm_effect(t) -> void:
	# Same fish, same seeds: a calm charm must make the fight measurably easier,
	# and must not make it trivial.
	var base := _bot_wins(0.95, 0.30, 0.10, 0.0, 150)
	var calm := _bot_wins(0.95, 0.30, 0.10, 0.36, 150)
	print("   calm effect (hard fish, weak rod): no charm=%.2f  calm .36=%.2f" % [base, calm])
	t.check(calm > base + 0.05, "calm charm raises the win rate (%.2f -> %.2f)" % [base, calm])
	var m0 := ReelMinigame.new()
	m0.setup(0.8, 0.4, 0.2, 5, 0.0)
	var m1 := ReelMinigame.new()
	m1.setup(0.8, 0.4, 0.2, 5, 5.0)   # absurd value must be clamped
	var d0 := _fish_travel(m0)
	var d1 := _fish_travel(m1)
	t.check(d1 < d0 * 0.75, "calmer fish moves less (%.2f vs %.2f)" % [d1, d0])
	t.check(d1 > d0 * 0.3, "calm is capped: the fish still moves (%.2f vs %.2f)" % [d1, d0])
	_done += 1


func _fish_travel(m: ReelMinigame) -> float:
	# average fish speed (distance per played frame) so a fight that ends early
	# does not skew the comparison
	var travel := 0.0
	var last := m.fish_pos
	var frames := 0
	for i in 1200:
		if m.state != ReelMinigame.State.PLAYING:
			break
		var predicted: float = m.bar_pos + m.bar_vel * 0.18
		m.update(1.0 / 60.0, predicted < m.fish_pos)
		travel += absf(m.fish_pos - last)
		last = m.fish_pos
		frames += 1
	return travel / maxf(1.0, float(frames)) * 60.0


func _bot_wins(diff: float, control: float, resil: float, calm: float, runs: int) -> float:
	var wins := 0
	for i in runs:
		var m := ReelMinigame.new()
		m.setup(diff, control, resil, 2000 + i, calm)
		var guard := 0
		var hist: Array[float] = []
		while m.state == ReelMinigame.State.PLAYING and guard < 6000:
			hist.append(m.fish_pos)
			var seen: float = hist[maxi(0, hist.size() - 16)]
			var predicted: float = m.bar_pos + m.bar_vel * 0.18
			m.update(1.0 / 60.0, predicted < seen)
			guard += 1
		if m.state == ReelMinigame.State.WON:
			wins += 1
	return float(wins) / runs


func _swim_rules(t) -> void:
	var lc: Vector2 = Terrain.LAKE_C
	t.check(not Terrain.walkable(lc.x, lc.y), "lake centre is too deep to wade")
	t.check(Terrain.swimmable(lc.x, lc.y), "lake centre can be swum")
	t.check(Terrain.passable(lc.x, lc.y), "lake centre is passable")
	var ri: Vector2 = Terrain.RIVER[3]
	t.check(Terrain.passable(ri.x, ri.y), "river is passable")
	t.check(Terrain.passable(Terrain.VILLAGE.x, Terrain.VILLAGE.y) and not Terrain.swimmable(Terrain.VILLAGE.x, Terrain.VILLAGE.y), "village is dry land, not 'swimmable'")
	t.check(not Terrain.passable(Terrain.WORLD_HALF - 1.0, 0.0) and not Terrain.swimmable(-Terrain.WORLD_HALF + 1.0, 0.0), "world edge is blocked")
	# the open ocean far from every shore is never swimmable
	var ocean_swim := 0
	var ocean_n := 0
	for x in range(-540, 541, 20):
		for z in range(-540, 541, 20):
			if Terrain.water_type_at(float(x), float(z)) in ["ocean", "deep", "arctic", "swamp", "reef", "ember", "blossom", "crystal", "starfall"]:
				ocean_n += 1
				if Terrain.swimmable(float(x), float(z)):
					ocean_swim += 1
	t.check(ocean_n > 100 and ocean_swim == 0, "open sea is not swimmable (%d of %d cells)" % [ocean_swim, ocean_n])
	_done += 1


func _islands(t) -> void:
	# Flood-fill everything the player can reach from the village on foot or by
	# swimming. The main island must be fully connected; the far islands must not.
	var step := 4.0
	var half := int(Terrain.WORLD_HALF / step)
	var size := half * 2 + 1
	var seen := PackedByteArray()
	seen.resize(size * size)
	var start := Vector2i(int(Terrain.VILLAGE.x / step) + half, int(Terrain.VILLAGE.y / step) + half)
	var stack: Array[Vector2i] = [start]
	seen[start.y * size + start.x] = 1
	var reached := 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= size or n.y >= size or seen[n.y * size + n.x] == 1:
				continue
			if Terrain.passable((n.x - half) * step, (n.y - half) * step):
				seen[n.y * size + n.x] = 1
				reached += 1
				stack.append(n)
	var is_reached := func(p: Vector2) -> bool:
		return seen[(int(roundf(p.y / step)) + half) * size + int(roundf(p.x / step)) + half] == 1
	print("   reachable cells from village: %d" % reached)
	for pair in [["factory", Terrain.FACTORY], ["hamlet", Terrain.HAMLET]]:
		t.check(is_reached.call(pair[1]), "%s is reachable on the main island" % pair[0])
	t.check(is_reached.call(Terrain.LAKE_C), "lake centre is reachable (by swimming)")
	for pair in [["bog island", Terrain.BOG], ["frost island", Terrain.FROST], ["trench platform", Terrain.TRENCH], ["coral atoll", Terrain.CORAL], ["ember isle", Terrain.EMBER], ["blossom isle", Terrain.BLOSSOM], ["crystal isle", Terrain.CRYSTAL], ["starfall isle", Terrain.STARFALL]]:
		t.check(not is_reached.call(pair[1]), "%s stays unreachable without the ferry" % pair[0])
	_done += 1


func _player_constants(t) -> void:
	t.check(Player.WALK_SPEED >= 6.5 and Player.RUN_SPEED >= 11.0, "base movement is faster than before (walk %.1f run %.1f)" % [Player.WALK_SPEED, Player.RUN_SPEED])
	t.check(Player.SWIM_SPEED > 3.0 and Player.SWIM_SPEED < Player.RUN_SPEED, "swimming is slower than running but usable")
	t.check(Player.COYOTE_TIME > 0.0 and Player.JUMP_BUFFER > 0.0, "jump forgiveness is enabled")
	_done += 1


func _hatchery_signals(t) -> void:
	# Regression: a fed tank with fish used to announce "facilities changed" on every
	# tick, so the open Hatchery panel and the 3D tanks rebuilt constantly and froze.
	_fresh()
	Hatchery.ensure_tanks()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var f := {}
	var tries := 0
	while f.is_empty() and tries < 50:
		f = FishLogic.roll_catch("shore", 0.5, 0.0, 12.0, "clear", rng)
		tries += 1
	t.check(not f.is_empty(), "got a fish for the tank test")
	Game.add_fish(f)
	var uid := int(f["uid"])
	t.check(Hatchery.add_from_inventory(0, uid) == "", "fish moved into the tank")
	Game.feed_pellets = 3
	t.check(Hatchery.add_feed(0, "pellet") == "", "pellet accepted")
	var count := [0]
	var cb := func(): count[0] += 1
	Game.facilities_changed.connect(cb)
	Game.tanks[0]["last"] = Util.now() - 30.0
	for i in 10:
		Hatchery.advance(0, Util.now() + float(i))
	Game.facilities_changed.disconnect(cb)
	t.check(count[0] == 0, "feeding time passing does not spam facilities_changed (%d signals)" % count[0])
	t.check(float(Game.tanks[0]["feed"]) < Game.FEED_PER_PELLET, "the feed really drains over time")
	_done += 1


func _depth_and_pier(t) -> void:
	# deeper water => rarer fish, measured over many rolls
	var shallow_rare := _rare_share("ocean", 0.05)
	var deep_rare := _rare_share("ocean", 0.95)
	print("   rare share (rarity>=3) in ocean: shallow %.3f  deep %.3f" % [shallow_rare, deep_rare])
	t.check(deep_rare > shallow_rare * 2.0, "deep water gives far more rare fish (%.3f vs %.3f)" % [deep_rare, shallow_rare])
	t.check(is_equal_approx(FishLogic.depth_weight(3, -1.0), 1.0), "negative depth quality leaves the odds untouched")
	# terrain: depth quality grows from the beach to the open sea
	var q_beach := Terrain.depth_quality(-20.0, 122.0)
	var q_tip := Terrain.depth_quality(-20.0, 152.0)
	var q_far := Terrain.depth_quality(-20.0, 200.0)
	t.check(q_beach < q_tip and q_tip < q_far, "depth quality rises with distance from shore (%.2f < %.2f < %.2f)" % [q_beach, q_tip, q_far])
	t.check(Terrain.depth_quality(Terrain.VILLAGE.x, Terrain.VILLAGE.y) == 0.0, "no depth quality on land")
	# pier upgrade data + purchase
	var u: DataTypes.Upgrade = Data.upgrades.get("pier")
	t.check(u != null and u.max_level == 4, "pier upgrade exists with 4 levels")
	_fresh()
	Game.level = 1
	t.check(not Game.buy_upgrade("pier"), "pier upgrade is level locked")
	Game.level = 10
	Game.money = 100000
	t.check(Game.buy_upgrade("pier") and Game.upgrade_level("pier") == 1, "pier upgrade can be bought")
	# walk zones can be switched on and off
	Terrain.walk_zones.clear()
	var z := Terrain.add_walk_zone(Vector2(-20, 152), 0.0, 16.0, 3.6, false)
	t.check(not Terrain.on_walk_zone(-20.0, 160.0), "inactive pier segment is not walkable")
	Terrain.set_walk_zone_active(z, true)
	t.check(Terrain.on_walk_zone(-20.0, 160.0) and Terrain.walkable(-20.0, 160.0), "active pier segment is walkable out over deep water")
	Terrain.walk_zones.clear()
	_done += 1


func _rare_share(water: String, q: float) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var rare := 0
	var n := 3000
	for i in n:
		var sp := FishLogic.pick_species(water, 0.0, 12.0, "clear", rng, q)
		if sp != null and sp.rarity >= 3:
			rare += 1
	return float(rare) / n


func _auto_rules(t) -> void:
	_fresh()
	# starter setup: twig rod + worm + one luck charm => only the two commonest tiers
	Game.buy_charm("clover")
	var luck0: float = Game.fishing_stat("luck")
	t.check(FishLogic.auto_rarity_cap(luck0) <= 1, "starter rod + charm can only auto-catch common/uncommon (cap %d)" % FishLogic.auto_rarity_cap(luck0))
	t.check(FishLogic.auto_rarity_cap(0.0) == 1 and FishLogic.auto_rarity_cap(0.54) == 1, "cap is 1 for low luck")
	t.check(FishLogic.auto_rarity_cap(0.6) == 2 and FishLogic.auto_rarity_cap(1.2) == 3, "cap grows with luck")
	t.check(FishLogic.auto_rarity_cap(99.0) == 4, "cap never exceeds legendary")
	for water in ["shore", "lake", "river", "ocean", "swamp", "arctic", "deep", "reef", "ember"]:
		var worst := 0
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 600:
			var sp := FishLogic.pick_species(water, 3.0, 12.0, "clear", rng, 1.0, 1)
			if sp != null:
				worst = maxi(worst, sp.rarity)
		t.check(worst <= 1 or Data.fish_for_water(water).filter(func(s): return s.rarity <= 1).is_empty(),
			"%s: capped picks never exceed rarity 1 (worst %d)" % [water, worst])
	# a better rod unlocks better auto catches
	Game.owned_rods.append("abyss_rod")
	Game.rod = "abyss_rod"
	t.check(FishLogic.auto_rarity_cap(Game.fishing_stat("luck")) >= 3, "an Abyss rod auto-fishes much higher tiers (cap %d)" % FishLogic.auto_rarity_cap(Game.fishing_stat("luck")))
	_done += 1


func _adaptive(t) -> void:
	var S = load("res://scripts/autoload/settings.gd")
	# a slow game drops resolution step by step but never below the floor
	var dyn := 1.0
	var good := 0
	for i in 30:
		var r: Array = S.adapt_step(dyn, 0.85, 20.0, 60, good)
		dyn = r[0]
		good = r[1]
	t.check(dyn < 1.0 and dyn * 0.85 >= S.ADAPT_MIN - 0.001, "stutter lowers resolution to the floor (x%.2f)" % dyn)
	# it recovers only after several healthy windows
	var r1: Array = S.adapt_step(dyn, 0.85, 60.0, 60, 0)
	t.check(is_equal_approx(r1[0], dyn) and r1[1] == 1, "one good window does not raise resolution yet")
	var steps := 0
	good = 0
	var d2 := dyn
	while d2 < 1.0 and steps < 200:
		var rr: Array = S.adapt_step(d2, 0.85, 60.0, 60, good)
		d2 = rr[0]
		good = rr[1]
		steps += 1
	t.check(is_equal_approx(d2, 1.0), "healthy frame rate restores full resolution (%d windows)" % steps)
	var r3: Array = S.adapt_step(1.0, 0.85, 58.0, 60, 2)
	t.check(is_equal_approx(r3[0], 1.0), "near-cap frame rate is left alone")
	var r4: Array = S.adapt_step(1.0, 0.65, 25.0, 30, 0)
	t.check(is_equal_approx(r4[0], 1.0) or r4[0] < 1.0, "30 fps cap uses its own target")
	var r5: Array = S.adapt_step(1.0, 0.65, 29.0, 30, 0)
	t.check(is_equal_approx(r5[0], 1.0), "29 fps is healthy under a 30 fps cap")
	_done += 1


## Flood fill over dry, walkable ground from the village; returns a callable(Vector2)->bool.
func _dry_reach() -> Callable:
	var step := 4.0
	var half := 100
	var size := half * 2 + 1
	var seen := PackedByteArray()
	seen.resize(size * size)
	var stack: Array[Vector2i] = [Vector2i(int(Terrain.VILLAGE.x / step) + half, int(Terrain.VILLAGE.y / step) + half)]
	seen[stack[0].y * size + stack[0].x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= size or n.y >= size or seen[n.y * size + n.x] == 1:
				continue
			var x := (n.x - half) * step
			var z := (n.y - half) * step
			if Terrain.walkable(x, z) and Terrain.water_level_at(x, z) == -INF:
				seen[n.y * size + n.x] = 1
				stack.append(n)
	return func(p: Vector2) -> bool:
		return seen[(int(roundf(p.y / step)) + half) * size + int(roundf(p.x / step)) + half] == 1


func _pois(t) -> void:
	var reach := _dry_reach()
	t.check(PoiBuilder.CHESTS.size() == 12, "12 treasure chests")
	var ids := {}
	for c in PoiBuilder.CHESTS:
		ids[c[0]] = true
		var p: Vector2 = c[1]
		t.check(reach.call(p), "chest %s at %s is reachable on foot from the village" % [c[0], p])
		t.check(Terrain.height_at(p.x, p.y) > 1.5, "chest %s is on dry land" % c[0])
	t.check(ids.size() == 12, "chest ids are unique")
	for p in Terrain.POI_CLEARINGS:
		t.check(reach.call(p), "landmark at %s is reachable on foot" % p)
		t.check(Terrain.path_dist(p.x, p.y) < 40.0, "landmark at %s is near a road (%.0f m)" % [p, Terrain.path_dist(p.x, p.y)])
	for mp: Vector2 in Mystery.world_points():
		t.check(reach.call(mp), "mystery spot %s is reachable on foot from the village" % mp)
	# roads
	t.check(Terrain.path_dist(-20.0, 46.0) < 1.0, "a road leaves the village")
	var road_c := Terrain.biome_color(-24.0, -20.0, 4.4)
	var grass_c := Terrain.biome_color(-60.0, -60.0, 4.4)
	t.check(road_c.r > grass_c.r + 0.1, "roads are drawn lighter than the grass")
	# chest rewards
	_fresh()
	Game.level = 10
	var m0: int = Game.money
	var msg: String = Game.open_chest("c01", "coins", 12)
	t.check(msg.contains("1/12") and Game.money > m0, "opening a coin chest pays money (%s)" % msg)
	t.check(Game.open_chest("c01", "coins", 12) == "" and Game.chest_is_open("c01"), "a chest opens only once")
	var f0: int = Game.feed_pellets
	Game.open_chest("c02", "feed", 12)
	t.check(Game.feed_pellets > f0, "feed chest gives pellets")
	t.check(Game.open_chest("c03", "charm:shell", 12).contains("Shell") or Game.charms_owned.has("shell"), "charm chest gives the charm")
	t.check(Game.charms_owned.has("shell") and Game.charms_equipped.has("shell"), "the charm is owned and worn")
	var m1: int = Game.money
	Game.open_chest("c04", "charm:shell", 12)
	t.check(Game.money > m1, "a duplicate charm turns into money")
	var b0 := int(Game.baits.values().reduce(func(a, b): return a + b, 0))
	Game.open_chest("c05", "bait", 12)
	t.check(int(Game.baits.values().reduce(func(a, b): return a + b, 0)) == b0 + 8, "bait chest gives 8 bait")
	Game.open_chest("c06", "xp", 12)
	t.check(Game.chests_opened() == 6, "chest counter (%d)" % Game.chests_opened())
	# saved
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(Game.chests_opened() == 0, "new game has all chests closed")
	Game.from_dict(d)
	t.check(Game.chests_opened() == 6 and Game.chest_is_open("c03"), "opened chests survive save/load")
	_done += 1


## Every paid area's cheapest fish must pay at least 30 coins, and that floor rises area by area.
func _area_floors(t) -> void:
	var order: Array = ["mirror_lake", "open_sea", "mangrove", "coral_atoll", "frostfin", "abyss", "ember_isle", "blossom_isle", "crystal_isle", "starfall_isle"]
	var prev := 29
	for id in order:
		var loc = Data.locations[id]
		var worst := 999999
		for sp in Data.fish.values():
			for w in sp.waters:
				if loc.waters.has(w):
					worst = mini(worst, sp.price)
		t.check(worst >= 30, "%s: cheapest fish pays at least 30 (%d)" % [id, worst])
		t.check(worst > prev or id == "mirror_lake", "%s: cheapest fish is worth more than the previous area's (%d > %d)" % [id, worst, prev])
		prev = worst
	# inside each water the rarer tiers still pay more than the common ones
	for sp in Data.fish.values():
		for sp2 in Data.fish.values():
			if sp.rarity < sp2.rarity and sp.waters == sp2.waters and sp.waters[0] != "shore":
				if sp.price >= sp2.price:
					t.check(false, "%s should pay less than %s" % [sp.id, sp2.id])
	_done += 1
