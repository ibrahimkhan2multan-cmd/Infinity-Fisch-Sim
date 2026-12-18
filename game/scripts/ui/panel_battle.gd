class_name PanelBattle
extends PanelBase
## The Abyssal Leviathan battle screen. All rules live in LeviathanBattle; this panel draws the
## monster, the timing bar and the three big buttons (STRIKE, BRACE, PEARL BURST).

var battle: LeviathanBattle
var reward: Dictionary = {}
var _view: BossView
var _msg: Label
var _boss_bar: ProgressBar
var _line_bar: ProgressBar
var _time_label: Label
var _won_paid := false
var _result_shown := false


func _init() -> void:
	super()
	title = "Abyssal Leviathan"
	live = false


func _on_open() -> void:
	battle = null
	reward = {}
	_won_paid = false
	_result_shown = false
	refresh()


func close_panel() -> void:
	battle = null
	super()


func begin(tier: int) -> void:
	battle = LeviathanBattle.start(tier)
	reward = {}
	_won_paid = false
	_result_shown = false
	refresh()


func _process(delta: float) -> void:
	super(delta)
	if not visible or battle == null:
		return
	if not battle.finished():
		battle.tick(delta)
	# a strike or a pearl burst can end the fight between ticks, so check every frame
	if battle.finished():
		if not _result_shown:
			_result_shown = true
			_finish_fight()
		return
	_update_view()


func _finish_fight() -> void:
	if battle.result == "won" and not _won_paid:
		_won_paid = true
		reward = Atlantis.claim_victory(battle.tier)
		Sfx.play("level_up")
		if bool(reward.get("crown", false)):
			Game.notify.emit("You won the Crown of the Leviathan, the best charm in the game!", "rare")
		if bool(reward.get("slot", false)):
			Game.notify.emit("A new permanent charm slot!", "rare")
	elif battle.result == "lost":
		Sfx.play("error")
	refresh()


func _populate(_t: int) -> void:
	if battle == null:
		_select()
	elif battle.finished():
		_result()
	else:
		_fight()


func _select() -> void:
	add_note("The Abyssal Leviathan sleeps under the Throne. Time your STRIKES on the glowing bar, BRACE when it winds up, and use pearls for a burst. Your rod's luck, your level, Harpoon Mastery and Barnacle Plating decide how hard you hit and how much you can take; a weak build runs out of time.", UI.C_TEXT)
	add_note("Your strength: %d damage per hit, %d line, strike zone %d%%." % [int(round(LeviathanBattle.current_power())), int(round(LeviathanBattle.current_line())), int(round(LeviathanBattle.current_zone() * 200.0))], UI.C_ACCENT)
	for i in 3:
		var tier := i + 1
		var d: Dictionary = Atlantis.TIERS[i]
		var open := tier <= Atlantis.boss_unlocked()
		var reward_text := "%d shards, %d pearls, %s" % [d["shards"], d["pearls"], Util.money(int(d["money"]))]
		if tier == 2 and not Atlantis.has_crown():
			reward_text += ", and the CROWN OF THE LEVIATHAN (the best charm) the first time"
		if tier == 3 and Atlantis.bonus_slots() == 0:
			reward_text += ", and a permanent extra charm slot the first time"
		var sub := "%d health. Won %d time(s). Reward: %s." % [int(d["hp"]), Atlantis.boss_wins(tier), reward_text]
		if open:
			add_row(String(d["name"]), sub, [["Fight", func(): begin(tier), true, UI.C_BAD]], UI.C_GOLD)
		else:
			add_row(String(d["name"]), "Locked: beat the %s first. %s" % [Atlantis.TIERS[i - 1]["name"], sub], [["Locked", Callable(), false]], UI.C_DIM)


func _fight() -> void:
	_view = BossView.new()
	_view.battle = battle
	_view.custom_minimum_size = Vector2(0, 400)
	_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(_view)
	_boss_bar = UI.bar(battle.boss_hp, battle.boss_max, UI.C_BAD, 22)
	content.add_child(_boss_bar)
	_line_bar = UI.bar(battle.line, battle.line_max, UI.C_GOOD, 18)
	content.add_child(_line_bar)
	_time_label = UI.label("", UI.FONT_SMALL, UI.C_DIM)
	content.add_child(_time_label)
	_msg = UI.label(battle.message, UI.FONT, UI.C_TEXT)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_msg)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	var strike := UI.button("STRIKE", func(): _strike(), true, Vector2(0, 120), UI.C_GOLD)
	strike.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(strike)
	var brace := UI.button("BRACE", func(): battle.brace(), true, Vector2(0, 120), UI.C_ACCENT)
	brace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(brace)
	var burst := UI.button("PEARL BURST\n%d pearls" % LeviathanBattle.BURST_COST, func(): battle.burst(), true, Vector2(0, 120), UI.C_GOOD)
	burst.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(burst)
	_update_view()


func _strike() -> void:
	var r := battle.strike()
	if r == "perfect" or r == "good":
		Sfx.play("catch")
	elif r == "miss":
		Sfx.play("error")


func _update_view() -> void:
	if _view == null or not is_instance_valid(_view) or battle == null or battle.finished():
		return
	_view.queue_redraw()
	_boss_bar.max_value = battle.boss_max
	_boss_bar.value = battle.boss_hp
	_line_bar.max_value = battle.line_max
	_line_bar.value = battle.line
	_msg.text = battle.message
	_time_label.text = "%s   Phase %d / 3   Time left %d s   Bursts left %d   Pearls %d" % [
		battle.boss_name, battle.phase(), int(ceil(battle.time_left())), LeviathanBattle.BURST_MAX - battle.bursts, Atlantis.pearls()]


func _result() -> void:
	if battle.result == "won":
		add_note("VICTORY! " + battle.message, UI.C_GOOD)
		var lines: Array[String] = ["+%d relic shards, +%d pearls, +%s" % [reward.get("shards", 0), reward.get("pearls", 0), Util.money(int(reward.get("money", 0)))]]
		if bool(reward.get("crown", false)):
			lines.append("THE CROWN OF THE LEVIATHAN is yours (worn if you had a free slot).")
		if bool(reward.get("slot", false)):
			lines.append("A permanent extra charm slot!")
		for l in lines:
			add_row(l, "", [], UI.C_GOLD)
	else:
		add_note("DEFEAT. " + battle.message, UI.C_BAD)
		add_note("Tip: stronger rods, charms and Harpoon Mastery hit harder; Barnacle Plating and line resilience let you survive. Time brace taps for the last second of the wind-up.", UI.C_DIM)
	var tier := battle.tier
	add_row("Fight again", "", [["Again", func(): begin(tier), true, UI.C_BAD]])
	add_row("Back to the list", "", [["Back", func():
		battle = null
		refresh(), true]])


## Draws the Leviathan, the telegraph ring and the timing bar (everything animates from the
## battle's own clock; nothing here changes the rules).
class BossView extends Control:
	var battle: LeviathanBattle

	func _draw() -> void:
		if battle == null:
			return
		var w := size.x
		var h := size.y
		var t := battle.time
		draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.14, 0.24))
		draw_rect(Rect2(0, h * 0.55, w, h * 0.45), Color(0.03, 0.1, 0.18))
		var shake := Vector2(sin(t * 60.0), cos(t * 47.0)) * 9.0 * (battle.hit_flash / 0.25)
		var c := Vector2(w * 0.5, h * 0.36) + shake + Vector2(0, sin(t * 1.6) * 8.0)
		var ph := battle.phase()
		var body := [Color("2a7a9a"), Color("5a4aa8"), Color("a83a5a")][ph - 1] as Color
		if battle.hit_flash > 0.0:
			body = body.lerp(Color.WHITE, 0.55)
		var s := minf(w, h * 1.5) / 520.0 * (1.0 + 0.12 * float(battle.tier - 1))
		# tentacles
		for i in 6:
			var pts := PackedVector2Array()
			var base := c + Vector2((float(i) - 2.5) * 62.0 * s, 70.0 * s)
			for k in 12:
				var f := float(k) / 11.0
				pts.append(base + Vector2(sin(t * 2.0 + float(i) + f * 4.0) * 26.0 * s * f, f * 150.0 * s))
			draw_polyline(pts, body.darkened(0.25), 14.0 * s, true)
		# head
		var head := PackedVector2Array()
		for k in 40:
			var a := TAU * float(k) / 40.0
			head.append(c + Vector2(cos(a) * 190.0 * s, sin(a) * 120.0 * s))
		draw_colored_polygon(head, body)
		# crest fins
		for i in 5:
			var fx := (float(i) - 2.0) * 70.0 * s
			draw_colored_polygon(PackedVector2Array([c + Vector2(fx - 22.0 * s, -100.0 * s), c + Vector2(fx, -170.0 * s - 12.0 * s * sin(t * 3.0 + float(i))), c + Vector2(fx + 22.0 * s, -100.0 * s)]), body.darkened(0.2))
		# eyes (glow brighter in later phases)
		var eye := [Color("ffe070"), Color("ff9aff"), Color("ff4040")][ph - 1] as Color
		for sx in [-1.0, 1.0]:
			var ec := c + Vector2(sx * 70.0 * s, -20.0 * s)
			draw_circle(ec, 30.0 * s, Color(0.02, 0.02, 0.05))
			draw_circle(ec, 21.0 * s, eye)
			draw_circle(ec + Vector2(0, 0), 8.0 * s, Color(0.05, 0.0, 0.0))
		# jaw and teeth
		draw_rect(Rect2(c.x - 120.0 * s, c.y + 45.0 * s, 240.0 * s, 32.0 * s), Color(0.05, 0.02, 0.08))
		for i in 9:
			var tx := c.x - 112.0 * s + float(i) * 28.0 * s
			draw_colored_polygon(PackedVector2Array([Vector2(tx, c.y + 45.0 * s), Vector2(tx + 24.0 * s, c.y + 45.0 * s), Vector2(tx + 12.0 * s, c.y + 76.0 * s)]), Color("f0ecd8"))
		# telegraph: a red ring that closes in on you
		if battle.telegraphing():
			var total: float = LeviathanBattle.TELEGRAPH[ph - 1]
			var k := clampf(battle.tele_left / total, 0.0, 1.0)
			var ring_c := Vector2(w * 0.5, h * 0.36)
			draw_arc(ring_c, 40.0 + 260.0 * k * s, 0.0, TAU, 48, Color(1.0, 0.25, 0.2, 0.9), 8.0, true)
			if battle.brace_left > 0.0:
				draw_arc(ring_c, 300.0 * s, 0.0, TAU, 48, Color(0.4, 0.8, 1.0, 0.9), 10.0, true)
		elif battle.brace_left > 0.0:
			draw_arc(Vector2(w * 0.5, h * 0.36), 300.0 * s, 0.0, TAU, 48, Color(0.4, 0.8, 1.0, 0.8), 10.0, true)
		if battle.hurt_flash > 0.0:
			draw_rect(Rect2(0, 0, w, h), Color(1, 0, 0, 0.35 * battle.hurt_flash / 0.35))
		# timing bar
		var bx := w * 0.06
		var bw := w * 0.88
		var by := h - 54.0
		draw_rect(Rect2(bx, by, bw, 30.0), Color(0.1, 0.16, 0.22))
		draw_rect(Rect2(bx + bw * (0.5 - battle.zone_half), by, bw * battle.zone_half * 2.0, 30.0), Color(1.0, 0.82, 0.3, 0.65))
		draw_rect(Rect2(bx + bw * (0.5 - battle.perfect_half()), by, bw * battle.perfect_half() * 2.0, 30.0), Color(1, 1, 1, 0.85))
		var mx := bx + bw * battle.marker
		var mcol := Color("40ffa0") if battle.in_zone() else Color("ff6060")
		if battle.stun > 0.0:
			mcol = Color(0.5, 0.5, 0.5)
		draw_rect(Rect2(mx - 5.0, by - 8.0, 10.0, 46.0), mcol)
