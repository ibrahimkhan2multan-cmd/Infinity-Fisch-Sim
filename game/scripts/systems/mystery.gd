class_name Mystery
extends RefCounted
## The secret of the main island: "The Three Keys".
##
##  1. Hermit Orrin (west of the ruins) tells you about three rune stones.
##  2. Each rune stone asks a question about something you can count on the island.
##     A right answer gives its key (Sun, Moon, Tide). Wrong answers lock the stone for a while.
##  3. With all three keys, the Hermit's verses tell you which landmark each key belongs to.
##     Only then do the keyholes appear at the Lighthouse, the Ruins, the Camp (and a rusted decoy
##     at the Farm).
##  4. Put every key into its own keyhole and a vault rises from the ruins. It holds the
##     Relic of the Three Keys: a rod 200 % better than the best rod in any shop.
##
## State lives in Game.flags["mystery"] so it is saved with the game.

const KEYS: Array[String] = ["sun", "moon", "tide"]
const KEY_NAMES := {"sun": "Sun Key", "moon": "Moon Key", "tide": "Tide Key"}
const KEY_COLORS := {"sun": Color("ffd36a"), "moon": Color("9ab8ff"), "tide": Color("4affd0")}
const REWARD_ROD := "relic_rod"

## Things the riddles ask you to count. The world builders use the same constants, so the
## answers always match what is really standing on the island (the tests check this).
const WINDMILL_SAILS := 4
const RUINS_PILLARS := 9
const MARKET_STALLS := 3

const HERMIT_POS := Vector2(-108, 8)
const VAULT_POS := Vector2(-87.5, -16.5)      # inside the ring of ruin pillars

const STONES := {
	"sun": {
		"name": "Sun Stone", "pos": Vector2(70, -105),
		"question": "I am the Sun Stone. I give my key to those who have watched the windmill turn. How many sails does the windmill at Windmill Farm have?",
		"clue": "Windmill Farm lies east of Driftwood Village. Follow the signpost, then count the sails.",
		"options": ["3", "4", "5", "6"], "value": "4",
	},
	"moon": {
		"name": "Moon Stone", "pos": Vector2(-118, 71),
		"question": "I am the Moon Stone. I give my key to those who have counted the old stones. How many pillars stand in a ring around the glowing stone of the Ancient Ruins?",
		"clue": "The Ancient Ruins are on the hill west of the village. Tall and short pillars all count.",
		"options": ["7", "8", "9", "10"], "value": "9",
	},
	"tide": {
		"name": "Tide Stone", "pos": Vector2(150, 35),
		"question": "I am the Tide Stone. I give my key to those who know where fish are sold. How many stalls stand in Driftwood's Fish Market?",
		"clue": "The Fish Market is the row of coloured stalls in the village plaza. Count the awnings.",
		"options": ["2", "3", "4", "5"], "value": "3",
	},
}

## Where each landmark's keyhole stands (the Farm one is a rusted decoy).
const HOLES := {
	"lighthouse": {"name": "Lighthouse", "pos": Vector2(64, 101), "key": "sun"},
	"ruins": {"name": "Ancient Ruins", "pos": Vector2(-84, -24), "key": "moon"},
	"camp": {"name": "Riverside Camp", "pos": Vector2(127, -73.5), "key": "tide"},
	"farm": {"name": "Windmill Farm", "pos": Vector2(84, 44), "key": ""},
}
const HOLE_ORDER: Array[String] = ["farm", "lighthouse", "camp", "ruins"]

const VERSES := {
	"sun": "The golden key longs for the tower that watches over the sea.",
	"moon": "The silver key sleeps where ancient stones remember the night.",
	"tide": "The tide key rests beside running water and a warm fire.",
}

## How many wrong answers in a row have been given, per stone, and when it speaks again
## (in memory only: restarting the game clears the waiting time).
static var _wrong: Dictionary = {}
static var _locked_until: Dictionary = {}


static func _s() -> Dictionary:
	var m: Dictionary = Game.flags.get("mystery", {})
	if m.is_empty():
		m = {"started": false, "keys": [], "known": [], "placed": [], "vault": false, "done": false}
		Game.flags["mystery"] = m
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


static func has_key(k: String) -> bool:
	return (_s()["keys"] as Array).has(k)


static func key_count() -> int:
	return (_s()["keys"] as Array).size()


static func all_keys() -> bool:
	return key_count() == KEYS.size()


static func knows_place(k: String) -> bool:
	return (_s()["known"] as Array).has(k)


static func doors_open() -> bool:
	return (_s()["known"] as Array).size() == KEYS.size()


static func is_placed(k: String) -> bool:
	return (_s()["placed"] as Array).has(k)


static func placed_count() -> int:
	return (_s()["placed"] as Array).size()


static func vault_open() -> bool:
	return bool(_s()["vault"])


static func done() -> bool:
	return bool(_s()["done"])


## Index of the right option of a stone's question.
static func stone_answer_index(k: String) -> int:
	var st: Dictionary = STONES[k]
	return (st["options"] as Array).find(st["value"])


static func seconds_locked(k: String) -> int:
	var until: float = float(_locked_until.get(k, 0.0))
	return maxi(0, int(ceilf(until - Time.get_ticks_msec() / 1000.0)))


## Answer a rune stone. Returns {"ok": bool, "text": String}.
static func answer_stone(k: String, idx: int) -> Dictionary:
	if not STONES.has(k):
		return {"ok": false, "text": ""}
	begin()
	if has_key(k):
		return {"ok": true, "text": "You already hold the %s." % KEY_NAMES[k]}
	var wait := seconds_locked(k)
	if wait > 0:
		return {"ok": false, "text": "The stone is silent. Think, then try again in %d s." % wait}
	if idx == stone_answer_index(k):
		(_s()["keys"] as Array).append(k)
		_wrong[k] = 0
		Sfx.play("coin")
		Game.items_changed.emit()
		var msg := "The stone glows and gives you the %s!" % KEY_NAMES[k]
		if all_keys():
			msg += " You hold all three keys - go back to Hermit Orrin."
		Game.notify.emit(msg, "rare")
		return {"ok": true, "text": msg}
	var n := int(_wrong.get(k, 0)) + 1
	_wrong[k] = n
	var lock := 8.0 * minf(float(n), 5.0)
	_locked_until[k] = Time.get_ticks_msec() / 1000.0 + lock
	return {"ok": false, "text": "Wrong answer. The stone dims for %d seconds. Look around the island again." % int(lock)}


## Hermit's verse for a key: options are the four landmarks.
static func hermit_options() -> Array:
	var out: Array = []
	for id in HOLE_ORDER:
		out.append(HOLES[id]["name"])
	return out


static func hermit_answer_index(k: String) -> int:
	for i in HOLE_ORDER.size():
		if HOLES[HOLE_ORDER[i]]["key"] == k:
			return i
	return -1


static func answer_hermit(k: String, idx: int) -> Dictionary:
	if not all_keys():
		return {"ok": false, "text": "Bring me all three keys first."}
	if knows_place(k):
		return {"ok": true, "text": "You already understood that verse."}
	if idx == hermit_answer_index(k):
		(_s()["known"] as Array).append(k)
		Sfx.play("coin")
		Game.items_changed.emit()
		var msg := "Yes... the %s belongs at the %s." % [KEY_NAMES[k], HOLES[HOLE_ORDER[idx]]["name"]]
		if doors_open():
			msg += " The three hidden keyholes have appeared!"
		Game.notify.emit(msg, "rare")
		return {"ok": true, "text": msg}
	return {"ok": false, "text": "No... listen to the verse again."}


## Use the keyhole at a landmark. Returns {"ok": bool, "text": String}.
static func try_place(hole: String) -> Dictionary:
	if not HOLES.has(hole) or not doors_open():
		return {"ok": false, "text": ""}
	var want: String = HOLES[hole]["key"]
	if want == "":
		return {"ok": false, "text": "The lock here is rusted shut. This is not one of the three doors."}
	if is_placed(want):
		return {"ok": true, "text": "The %s already glows in this keyhole." % KEY_NAMES[want]}
	if not has_key(want):
		return {"ok": false, "text": "You do not have the key for this door."}
	(_s()["placed"] as Array).append(want)
	var msg := "The %s turns in the lock!" % KEY_NAMES[want]
	if placed_count() == KEYS.size():
		_s()["vault"] = true
		msg = "All three keys turn. Stone grinds under the Ancient Ruins - a vault has risen!"
	Sfx.play("coin")
	Game.items_changed.emit()
	Game.notify.emit(msg, "rare")
	return {"ok": true, "text": msg}


## Open the vault and take the rod. Returns the toast text ("" if it is not available).
static func claim_reward() -> String:
	if not vault_open() or done():
		return ""
	_s()["done"] = true
	if not Game.owned_rods.has(REWARD_ROD):
		Game.owned_rods.append(REWARD_ROD)
	Game.rod = REWARD_ROD
	Sfx.play("coin")
	Game.equipment_changed.emit()
	Game.items_changed.emit()
	return "You found the %s! It is now your rod." % Data.rods[REWARD_ROD].name


## Positions the mystery places in the world (for tests and clearings).
static func world_points() -> Array:
	var pts: Array = [HERMIT_POS, VAULT_POS]
	for k in STONES:
		pts.append(STONES[k]["pos"])
	for h in HOLES:
		pts.append(HOLES[h]["pos"])
	return pts


## Lines for the journal: [text, done?] per step.
static func journal() -> Array:
	var out: Array = []
	out.append(["Meet Hermit Orrin, west of the Ancient Ruins.", started()])
	for k in KEYS:
		out.append(["%s: %s" % [STONES[k]["name"], ("key found" if has_key(k) else STONES[k]["clue"])], has_key(k)])
	out.append(["Take all three keys to Hermit Orrin and solve his verses.", doors_open()])
	if doors_open():
		for k in KEYS:
			var place: String = HOLES[HOLE_ORDER[hermit_answer_index(k)]]["name"]
			out.append(["%s opens the door at: %s" % [KEY_NAMES[k], place], is_placed(k)])
	out.append(["The vault rises from the Ancient Ruins.", done()])
	return out
