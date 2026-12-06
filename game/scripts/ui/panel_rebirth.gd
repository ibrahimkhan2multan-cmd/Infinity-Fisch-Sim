class_name PanelRebirth
extends PanelBase
## Rebirth: pay a toll and reset your money upgrades for permanent luck and fish money.

var _confirm := false


func _init() -> void:
	super()
	title = "Rebirth"
	live = false


func _on_open() -> void:
	_confirm = false


func _populate(_t: int) -> void:
	var n := Rebirth.count()
	content.add_child(UI.label("Rebirths: %d / %d" % [n, Rebirth.MAX_REBIRTHS], UI.FONT, UI.C_GOLD))
	add_note("Now: permanent luck +%d%%, every fish worth x%s." % [int(round(Rebirth.luck() * 100.0)), Rebirth._fmt(Rebirth.money_mult())], UI.C_TEXT)
	if n >= Rebirth.MAX_REBIRTHS:
		add_note("You are fully reborn. Nothing more to gain.", UI.C_GOOD)
		return
	add_header("Next rebirth (%d)" % (n + 1))
	add_note("Permanent luck becomes +%d%%, fish worth x%s." % [
		int(round(Rebirth.luck_for(n + 1) * 100.0)), Rebirth._fmt(Rebirth.money_mult_for(n + 1))], UI.C_GOOD)
	add_note("You LOSE the toll (only that much money) and all your Fishing Guild upgrades (bag size, boots, belt ...). You KEEP the rest of your money, your level, perks, rods, charms, baits, permits, fish and mysteries.", UI.C_BAD)
	add_note("Requirements: level %d, and a toll of %s (you have %s)." % [Rebirth.MIN_LEVEL, Util.money(Rebirth.toll()), Util.money(Game.money)], UI.C_TEXT)
	var why := Rebirth.blocked_reason()
	add_row("Be reborn", why if why != "" else "Tap twice to confirm.",
		[["Really be reborn?" if _confirm else "Rebirth", func():
			if _confirm:
				_confirm = false
				Rebirth.perform()
			else:
				_confirm = true
			refresh(), why == "", UI.C_BAD]])
	add_header("What the later rebirths give")
	for k in [1, 5, 10, 20, 21, 30]:
		add_row("Rebirth %d" % k, "luck +%d%%  ·  fish x%s" % [int(round(Rebirth.luck_for(k) * 100.0)), Rebirth._fmt(Rebirth.money_mult_for(k))], [], UI.C_DIM)
