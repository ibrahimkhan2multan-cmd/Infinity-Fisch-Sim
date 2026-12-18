extends RefCounted
## Atlantis part 2: pearls and shards, bounties, the Pearl Market, relics, atmosphere settings.

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Game.reset_new_game()
	GameEvents.enabled = false
	_pearls(t)
	_bounties(t)
	_market(t)
	_relics(t)
	_save(t)
	await _fx(t)
	t.check(_done == 1, "the async atmosphere section ran to the end (%d)" % _done)
	Game.reset_new_game()


func _pearls(t) -> void:
	t.check(Atlantis.pearls() == 0 and Atlantis.shards() == 0, "a new game has no pearls or shards")
	var total := 0
	for sp in ["lamp_guppy", "marble_wrasse", "opal_manta", "lantern_titan", "sovereign_of_atlantis"]:
		var f := FishLogic.make_fish(sp, 0.5)
		var n := Atlantis.pearls_for(f)
		var r: int = (Data.fish[sp] as DataTypes.FishSpecies).rarity
		t.check(n == Atlantis.PEARLS_BY_RARITY[r], "%s (rarity %d) is worth %d pearls" % [sp, r, n])
		total += Atlantis.on_catch(f)
	t.check(Atlantis.pearls() == total and total == 1 + 2 + 8 + 21 + 21, "pearls were paid for the catches (%d)" % total)
	var mut := FishLogic.make_fish("lamp_guppy", 0.5)
	mut["mut"] = "golden"
	t.check(Atlantis.pearls_for(mut) == 2, "a mutated fish pays double")
	t.check(Atlantis.on_catch(FishLogic.make_fish("sand_dab", 0.5)) == 0 and Atlantis.pearls() == total, "fish from other waters pay no pearls")
	t.check(Atlantis.water_of("lamp_guppy") == "atlantis_shallows" and Atlantis.water_of("sand_dab") == "", "water_of")
	t.check(Atlantis.spend_pearls(5) and Atlantis.pearls() == total - 5 and not Atlantis.spend_pearls(99999), "pearls can be spent, never below zero")
	t.check(Atlantis.spend_shards(0) and not Atlantis.spend_shards(1), "no shards to spend")


func _bounties(t) -> void:
	Game.reset_new_game()
	var arr := Atlantis.bounties()
	t.check(arr.size() == 3 and arr[0]["need"] == 3 and arr[1]["need"] == 6 and arr[2]["need"] == 10, "three bounties: 3, 6 and 10 fish")
	var w: String = arr[0]["water"]
	t.check(WorldDB.ATLANTIS_WATERS.has(w) and Atlantis.bounty_text(arr[0]).contains("Catch 3 fish"), "bounty 1 asks for a real Atlantis water: %s" % Atlantis.bounty_text(arr[0]))
	var species := ""
	for f: DataTypes.FishSpecies in Data.fish.values():
		if f.waters.has(w):
			species = f.id
			break
	var before := Atlantis.pearls()
	for i in 2:
		Atlantis.on_catch(FishLogic.make_fish(species, 0.5))
	t.check(int(arr[0]["have"]) == 2 and not arr[0]["done"], "progress counts fish of that water (2/3)")
	t.check(not Atlantis.claim_bounty(0), "an unfinished bounty cannot be claimed")
	Atlantis.on_catch(FishLogic.make_fish(species, 0.5))
	t.check(arr[0]["done"] and int(arr[0]["have"]) == 3, "the third fish completes it")
	Atlantis.on_catch(FishLogic.make_fish(species, 0.5))
	t.check(int(arr[0]["have"]) == 3, "extra fish do not overfill it")
	var p0 := Atlantis.pearls()
	t.check(Atlantis.claim_bounty(0) and Atlantis.pearls() == p0 + 20, "claiming pays 20 pearls")
	var fresh: Dictionary = Atlantis.bounties()[0]
	t.check(not fresh["done"] and int(fresh["have"]) == 0 and not Atlantis.claim_bounty(0), "a fresh contract takes its place")
	t.check(before >= 0 and Atlantis.pearls() > before, "(pearls from the fish and the bounty)")


func _market(t) -> void:
	Game.reset_new_game()
	Atlantis.add_pearls(1000)
	t.check(GameEvents.IDS.size() == 10 and Atlantis.SUMMON_COST.size() == 10, "every event has a price")
	for id in GameEvents.IDS:
		t.check(Atlantis.summon_cost(id) >= 50 and Atlantis.summon_cost(id) <= 120, "%s costs %d pearls" % [id, Atlantis.summon_cost(id)])
	var p0 := Atlantis.pearls()
	t.check(Atlantis.summon("gold_frenzy") and GameEvents.active() == "gold_frenzy" and Atlantis.pearls() == p0 - 120, "summoning Gold Frenzy costs 120 pearls and starts it")
	t.check(not Atlantis.summon("lucky_tide") and Atlantis.pearls() == p0 - 120, "no second summon while an event runs (nothing is charged)")
	GameEvents.stop(false)
	Atlantis._s()["pearls"] = 10
	t.check(not Atlantis.summon("lucky_tide") and GameEvents.active() == "", "too few pearls: nothing happens")
	Atlantis._s()["pearls"] = 500
	var luck0: float = Game.fishing_stat("luck")
	var lure0: float = Game.fishing_stat("lure")
	var ctrl0: float = Game.fishing_stat("control")
	t.check(Atlantis.drink("tonic") and is_equal_approx(Game.fishing_stat("luck"), luck0 + 1.0), "Pearl Tonic: +1.0 luck")
	t.check(Atlantis.drink("brew") and is_equal_approx(Game.fishing_stat("lure"), lure0 + 1.0), "Reef Brew: +1.0 lure")
	t.check(Atlantis.drink("draught") and Game.fishing_stat("control") > ctrl0 or ctrl0 >= 0.8, "Abyssal Draught: more control")
	t.check(Atlantis.pearls() == 500 - 50 - 40 - 60, "the elixirs cost 50 + 40 + 60 pearls")
	t.check(not Atlantis.drink("nonsense"), "unknown elixir")


func _relics(t) -> void:
	Game.reset_new_game()
	t.check(not Atlantis.buy_relic("fortune") and Atlantis.relic_rank("fortune") == 0, "no shards, no relic")
	Atlantis.add_shards(100)
	t.check(Atlantis.relic_cost("fortune") == 3 and Atlantis.buy_relic("fortune") and Atlantis.relic_cost("fortune") == 6 and Atlantis.shards() == 97, "ranks get dearer: 3, then 6")
	t.check(Atlantis.RELIC_IDS.size() == 4, "four relics")
	Atlantis.add_shards(400)
	for id in Atlantis.RELIC_IDS:
		for i in 12:
			Atlantis.buy_relic(id)
		t.check(Atlantis.relic_rank(id) == Atlantis.relic_max(id) and not Atlantis.buy_relic(id), "%s can be maxed" % id)


func _save(t) -> void:
	Game.reset_new_game()
	Atlantis.add_pearls(77)
	Atlantis.add_shards(5)
	Atlantis.buy_relic("harpoon")
	Atlantis.on_catch(FishLogic.make_fish("lamp_guppy", 0.5))
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(Atlantis.pearls() == 0 and Atlantis.relic_rank("harpoon") == 0, "a new game forgets the currencies")
	Game.from_dict(d)
	t.check(Atlantis.pearls() == 78 and Atlantis.shards() == 3 and Atlantis.relic_rank("harpoon") == 1, "pearls, shards and relics survive a save")
	# a save made before pearls existed still loads
	Game.flags["atlantis"] = {"entered": true, "inside": false, "tech": {"sonar": 2}}
	t.check(Atlantis.pearls() == 0 and Atlantis.boss_best() == 0 and Atlantis.bounties().size() == 3 and Atlantis.rank("sonar") == 2, "an old save without the new fields works")


func _fx(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	var st: Node = loop.root.get_node("Settings")
	for pre in ["low", "medium", "high"]:
		t.check(Settings.PRESETS[pre].has("ambient_fx"), "preset %s sets atmosphere effects" % pre)
	t.check(Settings.PRESETS["low"]["ambient_fx"] == 0 and Settings.PRESETS["medium"]["ambient_fx"] == 1 and Settings.PRESETS["high"]["ambient_fx"] == 2, "low/medium/high = off/some/full")
	var holder := Node3D.new()
	loop.root.add_child(holder)
	var fx := AtlantisFx.new()
	holder.add_child(fx)
	var keep: int = st.ambient_fx
	st.ambient_fx = 0
	fx.apply()
	t.check(fx.visible_jellies() == 0 and not fx.motes.emitting and not fx.shafts[0].visible, "Off: no jellyfish, no motes, no light shafts")
	st.ambient_fx = 1
	fx.inside = true
	fx.apply()
	t.check(fx.visible_jellies() == 6 and fx.motes.amount == 30 and fx.motes.emitting and not fx.shafts[0].visible, "Some: 6 jellyfish, 30 motes, no shafts")
	st.ambient_fx = 2
	fx.apply()
	t.check(fx.visible_jellies() == 14 and fx.motes.amount == 90 and fx.shafts[0].visible and fx.shafts.size() == 6, "Full: 14 jellyfish, 90 motes, 6 light shafts")
	fx.inside = false
	fx.apply()
	t.check(not fx.motes.emitting, "outside Atlantis nothing emits")
	st.ambient_fx = keep
	holder.queue_free()
	_done += 1
