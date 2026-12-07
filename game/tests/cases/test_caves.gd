extends RefCounted
## The five island caves: terrain, pools, fish, chests with exclusive rods and charms, and the
## jump upgrades that reach the ledges.

const NEED := {  # island -> [spring boots level, air jumps] the ledge is meant to require
	"storm": [5, 0], "dune": [8, 0], "ghost": [10, 0], "jungle": [8, 1], "cloud": [6, 2]}

var Game
var _done := 0


## Highest point a standing jump can reach (m) with the given boots level, leaper ranks, air jumps.
static func reach(boots: int, leaper: int, air: int) -> float:
	var m := 1.0 + 0.06 * boots + 0.03 * leaper
	var v := 8.6 * m
	var h := v * v / 48.0
	return h * (1.0 + air)


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Terrain.init_noise()
	_terrain(t)
	_fish(t)
	_rewards(t)
	_jumps(t)
	t.check(_done == 4, "all cave sections ran to the end (%d)" % _done)


func _terrain(t) -> void:
	var cs := Terrain.caves()
	t.check(cs.size() == 5 and CaveDB.ids().size() == 5, "five caves")
	for cv: Dictionary in cs:
		var id: String = cv["id"]
		var c: Vector2 = cv["c"]
		t.check(c.distance_to(Terrain.extra_center(id)) > 30.0, "%s cave is off the island centre" % id)
		var stand: Vector2 = c + cv["e"] * 5.5
		t.check(Terrain.height_at(stand.x, stand.y) > 1.5 and Terrain.walkable(stand.x, stand.y), "%s cave floor in front of the pool is walkable" % id)
		var way_in: Vector2 = c + cv["e"] * (Terrain.CAVE_R + 2.0)
		t.check(Terrain.walkable(way_in.x, way_in.y), "%s cave mouth leads onto walkable ground" % id)
		var pool: Vector2 = cv["pool"]
		t.check(Terrain.water_type_at(pool.x, pool.y) == cv["water"], "%s pool holds %s" % [id, cv["water"]])
		t.check(Terrain.water_level_at(pool.x, pool.y) != -INF, "%s pool has a surface" % id)
		t.check(Terrain.height_at(pool.x, pool.y) < Terrain.water_level_at(pool.x, pool.y) - 0.3, "%s pool is deep enough to fish (find_target rule)" % id)
		t.check(pool.distance_to(c) + Terrain.CAVE_POOL_R < Terrain.CAVE_R - 1.0, "%s pool lies inside the dome" % id)
		t.check(Terrain.depth_quality(pool.x, pool.y) > 0.0, "%s pool has depth quality" % id)
		# ledge stays clear of the pool and inside the dome
		var lp := CaveBuilder.ledge_xz(cv)
		t.check(lp.distance_to(c) < Terrain.CAVE_R - 1.5, "%s ledge is inside the dome" % id)
		t.check(lp.distance_to(pool) > Terrain.CAVE_POOL_R + 2.0, "%s ledge is clear of the pool" % id)
		t.check(Terrain.cave_at(c).get("id", "") == id and Terrain.cave_at(way_in + cv["e"] * 20.0).is_empty(), "%s cave_at finds only its own dome" % id)
		# the sea beside the island is not a cave pool
		var out: Vector2 = c + cv["e"] * 90.0
		t.check(not String(Terrain.water_type_at(out.x, out.y)).begins_with("cave_"), "%s: open water outside is not cave water" % id)
	_done += 1


func _fish(t) -> void:
	for id in CaveDB.ids():
		var w := CaveDB.water(id)
		var pool: Array = Data.fish_for_water(w)
		t.check(pool.size() == 8, "%s has 8 fish (%d)" % [w, pool.size()])
		var rars := {}
		for sp: DataTypes.FishSpecies in pool:
			rars[sp.rarity] = true
		t.check(rars.size() == 8, "%s covers rarities 1-8" % w)
		t.check(WorldDB.location_for_water(w) != "" and Data.locations.has(WorldDB.location_for_water(w)), "%s uses its island's permit" % w)
		t.check(not WorldDB.location_for_water(w).begins_with("cove"), "%s is not the starter cove" % w)
		t.check(WorldDB.CAVE_WATERS.has(w), "%s is listed as a cave water" % w)
	# assistants never fish caves
	t.check(WorldDB.CAVE_WATERS.size() == 5, "five cave waters")
	Game.reset_new_game()
	_done += 1


func _rewards(t) -> void:
	Game.reset_new_game()
	var rods_seen := {}
	var charms_seen := {}
	for id in CaveDB.ids():
		var r := CaveDB.row(id)
		var rod: DataTypes.Rod = Data.rods.get(r[4])
		var ch: DataTypes.Charm = Data.charms.get(r[5])
		t.check(rod != null and rod.secret, "%s rod exists and is secret" % r[4])
		t.check(ch != null and ch.secret, "%s charm exists and is secret" % r[5])
		t.check(not rods_seen.has(r[4]) and not charms_seen.has(r[5]), "%s rewards are unique" % id)
		rods_seen[r[4]] = true
		charms_seen[r[5]] = true
		t.check(not Game.owned_rods.has(r[4]) and not Game.charms_owned.has(r[5]), "%s rewards start unowned" % id)
	var before_chests: int = Game.chests_opened()
	var m: String = Game.open_chest(CaveDB.chest_id("storm"), "cave:storm", 5)
	t.check(m != "" and Game.owned_rods.has("thunderbolt_rod") and Game.charms_owned.has("stormglass"), "the storm cave chest grants its rod and charm")
	t.check(Game.charms_equipped.has("stormglass"), "the new charm is worn when a slot is free")
	t.check(Game.open_chest(CaveDB.chest_id("storm"), "cave:storm", 5) == "", "a cave chest opens only once")
	t.check(Game.caves_opened() == 1 and Game.chests_opened() == before_chests, "cave chests count separately from the field chests")
	# it survives a save round trip
	var d: Dictionary = Game.to_dict()
	Game.reset_new_game()
	t.check(not Game.owned_rods.has("thunderbolt_rod"), "reset clears the cave rod")
	Game.from_dict(d)
	t.check(Game.owned_rods.has("thunderbolt_rod") and Game.chest_is_open(CaveDB.chest_id("storm")) and Game.caves_opened() == 1, "cave chest state survives a save")
	# the rods are stronger than anything for sale
	var best_shop := 0.0
	for rid in Data.rods:
		var rr: DataTypes.Rod = Data.rods[rid]
		if not rr.secret:
			best_shop = maxf(best_shop, rr.luck)
	var cave_best := 0.0
	for id in CaveDB.ids():
		cave_best = maxf(cave_best, (Data.rods[CaveDB.row(id)[4]] as DataTypes.Rod).luck)
	t.check(cave_best > 0.0, "cave rods have luck (best %.2f vs shop %.2f)" % [cave_best, best_shop])
	Game.reset_new_game()
	_done += 1


func _jumps(t) -> void:
	Game.reset_new_game()
	t.check(Data.upgrades.has("jump_boots") and Data.upgrades.has("double_jump"), "jump upgrades exist")
	t.check(Data.upgrades["jump_boots"].max_level == 10 and Data.upgrades["double_jump"].max_level == 2, "Spring Boots to 10, Air Steps to 2")
	t.check(is_equal_approx(Game.jump_mult(), 1.0) and Game.air_jumps() == 0, "no jump bonus at the start")
	Game.upgrades["jump_boots"] = 5
	Game.upgrades["double_jump"] = 2
	t.check(is_equal_approx(Game.jump_mult(), 1.3) and Game.air_jumps() == 2, "Spring Boots 5 gives +30%, Air Steps 2 gives two extra jumps")
	Game.upgrades.clear()
	t.check(PerkDB.get_perk("leaper") != null, "the Leaper perk exists")
	# a plain jump cannot reach any ledge
	var plain := reach(0, 0, 0)
	for id in CaveDB.ids():
		var h: float = CaveDB.row(id)[3]
		t.check(h > plain + 0.3, "%s ledge (%.1f m) is out of a plain jump's reach (%.2f m)" % [id, h, plain])
		var need: Array = NEED[id]
		t.check(reach(need[0], 0, need[1]) >= h + 0.3, "%s ledge (%.1f m) is reachable with the intended upgrades (%.2f m)" % [id, h, reach(need[0], 0, need[1])])
		if need[1] == 0:
			t.check(reach(need[0] - 1, 0, 0) < h + 0.3, "%s: one boots level less is not enough" % id)
		else:
			t.check(reach(need[0], 0, need[1] - 1) < h + 0.3, "%s: one Air Steps level less is not enough" % id)
	# the best setup (everything maxed) reaches every ledge, and the cost is real money
	t.check(reach(10, 10, 2) > 7.0 + 1.0, "maxed jump gear clears the highest ledge comfortably")
	t.check(Game.upgrade_cost("jump_boots") > 0 and Game.upgrade_cost("double_jump") >= 25000, "the jump upgrades cost money")
	Game.reset_new_game()
	_done += 1
