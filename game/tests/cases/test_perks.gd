extends RefCounted
## Perks: points earned per level (also for saves made before perks existed), costs,
## buying/maxing/resetting, effects on the real stats, saving, and the perks panel.

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	_points(t)
	_data(t)
	_buying(t)
	_effects(t)
	_save(t)
	_levelup(t)
	_panel(t)
	t.check(_done == 7, "all perk sections ran to the end (%d)" % _done)


func _points(t) -> void:
	Game.reset_new_game()
	t.check(Game.level == 1 and Game.perk_points_total() == 0 and Game.perk_points_free() == 0, "level 1 has 0 points")
	Game.level = 2
	t.check(Game.perk_points_total() == 10, "level 2 -> 10 points")
	Game.level = 12
	t.check(Game.perk_points_free() == 110, "level 12 -> 110 points")
	Game.level = Game.MAX_LEVEL
	t.check(Game.perk_points_total() == 10 * (Game.MAX_LEVEL - 1), "level %d -> %d points" % [Game.MAX_LEVEL, Game.perk_points_total()])
	Game.reset_new_game()
	_done += 1


func _data(t) -> void:
	t.check(PerkDB.all().size() == PerkDB.ROWS.size(), "every perk row loads (%d)" % PerkDB.all().size())
	for p: PerkDB.Perk in PerkDB.all().values():
		t.check(p.max_rank >= 5 and p.per_rank > 0.0 and p.category >= 0 and p.category < PerkDB.CATEGORIES.size(), "perk %s is valid" % p.id)
		t.check(p.rank_cost(0) == 1 and p.rank_cost(p.max_rank - 1) > 1, "%s: the first rank costs 1, the last costs more" % p.id)
		t.check(p.total_cost(2) == 2 and p.total_cost(5) == 1 * 4 + 2, "%s: cumulative cost is right" % p.id)
	var all_cost := PerkDB.cost_of_everything()
	t.check(all_cost > 10 * (Game.MAX_LEVEL - 1) * 0.9, "buying every rank of every perk (%d points) takes about all points of a level-%d player (%d)" % [all_cost, Game.MAX_LEVEL, 10 * (Game.MAX_LEVEL - 1)])
	for c in PerkDB.CATEGORIES.size():
		var n := 0
		for p: PerkDB.Perk in PerkDB.all().values():
			if p.category == c:
				n += 1
		t.check(n >= 3, "category %s has %d perks" % [PerkDB.CATEGORIES[c], n])
	_done += 1


func _buying(t) -> void:
	Game.reset_new_game()
	t.check(not Game.buy_perk("fortune") and Game.perk_rank("fortune") == 0, "no points -> cannot buy")
	Game.level = 3   # 20 points
	t.check(Game.buy_perk("fortune") and Game.perk_rank("fortune") == 1 and Game.perk_points_free() == 19, "rank 1 costs 1 point")
	for i in 3:
		Game.buy_perk("fortune")
	t.check(Game.perk_rank("fortune") == 4 and Game.perk_points_free() == 16, "ranks 1-4 cost 4 points")
	t.check(Game.buy_perk("fortune") and Game.perk_points_free() == 14, "rank 5 costs 2 points")
	t.check(not Game.buy_perk("no_such_perk"), "unknown perk refused")
	# cannot spend more than earned
	Game.level = 2   # 10 points, but 6 already spent -> 4 free
	Game.perks = {}
	Game.perks["fortune"] = 4
	for i in 10:
		Game.buy_perk("fortune")
	t.check(Game.perk_points_free() >= 0 and Game.perk_points_spent() <= Game.perk_points_total(), "spending never goes past what you earned")
	# reset gives everything back
	Game.reset_perks()
	t.check(Game.perk_points_free() == Game.perk_points_total() and Game.perks.is_empty(), "reset gives all points back")
	# max rank stops
	Game.level = Game.MAX_LEVEL
	for i in 40:
		Game.buy_perk("quick_bite")
	t.check(Game.perk_rank("quick_bite") == PerkDB.get_perk("quick_bite").max_rank, "a perk stops at its max rank")
	t.check(not Game.buy_perk("quick_bite"), "a maxed perk is refused")
	Game.reset_new_game()
	_done += 1


func _effects(t) -> void:
	Game.reset_new_game()
	Game.level = Game.MAX_LEVEL
	var luck0: float = Game.fishing_stat("luck")
	var lure0: float = Game.fishing_stat("lure")
	var size0: float = Game.fishing_stat("size")
	var cap0: int = Game.capacity()
	var walk0: float = Game.walk_speed_mult()
	var swim0: float = Game.swim_speed_mult()
	var range0: float = Game.fishing_stat("range")
	Game.perks = {"fortune": 20, "quick_bite": 10, "big_catch": 5, "deep_pockets": 10, "fleet_foot": 10, "strong_swimmer": 10, "far_caster": 4, "steady_hands": 10, "strong_line": 10}
	t.check(is_equal_approx(Game.fishing_stat("luck") - luck0, 1.0), "Fortune 20 -> +100%% luck (+%.2f)" % (Game.fishing_stat("luck") - luck0))
	t.check(is_equal_approx(Game.fishing_stat("lure") - lure0, 0.3), "Quick Bite 10 -> +0.30 lure")
	t.check(is_equal_approx(Game.fishing_stat("size") - size0, 0.15), "Big Catch 5 -> +15%% size")
	t.check(Game.capacity() == cap0 + 40, "Deep Pockets 10 -> +40 slots")
	t.check(is_equal_approx(Game.walk_speed_mult() - walk0, 0.2) and is_equal_approx(Game.run_speed_mult() - walk0, 0.2), "Fleet Foot 10 -> +20%% walk and run")
	t.check(is_equal_approx(Game.swim_speed_mult() - swim0, 0.3), "Strong Swimmer 10 -> +30%% swim")
	t.check(Game.fishing_stat("range") <= GearDB.MAX_CAST_RANGE and Game.fishing_stat("range") >= range0, "Far Caster never goes over the cast cap")
	t.check(Game.fishing_stat("control") <= 1.0 and Game.fishing_stat("resilience") <= 1.0, "control and resilience stay <= 100%%")
	# sell price and xp
	var f := FishLogic.make_fish(Data.fish.keys()[0], 1.0)
	var price0: int = Economy.sell_price(f)
	Game.perks = {"haggler": 20}
	var wh0: int = Game.warehouse_capacity()
	Game.perks = {"storekeeper": 4}
	t.check(Game.warehouse_capacity() == wh0 + 20, "Storekeeper 4 -> +20 warehouse slots")
	Game.perks = {"haggler": 20}
	t.check(Economy.sell_price(f) >= int(round(price0 * 1.19)), "Haggler 20 -> sells ~20%% higher (%d -> %d)" % [price0, Economy.sell_price(f)])
	Game.perks = {}
	# XP: same action gives more xp with Quick Study
	Game.reset_new_game()
	var before: int = Game.xp
	Game.add_xp(50)
	var gain_plain: int = Game.xp - before
	Game.reset_new_game()
	Game.perks = {"quick_study": 15}
	Game.level = 1   # perks need points to be valid, but add_xp itself only reads the rank
	var b2: int = Game.xp
	Game.add_xp(50)
	var gain_perk: int = Game.xp - b2
	t.check(gain_perk > gain_plain * 1.25, "Quick Study 15 -> +30%% xp (%d -> %d)" % [gain_plain, gain_perk])
	# mutation
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var m0 := 0
	var m1 := 0
	for i in 20000:
		if FishLogic.roll_mutation(0.0, rng) != "":
			m0 += 1
		if FishLogic.roll_mutation(0.0, rng, 0.4) != "":
			m1 += 1
	t.check(m1 > m0 * 1.2, "Lucky Strain 10 (+40%%) gives more mutations (%d -> %d of 20000)" % [m0, m1])
	Game.reset_new_game()
	_done += 1


func _save(t) -> void:
	Game.reset_new_game()
	Game.level = 15
	Game.perks = {"fortune": 6, "haggler": 3}
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	Game.from_dict(d)
	t.check(Game.perk_rank("fortune") == 6 and Game.perk_rank("haggler") == 3 and Game.level == 15, "perks survive a save/load")
	t.check(Game.perk_points_free() == 140 - (4 + 2 * 2) - 3, "points left after loading are right (%d)" % Game.perk_points_free())
	# an OLD save (made before perks existed) at level 20 gets all its points
	var old: Dictionary = d.duplicate(true)
	old.erase("perks")
	old["level"] = 20
	Game.reset_new_game()
	Game.from_dict(old)
	t.check(Game.perks.is_empty() and Game.perk_points_free() == 190, "an old save at level 20 gets 190 points (%d)" % Game.perk_points_free())
	# garbage in the save is cleaned up
	var bad: Dictionary = d.duplicate(true)
	bad["perks"] = {"fortune": 999, "nonsense": 5, "haggler": -3}
	bad["level"] = 40
	Game.reset_new_game()
	Game.from_dict(bad)
	t.check(Game.perk_rank("fortune") == PerkDB.get_perk("fortune").max_rank and Game.perk_rank("nonsense") == 0 and Game.perk_rank("haggler") == 0, "invalid perk data in a save is cleaned up")
	# an impossible state (more spent than earned) is refunded
	var cheat: Dictionary = d.duplicate(true)
	cheat["perks"] = {"fortune": 20, "quick_bite": 15}
	cheat["level"] = 2
	Game.reset_new_game()
	Game.from_dict(cheat)
	t.check(Game.perks.is_empty() and Game.perk_points_free() == 10, "spent > earned is refunded")
	Game.reset_new_game()
	_done += 1


func _levelup(t) -> void:
	Game.reset_new_game()
	var seen := {"lv": 0}
	var cb := func(l): seen["lv"] = l
	Game.level_up.connect(cb)
	var start_points: int = Game.perk_points_free()
	Game.add_xp(Game.xp_needed(1) / 2 + 1)
	Game.level_up.disconnect(cb)
	t.check(Game.level >= 2 and Game.perk_points_free() == start_points + 10 * (Game.level - 1), "gaining a level gives 10 points (level %d, %d points)" % [Game.level, Game.perk_points_free()])
	Game.reset_new_game()
	_done += 1


func _panel(t) -> void:
	Game.reset_new_game()
	Game.level = 8
	var p := PanelPerks.new()
	Engine.get_main_loop().root.add_child(p)
	t.check(p.tab_names.size() == 3, "the perks panel has 3 tabs")
	p.queue_free()
	Game.reset_new_game()
	_done += 1
