extends RefCounted
## The five outer islands (Stormbreak, Sunscar Dunes, Wraith, Emerald Canopy, Cloudreach):
## placement, land and water, fish pools, permits, and the lists that must know about them.

const IDS := ["storm", "dune", "ghost", "jungle", "cloud"]
const PERMITS := {"storm": "stormbreak_isle", "dune": "sunscar_dunes", "ghost": "wraith_isle", "jungle": "emerald_canopy", "cloud": "cloudreach_isle"}

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Terrain.init_noise()
	_placement(t)
	_water(t)
	_fish(t)
	_permits(t)
	_lists(t)
	t.check(_done == 5, "all extra-island sections ran to the end (%d)" % _done)


func _centres() -> Dictionary:
	return {"storm": Terrain.extra_center("storm"), "dune": Terrain.extra_center("dune"), "ghost": Terrain.extra_center("ghost"),
		"jungle": Terrain.extra_center("jungle"), "cloud": Terrain.extra_center("cloud")}


func _placement(t) -> void:
	t.check(Terrain.EXTRA.size() == 6, "six extra islands (five themed ones and Hollowmaw)")
	var all_centres: Array = [Terrain.BOG, Terrain.FROST, Terrain.TRENCH, Terrain.CORAL, Terrain.EMBER, Terrain.BLOSSOM, Terrain.CRYSTAL, Terrain.STARFALL]
	var mine := _centres()
	for id in IDS:
		var c: Vector2 = mine[id]
		t.check(c != Vector2.ZERO, "%s has a position" % id)
		t.check(absf(c.x) + Terrain.EXTRA_R < Terrain.WORLD_HALF - 20.0 and absf(c.y) + Terrain.EXTRA_R < Terrain.WORLD_HALF - 20.0, "%s sits inside the world with room to spare" % id)
		t.check(Terrain.height_at(c.x, c.y) > 1.5 and Terrain.walkable(c.x, c.y), "%s centre is walkable land (%.1f m)" % [id, Terrain.height_at(c.x, c.y)])
		for o: Vector2 in all_centres:
			t.check(c.distance_to(o) > 250.0, "%s is far from every older island (%.0f m)" % [id, c.distance_to(o)])
		# nothing but sea between the island zone edge and the world edge
		t.check(Terrain.EXTRA_WATER_R <= 100.0 and c.distance_to(Vector2.ZERO) > 250.0, "%s is far from the mainland" % id)
		var land := 0
		for dx in range(-70, 71, 5):
			for dz in range(-70, 71, 5):
				if Terrain.water_level_at(c.x + dx, c.y + dz) == -INF:
					land += 1
		t.check(land * 25 > 5000, "%s has plenty of dry land (%d m2)" % [id, land * 25])
	for i in IDS.size():
		for j in range(i + 1, IDS.size()):
			var d: float = (mine[IDS[i]] as Vector2).distance_to(mine[IDS[j]])
			t.check(d > 2.0 * Terrain.EXTRA_WATER_R + 50.0, "%s and %s have separate water zones (%.0f m)" % [IDS[i], IDS[j], d])
	_done += 1


func _water(t) -> void:
	var mine := _centres()
	for id in IDS:
		var c: Vector2 = mine[id]
		var ok := 0
		for ang in range(0, 360, 30):
			var q: Vector2 = c + Vector2.from_angle(deg_to_rad(ang)) * 80.0
			if Terrain.water_type_at(q.x, q.y) == id:
				ok += 1
		t.check(ok >= 10, "%s fishing water surrounds the island (%d of 12 bearings)" % [id, ok])
		var far := c + Vector2(0, 1).rotated(0.7) * 140.0
		t.check(Terrain.water_type_at(far.x, far.y) in ["ocean", "shore", ""], "far from %s is plain sea (%s)" % [id, Terrain.water_type_at(far.x, far.y)])
		t.check(Terrain.depth_quality(c.x + 85.0, c.y) >= 0.0, "%s has a depth quality" % id)
	# the older zones are untouched
	t.check(Terrain.water_type_at(Terrain.BLOSSOM.x + 105.0, Terrain.BLOSSOM.y) == "blossom", "Blossom water is unchanged")
	t.check(Terrain.water_type_at(-20.0, 160.0) == "shore", "the home cove is unchanged")
	_done += 1


func _fish(t) -> void:
	var starfall_price := {}
	for sp: DataTypes.FishSpecies in Data.fish_for_water("starfall"):
		starfall_price[sp.rarity] = sp.price
	for id in IDS:
		var pool := Data.fish_for_water(id)
		var tiers := {}
		for sp: DataTypes.FishSpecies in pool:
			tiers[sp.rarity] = true
			t.check(sp.waters == [id], "%s lives only in %s water" % [sp.id, id])
			t.check(sp.is_salt() and sp.grow_time > 0.0 and sp.fertility > 0.0, "%s can be farmed" % sp.id)
			t.check(sp.price > int(starfall_price.get(sp.rarity, 0)) * 1.2, "%s pays more than the Starfall fish of its tier (%d)" % [sp.id, sp.price])
		t.check(pool.size() == 10, "%s has 10 species (%d)" % [id, pool.size()])
		for r in [0, 1, 2, 3, 4, 5, 6, 7, 8]:
			t.check(tiers.has(r), "%s has a %s fish" % [id, Util.rarity_name(r)])
		t.check(Util.WATER_NAMES.has(id), "%s has a display name (%s)" % [id, Util.WATER_NAMES.get(id, "")])
		# real rolls: every tier can actually be caught here
		var rng := RandomNumberGenerator.new()
		rng.seed = 55
		var seen := {}
		for i in 6000:
			seen[FishLogic.pick_species(id, 6.0, 12.0, "clear", rng, 0.8).rarity] = true
		t.check(seen.has(4) and seen.has(5), "%s: Legendary and Mythic bite at high luck" % id)
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = 56
		var low := 0
		for i in 3000:
			if FishLogic.pick_species(id, 0.0, 12.0, "clear", rng2, 0.2).rarity <= 1:
				low += 1
		t.check(low > 1500, "%s: common fish are the usual catch with no luck (%d of 3000)" % [id, low])
	# a fish from these waters is worth the listed price (no hidden zero)
	var sp: DataTypes.FishSpecies = Data.fish["stormbreak_leviathan"]
	var fish := FishLogic.make_fish(sp.id, sp.avg_weight(), "")
	t.check(FishLogic.fish_value(fish) > 10000000, "the Stormbreak Leviathan is worth a fortune (%d)" % FishLogic.fish_value(fish))
	t.check(Data.fish["tempest_leviathan"].waters == ["ocean"], "the ocean's Tempest Leviathan Pup is still in the ocean")
	_done += 1


func _permits(t) -> void:
	var last_level := 34
	var last_cost := 13000
	for id in IDS:
		var pid: String = PERMITS[id]
		var loc: DataTypes.Location = Data.locations.get(pid)
		t.check(loc != null, "%s permit exists" % pid)
		if loc == null:
			continue
		t.check(loc.waters == [id] and WorldDB.location_for_water(id) == pid, "%s unlocks %s water" % [pid, id])
		t.check(loc.level_req > last_level and loc.level_req <= Game.MAX_LEVEL, "%s: level %d is reachable (max %d)" % [pid, loc.level_req, Game.MAX_LEVEL])
		t.check(loc.cost > last_cost, "%s costs more than the last area (%d)" % [pid, loc.cost])
		last_level = loc.level_req
		last_cost = loc.cost
	Game.reset_new_game()
	Game.money = 100000
	Game.level = 20
	t.check(not Game.buy_permit("stormbreak_isle"), "level 20 cannot buy the Stormbreak permit")
	Game.level = 36
	Game.money = 14999
	t.check(not Game.buy_permit("stormbreak_isle"), "not enough money cannot buy it")
	Game.money = 15000
	t.check(Game.buy_permit("stormbreak_isle") and Game.has_water_access("storm") and Game.money == 0, "level 36 and 15000 buys it")
	t.check(not Game.has_water_access("dune"), "the other islands stay locked")
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	Game.from_dict(d)
	t.check(Game.has_water_access("storm"), "the permit survives a save and load")
	Game.level = Game.MAX_LEVEL
	Game.money = 24000
	t.check(Game.buy_permit("cloudreach_isle"), "the last island is buyable at the maximum level")
	Game.reset_new_game()
	_done += 1


func _lists(t) -> void:
	for id in IDS:
		t.check(WorldDB.WATER_ORDER.has(id), "%s is in the collection / assistant water list" % id)
	for w in ["shore", "lake", "river", "ocean", "swamp", "arctic", "deep", "reef", "ember", "blossom", "crystal", "starfall"]:
		t.check(WorldDB.WATER_ORDER.has(w), "%s is still in the list" % w)
	t.check(WorldDB.WATER_ORDER.size() == 28, "28 water types (12 seas + 5 island waters + 5 cave pools + Hollowmaw and the Hollow Deep + 4 Atlantis waters)")
	# every water type has fish and a permit
	for w in WorldDB.WATER_ORDER:
		t.check(Data.fish_for_water(w).size() > 0, "%s has fish" % w)
		t.check(Data.locations.has(WorldDB.location_for_water(w)), "%s has a permit" % w)
	# assistants: with every permit they fish in the new waters too
	Game.reset_new_game()
	for pid in PERMITS.values():
		if not Game.permits.has(pid):
			Game.permits.append(pid)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var hit := {}
	for i in 600:
		var f := Assistants.roll_assistant_catch(rng)
		if not f.is_empty():
			hit[(Data.fish[f["sp"]] as DataTypes.FishSpecies).waters[0]] = true
	for id in IDS:
		t.check(hit.has(id), "assistants can catch fish from %s" % id)
	Game.reset_new_game()
	_done += 1
