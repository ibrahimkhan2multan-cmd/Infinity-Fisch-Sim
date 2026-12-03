class_name PanelPerks
extends PanelBase
## Perks: spend the perk points you earn with every level (10 per level) on permanent
## bonuses for fishing, moving around and business. Points can be reset for free.

var _confirm_reset := false


func _init() -> void:
	super()
	title = "Perks"
	var names: Array[String] = []
	for c in PerkDB.CATEGORIES:
		names.append(c)
	tab_names = names
	live = false


func _on_open() -> void:
	_confirm_reset = false


func _populate(t: int) -> void:
	content.add_child(UI.label("Perk points: %d free" % Game.perk_points_free(), UI.FONT, UI.C_GOLD))
	add_note("You earn %d points with every level you gain (%d earned so far at level %d, %d spent). Later ranks of a perk cost more points." % [
		PerkDB.POINTS_PER_LEVEL, Game.perk_points_total(), Game.level, Game.perk_points_spent()], UI.C_TEXT)
	for p: PerkDB.Perk in PerkDB.all().values():
		if p.category != t:
			continue
		var rank := Game.perk_rank(p.id)
		var title_text := "%s  rank %d / %d" % [p.name, rank, p.max_rank]
		var sub := p.desc + " per rank. Now: " + _now_text(p, rank)
		if rank >= p.max_rank:
			add_row(title_text, sub, [["Maxed", Callable(), false]], UI.C_GOOD)
		else:
			var cost := p.rank_cost(rank)
			var pid := p.id
			add_row(title_text, sub,
				[["+1 (%d pt)" % cost, func():
					Game.buy_perk(pid)
					refresh(), Game.perk_points_free() >= cost, UI.C_GOOD]],
				UI.C_TEXT if rank == 0 else UI.C_ACCENT)
	if Game.perk_points_spent() > 0:
		add_row("Reset all perks", "Gives back every point you spent so you can choose again (free).",
			[["Really reset?" if _confirm_reset else "Reset", func():
				if _confirm_reset:
					Game.reset_perks()
					_confirm_reset = false
				else:
					_confirm_reset = true
				refresh(), true, UI.C_BAD]])


func _now_text(p: PerkDB.Perk, rank: int) -> String:
	if rank == 0:
		return "nothing yet"
	var v := p.per_rank * float(rank)
	match p.id:
		"far_caster": return "+%.1f m" % v
		"deep_pockets", "storekeeper": return "+%d slots" % int(v)
		_: return "+%d%%" % int(round(v * 100.0))
