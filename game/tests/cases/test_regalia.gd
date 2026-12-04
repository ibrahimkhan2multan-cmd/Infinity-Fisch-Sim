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
	t.check(Regalia.HOOK_CHANCE > 0.05 and Regalia.HOOK_CHANCE < 0.3, "a sensible hook chance (%.2f)" % Regalia.HOOK_CHANCE)
	_fresh()
	t.check(not Regalia.started() and Regalia.piece_count() == 0 and not Regalia.done(), "a new game has not started it")
	var lines := Regalia.journal()
	t.check(lines.size() == 7, "journal has meet + 5 pieces + forge (%d lines)" % lines.size())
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
		if Regalia.try_hook("reef", rng) != "":
			hits += 1
	var rate := float(hits) / 4000.0
	t.check(absf(rate - Regalia.HOOK_CHANCE) < 0.03, "the real hook rate is about %.0f%% (%.1f%%)" % [Regalia.HOOK_CHANCE * 100.0, rate * 100.0])
	Regalia.chance_override = -1.0
	# done state stops hooks
	_fresh()
	Regalia.begin()
	Game.flags["regalia"]["done"] = true
	Regalia.chance_override = 1.0
	t.check(Regalia.try_hook("deep", rng) == "", "nothing is hooked once the rod is forged")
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
	Clock.hour = 13.0
	var r := Regalia.forge()
	t.check(not r["ok"] and str(r["text"]).contains("moon") and not Game.owned_rods.has("regalia_rod"), "the rite refuses in daylight")
	Clock.hour = 19.0
	t.check(not Regalia.forge()["ok"], "19:00 is still too early")
	Clock.hour = 5.7
	t.check(not Regalia.forge()["ok"], "05:42 is too late")
	Clock.hour = 22.0
	var r2 := Regalia.forge()
	t.check(r2["ok"] and Game.owned_rods.has("regalia_rod") and Game.rod == "regalia_rod" and Regalia.done(), "at night the rite forges the rod and equips it")
	t.check(Regalia.forge()["ok"] and Game.owned_rods.count("regalia_rod") == 1, "forging twice does not give a second rod")
	Clock.hour = 12.0
	# midnight counts too
	_fresh()
	Regalia.begin()
	for k in Regalia.PIECES:
		(Game.flags["regalia"]["pieces"] as Array).append(k)
	Clock.hour = 0.5
	t.check(Regalia.forge()["ok"], "just after midnight works")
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
