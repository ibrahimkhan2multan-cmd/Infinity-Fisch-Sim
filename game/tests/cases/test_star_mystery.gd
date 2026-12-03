extends RefCounted
## The Starfall Vigil: the shard stones, Astra, the altar order and the Heart of the Cosmos.

var Game
var _done := 0


func _fresh() -> void:
	Game.reset_new_game()
	StarMystery.reset_waits()


func run(t) -> void:
	var loop := Engine.get_main_loop() as SceneTree
	Game = loop.root.get_node("Game")
	Terrain.init_noise()
	_world(t)
	_flow(t)
	_reward(t)
	t.check(_done == 3, "all star-mystery sections ran to the end (%d)" % _done)


func _world(t) -> void:
	# every place of the mystery is real, walkable land on the right island
	var isl := {"petal": Terrain.BLOSSOM, "prism": Terrain.CRYSTAL, "star": Terrain.STARFALL}
	var rad := {"petal": Terrain.BLOSSOM_R, "prism": Terrain.CRYSTAL_R, "star": Terrain.STARFALL_R}
	for k in StarMystery.SHARDS:
		var p: Vector2 = StarMystery.STONES[k]["pos"]
		t.check(Terrain.height_at(p.x, p.y) > 1.5 and Terrain.walkable(p.x, p.y), "%s stone stands on dry land (%.1f m)" % [k, Terrain.height_at(p.x, p.y)])
		t.check(p.distance_to(isl[k]) < float(rad[k]) - 10.0 and p.distance_to(isl[k]) > 30.0, "%s stone is on its own island, clear of the village ring (%.0f m from the centre)" % [k, p.distance_to(isl[k])])
	# stones must not hide among the village buildings (ring 29-36 m) - keep them well outside it
	for k in StarMystery.SHARDS:
		var q: Vector2 = StarMystery.STONES[k]["pos"]
		t.check(q.distance_to(isl[k]) > 45.0, "%s stone is well outside the village ring (%.0f m from the centre)" % [k, q.distance_to(isl[k])])
	t.check((StarMystery.STONES["petal"]["pos"] as Vector2).distance_to(Terrain.BLOSSOM_HILL) < 35.0, "the Petal Stone is by the foot of the pagoda hill")
	t.check(StarMystery.ASTRA_POS.distance_to(Terrain.STARFALL_HILL) < 25.0 and Terrain.walkable(StarMystery.ASTRA_POS.x, StarMystery.ASTRA_POS.y), "Astra stands by the observatory hill on dry land")
	var tp := StarMystery.temple_pos()
	t.check(tp.distance_to(Terrain.STARFALL) < 4.0 and Terrain.height_at(tp.x, tp.y) > 4.0, "the Star Temple altar is on the raised dais")
	var chest := tp + StarMystery.CHEST_OFFSET
	t.check(Terrain.height_at(chest.x, chest.y) > 4.0 and chest.distance_to(tp) < 12.0, "the reward chest fits inside the temple ring")
	# the pillar ring around the Great Crystal is on land (all 7 can be built)
	var home := (Vector2(-20, 100) - Terrain.CRYSTAL).normalized()
	var gp := Terrain.CRYSTAL - home * 52.0
	var ok := 0
	for i in StarMystery.CRYSTAL_PILLARS:
		var q := gp + Vector2.from_angle(TAU * float(i) / float(StarMystery.CRYSTAL_PILLARS)) * 12.5
		if Terrain.height_at(q.x, q.y) > 1.2 and Terrain.walkable(q.x, q.y):
			ok += 1
	t.check(ok == StarMystery.CRYSTAL_PILLARS, "all %d prism pillars stand on land (%d)" % [StarMystery.CRYSTAL_PILLARS, ok])
	# questions: four options, exactly one right, and the answers match the world constants
	var truth := {"petal": StarMystery.PAGODA_ROOFS, "prism": StarMystery.CRYSTAL_PILLARS, "star": StarMystery.TEMPLE_COLUMNS}
	for k in StarMystery.SHARDS:
		var st: Dictionary = StarMystery.STONES[k]
		t.check((st["options"] as Array).size() == 4 and StarMystery.stone_answer_index(k) >= 0, "%s question has four options and a right one" % k)
		t.check(str(st["value"]) == str(truth[k]), "%s answer (%s) matches what is built (%d)" % [k, st["value"], truth[k]])
		t.check(str(st["question"]) != "" and str(st["clue"]) != "", "%s has a question and a clue" % k)
	t.check(StarMystery.ORDER.size() == 3 and StarMystery.VERSE != "", "there is an order and a verse")
	# the pillars, columns and roofs in the scenery code really use those constants
	var src := FileAccess.get_file_as_string("res://scripts/world/island_decor.gd")
	t.check(src.contains("StarMystery.PAGODA_ROOFS") and src.contains("StarMystery.CRYSTAL_PILLARS") and src.contains("StarMystery.TEMPLE_COLUMNS"), "the scenery builds exactly the counted things")
	_done += 1


func _flow(t) -> void:
	_fresh()
	t.check(not StarMystery.started() and StarMystery.shard_count() == 0, "a new game has no star mystery")
	var wrong: int = (StarMystery.stone_answer_index("petal") + 1) % 4
	var r := StarMystery.answer_stone("petal", wrong)
	t.check(not bool(r["ok"]) and not StarMystery.has_shard("petal"), "a wrong answer gives no shard")
	t.check(StarMystery.seconds_locked("petal") > 0, "the stone goes quiet for a while after a wrong answer")
	r = StarMystery.answer_stone("petal", StarMystery.stone_answer_index("petal"))
	t.check(not bool(r["ok"]) and not StarMystery.has_shard("petal"), "even the right answer is refused while it is silent")
	StarMystery.reset_waits()
	r = StarMystery.answer_stone("petal", StarMystery.stone_answer_index("petal"))
	t.check(bool(r["ok"]) and StarMystery.has_shard("petal") and StarMystery.started(), "the right answer gives the Petal Shard and starts the mystery")
	t.check(not bool(StarMystery.place_shard("petal")["ok"]), "the altar refuses shards before you hold all three")
	t.check(not StarMystery.all_shards(), "one shard is not all three")
	StarMystery.answer_stone("prism", StarMystery.stone_answer_index("prism"))
	StarMystery.answer_stone("star", StarMystery.stone_answer_index("star"))
	t.check(StarMystery.all_shards() and StarMystery.shard_count() == 3, "three right answers give all shards")
	# wrong order resets the altar (nothing is lost)
	var bad := StarMystery.place_shard("star")
	t.check(not bool(bad["ok"]) and StarMystery.placed_count() == 0 and StarMystery.shard_count() == 3, "the wrong first shard makes them fall back and nothing is lost")
	t.check(bool(StarMystery.place_shard("petal")["ok"]) and StarMystery.placed_count() == 1, "the right first shard is accepted")
	bad = StarMystery.place_shard("star")
	t.check(not bool(bad["ok"]) and StarMystery.placed_count() == 0, "a wrong second shard resets the altar")
	for k in StarMystery.ORDER:
		t.check(bool(StarMystery.place_shard(k)["ok"]), "placing %s in order works" % k)
	t.check(StarMystery.altar_open() and not StarMystery.done(), "the altar opens after the third shard")
	var j := StarMystery.journal()
	t.check(j.size() >= 6, "the journal lists the steps (%d)" % j.size())
	_done += 1


func _reward(t) -> void:
	# continues with the opened altar of _flow
	t.check(StarMystery.claim_reward().contains("Heart of the Cosmos"), "claiming gives the Heart of the Cosmos")
	t.check(Game.charms_owned.has("cosmos") and Game.charms_equipped.has("cosmos") and StarMystery.done(), "the charm is owned, worn and the mystery is done")
	t.check(StarMystery.claim_reward() == "", "it can only be claimed once")
	t.check(absf(Game.charm_total("luck") - Data.charms["cosmos"].luck) < 0.001, "its luck counts (%.2f)" % Game.charm_total("luck"))
	# it survives a save/load round-trip
	var d: Dictionary = Game.to_dict()
	var json := JSON.stringify(d)
	Game.reset_new_game()
	t.check(not Game.charms_owned.has("cosmos"), "a new game does not have it")
	Game.from_dict(JSON.parse_string(json))
	t.check(Game.charms_owned.has("cosmos") and StarMystery.done() and StarMystery.altar_open(), "the charm and the solved mystery survive saving and loading")
	# full slots: it is owned but not worn
	Game.reset_new_game()
	StarMystery.reset_waits()
	Game.charms_owned = ["clover", "shell", "coin"]
	Game.charms_equipped = ["clover", "shell", "coin"]
	var st: Dictionary = StarMystery._s()
	st["open"] = true
	t.check(StarMystery.claim_reward() != "" and Game.charms_owned.has("cosmos") and not Game.charms_equipped.has("cosmos") and Game.charms_equipped.size() == 3, "with three charms already on, the new one is owned but stays in the bag")
	# not available before the altar opens
	Game.reset_new_game()
	t.check(StarMystery.claim_reward() == "" and not Game.charms_owned.has("cosmos"), "no reward before the altar is open")
	_done += 1
