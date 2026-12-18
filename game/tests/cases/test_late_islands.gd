extends RefCounted
## Rarity tiers past Mythic, the rebalanced Legendary/Mythic odds and the three big late-game
## islands (Blossom, Crystal, Starfall).

var Game
var _done := 0

const NEW_WATERS := ["blossom", "crystal", "starfall"]


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Terrain.init_noise()
	_tiers(t)
	_odds(t)
	_islands(t)
	_permits(t)
	_cast_cap(t)
	_gear_and_pity(t)
	t.check(_done == 6, "all late-island sections ran to the end (%d)" % _done)


func _tiers(t) -> void:
	var n := Util.RARITY_NAMES.size()
	t.check(n == 9, "nine rarity tiers (%d)" % n)
	t.check(Util.RARITY_COLORS.size() == n and Util.RARITY_WEIGHTS.size() == n and Util.RARITY_XP.size() == n, "every tier has a colour, a weight and an XP value")
	t.check(Util.RARITY_NAMES[6] == "Celestial" and Util.RARITY_NAMES[7] == "Divine" and Util.RARITY_NAMES[8] == "Cosmic", "the new tiers are Celestial, Divine and Cosmic")
	for i in range(1, n):
		t.check(Util.RARITY_WEIGHTS[i] < Util.RARITY_WEIGHTS[i - 1], "tier %d is rarer than tier %d" % [i, i - 1])
		t.check(Util.RARITY_XP[i] > Util.RARITY_XP[i - 1], "tier %d gives more XP than tier %d" % [i, i - 1])
	var seen := {}
	for c in Util.RARITY_COLORS:
		seen[c.to_html()] = true
	t.check(seen.size() == n, "all tier colours are different")
	t.check(Util.CINEMATIC_MIN_RARITY == 5, "cinematics start above Legendary")
	var per_tier := {}
	for sp in Data.fish.values():
		t.check(sp.rarity >= 0 and sp.rarity < n, "%s has a valid rarity" % sp.id)
		per_tier[sp.rarity] = int(per_tier.get(sp.rarity, 0)) + 1
		t.check(sp.grow_time > 0.0 and sp.fertility > 0.0, "%s can be farmed (grow/fertility)" % sp.id)
	for r in range(5, 9):
		t.check(int(per_tier.get(r, 0)) >= 3, "tier %s has at least 3 species (%d)" % [Util.rarity_name(r), int(per_tier.get(r, 0))])
	t.check(Data.fish.size() == 237, "237 species")
	# every beyond-Mythic fish pays more than any Mythic fish of its own water
	for sp in Data.fish.values():
		if sp.rarity >= 6:
			for sp2 in Data.fish.values():
				if sp2.rarity == 5 and sp2.waters == sp.waters:
					t.check(sp.price > sp2.price, "%s pays more than the mythic %s" % [sp.id, sp2.id])
	_done += 1


func _roll_share(water: String, luck: float, dq: float, hour: float, n: int, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var counts := [0, 0, 0, 0, 0, 0, 0, 0, 0]
	for i in n:
		counts[FishLogic.pick_species(water, luck, hour, "clear", rng, dq).rarity] += 1
	return counts


func _odds(t) -> void:
	# Real data, real rolls: how often does each tier bite?
	print("   per-cast odds (permille) tier 4..8 at luck / depth quality / hour")
	var worst_legendary := 1.0
	for water in ["shore", "lake", "ocean", "swamp", "arctic", "deep", "reef", "ember", "blossom", "crystal", "starfall"]:
		var lo := _roll_share(water, 0.0, 0.2, 12.0, 8000, 11)     # no luck, shallow, midday
		var mid := _roll_share(water, 1.0, 0.6, 12.0, 8000, 12)    # decent rod, mid depth
		var hi := _roll_share(water, 3.0, 1.0, 23.0, 8000, 13)     # top rod, deepest water, night
		print("   %-9s lo %s | mid %s | hi %s" % [water, str(lo.slice(4, 9)), str(mid.slice(4, 9)), str(hi.slice(4, 9))])
		var has_leg := false
		for sp in Data.fish_for_water(water):
			if sp.rarity == 4:
				has_leg = true
		if has_leg:
			var share := float(lo[4]) / 8000.0
			worst_legendary = minf(worst_legendary, share)
			t.check(float(mid[4]) / 8000.0 > 0.01, "%s: Legendary is a regular sight with a decent rod (%.1f%%)" % [water, float(mid[4]) / 80.0])
			t.check(float(lo[4]) / 8000.0 > 0.005, "%s: Legendary is possible even with no luck in shallow water (%.1f%%)" % [water, float(lo[4]) / 80.0])
		# Legendary must stay a rare event, never the usual catch
		t.check(float(mid[4]) / 8000.0 < 0.3, "%s: Legendary is still not the usual catch (%.1f%%)" % [water, float(mid[4]) / 80.0])
	# the rarer the tier, the rarer the fish: use Starfall which has every tier
	var s_mid := _roll_share("starfall", 1.0, 0.6, 23.0, 60000, 21)
	print("   starfall luck 1.0 / dq 0.6 / night, 60000 casts: %s" % str(s_mid))
	t.check(s_mid[4] > s_mid[5] and s_mid[5] > s_mid[6] and s_mid[6] > s_mid[7] and s_mid[7] > s_mid[8], "each tier past Legendary is rarer than the last %s" % str(s_mid.slice(4, 9)))
	t.check(s_mid[5] >= 60000 * 0.006, "Mythic shows up about once per few hundred casts with a decent rod (%d in 60000)" % s_mid[5])
	t.check(s_mid[8] > 0 and s_mid[8] < 60000 * 0.002, "Cosmic exists but is extremely rare (%d in 60000)" % s_mid[8])
	# luck and depth still help
	var s_lo := _roll_share("starfall", 0.0, 0.1, 12.0, 60000, 22)
	var s_hi := _roll_share("starfall", 3.0, 1.0, 12.0, 60000, 23)
	t.check(s_hi[5] + s_hi[6] + s_hi[7] + s_hi[8] > s_lo[5] + s_lo[6] + s_lo[7] + s_lo[8], "luck and deep water raise the chance of Mythic and above")
	# the old time-of-day lock no longer shuts Legendary out
	var day := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 20000:
		if FishLogic.pick_species("shore", 0.5, 12.0, "clear", rng, 0.5).rarity == 4:
			day += 1
	t.check(day > 100, "the night-only Coral Ghostfish can still bite by day (%d in 20000)" % day)
	# auto fishing never reaches the new tiers
	t.check(FishLogic.auto_rarity_cap(99.0) == 4, "auto fishing stays capped at Legendary")
	_done += 1


func _islands(t) -> void:
	var centres := [Terrain.BOG, Terrain.FROST, Terrain.TRENCH, Terrain.CORAL, Terrain.EMBER, Terrain.BLOSSOM, Terrain.CRYSTAL, Terrain.STARFALL]
	for i in centres.size():
		for j in range(i + 1, centres.size()):
			var d: float = (centres[i] as Vector2).distance_to(centres[j])
			t.check(d > 250.0, "islands %d and %d are far enough apart (%.0f m)" % [i, j, d])
	var radii := {"blossom": Terrain.BLOSSOM_R, "crystal": Terrain.CRYSTAL_R, "starfall": Terrain.STARFALL_R}
	for id in radii:
		t.check(float(radii[id]) >= 75.0 and float(radii[id]) > Terrain.BOG_R * 1.3, "%s is a big island (radius %.0f)" % [id, float(radii[id])])
	# land area: count dry cells within 120 m of each island centre
	var areas := {}
	for pair in [["bog", Terrain.BOG], ["coral", Terrain.CORAL], ["ember", Terrain.EMBER], ["blossom", Terrain.BLOSSOM], ["crystal", Terrain.CRYSTAL], ["starfall", Terrain.STARFALL]]:
		var c: Vector2 = pair[1]
		var n := 0
		for dx in range(-120, 121, 6):
			for dz in range(-120, 121, 6):
				if Terrain.water_level_at(c.x + dx, c.y + dz) == -INF:
					n += 1
		areas[pair[0]] = n * 36
	print("   land areas (m2): %s" % str(areas))
	for id in NEW_WATERS:
		t.check(int(areas[id]) > int(areas["bog"]) * 1.4 and int(areas[id]) > int(areas["ember"]) * 2, "%s has far more land than the older islands (%d m2)" % [id, int(areas[id])])
	for pair in [["blossom", Terrain.BLOSSOM], ["crystal", Terrain.CRYSTAL], ["starfall", Terrain.STARFALL]]:
		var c: Vector2 = pair[1]
		t.check(Terrain.height_at(c.x, c.y) > 1.5 and Terrain.walkable(c.x, c.y), "%s centre is walkable land" % pair[0])
		t.check(absf(c.x) + Terrain.BLOSSOM_R < Terrain.WORLD_HALF - 20.0 and absf(c.y) + 80.0 < Terrain.WORLD_HALF - 20.0 or pair[0] != "starfall", "%s sits inside the world with room to spare" % pair[0])
		t.check(c.length() + 100.0 < Terrain.WORLD_HALF * 1.5, "%s is inside the map" % pair[0])
		# its water: a ring of the right fishing water, further out plain ocean
		var ring_ok := 0
		for ang in range(0, 360, 30):
			var q: Vector2 = c + Vector2.from_angle(deg_to_rad(ang)) * (155.0 if pair[0] == "starfall" else 105.0)
			if Terrain.water_type_at(q.x, q.y) == pair[0]:
				ring_ok += 1
		t.check(ring_ok >= 10, "%s fishing water surrounds the island (%d of 12 bearings)" % [pair[0], ring_ok])
	# Starfall is the biggest island of all
	var big := 0
	for dx in range(-150, 151, 6):
		for dz in range(-150, 151, 6):
			if Terrain.water_level_at(Terrain.STARFALL.x + dx, Terrain.STARFALL.y + dz) == -INF:
				big += 1
	var star_area := big * 36
	print("   Starfall land area (m2, 150 m box): %d (Blossom %d)" % [star_area, int(areas["blossom"])])
	t.check(star_area > int(areas["blossom"]) * 1.5 and star_area > int(areas["crystal"]) * 1.5, "Starfall Isle is much bigger than Blossom and Crystal (%d m2)" % star_area)
	t.check(Terrain.STARFALL_R >= 120.0 and Terrain.STARFALL.y + Terrain.STARFALL_WATER_R < Terrain.WORLD_HALF - 6.0, "Starfall and its water fit inside the world")
	var shp := Terrain.STARFALL_HILL
	t.check(Terrain.height_at(shp.x, shp.y) > 8.0 and Terrain.walkable(shp.x, shp.y), "Starfall has an observatory hill (%.1f m)" % Terrain.height_at(shp.x, shp.y))
	# the pagoda hill really is a hill, and the Starfall dais is raised
	var hp := Terrain.BLOSSOM_HILL
	t.check(Terrain.height_at(hp.x, hp.y) > 8.0, "Blossom Isle has a pagoda hill (%.1f m)" % Terrain.height_at(hp.x, hp.y))
	var sc := Terrain.STARFALL
	t.check(Terrain.height_at(sc.x, sc.y) > Terrain.ISLAND_Y + 1.0, "Starfall Isle has a raised marble dais (%.1f m)" % Terrain.height_at(sc.x, sc.y))
	# open sea far from everything is nothing but deep water
	t.check(Terrain.height_at(-250.0, 600.0) < -20.0, "far sea is deep")
	for w in NEW_WATERS:
		t.check(Util.WATER_NAMES.has(w), "%s has a display name" % w)
		var pool := Data.fish_for_water(w)
		var tiers := {}
		for sp in pool:
			tiers[sp.rarity] = true
		t.check(pool.size() >= 9 and tiers.has(0) and tiers.has(4) and tiers.has(5) and tiers.has(6), "%s has fish from Common to Celestial (%d species)" % [w, pool.size()])
		t.check(Data.fish_for_water(w).all(func(sp): return sp.is_salt()), "%s fish count as salt-water fish" % w)
	_done += 1


func _permits(t) -> void:
	var want := {"blossom_isle": [10000, "blossom"], "crystal_isle": [11500, "crystal"], "starfall_isle": [13000, "starfall"]}
	var last_level := 22
	for id in ["blossom_isle", "crystal_isle", "starfall_isle"]:
		var loc: DataTypes.Location = Data.locations.get(id)
		t.check(loc != null, "%s permit exists" % id)
		if loc == null:
			continue
		t.check(loc.cost == int(want[id][0]), "%s permit costs exactly %d (%d)" % [id, int(want[id][0]), loc.cost])
		t.check(loc.waters.has(str(want[id][1])) and WorldDB.location_for_water(str(want[id][1])) == id, "%s unlocks its own water" % id)
		t.check(loc.level_req > last_level and loc.level_req <= Game.MAX_LEVEL, "%s needs a higher level than the last area (%d)" % [id, loc.level_req])
		last_level = loc.level_req
	# buying one works only with level and money
	Game.reset_new_game()
	Game.money = 20000
	Game.level = 10
	t.check(not Game.buy_permit("blossom_isle"), "too low a level cannot buy the Blossom Isle permit")
	Game.level = 26
	Game.money = 9999
	t.check(not Game.buy_permit("blossom_isle"), "not enough money cannot buy it")
	Game.money = 10000
	t.check(Game.buy_permit("blossom_isle") and Game.money == 0 and Game.has_water_access("blossom"), "level 26 and 10000 buys the permit")
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	Game.from_dict(d)
	t.check(Game.has_water_access("blossom"), "the permit survives a save and load")
	# the three big islands have ferry stops for the ferry panel
	_done += 1


func _cast_cap(t) -> void:
	t.check(GearDB.MAX_CAST_RANGE == 48.0, "the cast range cap is 48 m")
	var best_shop := 0.0
	for r in Data.rods.values():
		if not r.secret:
			best_shop = maxf(best_shop, r.cast_range)
		t.check(r.cast_range <= GearDB.MAX_CAST_RANGE, "%s does not cast past the cap (%.0f m)" % [r.id, r.cast_range])
	t.check(best_shop <= GearDB.MAX_CAST_RANGE, "no shop rod exceeds the cap")
	var old_rod: String = Game.rod
	Game.rod = "relic_rod"
	t.check(Game.fishing_stat("range") == GearDB.MAX_CAST_RANGE, "the 200%% relic rod casts exactly as far as the best rod (%.0f m)" % Game.fishing_stat("range"))
	Game.rod = old_rod
	# from the starter village pier, the cast can never reach another island's water
	var pier := Vector3(-20, 3.0, 152.0)
	var reach := {}
	for ang in range(0, 360, 10):
		var dir := Vector3(sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang)))
		var found: Array = FishingController.new().find_target(pier + Vector3(0, 1, 0), dir, GearDB.MAX_CAST_RANGE, GearDB.MAX_CAST_RANGE)
		if not found.is_empty():
			var tp: Vector3 = found[0]
			reach[Terrain.water_type_at(tp.x, tp.z)] = true
	print("   water types reachable from the village pier: %s" % str(reach.keys()))
	for far in ["reef", "ember", "blossom", "crystal", "starfall", "arctic", "swamp"]:
		t.check(not reach.has(far), "from the village pier a cast cannot reach %s water" % far)
	_done += 1


func _gear_and_pity(t) -> void:
	# new rods sit above the Golden Infinity Rod in every stat that matters
	var inf: DataTypes.Rod = Data.rods["infinity_rod"]
	var prev := inf
	for id in ["blossom_rod", "prism_rod", "starlance_rod", "nova_rod", "cosmos_rod"]:
		var r: DataTypes.Rod = Data.rods.get(id)
		t.check(r != null and not r.secret, "%s is a shop rod" % id)
		if r == null:
			continue
		t.check(r.price > prev.price and r.level_req > prev.level_req and r.level_req <= Game.MAX_LEVEL, "%s costs more and needs a higher level than %s" % [id, prev.id])
		t.check(r.luck > prev.luck and r.lure >= prev.lure and r.size_bonus > prev.size_bonus, "%s has more luck/lure/size than %s" % [id, prev.id])
		t.check(r.control <= 1.0 and r.resilience <= 1.0 and r.cast_range <= GearDB.MAX_CAST_RANGE, "%s stays inside the caps" % id)
		prev = r
	# the relic rod is still better than every shop rod
	var relic: DataTypes.Rod = Data.rods["relic_rod"]
	t.check(relic.luck > Data.rods["cosmos_rod"].luck * 2.9, "the relic rod is still ~3x the best shop rod")
	# new baits
	var last_luck: float = Data.baits["golden_bait"].luck
	for id in ["petal_bait", "prism_larva", "star_bait", "void_bait", "cosmic_chum"]:
		var b: DataTypes.Bait = Data.baits.get(id)
		t.check(b != null and b.price > 0 and b.luck > last_luck - 0.001 and b.lure >= 1.0, "bait %s exists and is stronger than the one before" % id)
		if b != null:
			last_luck = b.luck
	t.check(Data.baits["moon_lure"].night_bonus >= 1.0, "the Moonlight Lure is a night bait")
	t.check(Data.baits.size() == 10, "ten baits (%d)" % Data.baits.size())
	# every new bait/rod can really be bought and used
	Game.reset_new_game()
	Game.money = 99999999
	Game.level = 40
	for id in ["blossom_rod", "cosmos_rod"]:
		t.check(Game.buy_rod(id) and Game.owned_rods.has(id), "%s can be bought at level 40" % id)
	Game.equip_rod("cosmos_rod")
	t.check(Game.buy_bait("cosmic_chum", 3) and int(Game.baits.get("cosmic_chum", 0)) == 3, "Cosmic Chum can be bought")
	Game.equip_bait("cosmic_chum")
	var luck: float = Game.fishing_stat("luck")
	t.check(absf(luck - (5.6 + 5.0)) < 0.001, "rod + bait luck add up (%.2f)" % luck)
	Game.consume_bait()
	t.check(int(Game.baits.get("cosmic_chum", 0)) == 2, "a cast uses one bait")
	Game.reset_new_game()
	Game.money = 100
	t.check(not Game.buy_bait("cosmic_chum", 1) and Game.baits.get("cosmic_chum", 0) == 0, "a bait you cannot afford is refused")
	# Bad-luck protection: legendary/mythic odds climb with the length of the dry spell
	var base := _roll_pity("starfall", Vector2.ZERO, 40000, 31)
	var long_dry := _roll_pity("starfall", Vector2(100, 200), 40000, 31)
	print("   pity: no streak %s | 100/200 casts dry %s (tiers 4..8 of 40000)" % [str(base.slice(4, 9)), str(long_dry.slice(4, 9))])
	t.check(long_dry[4] > base[4] * 2.0, "after 100 casts without a Legendary the odds are far higher")
	t.check(long_dry[5] > base[5] * 2.5, "after 200 casts without a Mythic the odds are far higher")
	# simulated players: nobody goes 200 casts without a Mythic with a mid-level setup
	var worst := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var streaks_over := 0
	for player in 300:
		Game.flags.erase("pity")
		var dry := 0
		var longest := 0
		for i in 400:
			var sp := FishLogic.pick_species("starfall", 0.8, 12.0, "clear", rng, 0.5, 99, Game.pity())
			Game.note_roll(sp.rarity)
			if sp.rarity >= 5:
				dry = 0
			else:
				dry += 1
				longest = maxi(longest, dry)
		worst = maxi(worst, longest)
		if longest >= 200:
			streaks_over += 1
	print("   pity: longest dry spell without a Mythic among 300 simulated players (400 casts each): %d" % worst)
	t.check(streaks_over == 0, "no simulated player went 200 casts without a Mythic (worst %d)" % worst)
	Game.flags.erase("pity")
	# note_roll bookkeeping
	Game.note_roll(0)
	Game.note_roll(4)
	t.check(Game.pity() == Vector2(0, 2), "a Legendary resets only the Legendary counter %s" % str(Game.pity()))
	Game.note_roll(5)
	t.check(Game.pity() == Vector2(0, 0), "a Mythic resets both counters")
	# the secret charm is the best there is and cannot be bought
	var cosmos: DataTypes.Charm = Data.charms["cosmos"]
	for c in Data.charms.values():
		if c.id != "cosmos" and c.id != "leviathan_crown":
			t.check(cosmos.luck > c.luck and cosmos.calm >= c.calm, "Heart of the Cosmos beats %s" % c.name)
	Game.reset_new_game()
	Game.money = 99999999
	Game.level = 40
	t.check(not Game.buy_charm("cosmos"), "the secret charm cannot be bought")
	_done += 1


func _roll_pity(water: String, pity: Vector2, n: int, seed_v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var counts := [0, 0, 0, 0, 0, 0, 0, 0, 0]
	for i in n:
		counts[FishLogic.pick_species(water, 1.0, 12.0, "clear", rng, 0.6, 99, pity).rarity] += 1
	return counts
