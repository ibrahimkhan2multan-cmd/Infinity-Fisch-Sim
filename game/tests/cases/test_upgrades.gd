extends RefCounted
## Bag and speed upgrades: data, costs, buying rules, the numbers they produce, saves,
## and the fact that the player really moves faster (physics constants + multipliers).

var Game
var _done := 0

const NEW_IDS := ["backpack_xl", "backpack_cooler", "boots", "swim_fins", "sprint_training"]


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	_data(t)
	_bag(t)
	_speed(t)
	_buying(t)
	_save(t)
	_belt(t)
	t.check(_done == 6, "all upgrade sections ran to the end (%d)" % _done)


func _data(t) -> void:
	for id in NEW_IDS:
		var u: DataTypes.Upgrade = Data.upgrades.get(id)
		t.check(u != null, "upgrade %s exists" % id)
		if u == null:
			continue
		t.check(u.max_level >= 5 and u.base_cost > 0 and u.growth > 1.0, "%s has sane levels and costs" % id)
		t.check(u.level_req >= 1 and u.level_req <= Game.MAX_LEVEL, "%s needs a reachable level" % id)
		t.check(u.cost_at(1) > u.cost_at(0), "%s gets more expensive each level" % id)
	t.check(Data.upgrades["backpack"].max_level == 16, "the Bigger Backpack now goes to level 16")
	t.check(Data.upgrades["backpack_xl"].level_req > Data.upgrades["backpack"].level_req, "the Expedition Pack is a later upgrade")
	t.check(Data.upgrades["backpack_cooler"].level_req > Data.upgrades["backpack_xl"].level_req, "the Ice Cooler is the latest bag")
	_done += 1


func _bag(t) -> void:
	Game.reset_new_game()
	t.check(Game.capacity() == 20, "a fresh bag holds 20 (%d)" % Game.capacity())
	Game.upgrades["backpack"] = 16
	t.check(Game.capacity() == 20 + 8 * 16, "backpack level 16 -> %d slots" % Game.capacity())
	Game.upgrades["backpack_xl"] = 8
	t.check(Game.capacity() == 20 + 128 + 200, "plus the Expedition Pack -> %d" % Game.capacity())
	Game.upgrades["backpack_cooler"] = 5
	t.check(Game.capacity() == 20 + 128 + 200 + 300, "plus the Ice Cooler -> %d" % Game.capacity())
	# the bag really accepts that many fish, and not one more
	var cap: int = Game.capacity()
	var sp_id: String = Data.fish.keys()[0]
	var added := 0
	for i in cap + 5:
		if Game.add_fish(FishLogic.make_fish(sp_id, 1.0)):
			added += 1
	t.check(added == cap, "the big bag accepts exactly its capacity (%d of %d)" % [added, cap])
	Game.reset_new_game()
	_done += 1


func _speed(t) -> void:
	Game.reset_new_game()
	t.check(is_equal_approx(Game.walk_speed_mult(), 1.0) and is_equal_approx(Game.run_speed_mult(), 1.0) and is_equal_approx(Game.swim_speed_mult(), 1.0), "no upgrades -> speed multiplier 1.0")
	Game.upgrades["boots"] = 10
	t.check(is_equal_approx(Game.walk_speed_mult(), 1.6), "10 boots levels -> +60%% walk (%.2f)" % Game.walk_speed_mult())
	t.check(is_equal_approx(Game.run_speed_mult(), 1.6), "boots also speed up running")
	Game.upgrades["sprint_training"] = 5
	t.check(is_equal_approx(Game.run_speed_mult(), 1.85), "sprint training adds +25%% to running only (%.2f)" % Game.run_speed_mult())
	t.check(is_equal_approx(Game.walk_speed_mult(), 1.6), "sprint training does not change walking")
	Game.upgrades["swim_fins"] = 5
	t.check(is_equal_approx(Game.swim_speed_mult(), 1.4), "5 fins levels -> +40%% swim (%.2f)" % Game.swim_speed_mult())
	t.check(Player.RUN_SPEED * Game.run_speed_mult() < 25.0, "the top running speed (%.1f m/s) stays controllable" % (Player.RUN_SPEED * Game.run_speed_mult()))
	Game.reset_new_game()
	_done += 1


func _buying(t) -> void:
	Game.reset_new_game()
	# level gate and money gate
	Game.money = 10000000
	Game.level = 1
	t.check(not Game.buy_upgrade("backpack_cooler"), "the Ice Cooler is refused below its level")
	t.check(Game.upgrade_level("backpack_cooler") == 0, "…and nothing changed")
	Game.level = Game.MAX_LEVEL
	var cost: int = Data.upgrades["boots"].cost_at(0)
	var before: int = Game.money
	t.check(Game.buy_upgrade("boots"), "buying Light Boots works")
	t.check(Game.money == before - cost and Game.upgrade_level("boots") == 1, "boots level 1 cost exactly %d" % cost)
	t.check(is_equal_approx(Game.walk_speed_mult(), 1.06), "boots level 1 gives six percent more walking speed")
	for i in 20:
		Game.buy_upgrade("boots")
	t.check(Game.upgrade_level("boots") == 10, "boots stop at their maximum level (%d)" % Game.upgrade_level("boots"))
	var money_at_max: int = Game.money
	t.check(not Game.buy_upgrade("boots") and Game.money == money_at_max, "a maxed upgrade costs nothing and is refused")
	Game.money = 0
	t.check(not Game.buy_upgrade("backpack_xl"), "no money -> no Expedition Pack")
	Game.money = 10000000
	t.check(Game.buy_upgrade("backpack_xl") and Game.capacity() == 20 + 25, "buying the Expedition Pack raises capacity by 25 (%d)" % Game.capacity())
	Game.reset_new_game()
	_done += 1


func _save(t) -> void:
	Game.reset_new_game()
	Game.upgrades["boots"] = 4
	Game.upgrades["backpack_xl"] = 3
	Game.upgrades["swim_fins"] = 2
	var data: Dictionary = Game.to_dict()
	t.check(not data.is_empty(), "a save snapshot can be built")
	Game.reset_new_game()
	Game.from_dict(data)
	t.check(Game.upgrade_level("boots") == 4 and Game.upgrade_level("backpack_xl") == 3 and Game.upgrade_level("swim_fins") == 2, "new upgrades survive a save/load round trip")
	Game.reset_new_game()
	_done += 1


func _belt(t) -> void:
	var u: DataTypes.Upgrade = Data.upgrades.get("charm_slots")
	t.check(u != null and u.max_level == 5, "the Charm Belt upgrade exists with 5 levels")
	Game.reset_new_game()
	t.check(Game.charm_slots() == CharmDB.SLOTS, "3 charm slots to start (%d)" % Game.charm_slots())
	Game.level = Game.MAX_LEVEL
	Game.money = 100000000
	for i in 5:
		t.check(Game.buy_upgrade("charm_slots"), "buy Charm Belt level %d" % (i + 1))
	t.check(Game.charm_slots() == CharmDB.SLOTS + 5, "5 belt levels -> %d slots" % Game.charm_slots())
	t.check(not Game.buy_upgrade("charm_slots"), "the belt stops at level 5")
	# wear that many charms for real
	var ids := ["clover", "shell", "knot", "coin", "moonstone", "horseshoe", "pearl", "starfall"]
	for id in ids:
		Game.buy_charm(id)
	t.check(Game.charms_equipped.size() == 8, "8 charms can be worn at once (%d)" % Game.charms_equipped.size())
	t.check(Game.fishing_stat("calm") <= CharmDB.MAX_CALM, "calm stays capped even with 8 charms")
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	Game.from_dict(d)
	t.check(Game.charms_equipped.size() == 8 and Game.charm_slots() == 8, "8 worn charms survive a save/load")
	# a save without the belt cuts the worn charms back to 3
	var d2: Dictionary = d.duplicate(true)
	d2["upgrades"] = {}
	Game.reset_new_game()
	Game.from_dict(d2)
	t.check(Game.charms_equipped.size() == 3, "without the belt only 3 worn charms are kept on load (%d)" % Game.charms_equipped.size())
	Game.reset_new_game()
	_done += 1
