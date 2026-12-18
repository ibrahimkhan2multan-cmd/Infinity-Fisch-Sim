extends RefCounted
## The Leviathan battle: rules (strike, brace, burst, phases, enrage), balance across builds
## (simulated players), the rewards and the Crown of the Leviathan.

var Game


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Game.reset_new_game()
	GameEvents.enabled = false
	_rules(t)
	_balance(t)
	_rewards(t)
	Game.reset_new_game()


func _rules(t) -> void:
	var b := LeviathanBattle.make(1, 40.0, 100.0, 0.15)
	t.check(b.boss_max == 1800.0 and b.line == 100.0 and b.phase() == 1 and b.result == "", "tier 1 starts fresh")
	# marker bounces between 0 and 1
	var lo := 1.0
	var hi := 0.0
	for i in 300:
		b.tick(1.0 / 60.0)
		lo = minf(lo, b.marker)
		hi = maxf(hi, b.marker)
	t.check(lo >= 0.0 and hi <= 1.0 and lo < 0.1 and hi > 0.9, "the marker sweeps the whole bar (%.2f..%.2f)" % [lo, hi])
	var c := LeviathanBattle.make(1, 40.0, 100.0, 0.15)
	c.marker = 0.5
	t.check(c.strike() == "perfect" and is_equal_approx(c.boss_hp, 1800.0 - 80.0), "centre: perfect, double damage")
	t.check(c.strike() == "", "a second strike right away is ignored (cooldown)")
	c.tick(0.5)
	c.marker = 0.5 + 0.12
	t.check(c.strike() == "good" and is_equal_approx(c.boss_hp, 1800.0 - 120.0), "inside the zone: good, normal damage")
	c.tick(0.5)
	c.marker = 0.9
	var hp := c.boss_hp
	t.check(c.strike() == "miss" and c.boss_hp == hp and c.stun > 0.4, "outside the zone: a miss and a stun")
	c.tick(0.45)
	c.marker = 0.5
	t.check(c.strike() == "", "stunned: no strike")
	c.tick(0.2)
	c.marker = 0.5
	t.check(c.strike() == "perfect", "the stun passes")
	# brace and counter
	var d := LeviathanBattle.make(1, 40.0, 100.0, 0.15)
	d.attack_timer = 0.01
	d.tick(0.05)
	t.check(d.telegraphing(), "the Leviathan telegraphs its attack")
	d.tick(0.5)
	t.check(d.brace() and not d.brace(), "brace works once, then it cools down")
	d.tick(LeviathanBattle.TELEGRAPH[0] - 0.5 + 0.05)
	t.check(d.line == 100.0 and d.counter, "a brace in time blocks the hit and charges a counter")
	d.strike_cd = 0.0
	d.marker = 0.5
	var before := d.boss_hp
	d.strike()
	t.check(is_equal_approx(before - d.boss_hp, 40.0 * 2.0 * 1.5) and not d.counter, "the counter makes the next strike 50% stronger")
	# unblocked hit
	var e := LeviathanBattle.make(1, 40.0, 100.0, 0.15)
	e.attack_timer = 0.01
	e.tick(0.05)
	e.tick(1.3)
	t.check(is_equal_approx(e.line, 100.0 - 16.0) and e.hurt_flash > 0.0, "an unblocked hit costs 16 line")
	# brace too early: it has run out before the hit lands
	var g := LeviathanBattle.make(1, 40.0, 100.0, 0.15)
	g.attack_timer = 0.01
	g.tick(0.05)
	g.brace()
	g.tick(1.3)
	t.check(g.line < 100.0, "bracing too early does not help")
	# losing
	var h := LeviathanBattle.make(1, 40.0, 10.0, 0.15)
	h.attack_timer = 0.01
	h.tick(0.05)
	h.tick(1.3)
	t.check(h.result == "lost" and h.line == 0.0 and h.finished(), "when the line is gone you lose")
	t.check(h.strike() == "" and not h.brace(), "nothing works after the fight")
	# phases
	var p := LeviathanBattle.make(1, 40.0, 100.0, 0.15)
	p.boss_hp = p.boss_max * 0.5
	t.check(p.phase() == 2, "below 66% it is phase 2")
	p.boss_hp = p.boss_max * 0.2
	t.check(p.phase() == 3, "below 33% it is phase 3")
	# enrage and time out
	var q := LeviathanBattle.make(1, 40.0, 100000.0, 0.15)
	for i in 60 * 111:
		q.tick(1.0 / 60.0)
	t.check(q.enrage_mult() > 1.0 and q.result == "", "after 110 s it enrages")
	for i in 60 * 55:
		q.tick(1.0 / 60.0)
	t.check(q.result == "lost" and "time" in q.message, "and after 50 more seconds you lose to the clock")
	# pearl burst
	Game.reset_new_game()
	var r := LeviathanBattle.make(2, 40.0, 100.0, 0.15)
	t.check(not r.burst() and r.boss_hp == r.boss_max, "no pearls: no burst")
	Atlantis.add_pearls(70)
	t.check(r.burst() and Atlantis.pearls() == 50 and is_equal_approx(r.boss_hp, 6500.0 * 0.9), "a burst costs 20 pearls and takes 10% of its health")
	r.burst()
	t.check(Atlantis.pearls() == 30 and r.bursts == 2, "a second burst")
	Atlantis.add_pearls(100)
	r.burst()
	t.check(not r.burst() and r.bursts == 3, "at most three bursts per fight")


## Simulated player. skill: "bot" (perfect timing and braces), "human" (about 30% perfect,
## 50% good, 20% miss; brace fails now and then), "weak" (like human but 40% miss).
func _sim(b: LeviathanBattle, skill: String) -> Dictionary:
	var n := 0
	var attempt := 0
	var brace_n := 0
	var patterns := {
		"human": ["perfect", "good", "good", "miss", "good", "perfect", "good", "good", "good", "miss"],
		"weak": ["good", "miss", "good", "miss", "good", "good", "miss", "perfect", "miss", "good"],
	}
	var dt := 1.0 / 60.0
	var gap := 0.0
	while not b.finished() and n < 60 * 400:
		n += 1
		b.tick(dt)
		if b.telegraphing() and b.tele_left <= 0.55 and b.brace_cd <= 0.0:
			brace_n += 1
			if skill == "bot" or brace_n % 7 != 0:
				b.brace()
		gap -= dt
		if skill == "bot":
			if b.strike_cd <= 0.0 and b.stun <= 0.0 and absf(b.marker - 0.5) <= b.perfect_half():
				b.strike()
		elif gap <= 0.0 and b.strike_cd <= 0.0 and b.stun <= 0.0:
			var pat: Array = patterns[skill]
			var kind: String = pat[attempt % pat.size()]
			attempt += 1
			b.marker = 0.5 if kind == "perfect" else (0.5 + b.zone_half * 0.8 if kind == "good" else 0.95)
			b.strike()
			gap = 0.9
	return {"result": b.result, "time": b.time, "hp": b.boss_hp}


func _balance(t) -> void:
	# [name, power, line, zone]: builds from a fresh level-5 player to an end-game one
	var fresh: Array = [25.0, 118.0, 0.15]
	var mid: Array = [48.0, 150.0, 0.17]        # level 35, luck ~3
	var end: Array = [61.0 * 1.75, 160.0 * 1.75, 0.2]   # luck ~8, level 40, full Harpoon/Plating
	var res := {}
	for tier in [1, 2, 3]:
		for build in [["fresh", fresh], ["mid", mid], ["end", end]]:
			for skill in ["weak", "human", "bot"]:
				var a: Array = build[1]
				res["%d/%s/%s" % [tier, build[0], skill]] = _sim(LeviathanBattle.make(tier, a[0], a[1], a[2]), skill)["result"]
	t.check(res["1/fresh/weak"] == "won" and res["1/fresh/human"] == "won", "Awakened: even a weak build wins with some skill")
	t.check(res["2/fresh/human"] == "lost" and res["2/fresh/weak"] == "lost", "Ancient: a fresh build runs out of time even when it plays decently")
	t.check(res["2/mid/human"] == "won" and res["2/end/weak"] == "won", "Ancient: a mid-game build wins, an end-game build wins easily")
	t.check(res["3/mid/human"] == "lost" and res["3/end/weak"] == "lost", "Primordial: not for a mid build, nor for an end build that plays badly")
	t.check(res["3/end/human"] == "won" and res["3/end/bot"] == "won", "Primordial: an end-game build that plays well wins")
	t.check(res["3/fresh/bot"] == "lost", "even perfect play cannot save a fresh build from the Primordial Leviathan")
	# the real numbers from your gear
	Game.reset_new_game()
	Game.level = 35
	var p0: float = LeviathanBattle.current_power()
	Atlantis.add_shards(100)
	Atlantis.buy_relic("harpoon")
	Atlantis.buy_relic("harpoon")
	t.check(is_equal_approx(LeviathanBattle.current_power(), p0 * 1.3 / 1.0), "two ranks of Harpoon Mastery: +30% damage")
	var l0: float = LeviathanBattle.current_line()
	Atlantis.buy_relic("plating")
	t.check(is_equal_approx(LeviathanBattle.current_line(), l0 * 1.15), "Barnacle Plating: +15% line")
	var lv0: float = Game.fishing_stat("luck")
	var sell0 := FishLogic.fish_value(FishLogic.make_fish("sand_dab", 0.5))
	Atlantis.buy_relic("fortune")
	Atlantis.buy_relic("hoard")
	t.check(is_equal_approx(Game.fishing_stat("luck"), lv0 + 0.25), "Abyssal Fortune: +0.25 luck")
	t.check(absi(FishLogic.fish_value(FishLogic.make_fish("sand_dab", 0.5)) - int(round(sell0 * 1.05))) <= 1, "Leviathan Hoard: +5% sale value")
	var z0: float = LeviathanBattle.current_zone()
	t.check(z0 > 0.11 and z0 < 0.23, "the zone width follows your control (%.2f)" % z0)
	var sh := Atlantis.shards()
	t.check(not Atlantis.buy_relic("nonsense") and Atlantis.shards() == sh, "unknown relics cannot be bought")
	for i in 6:
		Atlantis.buy_relic("fortune")
	t.check(Atlantis.relic_rank("fortune") == 4, "Abyssal Fortune stops at rank 4")


func _rewards(t) -> void:
	Game.reset_new_game()
	t.check(Atlantis.boss_best() == 0 and Atlantis.boss_unlocked() == 1 and not Atlantis.has_crown(), "a new game: only the first tier is open")
	var crown: DataTypes.Charm = Data.charms["leviathan_crown"]
	var cosmos: DataTypes.Charm = Data.charms["cosmos"]
	t.check(crown.secret and crown.price == 0 and crown.luck > cosmos.luck and crown.calm > cosmos.calm, "the Crown is a secret charm better than the Heart of the Cosmos")
	for c: DataTypes.Charm in Data.charms.values():
		if c.id != "leviathan_crown":
			t.check(crown.luck > c.luck and crown.calm >= c.calm, "the Crown beats %s" % c.name)
	t.check(CharmDB.MAX_CALM >= crown.calm, "its calm fits under the calm cap")
	t.check(not Game.buy_charm("leviathan_crown"), "it cannot be bought")
	Game.money = 0
	var r1 := Atlantis.claim_victory(1)
	t.check(Atlantis.shards() == 3 and Atlantis.pearls() == 150 and Game.money == 500000 and r1["first"] and not r1["crown"], "tier 1 pays 3 shards, 150 pearls, $500,000, no crown")
	t.check(Atlantis.boss_best() == 1 and Atlantis.boss_unlocked() == 2 and Atlantis.boss_wins(1) == 1, "and opens tier 2")
	t.check(not Game.charms_owned.has("leviathan_crown"), "the Crown is not given yet")
	var r2 := Atlantis.claim_victory(2)
	t.check(r2["crown"] and Game.charms_owned.has("leviathan_crown") and Game.charms_equipped.has("leviathan_crown") and Atlantis.has_crown(), "beating the Ancient Leviathan gives the Crown, worn at once")
	t.check(Atlantis.shards() == 9 and Atlantis.boss_unlocked() == 3, "6 more shards; tier 3 opens")
	var luck_with: float = Game.fishing_stat("luck")
	Game.charms_equipped.erase("leviathan_crown")
	t.check(is_equal_approx(luck_with - Game.fishing_stat("luck"), 2.6), "the Crown adds +2.6 luck")
	var again := Atlantis.claim_victory(2)
	t.check(not again["first"] and not again["crown"] and Game.charms_owned.count("leviathan_crown") == 1, "winning again gives shards and pearls but no second crown")
	var slots: int = Game.charm_slots()
	var r3 := Atlantis.claim_victory(3)
	t.check(r3["slot"] and Game.charm_slots() == slots + 1 and Atlantis.bonus_slots() == 1, "beating the Primordial Leviathan adds a permanent charm slot")
	t.check(not Atlantis.claim_victory(3)["slot"] and Game.charm_slots() == slots + 1, "only once")
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(Atlantis.boss_best() == 0 and Game.charm_slots() == CharmDB.SLOTS, "a new game has none of it")
	Game.from_dict(d)
	t.check(Atlantis.boss_best() == 3 and Atlantis.has_crown() and Atlantis.bonus_slots() == 1 and Atlantis.shards() > 9, "victories survive a save")
