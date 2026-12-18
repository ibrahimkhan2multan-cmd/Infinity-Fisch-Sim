class_name PanelAtlantis
extends PanelBase
## The Archivist's console on Lantern Plaza. Four tabs:
##  Technology  - six permanent upgrades paid with money (a rebirth keeps them)
##  Pearl Market - spend Atlantean Pearls: summon a world event, drink an elixir
##  Bounties    - three contracts that pay pearls
##  Relics      - permanent upgrades paid with Relic Shards (from the Leviathan)


func _init() -> void:
	super()
	title = "Atlantean Technology"
	tab_names = ["Technology", "Pearl Market", "Bounties", "Relics"]
	live = true


func _populate(t: int) -> void:
	content.add_child(UI.label("Money %s    Pearls %d    Shards %d" % [Util.money(Game.money), Atlantis.pearls(), Atlantis.shards()], UI.FONT, UI.C_GOLD))
	match t:
		0: _tech()
		1: _market()
		2: _bounties()
		3: _relics()


func _tech() -> void:
	add_note("The Archivist: \"Our engines still hum under the silt. Tune them for your rod and they are yours for good.\" These upgrades are permanent and survive a rebirth.", UI.C_TEXT)
	for id in Atlantis.IDS:
		var d: Array = Atlantis.TECH[id]
		var rk := Atlantis.rank(id)
		var title_text := "%s  rank %d / %d" % [d[0], rk, Atlantis.MAX_RANK]
		var sub: String = String(d[1])
		if rk >= Atlantis.MAX_RANK:
			add_row(title_text, sub, [["Maxed", Callable(), false]], UI.C_GOOD)
		else:
			var cost := Atlantis.cost_at(id)
			var tid: String = id
			add_row(title_text, sub,
				[[Util.money(cost), func():
					Atlantis.buy(tid)
					refresh(), Game.money >= cost, UI.C_GOLD]],
				UI.C_TEXT if rk == 0 else UI.C_ACCENT)


func _market() -> void:
	add_note("Pearls drop from every fish you catch in Atlantis (more for rarer fish, double for mutations) and from bounties. Spend them here.", UI.C_TEXT)
	add_header("Summon a tide (starts a world event now)")
	if GameEvents.active() != "":
		add_note("%s is running (%d:%02d left). Wait until it ends to summon another." % [
			GameEvents.name_of(GameEvents.active()), int(GameEvents.time_left()) / 60, int(GameEvents.time_left()) % 60], UI.C_ACCENT)
	for id in GameEvents.IDS:
		var cost := Atlantis.summon_cost(id)
		var eid: String = id
		add_row(GameEvents.name_of(id), GameEvents.effect_of(id),
			[["%d pearls" % cost, func():
				Atlantis.summon(eid)
				refresh(), Atlantis.pearls() >= cost and GameEvents.active() == "", UI.C_ACCENT]],
			GameEvents.color_of(id))
	add_header("Elixirs (15 minutes)")
	for id in Atlantis.ELIXIRS:
		var d: Array = Atlantis.ELIXIRS[id]
		var cost := int(d[2])
		var eid: String = id
		add_row(String(d[0]), String(d[1]),
			[["%d pearls" % cost, func():
				Atlantis.drink(eid)
				refresh(), Atlantis.pearls() >= cost, UI.C_GOOD]])


func _bounties() -> void:
	add_note("The Archivist posts three contracts. Catch the fish, then claim the pearls here. A new contract replaces each one you claim.", UI.C_TEXT)
	var arr := Atlantis.bounties()
	for i in arr.size():
		var b: Dictionary = arr[i]
		var slot := i
		var prog := "%d / %d" % [int(b["have"]), int(b["need"])]
		if bool(b["done"]):
			add_row(Atlantis.bounty_text(b), "Done! Reward: %d pearls." % int(b["pearls"]),
				[["Claim", func():
					Atlantis.claim_bounty(slot)
					refresh(), true, UI.C_GOOD]], UI.C_GOOD)
		else:
			add_row(Atlantis.bounty_text(b), "Progress %s. Reward: %d pearls." % [prog, int(b["pearls"])], [], UI.C_TEXT)


func _relics() -> void:
	add_note("Relic Shards only come from beating the Abyssal Leviathan at the Throne (3 / 6 / 10 shards for the three tiers, every time). Relics are permanent.", UI.C_TEXT)
	for id in Atlantis.RELIC_IDS:
		var d: Array = Atlantis.RELICS[id]
		var rk := Atlantis.relic_rank(id)
		var title_text := "%s  rank %d / %d" % [d[0], rk, Atlantis.relic_max(id)]
		if rk >= Atlantis.relic_max(id):
			add_row(title_text, String(d[1]), [["Maxed", Callable(), false]], UI.C_GOOD)
		else:
			var cost := Atlantis.relic_cost(id)
			var rid: String = id
			add_row(title_text, String(d[1]),
				[["%d shards" % cost, func():
					Atlantis.buy_relic(rid)
					refresh(), Atlantis.shards() >= cost, UI.C_GOLD]],
				UI.C_TEXT if rk == 0 else UI.C_ACCENT)
