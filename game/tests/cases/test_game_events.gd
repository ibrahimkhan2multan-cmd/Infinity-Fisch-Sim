extends RefCounted
## World events (Gold Frenzy and friends): each one changes the numbers it says it changes,
## only while it runs; the scheduler starts them; state is saved.

var Game


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	GameEvents.enabled = true
	Game.reset_new_game()
	_defs(t)
	_effects(t)
	_catch_extras(t)
	_scheduler(t)
	_save(t)
	Game.reset_new_game()


func _defs(t) -> void:
	t.check(GameEvents.IDS.size() == 10 and GameEvents.DEFS.size() == 10, "ten events")
	var seen := {}
	for id in GameEvents.IDS:
		t.check(GameEvents.DEFS.has(id) and not seen.has(id), "%s is defined once" % id)
		seen[id] = true
		var d: Array = GameEvents.DEFS[id]
		t.check(String(d[0]) != "" and float(d[2]) >= 180.0 and float(d[3]) > 0.0 and String(d[4]) != "" and String(d[5]) != "", "%s has a name, length, weight and texts" % id)
	t.check(GameEvents.active() == "" and GameEvents.sell_mult() == 1.0 and GameEvents.luck_add() == 0.0 and not GameEvents.free_bait(), "no event: everything is normal")
	t.check(not GameEvents.start("nonsense"), "an unknown event does not start")


func _effects(t) -> void:
	Game.fish.clear()
	var f := FishLogic.make_fish("sand_dab", 0.5)
	var base_value := FishLogic.fish_value(f)
	var base_luck: float = Game.fishing_stat("luck")
	var base_lure: float = Game.fishing_stat("lure")
	var base_ctrl: float = Game.fishing_stat("control")
	var base_res: float = Game.fishing_stat("resilience")
	Game.xp = 0
	Game.level = 20
	Game.add_xp(10)
	var base_xp: int = Game.xp
	# gold frenzy
	GameEvents.start("gold_frenzy")
	t.check(GameEvents.active() == "gold_frenzy" and GameEvents.time_left() > 200.0, "Gold Frenzy runs for minutes")
	t.check(FishLogic.fish_value(f) == base_value * 2 or absi(FishLogic.fish_value(f) - base_value * 2) <= 1, "Gold Frenzy doubles a fish's value (%d -> %d)" % [base_value, FishLogic.fish_value(f)])
	t.check(Economy.sell_price(f) >= int(Economy.sell_price(FishLogic.make_fish("sand_dab", 0.5)) * 0.99), "the market price follows")
	t.check(Game.fishing_stat("luck") == base_luck, "Gold Frenzy leaves luck alone")
	GameEvents.stop(false)
	t.check(FishLogic.fish_value(f) == base_value and GameEvents.active() == "", "after the event the value is normal again")
	# lucky tide
	GameEvents.start("lucky_tide")
	t.check(is_equal_approx(Game.fishing_stat("luck"), base_luck + 4.0), "Lucky Tide adds +400% luck")
	GameEvents.stop(false)
	# fish frenzy
	GameEvents.start("fish_frenzy")
	t.check(is_equal_approx(Game.fishing_stat("lure"), base_lure + 4.0), "Fish Frenzy adds +4 lure")
	var wait_normal := 8.0 / maxf(0.2, base_lure)
	var wait_frenzy := 8.0 / maxf(0.2, Game.fishing_stat("lure"))
	t.check(wait_frenzy < wait_normal * 0.6, "bites come much faster (%.1f s -> %.1f s)" % [wait_normal, wait_frenzy])
	GameEvents.stop(false)
	# titan tide: heavier fish (same seed, same roll)
	var r1 := RandomNumberGenerator.new()
	r1.seed = 12345
	var plain := FishLogic.roll_catch("lake", 1.0, 0.0, 12.0, "clear", r1)
	GameEvents.start("titan_tide")
	var r2 := RandomNumberGenerator.new()
	r2.seed = 12345
	var titan := FishLogic.roll_catch("lake", 1.0, 0.0, 12.0, "clear", r2)
	t.check(not plain.is_empty() and plain["sp"] == titan["sp"] and is_equal_approx(float(titan["w"]), float(plain["w"]) * 1.5), "Titan Tide makes the same catch 1.5x heavier")
	GameEvents.stop(false)
	# xp surge
	GameEvents.start("xp_surge")
	Game.xp = 0
	Game.level = 20
	Game.add_xp(10)
	t.check(Game.xp == base_xp * 2, "XP Surge doubles XP (%d -> %d)" % [base_xp, Game.xp])
	GameEvents.stop(false)
	# mutation storm: many more mutations
	var plain_mut := _mutations(false)
	var storm_mut := _mutations(true)
	t.check(storm_mut > plain_mut * 2, "Mutation Storm makes mutations far more common (%d vs %d in 4000 rolls)" % [storm_mut, plain_mut])
	# calm waters
	GameEvents.start("calm_waters")
	t.check(Game.fishing_stat("control") > base_ctrl and Game.fishing_stat("resilience") > base_res or (base_ctrl >= 1.0 and base_res >= 1.0), "Calm Waters raises control and resilience")
	t.check(Game.fishing_stat("control") <= 1.0 and Game.fishing_stat("resilience") <= 1.0, "they stay capped at 1.0")
	GameEvents.stop(false)
	# bait bonanza
	Game.baits = {"worm": 5}
	Game.bait = "worm"
	Game.consume_bait()
	t.check(int(Game.baits["worm"]) == 4, "normally bait is used up")
	GameEvents.start("bait_bonanza")
	Game.consume_bait()
	Game.consume_bait()
	t.check(int(Game.baits["worm"]) == 4, "Bait Bonanza: bait is free")
	GameEvents.stop(false)
	Game.consume_bait()
	t.check(int(Game.baits["worm"]) == 3, "and used up again afterwards")


func _mutations(storm: bool) -> int:
	if storm:
		GameEvents.start("mutation_storm")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var n := 0
	for i in 4000:
		if FishLogic.roll_mutation(1.0 + GameEvents.luck_add(), rng, GameEvents.mutation_add()) != "":
			n += 1
	if storm:
		GameEvents.stop(false)
	return n


func _catch_extras(t) -> void:
	Game.money = 0
	var f := FishLogic.make_fish("sand_dab", 0.5)
	var none: Dictionary = GameEvents.on_catch(f)
	t.check(int(none["coins"]) == 0 and (none["twin"] as Dictionary).is_empty() and Game.money == 0, "no event: a catch has no extras")
	GameEvents.start("treasure_rain")
	var tr: Dictionary = GameEvents.on_catch(f)
	var want := int(round(float(FishLogic.fish_value(f)) * 0.4))
	t.check(int(tr["coins"]) == want and Game.money == want and want > 0, "Treasure Rain pays 40% of the fish (%d)" % want)
	GameEvents.stop(false)
	GameEvents.start("twin_shoals")
	var twins := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 400:
		var r: Dictionary = GameEvents.on_catch(f, rng)
		if not (r["twin"] as Dictionary).is_empty():
			twins += 1
			t.check(r["twin"]["sp"] == "sand_dab" and r["twin"]["uid"] != f["uid"], "a twin is a new fish of the same kind") if twins == 1 else null
	t.check(twins > 100 and twins < 190, "Twin Shoals: about 35%% of catches have a twin (%d of 400)" % twins)
	GameEvents.stop(false)


func _scheduler(t) -> void:
	Game.reset_new_game()
	GameEvents.enabled = false
	GameEvents.tick(1.0)
	t.check(GameEvents.active() == "" and float(Game.flags["events"]["next"]) == 0.0, "disabled: the scheduler does nothing")
	GameEvents.enabled = true
	GameEvents.tick(1.0)
	var nxt: float = Game.flags["events"]["next"]
	t.check(nxt > Util.now() + 100.0 and nxt < Util.now() + 140.0 and GameEvents.active() == "", "the first event is scheduled about two minutes out")
	Game.flags["events"]["next"] = Util.now() - 1.0
	GameEvents.tick(1.0)
	var first := GameEvents.active()
	t.check(first != "" and GameEvents.IDS.has(first), "when the time comes an event starts (%s)" % first)
	GameEvents.tick(1.0)
	t.check(GameEvents.active() == first, "only one event at a time")
	Game.flags["events"]["until"] = Util.now() - 1.0
	t.check(GameEvents.active() == "", "an expired event is over")
	GameEvents.tick(1.0)
	var gap: float = float(Game.flags["events"]["next"]) - Util.now()
	t.check(gap >= GameEvents.GAP_MIN - 1.0 and gap <= GameEvents.GAP_MAX + 1.0, "then the next one is %.0f s away" % gap)
	# never the same event twice in a row, and every event can come up
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	var repeat := false
	var prev := first
	for i in 300:
		Game.flags["events"]["last"] = prev
		var p := GameEvents.pick(rng)
		if p == prev:
			repeat = true
		seen[p] = true
		prev = p
	t.check(not repeat and seen.size() == 10, "picks never repeat and reach all ten events (%d seen)" % seen.size())
	GameEvents.stop(false)
	Game.flags["events"]["until"] = 0.0


func _save(t) -> void:
	Game.reset_new_game()
	GameEvents.start("gold_frenzy")
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(GameEvents.active() == "" and GameEvents.count_of("gold_frenzy") == 0, "reset clears the event")
	Game.from_dict(d)
	t.check(GameEvents.active() == "gold_frenzy" and GameEvents.time_left() > 200.0 and GameEvents.count_of("gold_frenzy") == 1, "a running event survives a save")
	Game.flags["events"]["until"] = Util.now() - 5.0
	t.check(GameEvents.active() == "", "...and is over if its time ran out while away")
