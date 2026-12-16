class_name PanelAtlantis
extends PanelBase
## The Archivist's console on Lantern Plaza: Atlantean Technology, six permanent upgrades
## with five ranks each, paid with money. A rebirth keeps them.


func _init() -> void:
	super()
	title = "Atlantean Technology"
	live = false


func _populate(_t: int) -> void:
	content.add_child(UI.label("Money: " + Util.money(Game.money), UI.FONT, UI.C_GOLD))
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
