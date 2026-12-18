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
	# older saves have no currencies / bounties / boss record yet
	for k in ["pearls", "shards", "bounty_done"]:
		if not m.has(k):
			m[k] = 0
	if not m.has("relics"):
		m["relics"] = {}
	if not m.has("boss"):
		m["boss"] = {"best": 0, "wins": [0, 0, 0], "crown": false, "slot": false}
	if not m.has("bounties"):
		m["bounties"] = []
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


# ==== Currencies: Atlantean Pearls and Relic Shards ==========================================
## Pearls come from every Atlantis catch and from bounties; they buy tide summons and elixirs.
## Relic Shards only come from defeating the Leviathan; they buy permanent Relic upgrades.

const PEARLS_BY_RARITY := [0, 1, 1, 2, 3, 5, 8, 13, 21]   ## index = fish rarity (1-8)


static func pearls() -> int:
	return int(_s()["pearls"])


static func shards() -> int:
	return int(_s()["shards"])


static func add_pearls(n: int) -> void:
	_s()["pearls"] = maxi(0, pearls() + n)
	Game.money_changed.emit(Game.money)


static func add_shards(n: int) -> void:
	_s()["shards"] = maxi(0, shards() + n)
	Game.money_changed.emit(Game.money)


static func spend_pearls(n: int) -> bool:
	if n < 0 or pearls() < n:
		return false
	add_pearls(-n)
	return true


static func spend_shards(n: int) -> bool:
	if n < 0 or shards() < n:
		return false
	add_shards(-n)
	return true


## The water of an Atlantis fish ("" for every other fish).
static func water_of(sp: String) -> String:
	var fs: DataTypes.FishSpecies = Data.fish.get(sp)
	if fs == null:
		return ""
	for w: String in fs.waters:
		if WorldDB.ATLANTIS_WATERS.has(w):
			return w
	return ""


static func pearls_for(f: Dictionary) -> int:
	var w := water_of(str(f.get("sp", "")))
	if w == "":
		return 0
	var fs: DataTypes.FishSpecies = Data.fish[f["sp"]]
	var n: int = PEARLS_BY_RARITY[clampi(fs.rarity, 0, 8)]
	if str(f.get("mut", "")) != "":
		n *= 2
	return n


## Called for every fish landed. Pays pearls and moves the bounties on.
## Returns the pearls earned (0 for fish from anywhere else).
static func on_catch(f: Dictionary) -> int:
	var w := water_of(str(f.get("sp", "")))
	if w == "":
		return 0
	var n := pearls_for(f)
	if n > 0:
		add_pearls(n)
	for b: Dictionary in _bounties():
		if not b["done"] and b["water"] == w:
			b["have"] = mini(int(b["need"]), int(b["have"]) + 1)
			if int(b["have"]) >= int(b["need"]):
				b["done"] = true
				Game.notify.emit("Bounty complete: %s. Claim it at the console." % bounty_text(b), "rare")
	return n


# ---- the bounty board: three contracts ----------------------------------------------------

const BOUNTY_NEED := [3, 6, 10]
const BOUNTY_PEARLS := [20, 60, 150]


static func _bounties() -> Array:
	var m := _s()
	var arr: Array = m["bounties"]
	while arr.size() < 3:
		arr.append(_make_bounty(arr.size()))
	return arr


static func bounties() -> Array:
	return _bounties()


static func _make_bounty(slot: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7001 + int(_s()["bounty_done"]) * 31 + slot * 977
	var w: String = WorldDB.ATLANTIS_WATERS[rng.randi() % WorldDB.ATLANTIS_WATERS.size()]
	return {"water": w, "need": BOUNTY_NEED[slot], "have": 0, "pearls": BOUNTY_PEARLS[slot], "done": false}


static func bounty_text(b: Dictionary) -> String:
	return "Catch %d fish in the %s" % [int(b["need"]), Util.WATER_NAMES.get(b["water"], b["water"])]


## Claims a finished bounty; a new one takes its place. Returns whether it paid out.
static func claim_bounty(slot: int) -> bool:
	var arr := _bounties()
	if slot < 0 or slot >= arr.size() or not arr[slot]["done"]:
		return false
	add_pearls(int(arr[slot]["pearls"]))
	var m := _s()
	m["bounty_done"] = int(m["bounty_done"]) + 1
	arr[slot] = _make_bounty(slot)
	Game.notify.emit("Bounty paid: +%d pearls." % int(BOUNTY_PEARLS[slot]), "good")
	Sfx.play("level_up")
	Game.items_changed.emit()
	return true


# ---- the Pearl Market --------------------------------------------------------------------

const SUMMON_COST := {"gold_frenzy": 120, "treasure_rain": 100, "xp_surge": 90, "titan_tide": 80,
	"twin_shoals": 80, "lucky_tide": 70, "mutation_storm": 70, "fish_frenzy": 60, "calm_waters": 50, "bait_bonanza": 50}

## id -> [name, description, pearls, stat, amount, seconds]
const ELIXIRS := {
	"tonic": ["Pearl Tonic", "+1.0 luck for 15 minutes.", 50, "luck", 1.0, 900.0],
	"brew": ["Reef Brew", "+1.0 lure for 15 minutes.", 40, "lure", 1.0, 900.0],
	"draught": ["Abyssal Draught", "+0.2 control for 15 minutes.", 60, "control", 0.2, 900.0],
}


static func summon_cost(id: String) -> int:
	return int(SUMMON_COST.get(id, 60))


## Pays pearls and starts that world event now. Fails if an event is already running.
static func summon(id: String) -> bool:
	if not GameEvents.DEFS.has(id) or GameEvents.active() != "":
		return false
	if not spend_pearls(summon_cost(id)):
		return false
	GameEvents.start(id)
	return true


static func drink(id: String) -> bool:
	if not ELIXIRS.has(id):
		return false
	var d: Array = ELIXIRS[id]
	if not spend_pearls(int(d[2])):
		return false
	Game.add_buff(str(d[3]), float(d[4]), float(d[5]))
	Game.notify.emit("%s: %s" % [d[0], d[1]], "good")
	Sfx.play("level_up")
	return true


# ---- the Relic Forge (shards, permanent) ------------------------------------------------

## id -> [name, description per rank, costs per rank in shards]
const RELICS := {
	"fortune": ["Abyssal Fortune", "+0.25 luck per rank.", [3, 6, 10, 15]],
	"hoard": ["Leviathan Hoard", "+5% value on every fish you sell per rank.", [2, 4, 6, 9, 12]],
	"harpoon": ["Harpoon Mastery", "+15% damage per rank in the Leviathan battle.", [2, 3, 5, 7, 10]],
	"plating": ["Barnacle Plating", "+15% line strength per rank in the Leviathan battle.", [2, 3, 5, 7, 10]],
}
const RELIC_IDS: Array[String] = ["fortune", "hoard", "harpoon", "plating"]


static func relic_rank(id: String) -> int:
	return int((_s()["relics"] as Dictionary).get(id, 0))


static func relic_max(id: String) -> int:
	return (RELICS[id][2] as Array).size()


static func relic_cost(id: String) -> int:
	var costs: Array = RELICS[id][2]
	return int(costs[mini(relic_rank(id), costs.size() - 1)])


static func buy_relic(id: String) -> bool:
	if not RELICS.has(id) or relic_rank(id) >= relic_max(id):
		return false
	if not spend_shards(relic_cost(id)):
		return false
	(_s()["relics"] as Dictionary)[id] = relic_rank(id) + 1
	Game.notify.emit("%s upgraded to rank %d." % [RELICS[id][0], relic_rank(id)], "rare")
	Sfx.play("level_up")
	Game.items_changed.emit()
	return true


static func relic_luck() -> float:
	return 0.25 * float(relic_rank("fortune"))


static func sell_mult() -> float:
	return 1.0 + 0.05 * float(relic_rank("hoard"))


# ---- the Abyssal Leviathan: progress and rewards -----------------------------------------

const CROWN := "leviathan_crown"

## name, hp, damage per hit, enrage after (s), shards, pearls, money
const TIERS := [
	{"name": "Awakened Leviathan", "hp": 1800.0, "dmg": 16.0, "enrage": 110.0, "shards": 3, "pearls": 150, "money": 500000},
	{"name": "Ancient Leviathan", "hp": 6500.0, "dmg": 22.0, "enrage": 120.0, "shards": 6, "pearls": 500, "money": 3000000},
	{"name": "Primordial Leviathan", "hp": 20000.0, "dmg": 30.0, "enrage": 130.0, "shards": 10, "pearls": 1500, "money": 15000000},
]


static func boss_best() -> int:
	return int((_s()["boss"] as Dictionary)["best"])


## The highest tier you may fight now (1-3): each one opens after beating the one before.
static func boss_unlocked() -> int:
	return mini(3, boss_best() + 1)


static func boss_wins(tier: int) -> int:
	return int(((_s()["boss"] as Dictionary)["wins"] as Array)[tier - 1])


static func has_crown() -> bool:
	return bool((_s()["boss"] as Dictionary)["crown"])


static func bonus_slots() -> int:
	return 1 if bool((_s()["boss"] as Dictionary)["slot"]) else 0


## Pays out a won battle (tier 1-3). Returns what was given.
static func claim_victory(tier: int) -> Dictionary:
	var t: Dictionary = TIERS[tier - 1]
	var boss: Dictionary = _s()["boss"]
	var first: bool = int((boss["wins"] as Array)[tier - 1]) == 0
	(boss["wins"] as Array)[tier - 1] = int((boss["wins"] as Array)[tier - 1]) + 1
	boss["best"] = maxi(int(boss["best"]), tier)
	var out := {"shards": int(t["shards"]), "pearls": int(t["pearls"]), "money": int(t["money"]), "crown": false, "slot": false, "first": first}
	add_shards(int(t["shards"]))
	add_pearls(int(t["pearls"]))
	Game.money += int(t["money"])
	Game.money_changed.emit(Game.money)
	if tier == 2 and first and not Game.charms_owned.has(CROWN):
		Game.charms_owned.append(CROWN)
		if Game.charms_equipped.size() < Game.charm_slots():
			Game.charms_equipped.append(CROWN)
		boss["crown"] = true
		out["crown"] = true
		Game.equipment_changed.emit()
		Game.inventory_changed.emit()
	if tier == 3 and first:
		boss["slot"] = true
		out["slot"] = true
		Game.equipment_changed.emit()
	Game.items_changed.emit()
	return out
