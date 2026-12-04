extends RefCounted
## Very high luck (1000 %+): Legendary and Mythic become common, Common and Uncommon almost
## never bite, time of day never shuts out a top fish, and the odds shown to the player are
## the odds the cast really uses.

var Game
var _done := 0

const WATERS := ["shore", "lake", "ocean", "deep", "starfall"]


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	_shares(t)
	_odds(t)
	_rolls(t)
	_clock(t)
	_below(t)
	_auto(t)
	_charms(t)
	t.check(_done == 7, "all high-luck sections ran to the end (%d)" % _done)


func _shares(t) -> void:
	for luck in [10.0, 15.0, 20.0, 30.0]:
		var sh := FishLogic.high_luck_shares(luck)
		var sum := 0.0
		for x in sh:
			sum += float(x)
		t.check(sh.size() == 9 and absf(sum - 1.0) < 0.0001, "target shares at luck %.0f sum to 1" % luck)
		t.check(float(sh[0]) + float(sh[1]) <= 0.025, "common+uncommon are at most 2.5%% at luck %.0f" % luck)
		t.check(float(sh[4]) >= 0.3 and float(sh[5]) >= 0.3, "legendary and mythic are each >= 30%% at luck %.0f" % luck)
		t.check(float(sh[6]) > float(sh[7]) and float(sh[7]) > float(sh[8]), "celestial > divine > cosmic at luck %.0f" % luck)
	t.check(FishLogic.high_luck_strength(8.9) == 0.0 and FishLogic.high_luck_strength(10.0) == 1.0, "the effect is off below 900%% and full at 1000%%")
	_done += 1


func _odds(t) -> void:
	for water in WATERS:
		for q in [0.0, 0.6, 1.0]:
			var o := FishLogic.tier_odds(water, 10.5, 12.0, "clear", q)
			var sum := 0.0
			for x in o:
				sum += float(x)
			t.check(absf(sum - 1.0) < 0.0001, "%s q=%.1f: odds sum to 1" % [water, q])
			t.check(float(o[0]) + float(o[1]) < 0.03, "%s q=%.1f: common+uncommon hardly bite at 1050%% (%.2f%%)" % [water, q, (float(o[0]) + float(o[1])) * 100.0])
			t.check(float(o[4]) > 0.25, "%s q=%.1f: legendary is common (%.0f%%)" % [water, q, float(o[4]) * 100.0])
			if _has_tier(water, 5):
				t.check(float(o[5]) > 0.25, "%s q=%.1f: mythic is common (%.0f%%)" % [water, q, float(o[5]) * 100.0])
			else:
				t.check(float(o[5]) == 0.0, "%s has no Mythic species, so none bites" % water)
		# at 2380 % luck (relic rod + cosmic chum + Heart of the Cosmos)
		var big := FishLogic.tier_odds(water, 23.8, 3.0, "clear", 0.5)
		if _has_tier(water, 5):
			t.check(float(big[5]) > 0.3, "%s: mythic is >30%% at 2380%% luck, even at 3 am" % water)
		t.check(float(big[6]) + float(big[7]) + float(big[8]) < 0.2, "%s: the three top tiers stay clearly rarer than Mythic" % water)
	# low luck is untouched
	var low := FishLogic.tier_odds("ocean", 1.0, 12.0, "clear", 0.5)
	t.check(float(low[0]) > 0.2, "normal luck still catches plenty of commons (%.0f%%)" % (float(low[0]) * 100.0))
	# auto fishing (capped at Legendary) still works with huge luck
	var auto := FishLogic.tier_odds("ocean", 20.0, 12.0, "clear", 0.5, 4)
	t.check(float(auto[5]) == 0.0 and float(auto[4]) > 0.5, "auto cap still holds: no Mythic, mostly Legendary (%.0f%%)" % (float(auto[4]) * 100.0))
	_done += 1


func _rolls(t) -> void:
	# the real random pick follows the shown odds
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var counts := [0, 0, 0, 0, 0, 0, 0, 0, 0]
	var n := 6000
	for i in n:
		counts[FishLogic.pick_species("starfall", 20.0, 12.0, "clear", rng, 0.5).rarity] += 1
	t.check(counts[5] > n * 0.25, "simulated: Mythic is %.0f%% of 6000 casts at 2000%% luck" % (100.0 * counts[5] / n))
	t.check(counts[4] > n * 0.25, "simulated: Legendary is %.0f%%" % (100.0 * counts[4] / n))
	t.check(counts[0] + counts[1] < n * 0.03, "simulated: Common+Uncommon are %.1f%%" % (100.0 * (counts[0] + counts[1]) / n))
	# a player with the best of everything never goes a long dry spell for a Mythic
	var worst := 0
	var run := 0
	for i in 3000:
		if FishLogic.pick_species("ocean", 23.8, 12.0, "clear", rng, 0.6, 99, Vector2.ZERO).rarity >= 5:
			run = 0
		else:
			run += 1
			worst = maxi(worst, run)
	t.check(worst < 30, "longest streak without a Mythic+ in 3000 casts: %d" % worst)
	_done += 1


func _clock(t) -> void:
	# day vs night makes no difference to Legendary+ (the old night/day fish bit only half the day)
	for sp in Data.fish.values():
		if sp.rarity >= 4 and sp.active != "any":
			var pool: Array = [sp]
			var wd := FishLogic.species_weights(pool, 1.0, 12.0, "clear", 0.5)
			var wn := FishLogic.species_weights(pool, 1.0, 23.0, "clear", 0.5)
			t.check(is_equal_approx(float(wd[0]), float(wn[0])), "%s bites equally at day and night" % sp.id)
	# but ordinary night fish still prefer the night
	var common := 0
	for sp in Data.fish.values():
		if sp.rarity < 4 and sp.active == "night":
			var wd := FishLogic.species_weights([sp], 1.0, 12.0, "clear", 0.5)
			var wn := FishLogic.species_weights([sp], 1.0, 23.0, "clear", 0.5)
			common += 1
			t.check(float(wn[0]) > float(wd[0]), "ordinary night fish %s still prefer the night" % sp.id)
	t.check(common > 0, "there are ordinary night fish to check (%d)" % common)
	_done += 1


func _below(t) -> void:
	# just under the 900 % ramp the old behaviour holds exactly
	var a := FishLogic.tier_odds("lake", 8.0, 12.0, "clear", 0.5)
	t.check(float(a[0]) + float(a[1]) > 0.02, "at 800%% luck common/uncommon still bite (%.1f%%)" % ((float(a[0]) + float(a[1])) * 100.0))
	# more luck never lowers the Mythic chance
	var last := 0.0
	for luck in [1.0, 4.0, 8.0, 9.5, 10.0, 15.0, 25.0]:
		var m: float = float(FishLogic.tier_odds("ocean", luck, 12.0, "clear", 0.5)[5])
		t.check(m >= last - 0.0001, "Mythic chance never drops as luck grows (luck %.1f: %.1f%%)" % [luck, m * 100.0])
		last = m
	_done += 1


func _has_tier(water: String, r: int) -> bool:
	for sp: DataTypes.FishSpecies in Data.fish_for_water(water):
		if sp.rarity == r:
			return true
	return false


func _auto(t) -> void:
	# luck alone still stops at Legendary...
	t.check(FishLogic.auto_rarity_cap_for(30.0, 0.5) == 4, "lots of luck from charms alone: auto stops at Legendary")
	# ...but a rod good enough for Mythic and beyond lifts the cap
	var want := {"infinity_rod": 4, "blossom_rod": 5, "prism_rod": 5, "starlance_rod": 6, "nova_rod": 7, "cosmos_rod": 8, "relic_rod": 8, "twig_rod": 1}
	for id in want:
		var rod: DataTypes.Rod = Data.rods[id]
		var cap := FishLogic.auto_rarity_cap_for(rod.luck, rod.luck)
		t.check(cap == int(want[id]), "auto fishing with the %s reaches tier %d (got %d)" % [rod.name, int(want[id]), cap])
	# and the fish really do come up in auto mode with such a rod
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var blossom: DataTypes.Rod = Data.rods["blossom_rod"]
	var luck: float = (blossom.luck + 1.0) * FishLogic.AUTO_LUCK_FACTOR
	var cap2 := FishLogic.auto_rarity_cap_for(blossom.luck + 1.0, blossom.luck)
	var myth := 0
	for i in 3000:
		var sp := FishLogic.pick_species("starfall", luck, 12.0, "clear", rng, 0.5, cap2)
		t.check(sp.rarity <= 5, "a Blossom rod never auto-catches above Mythic")
		if sp.rarity == 5:
			myth += 1
	t.check(myth > 15, "auto fishing with a Blossom rod catches Mythics (%d in 3000)" % myth)
	var cosmos: DataTypes.Rod = Data.rods["cosmos_rod"]
	var capc := FishLogic.auto_rarity_cap_for(cosmos.luck + 8.0, cosmos.luck)
	var top := 0
	for i in 6000:
		if FishLogic.pick_species("starfall", (cosmos.luck + 8.0) * FishLogic.AUTO_LUCK_FACTOR, 12.0, "clear", rng, 0.5, capc).rarity >= 6:
			top += 1
	t.check(top > 20, "auto fishing with the Cosmos Weaver brings up Celestial or better (%d in 6000)" % top)
	_done += 1


func _charms(t) -> void:
	var cosmos: DataTypes.Charm = Data.charms["cosmos"]
	var prev_luck := 0.8
	for id in ["petal", "astral", "nova", "eternity"]:
		var c: DataTypes.Charm = Data.charms.get(id)
		t.check(c != null and not c.secret and c.price > 0, "charm %s is a shop charm" % id)
		if c == null:
			continue
		t.check(c.luck > prev_luck, "%s has more luck (%.2f) than the charm before" % [id, c.luck])
		t.check(c.luck < cosmos.luck and c.calm <= cosmos.calm, "%s is still weaker than the secret Heart of the Cosmos" % id)
		t.check(c.level_req >= 26 and c.level_req <= Game.MAX_LEVEL, "%s needs a late-game level" % id)
		prev_luck = c.luck
	var eye: DataTypes.Charm = Data.charms["prism_eye"]
	t.check(eye.calm > Data.charms["tooth"].calm and eye.calm < cosmos.calm, "the Eye of the Prism is the best shop calm charm")
	# can actually be bought and worn
	Game.reset_new_game()
	Game.level = Game.MAX_LEVEL
	Game.money = 5000000
	for id in ["nova", "eternity", "prism_eye"]:
		t.check(Game.buy_charm(id), "buy %s" % id)
	t.check(Game.charms_equipped.size() == 3 and Game.charm_total("luck") > 3.5, "three late charms stack luck (%.2f)" % Game.charm_total("luck"))
	t.check(is_equal_approx(Game.fishing_stat("calm"), CharmDB.MAX_CALM), "calm is still capped at %d%%" % int(CharmDB.MAX_CALM * 100.0))
	Game.reset_new_game()
	_done += 1
