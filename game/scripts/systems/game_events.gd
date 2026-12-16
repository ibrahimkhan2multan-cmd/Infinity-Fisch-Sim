class_name GameEvents
extends RefCounted
## Timed world events (Gold Frenzy and friends). While the game runs, an event starts every few
## minutes, lasts a few minutes, and changes real game numbers:
##
##   gold_frenzy    fish are worth 2x (selling, orders, kitchen, factory: everything uses fish_value)
##   lucky_tide     +400% luck
##   fish_frenzy    bites come ~3x faster (+4 lure)
##   titan_tide     fish are 1.5x heavier
##   xp_surge       all XP x2
##   treasure_rain  every catch also drops coins worth 40% of the fish
##   mutation_storm 4x chance of mutations
##   twin_shoals    35% of catches bring a second identical-species fish
##   calm_waters    +0.25 control and resilience (easier reeling)
##   bait_bonanza   bait is not used up
##
## The state lives in Game.flags["events"] (saved). Times are unix seconds, so an event that ends
## while you are away is simply over when you come back. Only one event runs at a time.

const FIRST_DELAY := 120.0
const GAP_MIN := 240.0
const GAP_MAX := 480.0

## id -> [name, colour, how long (s), weight, short effect text, description]
const DEFS := {
	"gold_frenzy": ["Gold Frenzy", Color("ffd24a"), 240.0, 3.0, "Fish worth 2x", "Every fish is worth double: at the market, to customers, in the kitchen and in the factory."],
	"lucky_tide": ["Lucky Tide", Color("7affc8"), 240.0, 3.0, "Luck +400%", "The tide brings luck: rare fish bite far more often."],
	"fish_frenzy": ["Fish Frenzy", Color("5ac8ff"), 240.0, 3.0, "Bites ~3x faster", "The water boils with hungry fish: you wait about a third as long for a bite."],
	"titan_tide": ["Titan Tide", Color("ff9a5a"), 240.0, 2.0, "Fish 1.5x heavier", "Giants swim in. Every fish you catch is 50% heavier (and worth more)."],
	"xp_surge": ["XP Surge", Color("b08aff"), 300.0, 2.0, "XP x2", "All the XP you earn is doubled."],
	"treasure_rain": ["Treasure Rain", Color("ffe08a"), 240.0, 2.0, "Catch = +40% coins", "Coins wash up with every catch: a bonus of 40% of the fish's value."],
	"mutation_storm": ["Mutation Storm", Color("ff6ad0"), 240.0, 2.0, "Mutations x4", "Strange energy in the water: mutated fish are four times as common."],
	"twin_shoals": ["Twin Shoals", Color("9aff6a"), 240.0, 2.0, "35% twin catch", "Fish swim in pairs: 35% of catches bring a second fish of the same kind."],
	"calm_waters": ["Calm Waters", Color("a0d8ff"), 300.0, 2.0, "Easier reeling", "The sea is still: +0.25 control and line strength while reeling."],
	"bait_bonanza": ["Bait Bonanza", Color("ffb06a"), 300.0, 2.0, "Bait is free", "The fish are not picky: your bait is not used up."],
}
const IDS: Array[String] = ["gold_frenzy", "lucky_tide", "fish_frenzy", "titan_tide", "xp_surge", "treasure_rain", "mutation_storm", "twin_shoals", "calm_waters", "bait_bonanza"]

const SELL_MULT := 2.0
const LUCK_ADD := 4.0
const LURE_ADD := 4.0
const WEIGHT_MULT := 1.5
const XP_MULT := 2.0
const TREASURE_FRAC := 0.4
const MUTATION_ADD := 3.0
const TWIN_CHANCE := 0.35
const CALM_ADD := 0.25

## Tests switch the random scheduling off (the end-to-end run must not be disturbed).
static var enabled := true


static func _s() -> Dictionary:
	var m: Dictionary = Game.flags.get("events", {})
	if m.is_empty():
		m = {"id": "", "until": 0.0, "next": 0.0, "last": "", "count": {}}
		Game.flags["events"] = m
	return m


## The running event's id, or "" when none is running.
static func active() -> String:
	var m := _s()
	var id: String = m["id"]
	if id != "" and Util.now() < float(m["until"]):
		return id
	return ""


static func time_left() -> float:
	return maxf(0.0, float(_s()["until"]) - Util.now()) if active() != "" else 0.0


static func name_of(id: String) -> String:
	return String(DEFS[id][0]) if DEFS.has(id) else ""


static func effect_of(id: String) -> String:
	return String(DEFS[id][4]) if DEFS.has(id) else ""


static func color_of(id: String) -> Color:
	return DEFS[id][1] if DEFS.has(id) else Color.WHITE


static func count_of(id: String) -> int:
	return int((_s()["count"] as Dictionary).get(id, 0))


static func seconds_to_next() -> float:
	var m := _s()
	if active() != "":
		return 0.0
	return maxf(0.0, float(m["next"]) - Util.now())


## Starts an event now. `seconds` < 0 uses the event's own length.
static func start(id: String, seconds := -1.0) -> bool:
	if not DEFS.has(id):
		return false
	var m := _s()
	var dur: float = seconds if seconds > 0.0 else float(DEFS[id][2])
	m["id"] = id
	m["until"] = Util.now() + dur
	m["last"] = id
	var cnt: Dictionary = m["count"]
	cnt[id] = int(cnt.get(id, 0)) + 1
	Sfx.play("level_up")
	Game.notify.emit("EVENT: %s! %s for %d minutes." % [name_of(id), effect_of(id), int(round(dur / 60.0))], "rare")
	Game.items_changed.emit()
	return true


## Ends the running event (if any) and schedules the next one.
static func stop(reschedule := true) -> void:
	var m := _s()
	var id: String = m["id"]
	if id == "":
		return
	m["id"] = ""
	m["until"] = 0.0
	if reschedule:
		m["next"] = Util.now() + randf_range(GAP_MIN, GAP_MAX)
	Game.notify.emit("%s has ended." % name_of(id), "info")
	Game.items_changed.emit()


static func pick(rng: RandomNumberGenerator = null) -> String:
	var last: String = _s()["last"]
	var total := 0.0
	for id in IDS:
		if id != last:
			total += float(DEFS[id][3])
	var r := (rng.randf() if rng else randf()) * total
	for id in IDS:
		if id == last:
			continue
		r -= float(DEFS[id][3])
		if r <= 0.0:
			return id
	return IDS[0]


## Called from Clock every frame while the game runs.
static func tick(_dt: float) -> void:
	if not enabled:
		return
	var m := _s()
	var now := Util.now()
	var id: String = m["id"]
	if id != "":
		if now >= float(m["until"]):
			stop()
		return
	if float(m["next"]) <= 0.0:
		m["next"] = now + FIRST_DELAY
		return
	if now >= float(m["next"]):
		start(pick())


# ---- effects ----------------------------------------------------------------

static func sell_mult() -> float:
	return SELL_MULT if active() == "gold_frenzy" else 1.0


static func luck_add() -> float:
	return LUCK_ADD if active() == "lucky_tide" else 0.0


static func lure_add() -> float:
	return LURE_ADD if active() == "fish_frenzy" else 0.0


static func weight_mult() -> float:
	return WEIGHT_MULT if active() == "titan_tide" else 1.0


static func xp_mult() -> float:
	return XP_MULT if active() == "xp_surge" else 1.0


static func mutation_add() -> float:
	return MUTATION_ADD if active() == "mutation_storm" else 0.0


static func control_add() -> float:
	return CALM_ADD if active() == "calm_waters" else 0.0


static func free_bait() -> bool:
	return active() == "bait_bonanza"


## Extras for one successful catch: Treasure Rain coins and Twin Shoals' second fish.
## Returns {"coins": int, "twin": Dictionary (a new fish, or empty)}. Applies the coins.
static func on_catch(f: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	var out := {"coins": 0, "twin": {}}
	var id := active()
	if id == "treasure_rain":
		var coins := int(round(float(FishLogic.fish_value(f)) * TREASURE_FRAC))
		if coins > 0:
			Game.add_money(coins)
			out["coins"] = coins
	# a second fish: Twin Shoals (35%) and the Atlantean Tidal Net (6% per rank) stack
	var chance := Atlantis.twin_chance() + (TWIN_CHANCE if id == "twin_shoals" else 0.0)
	if chance > 0.0:
		var roll := rng.randf() if rng else randf()
		if roll < chance:
			var twin := FishLogic.make_fish(str(f["sp"]), float(f["w"]) * 0.9, str(f.get("mut", "")))
			out["twin"] = twin
	return out
