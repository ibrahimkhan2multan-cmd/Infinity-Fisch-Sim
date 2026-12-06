class_name PanelInventory
extends PanelBase
## Backpack: fish (favourite / release), gear (equip rods & bait, buffs),
## cooked dishes (eat) and factory products.


func _init() -> void:
	super()
	title = "Backpack"
	tab_names = ["Fish", "Gear", "Dishes", "Products", "Luck"]
	live = true


func _populate(t: int) -> void:
	match t:
		0: _fish()
		1: _gear()
		2: _dishes()
		3: _products()
		4: _luck()


func _fish() -> void:
	add_header("Fish  %d / %d" % [Game.fish.size(), Game.capacity()])
	if Game.fish.is_empty():
		add_note("Nothing here yet - go catch something! Cast with the big button near the water.")
		return
	var list: Array = Game.fish.duplicate()
	list.sort_custom(func(a, b): return FishLogic.fish_value(a) > FishLogic.fish_value(b))
	for f in page_of(list):
		var sp: DataTypes.FishSpecies = Data.fish[f["sp"]]
		var uid := int(f["uid"])
		var fav: bool = f.get("fav", false)
		add_row(FishLogic.display_name(f), "%s · %s" % [UI.fish_line(f), Util.money(FishLogic.fish_value(f))],
			[
				["Fav" if not fav else "Unfav", func():
					f["fav"] = not fav
					Game.inventory_changed.emit(), true],
				["Release", func():
					Game.remove_fish(uid), not fav, UI.C_BAD],
			], Util.rarity_color(sp.rarity))
	add_more_row(list.size())


## Luck tab: total luck, where it comes from and the exact odds of every rarity for a cast.
func _luck() -> void:
	_stat_summary()
	var luck: float = Game.fishing_stat("luck")
	var wt: String = str(Game.flags.get("last_water", "ocean"))
	if Data.fish_for_water(wt).is_empty():
		wt = "ocean"
	var place: String = Data.locations[WorldDB.location_for_water(wt)].name
	if luck >= FishLogic.HIGH_LUCK:
		add_note("Over %d%% luck: Common and Uncommon hardly ever bite, Legendary and Mythic are your everyday catch." % int(FishLogic.HIGH_LUCK * 100.0))
	else:
		add_note("At %d%% luck and above Common and Uncommon almost never bite and Legendary / Mythic become common. You need %d%% more." % [
			int(FishLogic.HIGH_LUCK * 100.0), int(round((FishLogic.HIGH_LUCK - luck) * 100.0))])
	add_header("Your odds per cast  (%s water, mid depth)" % place)
	var odds := FishLogic.tier_odds(wt, luck, Clock.hour, Clock.weather, 0.6, 99, Game.pity())
	for r in range(odds.size() - 1, -1, -1):
		add_row(Util.rarity_name(r), "%s" % _pct(float(odds[r])), [], Util.rarity_color(r))
	var pity: Vector2 = Game.pity()
	var mythic_caught := 0
	for id in Game.collection:
		var csp: DataTypes.FishSpecies = Data.fish.get(id)
		if csp != null and csp.rarity >= 5:
			mythic_caught += 1
	add_note("Manual casts since your last Legendary+: %d  ·  since your last Mythic+: %d  ·  Mythic+ species caught: %d. (Auto fishing does not count here and never brings up a Mythic: it stops at Legendary.)" % [
		int(pity.x), int(pity.y), mythic_caught], UI.C_TEXT)
	var top_here := 0
	for sp: DataTypes.FishSpecies in Data.fish_for_water(wt):
		top_here = maxi(top_here, sp.rarity)
	if top_here < 5:
		add_note("No Mythic fish live in %s water - Mythics bite in the lake, ocean, swamp, arctic, reef, ember, deep and in every island water from Blossom Isle onwards." % place)
	add_note("Odds are for the water type you fished last, at the current time and weather, with your bad-luck protection included. Deep water shifts them a little. Auto fishing uses 80% of your luck and tops out at Legendary.")


static func _pct(p: float) -> String:
	if p >= 0.1:
		return "%.0f%%" % (p * 100.0)
	if p >= 0.001:
		return "%.1f%%" % (p * 100.0)
	return "%.2f%%" % (p * 100.0) if p > 0.0 else "0%"


## Total luck (and the other fishing stats) with where each part comes from.
func _stat_summary() -> void:
	add_header("Your fishing stats (right now)")
	var r: DataTypes.Rod = Game.rod_data()
	var parts: Array[String] = ["rod %+d%%" % int(round(r.luck * 100.0))]
	var has_bait: bool = Game.bait != "" and int(Game.baits.get(Game.bait, 0)) > 0
	if has_bait:
		var b: DataTypes.Bait = Game.bait_data()
		parts.append("bait %+d%%" % int(round(b.luck * 100.0)))
		if FishLogic.is_night(Clock.hour) and b.night_bonus > 0.0:
			parts.append("night bait %+d%%" % int(round(b.night_bonus * 100.0)))
	var charm_luck: float = Game.charm_total("luck")
	if charm_luck != 0.0:
		parts.append("charms %+d%%" % int(round(charm_luck * 100.0)))
	var perk_luck: float = Game.perk_bonus("fortune")
	if perk_luck != 0.0:
		parts.append("perks %+d%%" % int(round(perk_luck * 100.0)))
	var buff_luck: float = Game.buff_amount("luck")
	if buff_luck != 0.0:
		parts.append("meal/buff %+d%%" % int(round(buff_luck * 100.0)))
	add_row("Total luck: %+d%%" % int(round(Game.fishing_stat("luck") * 100.0)), "  ·  ".join(parts))
	add_note("Lure x%.2f · Control %d%% · Range %dm · Size %+d%% · Calm %d%%" % [
		Game.fishing_stat("lure"), int(Game.fishing_stat("control") * 100.0), int(Game.fishing_stat("range")),
		int(Game.fishing_stat("size") * 100.0), int(round(Game.fishing_stat("calm") * 100.0))])


func _gear() -> void:
	_stat_summary()
	add_header("Rods")
	for id in Game.owned_rods:
		var r: DataTypes.Rod = Data.rods[id]
		var equipped: bool = id == Game.rod
		add_row(r.name + ("  (equipped)" if equipped else ""),
			"Luck %+d%% · Lure x%.2f · Control %d%% · Range %dm" % [int(r.luck * 100.0), r.lure, int(r.control * 100.0), int(r.cast_range)],
			[["Equip", func(): Game.equip_rod(id), not equipped]])
	add_header("Charms  %d / %d equipped" % [Game.charms_equipped.size(), Game.charm_slots()])
	if Game.charms_owned.is_empty():
		add_note("No charms yet. The Tackle Shop sells luck and calm charms.")
	else:
		add_note("Total from charms: Luck %+d%% · Fish %d%% slower in the reel bar." % [
			int(round(Game.charm_total("luck") * 100.0)), int(round(Game.fishing_stat("calm") * 100.0))])
	for id in Game.charms_owned:
		var c: DataTypes.Charm = Data.charms[id]
		var on: bool = Game.charms_equipped.has(id)
		add_row(c.name + ("  (equipped)" if on else ""), PanelShop.charm_stats(c),
			[["Take off" if on else "Equip", func():
				if on:
					Game.unequip_charm(id)
				else:
					report(Game.equip_charm(id)), true]], Util.rarity_color(c.rarity), CharmIcon.make(c, 48.0))
	add_header("Bait")
	var any_bait := false
	for id in Game.baits:
		var n := int(Game.baits[id])
		if n <= 0:
			continue
		any_bait = true
		var b: DataTypes.Bait = Data.baits[id]
		var equipped: bool = id == Game.bait
		add_row("%s x%d%s" % [b.name, n, "  (equipped)" if equipped else ""], b.desc,
			[["Equip", func(): Game.equip_bait(id), not equipped]])
	if not any_bait:
		add_note("No bait. Buy some at the Tackle Shop (casting without bait still works, but it is slower).")
	add_header("Active food buffs")
	var any_buff := false
	for stat in Game.buffs:
		var left := Game.buff_time_left(stat)
		if left > 0.0:
			any_buff = true
			add_row("+%d%% %s" % [int(round(Game.buff_amount(stat) * 100.0)), stat], "%s left" % Util.duration(left))
	if not any_buff:
		add_note("Eat a cooked dish to gain a temporary fishing boost.")
	add_header("Supplies")
	add_row("Feed pellets: %d" % Game.feed_pellets, "Used to feed the tanks in the Hatchery.")
	for id in Game.ingredients:
		var n := int(Game.ingredients[id])
		if n > 0:
			add_row("%s x%d" % [Data.ingredients[id].name, n], Data.ingredients[id].desc)


func _dishes() -> void:
	add_header("Cooked dishes  (%d)" % Game.dishes_total())
	if Game.dishes.is_empty():
		add_note("Cook fish at the Kitchen pavilion in the village. Dishes can be eaten for buffs or sold.")
		return
	for id in Game.dishes:
		var r: DataTypes.Recipe = Data.recipes[id]
		var list: Array = Game.dishes[id]
		var best := 0
		for v in list:
			best = maxi(best, int(v))
		add_row("%s x%d" % [r.name, list.size()], "%s  ·  best %s" % [Kitchen.buff_text(r), Util.money(best)],
			[["Eat", func(): report(Kitchen.eat(id))]])


func _products() -> void:
	add_header("Factory products  (%d / %d)" % [Game.products_total(), Game.warehouse_capacity()])
	if Game.products.is_empty():
		add_note("Process fish at the Cannery to make products. They are sold wholesale, used as feed, or delivered for contracts.")
		return
	for id in Game.products:
		var p: DataTypes.Product = Data.products[id]
		var n := Game.product_count(id)
		if n > 0:
			add_row("%s x%d" % [p.name, n], p.desc)
