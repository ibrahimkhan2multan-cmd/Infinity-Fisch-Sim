class_name StarMystery
extends RefCounted
## The second secret: "The Starfall Vigil". It spans the three late islands and rewards the
## best charm in the game, the Heart of the Cosmos.
##
##  1. Astra the stargazer (at her observatory on Starfall Isle) tells you that three shards of a
##     fallen star lie on the three big islands, each guarded by a shard stone.
##  2. Each shard stone asks you to count something that really stands on its island (the
##     numbers are shared constants the world builders use, and the tests check them).
##     A right answer gives its shard. Wrong answers lock the stone for a while.
##  3. With all three shards, Astra gives you a verse that says in which order they must be
##     placed on the altar of the Star Temple.
##  4. Place them in that order and the altar opens: the Heart of the Cosmos appears.
##     A wrong order makes the shards fall back into your bag (nothing is lost).
##
## State lives in Game.flags["star_mystery"] so it is saved with the game.

const SHARDS: Array[String] = ["petal", "prism", "star"]
const SHARD_NAMES := {"petal": "Petal Shard", "prism": "Prism Shard", "star": "Starlight Shard"}
const SHARD_COLORS := {"petal": Color("ff8ac0"), "prism": Color("7ae8ff"), "star": Color("ffe27a")}
## The order the shards go on the altar (the verse hints at it).
const ORDER: Array[String] = ["petal", "prism", "star"]
const REWARD_CHARM := "cosmos"

## Things the questions ask you to count. IslandDecor builds exactly this many.
const PAGODA_ROOFS := 4
const CRYSTAL_PILLARS := 7
const TEMPLE_COLUMNS := 10

const ASTRA_POS := Vector2(150, 498)        ## at the foot of the observatory hill, Starfall Isle
const CHEST_OFFSET := Vector2(6.5, 7.5)     ## from the Star Temple centre (see IslandDecor)

const STONES := {
	"petal": {
		"name": "Petal Stone", "island": "Blossom Isle", "pos": Vector2(492, 36),
		"question": "I am the Petal Stone of Blossom Isle. I give my shard to those who have looked up at the pagoda. How many roofs does the pagoda on the hill have?",
		"clue": "Blossom Isle: the stone stands at the foot of the pagoda hill (far side from the pier), marked by a pink beam of light. Count the pagoda's curved roofs from the bottom to the top.",
		"options": ["3", "4", "5", "6"], "value": "4",
	},
	"prism": {
		"name": "Prism Stone", "island": "Crystal Isle", "pos": Vector2(-508, 44),
		"question": "I am the Prism Stone of Crystal Isle. I give my shard to those who have walked around the Great Crystal. How many prism pillars stand in a ring around it?",
		"clue": "Crystal Isle: the stone stands just outside the ring of pillars around the Great Crystal (the huge crystal opposite the pier), marked by a cyan beam of light. Count the tall pillars of the ring.",
		"options": ["5", "6", "7", "8"], "value": "7",
	},
	"star": {
		"name": "Star Stone", "island": "Starfall Isle", "pos": Vector2(60, 480),
		"question": "I am the Star Stone of Starfall Isle. I give my shard to those who have stood inside the temple. How many golden columns hold up the Star Temple?",
		"clue": "Starfall Isle: the stone stands on the plain west of the temple, marked by a golden beam of light. Count the columns of the temple ring.",
		"options": ["8", "10", "12", "14"], "value": "10",
	},
}

const VERSE := "First the spring that drifts on the wind, then the light that sleeps in stone, and last the star that falls from the sky."

## Centre of the Star Temple (and its altar): just behind the plaza, away from the pier.
static func temple_pos() -> Vector2:
	var home_dir := (Vector2(-20, 100) - Terrain.STARFALL).normalized()
	return Terrain.STARFALL - home_dir * 2.0


static var _wrong: Dictionary = {}
static var _locked_until: Dictionary = {}


static func _s() -> Dictionary:
	var m: Dictionary = Game.flags.get("star_mystery", {})
	if m.is_empty():
		m = {"started": false, "shards": [], "placed": [], "open": false, "done": false}
		Game.flags["star_mystery"] = m
	return m


static func reset_waits() -> void:
	_wrong.clear()
	_locked_until.clear()


static func started() -> bool:
	return bool(_s()["started"])


static func begin() -> void:
	if not started():
		_s()["started"] = true
		Game.items_changed.emit()


static func has_shard(k: String) -> bool:
	return (_s()["shards"] as Array).has(k)


static func shard_count() -> int:
	return (_s()["shards"] as Array).size()


static func all_shards() -> bool:
	return shard_count() == SHARDS.size()


static func placed_count() -> int:
	return (_s()["placed"] as Array).size()


static func placed_list() -> Array:
	return (_s()["placed"] as Array).duplicate()


static func altar_open() -> bool:
	return bool(_s()["open"])


static func done() -> bool:
	return bool(_s()["done"])


static func stone_answer_index(k: String) -> int:
	var st: Dictionary = STONES[k]
	return (st["options"] as Array).find(st["value"])


static func seconds_locked(k: String) -> int:
	var until: float = float(_locked_until.get(k, 0.0))
	return maxi(0, int(ceilf(until - Time.get_ticks_msec() / 1000.0)))


## Answer a shard stone. Returns {"ok": bool, "text": String}.
static func answer_stone(k: String, idx: int) -> Dictionary:
	if not STONES.has(k):
		return {"ok": false, "text": ""}
	begin()
	if has_shard(k):
		return {"ok": true, "text": "You already hold the %s." % SHARD_NAMES[k]}
	var wait := seconds_locked(k)
	if wait > 0:
		return {"ok": false, "text": "The stone is silent. Think, then try again in %d s." % wait}
	if idx == stone_answer_index(k):
		(_s()["shards"] as Array).append(k)
		_wrong[k] = 0
		Sfx.play("coin")
		Game.items_changed.emit()
		var msg := "The stone glows and gives you the %s!" % SHARD_NAMES[k]
		if all_shards():
			msg += " You hold all three shards - take them to the altar of the Star Temple."
		Game.notify.emit(msg, "rare")
		return {"ok": true, "text": msg}
	var n := int(_wrong.get(k, 0)) + 1
	_wrong[k] = n
	var lock := 8.0 * minf(float(n), 5.0)
	_locked_until[k] = Time.get_ticks_msec() / 1000.0 + lock
	return {"ok": false, "text": "Wrong answer. The stone dims for %d seconds. Go and look at the island again." % int(lock)}


## Put a shard on the altar. Returns {"ok": bool, "text": String}.
static func place_shard(k: String) -> Dictionary:
	if not SHARDS.has(k):
		return {"ok": false, "text": ""}
	if not all_shards():
		return {"ok": false, "text": "The altar is silent. You need all three shards first."}
	if altar_open():
		return {"ok": true, "text": "The altar is already open."}
	var placed: Array = _s()["placed"]
	if placed.has(k):
		return {"ok": true, "text": "The %s already glows on the altar." % SHARD_NAMES[k]}
	if k == ORDER[placed.size()]:
		placed.append(k)
		Sfx.play("coin")
		var msg := "The %s sinks into the altar and shines." % SHARD_NAMES[k]
		if placed.size() == ORDER.size():
			_s()["open"] = true
			msg = "All three shards sing together. The altar opens - the Heart of the Cosmos rises from it!"
			Game.notify.emit(msg, "rare")
		Game.items_changed.emit()
		return {"ok": true, "text": msg}
	placed.clear()
	Sfx.play("error")
	Game.items_changed.emit()
	return {"ok": false, "text": "The altar hums out of tune and the shards fall back into your bag. The order was wrong - listen to the verse again."}


## Take the charm from the open altar. Returns the toast text ("" if not available).
static func claim_reward() -> String:
	if not altar_open() or done():
		return ""
	_s()["done"] = true
	if not Game.charms_owned.has(REWARD_CHARM):
		Game.charms_owned.append(REWARD_CHARM)
	if Game.charms_equipped.size() < Game.charm_slots() and not Game.charms_equipped.has(REWARD_CHARM):
		Game.charms_equipped.append(REWARD_CHARM)
	Sfx.play("coin")
	Game.equipment_changed.emit()
	Game.items_changed.emit()
	return "You took the %s! The best charm in the game is yours." % Data.charms[REWARD_CHARM].name


## Positions the mystery places in the world (for tests and clearings).
static func world_points() -> Array:
	var pts: Array = [ASTRA_POS]
	for k in STONES:
		pts.append(STONES[k]["pos"])
	return pts


## Lines for the journal: [text, done?] per step.
static func journal() -> Array:
	var out: Array = []
	out.append(["Meet Astra the stargazer at her observatory on Starfall Isle (far south).", started()])
	for k in SHARDS:
		var st: Dictionary = STONES[k]
		out.append(["%s on %s: %s" % [st["name"], st["island"], ("shard found" if has_shard(k) else st["clue"])], has_shard(k)])
	out.append(["Take all three shards back to Astra and learn the order.", all_shards()])
	if all_shards():
		out.append(["Place the shards on the altar of the Star Temple in the right order.", altar_open()])
	out.append(["Take the Heart of the Cosmos from the open altar.", done()])
	return out
