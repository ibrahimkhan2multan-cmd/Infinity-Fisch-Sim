extends RefCounted
## The Drowned Regalia mystery: data, placement, fishing the pieces up, the night-only rite,
## the 500 % rod, saves, and the Charm-free rules (auto fishing never finds a piece).

var Game
var Clock
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Clock = loop.root.get_node("Clock")
	Terrain.init_noise()
	_data(t)
	_world(t)
	_rod(t)
	_hooks(t)
	_rite(t)
	_save(t)
	t.check(_done == 6, "all regalia sections ran to the end (%d)" % _done)


func _fresh() -> void:
	Game.reset_new_game()
	Regalia.chance_override = -1.0


func _data(t) -> void:
	t.check(Regalia.PIECES.size() == 5, "five regalia pieces")
	var waters := {}
	for k in Regalia.PIECES:
		t.check(Regalia.NAMES.has(k) and Regalia.RIDDLES.has(k) and Regalia.WATERS.has(k) and Regalia.COLORS.has(k), "piece %s is fully described" % k)
		var w: String = Regalia.WATERS[k]
		waters[w] = true
		t.check(not Data.fish_for_water(w).is_empty(), "%s water has fish (so it can be cast into)" % w)
		t.check(Regalia.WATER_NAMES.has(w), "water %s has a display name" % w)
	t.check(waters.size() == 5, "the five pieces lie in five different waters")
	t.check(is_equal_approx(Regalia.HOOK_CHANCE, 0.40), "each bite in the right water has a 40%% chance (%.2f)" % Regalia.HOOK_CHANCE)
	_fresh()
	t.check(not Regalia.started() and Regalia.piece_count() == 0 and not Regalia.done(), "a new game has not started it")
	var lines := Regalia.journal()
	t.check(lines.size() == 7, "journal has meet + 5 pieces + forge before the mystery starts (%d lines)" % lines.size())
	_done += 1


func _world(t) -> void:
	for p in Regalia.world_points():
		var v: Vector2 = p
		t.check(Terrain.height_at(v.x, v.y) > 1.0 and Terrain.water_level_at(v.x, v.y) == -INF, "%s is on dry land (h %.1f)" % [str(v), Terrain.height_at(v.x, v.y)])
	var m := Regalia.maren_pos()
	t.check(m.distance_to(Terrain.TRENCH) < Terrain.TRENCH_R - 20.0, "Maren stands near the middle of the Trench Platform (%.1f m from centre)" % m.distance_to(Terrain.TRENCH))
	# does not overlap the first two mysteries' NPCs or anything else of theirs
	var others: Array = []
	others.append_array(Mystery.world_points())
	others.append_array(StarMystery.world_points())
	for o in others:
		t.check(m.distance_to(o) > 20.0, "Maren is far from the other mysteries' spots")
	t.check(Regalia.NOTICE_POS.distance_to(Vector2(-20, 58)) < Terrain.VILLAGE_R + 40.0, "the notice is at the village")
	# the pier-side water of the village is not where the notice stands
	t.check(Terrain.water_type_at(Regalia.NOTICE_POS.x, Regalia.NOTICE_POS.y) == "", "the notice is not in the water")
	_done += 1


func _rod(t) -> void:
	var best_luck := 0.0
	var best_lure := 0.0
	var best_size := 0.0
	for r: DataTypes.Rod in Data.rods.values():
		if not r.secret:
			best_luck = maxf(best_luck, r.luck)
			best_lure = maxf(best_lure, r.lure)
			best_size = maxf(best_size, r.size_bonus)
	var rod: DataTypes.Rod = Data.rods.get("regalia_rod")
	t.check(rod != null and rod.secret, "the regalia rod exists and is secret")
	t.check(is_equal_approx(rod.luck, best_luck * 6.0), "luck is exactly 6x the best shop rod (500%% better): %.1f vs %.1f" % [rod.luck, best_luck])
	t.check(is_equal_approx(rod.lure, best_lure * 6.0) and is_equal_approx(rod.size_bonus, best_size * 6.0), "lure and size are 6x too")
	var relic: DataTypes.Rod = Data.rods["relic_rod"]
	t.check(relic.luck < rod.luck and is_equal_approx(relic.luck, best_luck * 3.0), "the first mystery's relic is still 3x and weaker")
	t.check(rod.control <= 1.0 and rod.resilience <= 1.0 and rod.cast_range <= GearDB.MAX_CAST_RANGE, "control, resilience and range stay inside the caps")
	_fresh()
	Game.money = 999999999
	Game.level = Game.MAX_LEVEL
	t.check(not Game.buy_rod("regalia_rod"), "the regalia rod cannot be bought")
	Game.owned_rods.append("regalia_rod")
	Game.rod = "regalia_rod"
	t.check(Game.fishing_stat("range") <= GearDB.MAX_CAST_RANGE, "casting range is capped with the regalia rod")
	t.check(FishLogic.auto_rarity_cap_for(Game.fishing_stat("luck"), rod.luck) == 8, "auto fishing with the regalia rod can reach every tier")
	_fresh()
	_done += 1


func _hooks(t) -> void:
	_fresh()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# before meeting Maren nothing is ever hooked
	Regalia.chance_override = 1.0
	t.check(Regalia.try_hook("arctic", rng) == "", "no piece before the mystery is started")
	Regalia.begin()
	t.check(Regalia.started(), "begin() starts the mystery")
	# wrong water
	for w in ["shore", "lake", "river", "ocean", "starfall", "blossom", "crystal"]:
		t.check(Regalia.try_hook(w, rng) == "", "no piece in %s water" % w)
	# right water, forced chance
	t.check(Regalia.try_hook("arctic", rng) == "crown" and Regalia.has_piece("crown"), "the Crown comes up in arctic water")
	t.check(Regalia.try_hook("arctic", rng) == "", "the same piece does not come up twice")
	t.check(Regalia.try_hook("reef", rng) == "trident", "the Trident comes up on the reef")
	t.check(Regalia.try_hook("ember", rng) == "seal", "the Seal comes up at Ember Isle")
	t.check(Regalia.try_hook("swamp", rng) == "chalice", "the Chalice comes up in the swamp")
	t.check(not Regalia.all_pieces() and Regalia.piece_count() == 4, "four pieces so far")
	t.check(Regalia.try_hook("deep", rng) == "pearl" and Regalia.all_pieces(), "the Pearl comes up in the deep and that is all five")
	# the real chance
	_fresh()
	Regalia.begin()
	var hits := 0
	for i in 4000:
		(Game.flags["regalia"]["pieces"] as Array).clear()
		(Game.flags["regalia"]["miss"] as Dictionary).clear()
		if Regalia.try_hook("reef", rng) != "":
			hits += 1
	var rate := float(hits) / 4000.0
	t.check(absf(rate - Regalia.HOOK_CHANCE) < 0.03, "the real hook rate is about %.0f%% (%.1f%%)" % [Regalia.HOOK_CHANCE * 100.0, rate * 100.0])
	Regalia.chance_override = -1.0
	# bad-luck protection: every missed bite raises the next chance, a piece is guaranteed by the 5th
	_fresh()
	Regalia.begin()
	t.check(is_equal_approx(Regalia.chance_for("crown"), Regalia.HOOK_CHANCE) and Regalia.misses("crown") == 0, "the first bite has the base chance")
	t.check(is_equal_approx(Regalia.chance_for("crown"), 0.40), "the first bite is a 40%% chance")
	var worst := 0
	for trial in 3000:
		(Game.flags["regalia"]["pieces"] as Array).clear()
		(Game.flags["regalia"]["miss"] as Dictionary).clear()
		var bites := 0
		while Regalia.try_hook("arctic", rng) == "":
			bites += 1
			if bites > 50:
				break
		worst = maxi(worst, bites + 1)
	t.check(worst <= 5, "a piece comes up within 5 bites at the latest, 3000 simulated hunts (worst %d)" % worst)
	# misses are counted per piece and only in the right water
	_fresh()
	Regalia.begin()
	rng.seed = 123
	Regalia.chance_override = -1.0
	for i in 5:
		Regalia.try_hook("shore", rng)
		Regalia.try_hook("lake", rng)
	t.check(Regalia.misses("crown") == 0 and Regalia.misses("pearl") == 0, "bites in other waters do not count")
	Game.flags["regalia"]["miss"]["pearl"] = 2
	t.check(is_equal_approx(Regalia.chance_for("pearl"), 0.40 + 2 * Regalia.MISS_BONUS), "2 missed bites -> chance %.0f%%" % (Regalia.chance_for("pearl") * 100.0))
	t.check(Regalia.miss_text("pearl").contains("2 bites") and Regalia.miss_text("crown") == "", "the journal text shows the bite count")
	Regalia.chance_override = 1.0
	Regalia.try_hook("deep", rng)
	t.check(Regalia.misses("pearl") == 0 and Regalia.has_piece("pearl"), "finding the piece clears its counter")
	Regalia.chance_override = -1.0
	# a save made before the protection existed still loads
	_fresh()
	Game.flags["regalia"] = {"started": true, "pieces": ["crown"], "done": false}
	t.check(Regalia.misses("pearl") == 0 and Regalia.has_piece("crown"), "an older regalia save without the miss counter still works")
	# done state stops hooks
	_fresh()
	Regalia.begin()
	Game.flags["regalia"]["done"] = true
	Regalia.chance_override = 1.0
	t.check(Regalia.try_hook("deep", rng) == "", "nothing is hooked once the rod is forged")
	Regalia.chance_override = -1.0
	# the journal counts the bites that were rolled
	_fresh()
	Regalia.begin()
	t.check(Regalia.tries() == 0, "no bites rolled yet")
	Regalia.chance_override = 0.0
	for i in 7:
		Regalia.try_hook("arctic", rng)
	Regalia.try_hook("shore", rng)   # wrong water: not counted
	t.check(Regalia.tries() == 7, "7 bites in the right water were counted (%d)" % Regalia.tries())
	var jl: Array = Regalia.journal()
	t.check(str(jl[jl.size() - 1][0]).contains("Bites in the right waters so far: 7"), "the journal shows the bite counter")
	Regalia.chance_override = -1.0
	_fresh()
	_done += 1


func _rite(t) -> void:
	_fresh()
	t.check(not Regalia.forge()["ok"], "cannot forge before meeting Maren")
	Regalia.begin()
	t.check(not Regalia.forge()["ok"] and not Game.owned_rods.has("regalia_rod"), "cannot forge without the pieces")
	for k in Regalia.PIECES:
		(Game.flags["regalia"]["pieces"] as Array).append(k)
	# there is no night rule: any time of day works
	for h in [0.5, 6.0, 13.0, 19.0, 22.0]:
		_fresh()
		Regalia.begin()
		for k in Regalia.PIECES:
			(Game.flags["regalia"]["pieces"] as Array).append(k)
		Clock.hour = h
		var r := Regalia.forge()
		t.check(r["ok"] and Game.owned_rods.has("regalia_rod") and Game.rod == "regalia_rod" and Regalia.done(), "at %.1f o'clock the rite forges and equips the rod" % h)
		t.check(Regalia.forge()["ok"] and Game.owned_rods.count("regalia_rod") == 1, "forging twice does not give a second rod")
	Clock.hour = 12.0
	_fresh()
	_done += 1


func _save(t) -> void:
	_fresh()
	Regalia.begin()
	(Game.flags["regalia"]["pieces"] as Array).append("crown")
	(Game.flags["regalia"]["pieces"] as Array).append("pearl")
	var d: Dictionary = Game.to_dict()
	# save/load goes through JSON in the real game
	var parsed = JSON.parse_string(JSON.stringify(d))
	_fresh()
	Game.from_dict(parsed)
	t.check(Regalia.started() and Regalia.has_piece("crown") and Regalia.has_piece("pearl") and Regalia.piece_count() == 2, "progress survives a save/load through JSON")
	_fresh()
	_done += 1
