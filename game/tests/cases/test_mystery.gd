extends RefCounted
## More rods, the two new areas (Coral Atoll, Ember Isle) and the island mystery.

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Terrain.init_noise()
	_rods(t)
	_new_areas(t)
	_riddles_match_world(t)
	_mystery_flow(t)
	_mystery_save(t)
	t.check(_done == 5, "all 5 mystery sections ran to the end (%d)" % _done)


func _fresh() -> void:
	Game.reset_new_game()
	Game.money = 1_000_000
	Game.level = 30
	Mystery.reset_waits()


func _rods(t) -> void:
	var shop: Array = []
	var relic: DataTypes.Rod = Data.rods.get("relic_rod")
	for r in Data.rods.values():
		if not r.secret:
			shop.append(r)
	t.check(shop.size() >= 16, "at least 16 rods are sold (%d)" % shop.size())
	var last_price := -1
	var last_luck := -1.0
	var last_level := 0
	var ok := true
	for r in shop:
		if r.price < last_price or r.luck <= last_luck or r.level_req < last_level:
			ok = false
		last_price = r.price
		last_luck = r.luck
		last_level = r.level_req
	t.check(ok, "shop rods get steadily pricier, luckier and higher level")
	t.check(relic != null and relic.secret, "the relic rod exists and is secret")
	var best_luck := 0.0
	var best_lure := 0.0
	var best_size := 0.0
	for r in shop:
		best_luck = maxf(best_luck, r.luck)
		best_lure = maxf(best_lure, r.lure)
		best_size = maxf(best_size, r.size_bonus)
	t.check(relic.luck >= best_luck * 3.0 - 0.001, "relic luck is 3x (200 %% better than) the best shop rod (%.2f vs %.2f)" % [relic.luck, best_luck])
	t.check(relic.lure >= best_lure * 3.0 - 0.001, "relic lure is 3x the best shop rod")
	t.check(relic.size_bonus >= best_size * 3.0 - 0.001, "relic size bonus is 3x the best shop rod")
	t.check(relic.control <= 1.0 and relic.resilience <= 1.0 and relic.control > Data.rods["infinity_rod"].control, "control/resilience are better but capped at 100 %")
	_fresh()
	t.check(not Game.buy_rod("relic_rod") and not Game.owned_rods.has("relic_rod"), "the relic rod cannot be bought")
	t.check(Game.buy_rod("ember_rod") and Game.owned_rods.has("ember_rod"), "a new rod can be bought")
	for id in Data.rods:
		var style: Dictionary = RodModel._style(id)
		t.check(style["accent"] != Color("d9d3c3") or id == "twig_rod", "%s has its own look" % id)
	_done += 1


func _new_areas(t) -> void:
	for pair in [["coral_atoll", "reef"], ["ember_isle", "ember"]]:
		var loc: DataTypes.Location = Data.locations.get(pair[0])
		t.check(loc != null and loc.waters.has(pair[1]), "%s is a fishing area" % pair[0])
		t.check(WorldDB.location_for_water(pair[1]) == pair[0], "%s water is unlocked by the %s permit" % [pair[1], pair[0]])
		var rarities := {}
		for sp in Data.fish.values():
			if sp.waters.has(pair[1]):
				rarities[sp.rarity] = true
		t.check(rarities.size() >= 6 and rarities.has(5), "%s has fish from common up to mythic and beyond" % pair[1])
		t.check(Util.WATER_NAMES.has(pair[1]), "%s has a display name" % pair[1])
	t.check(Data.fish.size() == 205, "205 fish species (%d)" % Data.fish.size())
	var coral: Vector2 = Terrain.CORAL
	var ember: Vector2 = Terrain.EMBER
	t.check(Terrain.height_at(coral.x, coral.y) > 1.5 and Terrain.height_at(ember.x, ember.y) > 1.5, "both new islands are dry land")
	t.check(coral.distance_to(ember) > 250.0 and coral.distance_to(Terrain.BOG) > 250.0, "new islands do not overlap other waters")
	# the new waters cast fish of their own
	_fresh()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for w in ["reef", "ember"]:
		var f := FishLogic.roll_catch(w, 1.0, 0.1, 12.0, "clear", rng)
		t.check(not f.is_empty() and Data.fish[f["sp"]].waters.has(w), "%s water yields its own fish" % w)
	_done += 1


func _riddles_match_world(t) -> void:
	# the questions count real things; the answers must match what is built
	t.check(Mystery.STONES["sun"]["value"] == str(Mystery.WINDMILL_SAILS), "sun answer = windmill sails")
	t.check(Mystery.STONES["moon"]["value"] == str(Mystery.RUINS_PILLARS), "moon answer = ruin pillars")
	t.check(Mystery.STONES["tide"]["value"] == str(Mystery.MARKET_STALLS), "tide answer = market stalls")
	for k in Mystery.KEYS:
		var opts: Array = Mystery.STONES[k]["options"]
		t.check(Mystery.stone_answer_index(k) >= 0 and opts.size() == 4, "%s question has 4 options and one right answer" % k)
		var uniq := {}
		for o in opts:
			uniq[o] = true
		t.check(uniq.size() == opts.size(), "%s options are distinct" % k)
	for h in Mystery.HOLE_ORDER:
		t.check(Mystery.HOLES.has(h), "keyhole %s defined" % h)
	for k in Mystery.KEYS:
		t.check(Mystery.hermit_answer_index(k) >= 0, "%s key has a door" % k)
	# every point sits on dry ground away from water
	for p: Vector2 in Mystery.world_points():
		t.check(Terrain.height_at(p.x, p.y) > 2.0 and Terrain.walkable(p.x, p.y), "mystery point %s is on dry, walkable ground" % p)
	# the decoy: exactly three keyholes have a key
	var real := 0
	for h in Mystery.HOLES:
		if Mystery.HOLES[h]["key"] != "":
			real += 1
	t.check(real == 3 and Mystery.HOLES.size() == 4, "three real doors and one decoy")
	_done += 1


func _mystery_flow(t) -> void:
	_fresh()
	t.check(not Mystery.started() and not Mystery.doors_open() and not Mystery.done(), "a new game has not started the mystery")
	# the hermit refuses to read verses without all keys
	t.check(not bool(Mystery.answer_hermit("sun", 1)["ok"]), "hermit needs all three keys first")
	# wrong answer: no key, stone locks, even the right answer is refused while it is silent
	var right := Mystery.stone_answer_index("sun")
	var wrong := (right + 1) % 4
	var r1 := Mystery.answer_stone("sun", wrong)
	t.check(not bool(r1["ok"]) and not Mystery.has_key("sun"), "a wrong answer gives no key")
	t.check(Mystery.seconds_locked("sun") > 0, "a wrong answer silences the stone for a while")
	t.check(not bool(Mystery.answer_stone("sun", right)["ok"]) and not Mystery.has_key("sun"), "the stone stays silent while locked")
	Mystery.reset_waits()
	t.check(bool(Mystery.answer_stone("sun", right)["ok"]) and Mystery.has_key("sun"), "the right answer gives the Sun Key")
	t.check(Mystery.started(), "answering starts the mystery")
	for k in ["moon", "tide"]:
		Mystery.answer_stone(k, Mystery.stone_answer_index(k))
	t.check(Mystery.all_keys() and Mystery.key_count() == 3, "all three keys collected")
	# verses: wrong, then right
	var sun_door := Mystery.hermit_answer_index("sun")
	t.check(not bool(Mystery.answer_hermit("sun", (sun_door + 1) % 4)["ok"]) and not Mystery.knows_place("sun"), "a wrong verse answer is refused")
	for k in Mystery.KEYS:
		t.check(bool(Mystery.answer_hermit(k, Mystery.hermit_answer_index(k))["ok"]), "verse for %s solved" % k)
	t.check(Mystery.doors_open(), "keyholes appear after the verses are solved")
	# keyholes: decoy, wrong key spot, then the right ones
	t.check(not bool(Mystery.try_place("farm")["ok"]) and Mystery.placed_count() == 0, "the farm lock is a rusted decoy")
	t.check(bool(Mystery.try_place("lighthouse")["ok"]) and Mystery.is_placed("sun"), "sun key opens the lighthouse door")
	t.check(not Mystery.vault_open(), "vault stays closed with only one key placed")
	Mystery.try_place("ruins")
	Mystery.try_place("camp")
	t.check(Mystery.placed_count() == 3 and Mystery.vault_open(), "all three keys placed opens the vault")
	t.check(Mystery.claim_reward().contains("Relic") and Mystery.done(), "the vault gives the relic")
	t.check(Mystery.claim_reward() == "", "the reward is given only once")
	t.check(Game.owned_rods.has("relic_rod") and Game.rod == "relic_rod", "the relic rod is owned and equipped")
	var luck: float = Game.fishing_stat("luck", false)
	t.check(luck >= Data.rods["infinity_rod"].luck * 3.0 - 0.001, "equipped relic really is 3x the best shop rod's luck (%.2f)" % luck)
	t.check(Mystery.journal().size() > 8, "the journal lists every step")
	_done += 1


func _mystery_save(t) -> void:
	# progress survives saving and loading, and a new game starts fresh
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(not Mystery.started() and not Mystery.done(), "a new game resets the mystery")
	Game.from_dict(d)
	t.check(Mystery.done() and Mystery.has_key("sun") and Mystery.placed_count() == 3, "mystery progress survives the save round-trip")
	t.check(Game.owned_rods.has("relic_rod"), "the relic rod survives the save round-trip")
	_done += 1
