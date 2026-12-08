class_name Hollow
extends RefCounted
## The fourth secret: "The Hollow Seal". Hollowmaw Isle has a tunnel that goes deep. With its
## permit (level 30 and $100,000) you can walk in; a cinematic drops rocks behind you and
## you find yourself in the Hollow Deep, an underground lake with four islands and better
## fish. You cannot leave until you open the Seal:
##
##  1. The Warden (on the arrival island) tells you the mountain sealed itself and that three
##     seal keys lie on the three other islands, each guarded by a stone.
##  2. Tide Stone: count the glowing spires of Tide Isle. Ember Stone: name the colour of the
##     lantern flame on Ember Isle. Echo Stone: give it a fish caught in the Hollow Deep.
##     Wrong answers make a stone dim for a while (nothing is lost).
##  3. With all three keys the Warden gives you a verse that says in which order they go on the
##     Seal. A wrong order drops them back into your bag.
##  4. The right order breaks the Seal: the rocks crumble, the way out opens and the Rod of the
##     Hollow God (20x the luck, lure and size of the best rod any shop sells) appears.
##
## State lives in Game.flags["hollow"], so it is saved with the game. Once the Seal is open it
## stays open: you can walk in and out of the tunnel whenever you like.

const PERMIT := "hollowmaw_isle"
const KEYS: Array[String] = ["tide", "ember", "echo"]
const KEY_NAMES := {"tide": "Tide Key", "ember": "Ember Key", "echo": "Echo Key"}
const KEY_COLORS := {"tide": Color("5ac8ff"), "ember": Color("ff6a3a"), "echo": Color("c08aff")}
## The order the keys go on the Seal (the verse hints at it).
const ORDER: Array[String] = ["echo", "tide", "ember"]
const REWARD_ROD := "god_rod"

## Things the questions ask about. The realm builder makes exactly this many / this colour.
const TIDE_SPIRES := 6
const EMBER_FLAME := "violet"
const EMBER_FLAME_COLOR := Color("b060ff")

const WARDEN_POS := Vector2(-9, 1553)          ## on the arrival island
const SEAL_POS := Vector2(0, 1582)             ## the sealed tunnel, south rim of the arrival island
const CHEST_POS := Vector2(8, 1575)            ## the God Rod chest, beside the Seal
const ARRIVAL_POS := Vector2(0, 1561)          ## where the cinematic drops you
const EXIT_PROMPT := "Leave through the tunnel"

const STONES := {
	"tide": {
		"name": "Tide Stone", "island": "Tide Isle (west)", "pos": Vector2(-58, 1490), "kind": "choose",
		"question": "I am the Tide Stone. I give my key to those who have looked at the water's edge of my island. How many glowing spires ring Tide Isle?",
		"clue": "Tide Isle is the island to the west. The glowing blue spires stand in a ring around its middle. Count them all.",
		"options": ["4", "5", "6", "7"], "value": "6",
	},
	"ember": {
		"name": "Ember Stone", "island": "Ember Isle (east)", "pos": Vector2(58, 1490), "kind": "choose",
		"question": "I am the Ember Stone. I give my key to those who have seen my island's fire. What colour is the flame in the great lantern on Ember Isle?",
		"clue": "Ember Isle is the island to the east. A great brazier stands at its centre; look at the colour of its flame.",
		"options": ["red", "green", "violet", "white"], "value": "violet",
	},
	"echo": {
		"name": "Echo Stone", "island": "Echo Isle (north)", "pos": Vector2(0, 1436), "kind": "offer",
		"question": "I am the Echo Stone. I do not ask questions, I ask for a gift: bring me a fish caught in the Hollow Deep and I will answer with my key.",
		"clue": "Echo Isle is the island to the north. Fish in the lake with a rod (any island will do), then offer one fish from the Deep to the stone.",
		"options": [], "value": "",
	},
}

const VERSE := "First the voice that answers itself, then the water that remembers, and last the fire that never burns."

static var _wrong: Dictionary = {}
static var _locked_until: Dictionary = {}


static func _s() -> Dictionary:
	var m: Dictionary = Game.flags.get("hollow", {})
	if m.is_empty():
		m = {"entered": false, "inside": false, "started": false, "keys": [], "placed": [], "open": false, "done": false}
		Game.flags["hollow"] = m
	return m


static func reset_waits() -> void:
	_wrong.clear()
	_locked_until.clear()


# ---- the tunnel ----------------------------------------------------------------------

## Direction from Hollowmaw Isle's centre towards the pier (the way the ferry arrives).
static func home_dir() -> Vector2:
	return (Vector2(-20, 100) - Terrain.extra_center("hollow")).normalized()


## The tunnel mouth: on the side of the island away from the pier.
static func mouth_pos() -> Vector2:
	return Terrain.extra_center("hollow") - home_dir() * 30.0


## Where you stand in front of the tunnel (and where you come out).
static func mouth_front() -> Vector2:
	return mouth_pos() + home_dir() * 9.0


static func has_permit() -> bool:
	return Game.has_permit(PERMIT)


static func entered() -> bool:
	return bool(_s()["entered"])


static func inside() -> bool:
	return bool(_s()["inside"])


## Is the player locked inside (inside the Deep and the Seal is still shut)?
static func trapped() -> bool:
	return inside() and not seal_open()


static func started() -> bool:
	return bool(_s()["started"])


static func enter() -> void:
	var m := _s()
	m["entered"] = true
	m["inside"] = true
	m["started"] = true
	Game.items_changed.emit()


## Leaves the Deep. Only possible once the Seal is open. Returns whether it worked.
static func leave() -> bool:
	if not seal_open():
		return false
	_s()["inside"] = false
	Game.items_changed.emit()
	return true


# ---- keys, stones, seal --------------------------------------------------------------

static func has_key(k: String) -> bool:
	return (_s()["keys"] as Array).has(k)


static func key_count() -> int:
	return (_s()["keys"] as Array).size()


static func all_keys() -> bool:
	return key_count() == KEYS.size()


static func placed_list() -> Array:
	return (_s()["placed"] as Array).duplicate()


static func placed_count() -> int:
	return (_s()["placed"] as Array).size()


static func seal_open() -> bool:
	return bool(_s()["open"])


static func done() -> bool:
	return bool(_s()["done"])


static func stone_answer_index(k: String) -> int:
	var st: Dictionary = STONES[k]
	return (st["options"] as Array).find(st["value"])


static func seconds_locked(k: String) -> int:
	var until: float = float(_locked_until.get(k, 0.0))
	return maxi(0, int(ceilf(until - Time.get_ticks_msec() / 1000.0)))


static func _give_key(k: String) -> String:
	(_s()["keys"] as Array).append(k)
	_wrong[k] = 0
	Sfx.play("coin")
	Game.items_changed.emit()
	var msg := "The stone glows and gives you the %s!" % KEY_NAMES[k]
	if all_keys():
		msg += " You hold all three keys - show them to the Warden."
	Game.notify.emit(msg, "rare")
	return msg


## Answer a question stone (Tide, Ember). Returns {"ok": bool, "text": String}.
static func answer_stone(k: String, idx: int) -> Dictionary:
	if not STONES.has(k) or STONES[k]["kind"] != "choose":
		return {"ok": false, "text": ""}
	if has_key(k):
		return {"ok": true, "text": "You already hold the %s." % KEY_NAMES[k]}
	var wait := seconds_locked(k)
	if wait > 0:
		return {"ok": false, "text": "The stone is silent. Think, then try again in %d s." % wait}
	if idx == stone_answer_index(k):
		return {"ok": true, "text": _give_key(k)}
	var n := int(_wrong.get(k, 0)) + 1
	_wrong[k] = n
	var lock := 8.0 * minf(float(n), 5.0)
	_locked_until[k] = Time.get_ticks_msec() / 1000.0 + lock
	return {"ok": false, "text": "Wrong answer. The stone dims for %d seconds. Go and look at the island again." % int(lock)}


## uid of the cheapest fish in the bag that was caught in the Hollow Deep, or -1.
static func offerable_fish() -> int:
	var best := -1
	var best_price := 1 << 60
	for f: Dictionary in Game.fish:
		var sp: DataTypes.FishSpecies = Data.fish.get(str(f.get("sp", "")))
		if sp != null and sp.waters.has("hollow_deep") and sp.price < best_price:
			best_price = sp.price
			best = int(f.get("uid", -1))
	return best


## The Echo Stone: give it a fish from the Deep. Returns {"ok": bool, "text": String}.
static func offer_fish() -> Dictionary:
	if has_key("echo"):
		return {"ok": true, "text": "You already hold the %s." % KEY_NAMES["echo"]}
	var uid := offerable_fish()
	if uid < 0:
		return {"ok": false, "text": "You have no fish from the Hollow Deep. Cast a line into the lake and bring me one."}
	var f := Game.remove_fish(uid)
	var sp: DataTypes.FishSpecies = Data.fish.get(str(f.get("sp", "")))
	var msg := "The stone swallows your %s. " % (sp.name if sp != null else "fish") + _give_key("echo")
	return {"ok": true, "text": msg}


## Put a key on the Seal. Returns {"ok": bool, "text": String}.
static func place_key(k: String) -> Dictionary:
	if not KEYS.has(k):
		return {"ok": false, "text": ""}
	if not all_keys():
		return {"ok": false, "text": "The Seal does not move. You need all three keys first."}
	if seal_open():
		return {"ok": true, "text": "The Seal is already broken."}
	var placed: Array = _s()["placed"]
	if placed.has(k):
		return {"ok": true, "text": "The %s already glows in the Seal." % KEY_NAMES[k]}
	if k == ORDER[placed.size()]:
		placed.append(k)
		Sfx.play("coin")
		var msg := "The %s sinks into the Seal and shines." % KEY_NAMES[k]
		if placed.size() == ORDER.size():
			_s()["open"] = true
			msg = "The three keys sing together. The Seal cracks, the rocks fall away - the tunnel is open, and a chest rises from the stone!"
			Game.notify.emit(msg, "rare")
		Game.items_changed.emit()
		return {"ok": true, "text": msg}
	placed.clear()
	Sfx.play("error")
	Game.items_changed.emit()
	return {"ok": false, "text": "The Seal groans and the keys fall back into your bag. The order was wrong - ask the Warden for the verse again."}


## Take the rod from the open chest. Returns the toast text ("" if not available).
static func claim_reward() -> String:
	if not seal_open() or done():
		return ""
	_s()["done"] = true
	if not Game.owned_rods.has(REWARD_ROD):
		Game.owned_rods.append(REWARD_ROD)
	Game.rod = REWARD_ROD
	Sfx.play("level_up")
	Game.equipment_changed.emit()
	Game.items_changed.emit()
	return "The %s is yours - 20x the luck, lure and size of the best rod you can buy. It is now your rod." % Data.rods[REWARD_ROD].name


## Positions the mystery places in the realm (for tests).
static func world_points() -> Array:
	var pts: Array = [WARDEN_POS, SEAL_POS, CHEST_POS, ARRIVAL_POS]
	for k in STONES:
		pts.append(STONES[k]["pos"])
	return pts


## Lines for the journal: [text, done?] per step.
static func journal() -> Array:
	var out: Array = []
	out.append(["Enter the tunnel on Hollowmaw Isle (permit: level 30 and $100,000).", entered()])
	out.append(["Speak to the Warden on the arrival island of the Hollow Deep.", started() and entered()])
	for k in KEYS:
		var st: Dictionary = STONES[k]
		out.append(["%s on %s: %s" % [st["name"], st["island"], ("key found" if has_key(k) else st["clue"])], has_key(k)])
	out.append(["Take all three keys back to the Warden and learn the order.", all_keys()])
	if all_keys():
		out.append(["Place the keys on the Seal at the tunnel in the right order.", seal_open()])
	out.append(["Open the chest and take the Rod of the Hollow God.", done()])
	return out
