extends RefCounted
## Rebirth: curves (luck, money multiplier, toll), what is lost and kept, the effect on real
## fish values and luck, limits, saving, and old saves without the field.

var Game
var _done := 0


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	_curves(t)
	_rules(t)
	_perform(t)
	_effects(t)
	_save(t)
	t.check(_done == 5, "all rebirth sections ran to the end (%d)" % _done)


func _curves(t) -> void:
	t.check(Rebirth.luck_for(0) == 0.0 and Rebirth.money_mult_for(0) == 1.0, "no rebirth: no bonus")
	t.check(is_equal_approx(Rebirth.money_mult_for(1), 4.0), "first rebirth: fish worth x4")
	t.check(is_equal_approx(Rebirth.money_mult_for(20), 8.0), "rebirth 20: x8")
	for n in range(21, 31):
		t.check(is_equal_approx(Rebirth.money_mult_for(n), 10.0), "the last 10 rebirths (%d) give x10" % n)
	var prev := 0.0
	for n in range(1, 31):
		var m := Rebirth.money_mult_for(n)
		t.check(m >= prev and m >= 4.0 and m <= 10.0, "money multiplier only grows (%d: x%.2f)" % [n, m])
		prev = m
	t.check(is_equal_approx(Rebirth.luck_for(1), 2.5) and is_equal_approx(Rebirth.luck_for(20), 50.0), "luck +250%% per rebirth, +5000%% at 20")
	t.check(is_equal_approx(Rebirth.luck_for(30), 80.0), "luck +8000%% at 30")
	var pl := -1.0
	var pt := 0
	for n in range(0, 30):
		t.check(Rebirth.luck_for(n) > pl, "luck rises with every rebirth (%d)" % n)
		pl = Rebirth.luck_for(n)
		t.check(Rebirth.toll_for(n) > pt, "the toll rises (%d)" % n)
		pt = Rebirth.toll_for(n)
	_done += 1


func _rules(t) -> void:
	Game.reset_new_game()
	t.check(Game.rebirths == 0 and Rebirth.blocked_reason().contains("level"), "a new game cannot be reborn yet (level)")
	Game.level = Rebirth.MIN_LEVEL
	Game.money = Rebirth.toll() - 1
	t.check(Rebirth.blocked_reason().contains("toll"), "level reached but too poor: blocked")
	t.check(not Rebirth.perform() and Game.rebirths == 0 and Game.money == Rebirth.toll() - 1, "a blocked rebirth changes nothing")
	Game.money = Rebirth.toll()
	t.check(Rebirth.blocked_reason() == "", "level and toll met: allowed")
	Game.rebirths = Rebirth.MAX_REBIRTHS
	Game.money = 999999999999
	t.check(Rebirth.blocked_reason().contains("maximum") and not Rebirth.perform(), "no rebirth beyond %d" % Rebirth.MAX_REBIRTHS)
	Game.reset_new_game()
	_done += 1


func _perform(t) -> void:
	Game.reset_new_game()
	Game.level = 25
	Game.perks = {"fortune": 3, "haggler": 2}
	Game.upgrades = {"backpack": 5, "boots": 4, "charm_slots": 2, "warehouse": 3}
	Game.owned_rods = Game.owned_rods.duplicate()
	var rods_before: Array = Game.owned_rods.duplicate()
	var permits_before: Array = Game.permits.duplicate()
	var xp_before: int = Game.xp
	Game.money = Rebirth.toll() + 5000
	var toll := Rebirth.toll()
	t.check(Rebirth.perform(), "the rebirth happens")
	t.check(Game.rebirths == 1, "rebirth counter is 1")
	t.check(Game.money == 5000, "only the toll was taken, the rest of the money stays (%d)" % Game.money)
	t.check(Game.upgrades.is_empty(), "all guild/money upgrades are gone")
	t.check(Game.upgrade_level("backpack") == 0 and Game.capacity() == Game.BASE_CAPACITY + int(Game.perk_bonus("deep_pockets")), "bag size is back to the base")
	t.check(Game.perk_rank("fortune") == 3 and Game.perk_rank("haggler") == 2, "perks are kept")
	t.check(Game.level == 25 and Game.xp == xp_before, "level and xp are kept")
	t.check(Game.owned_rods == rods_before and Game.permits == permits_before, "rods and permits are kept")
	t.check(toll > 0, "the toll was %d" % toll)
	# a second one costs more
	t.check(Rebirth.toll() > toll, "the second toll is higher")
	Game.reset_new_game()
	# charms above the new slot count return to the collection
	Game.level = 25
	Game.upgrades = {"charm_slots": 2}
	var slots: int = Game.charm_slots()
	var all_charms: Array = Data.charms.keys()
	Game.charms_owned = all_charms.duplicate()
	Game.charms_equipped = all_charms.slice(0, slots)
	Game.money = Rebirth.toll()
	Rebirth.perform()
	t.check(Game.charms_equipped.size() <= Game.charm_slots(), "worn charms fit the slots after the reset")
	Game.reset_new_game()
	_done += 1


func _effects(t) -> void:
	Game.reset_new_game()
	var ids: Array = Data.fish.keys()
	var fish: Dictionary = FishLogic.make_fish(ids[0], Data.fish[ids[0]].avg_weight(), "")
	var base_luck: float = Game.fishing_stat("luck")
	var base_val: int = FishLogic.fish_value(fish)
	t.check(base_val > 0, "a fish has a value")
	for n in [1, 5, 20, 21, 30]:
		Game.rebirths = n
		var v: int = FishLogic.fish_value(fish)
		t.check(absf(float(v) - float(base_val) * Rebirth.money_mult_for(n)) <= 1.0, "rebirth %d: the fish is worth x%.2f (%d -> %d)" % [n, Rebirth.money_mult_for(n), base_val, v])
		t.check(absf(float(Game.fishing_stat("luck")) - base_luck - Rebirth.luck_for(n)) < 0.001, "rebirth %d: luck +%d%% in the real stat" % [n, int(Rebirth.luck_for(n) * 100.0)])
	# the sell price follows the fish value
	Game.rebirths = 0
	var p0: int = Economy.sell_price(fish)
	Game.rebirths = 30
	var p30: int = Economy.sell_price(fish)
	t.check(p30 >= p0 * 9, "the market pays x10 at rebirth 30 (%d -> %d)" % [p0, p30])
	Game.reset_new_game()
	_done += 1


func _save(t) -> void:
	Game.reset_new_game()
	Game.rebirths = 7
	var d: Dictionary = Game.to_dict()
	t.check(int(d.get("rebirths", -1)) == 7, "the save holds the rebirth count")
	Game.reset_new_game()
	t.check(Game.rebirths == 0, "a new game starts at 0 rebirths")
	Game.from_dict(d)
	t.check(Game.rebirths == 7, "the save loads the rebirth count")
	d.erase("rebirths")
	Game.from_dict(d)
	t.check(Game.rebirths == 0, "an old save without the field loads as 0")
	d["rebirths"] = 9999
	Game.from_dict(d)
	t.check(Game.rebirths == Rebirth.MAX_REBIRTHS, "a corrupt count is clamped")
	Game.reset_new_game()
	_done += 1
