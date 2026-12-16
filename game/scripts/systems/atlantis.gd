class_name Atlantis
extends RefCounted
## Sunken Atlantis: a drowned city under a glass dome, reached through the Atlantis Portal in
## the village (permit "sunken_atlantis": level 35 and $250,000 from the Fishing Guild).
##
## * Four districts (see Terrain.ATL_ZONES), each with its own water and 8 new fish.
## * You can go back through the return portal on Lantern Plaza whenever you like.
## * The Archivist on Lantern Plaza sells Atlantean Technology: six upgrades with five ranks
##   each, paid with money. They are permanent (a rebirth keeps them).
##
## State lives in Game.flags["atlantis"] = {entered, inside, tech{id: rank}}, so it is saved.

const PERMIT := "sunken_atlantis"
const MAX_RANK := 5
const PORTAL_POS := Vector2(40, 66)             ## the portal arch in Driftwood Village
const ARRIVAL_POS := Vector2(0, 2068)           ## where the portal drops you (Lantern Plaza)
const RETURN_POS := Vector2(0, 2096)            ## the return portal, south edge of the plaza
const ARCHIVIST_POS := Vector2(-9, 2070)
const CONSOLE_POS := Vector2(-9, 2073)

## id -> [name, description (per rank), base cost, cost growth]
const TECH := {
	"sonar": ["Sonar Array", "+0.30 lure per rank: fish find your hook much faster.", 150000, 2.1],
	"lens": ["Depth Lens", "+0.15 luck per rank: rarer fish come up.", 200000, 2.2],
	"winch": ["Pressure Winch", "+0.06 line resilience per rank (the line forgives mistakes).", 180000, 2.1],
	"net": ["Tidal Net", "+6% chance per rank that a second fish (a twin) is caught with every fish.", 300000, 2.3],
	"bubble": ["Cargo Bubble", "+40 fish slots in your bag per rank.", 120000, 2.0],
	"drive": ["Aqua Drive", "+10% swimming speed per rank.", 100000, 2.0],
}
const IDS: Array[String] = ["sonar", "lens", "winch", "net", "bubble", "drive"]

const LURE_PER_RANK := 0.30
const LUCK_PER_RANK := 0.15
const RESILIENCE_PER_RANK := 0.06
const TWIN_PER_RANK := 0.06
const SLOTS_PER_RANK := 40
const SWIM_PER_RANK := 0.10


static func _s() -> Dictionary:
	var m: Dictionary = Game.flags.get("atlantis", {})
	if m.is_empty():
		m = {"entered": false, "inside": false, "tech": {}}
		Game.flags["atlantis"] = m
	return m


static func has_permit() -> bool:
	return Game.has_permit(PERMIT)


static func entered() -> bool:
	return bool(_s()["entered"])


static func inside() -> bool:
	return bool(_s()["inside"])


static func enter() -> void:
	var m := _s()
	m["entered"] = true
	m["inside"] = true
	Game.items_changed.emit()


static func leave() -> void:
	_s()["inside"] = false
	Game.items_changed.emit()


# ---- technology ----------------------------------------------------------------------

static func rank(id: String) -> int:
	return int((_s()["tech"] as Dictionary).get(id, 0))


static func cost_at(id: String) -> int:
	var d: Array = TECH[id]
	return int(round(float(d[2]) * pow(float(d[3]), float(rank(id)))))


static func can_buy(id: String) -> bool:
	return TECH.has(id) and rank(id) < MAX_RANK and Game.money >= cost_at(id)


## Buys the next rank. Returns whether it worked.
static func buy(id: String) -> bool:
	if not TECH.has(id) or rank(id) >= MAX_RANK:
		return false
	if not Game.spend(cost_at(id)):
		return false
	(_s()["tech"] as Dictionary)[id] = rank(id) + 1
	Game.notify.emit("%s upgraded to rank %d." % [TECH[id][0], rank(id)], "rare")
	Sfx.play("level_up")
	Game.items_changed.emit()
	return true


static func lure_add() -> float:
	return LURE_PER_RANK * float(rank("sonar"))


static func luck_add() -> float:
	return LUCK_PER_RANK * float(rank("lens"))


static func resilience_add() -> float:
	return RESILIENCE_PER_RANK * float(rank("winch"))


static func twin_chance() -> float:
	return TWIN_PER_RANK * float(rank("net"))


static func bag_slots() -> int:
	return SLOTS_PER_RANK * rank("bubble")


static func swim_mult() -> float:
	return 1.0 + SWIM_PER_RANK * float(rank("drive"))
