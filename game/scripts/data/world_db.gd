class_name WorldDB
extends RefCounted
## Fishing locations (permits) and business upgrades.

static func build_locations() -> Dictionary:
	var rows: Array = [
		["cove", "Driftwood Cove", ["shore"], 1, 0, "Calm shallows around the home village. Free to fish."],
		["mirror_lake", "Mirror Lake & Silverrun River", ["lake", "river"], 3, 60, "Fresh water north of the village."],
		["open_sea", "Open Sea", ["ocean"], 6, 250, "Deep blue water beyond the shallows."],
		["mangrove", "Mangrove Bog", ["swamp"], 9, 500, "Murky island waters reachable by ferry."],
		["coral_atoll", "Coral Atoll", ["reef"], 11, 900, "Sunlit tropical reef reachable by ferry."],
		["frostfin", "Frostfin Isle", ["arctic"], 13, 1500, "Icy island waters reachable by ferry."],
		["abyss", "Abyss Trench", ["deep"], 18, 4000, "The deepest water. Ferry to the trench platform."],
		["ember_isle", "Ember Isle", ["ember"], 22, 9000, "Warm, glowing waters around a sleeping volcano."],
		["blossom_isle", "Blossom Isle", ["blossom"], 26, 10000, "A huge island of cherry blossom, red gates and a pagoda hill."],
		["crystal_isle", "Crystal Isle", ["crystal"], 30, 11500, "Glowing crystal spires and jewel-bright water."],
		["starfall_isle", "Starfall Isle", ["starfall"], 34, 13000, "A marble temple island where the stars fall into the sea."],
		["stormbreak_isle", "Stormbreak Isle", ["storm"], 36, 15000, "A black rock crowned with lightning rods. The sea here never calms."],
		["sunscar_dunes", "Sunscar Dunes", ["dune"], 37, 17000, "Golden dunes, a buried sun temple and a lagoon that glitters like a mirage."],
		["wraith_isle", "Wraith Isle", ["ghost"], 38, 19000, "A fog-wrapped island of ghost lanterns and a drowned graveyard."],
		["emerald_canopy", "Emerald Canopy", ["jungle"], 39, 21000, "A jungle island with a giant world tree and a ruined jade temple."],
		["cloudreach_isle", "Cloudreach Isle", ["cloud"], 40, 24000, "A white island above the haze, ringed with floating stones."],
		["hollowmaw_isle", "Hollowmaw Isle", ["hollow", "hollow_deep"], 30, 100000, "A grey island with a tunnel that goes deep. What lies below is sealed in by the mountain itself."],
		["sunken_atlantis", "Sunken Atlantis", ["atlantis_shallows", "atlantis_ruins", "atlantis_reef", "atlantis_abyss"], 35, 250000, "A drowned city under glass, reached through the Atlantis Portal in the village. Four districts, 32 new fish and Atlantean technology."],
	]
	var out := {}
	for r in rows:
		var l := DataTypes.Location.new()
		l.id = r[0]
		l.name = r[1]
		var ws: Array[String] = []
		for w in r[2]:
			ws.append(str(w))
		l.waters = ws
		l.level_req = r[3]
		l.cost = r[4]
		l.desc = r[5]
		out[l.id] = l
	return out


static func build_upgrades() -> Dictionary:
	var rows: Array = [
		# id, name, desc, max, base_cost, growth, level_req
		["backpack", "Bigger Backpack", "+8 fish slots per level.", 16, 80, 1.45, 1],
		["backpack_xl", "Expedition Pack", "+25 fish slots per level. Big money, big bag.", 8, 40000, 1.7, 22],
		["backpack_cooler", "Ice Cooler", "+60 fish slots per level (a cooler box on your back).", 5, 600000, 1.9, 30],
		["charm_slots", "Charm Belt", "+1 charm you can wear at once per level (3 slots to start, up to 8).", 5, 20000, 2.4, 12],
		["boots", "Light Boots", "+6% walking and running speed per level.", 10, 300, 1.6, 3],
		["swim_fins", "Swim Fins", "+8% swimming speed per level.", 5, 900, 1.75, 8],
		["jump_boots", "Spring Boots", "+6% jump power per level (more height). Reaches the cave ledges.", 10, 1500, 1.7, 4],
		["double_jump", "Air Steps", "Jump again in mid-air (1 extra jump per level).", 2, 25000, 6.0, 12],
		["sprint_training", "Sprint Training", "+5% running speed per level (on top of the boots).", 5, 6000, 1.9, 16],
		["tank_count", "Extra Fish Tank", "Build another tank at the Hatchery.", 5, 400, 1.9, 4],
		["tank_tech", "Tank Technology", "Tanks hold more fish and breed & grow faster.", 5, 600, 1.8, 5],
		["market_stalls", "Market Stall", "More customers can queue at once.", 3, 500, 2.1, 3],
		["factory_lines", "Factory Line", "Process more batches at the same time.", 5, 1200, 1.9, 6],
		["factory_batch", "Bigger Batches", "+2 fish per factory batch.", 5, 1000, 1.8, 6],
		["factory_speed", "Faster Machinery", "Factory lines run 12% faster per level.", 5, 1500, 1.8, 7],
		["warehouse", "Warehouse", "Larger storage for products and assistant catches.", 14, 300, 1.5, 3],
		["kitchen_speed", "Pro Kitchen", "Cooking is 10% faster per level.", 5, 450, 1.7, 4],
		["pier", "Longer Pier", "Extends every pier (village, lake and island docks) 16 m further out, up to 4 times. Deeper water = rarer, better fish.", 4, 500, 1.8, 4],
		["assistants", "Hire Assistant Angler", "Assistants fish for you and fill the dock crate.", 5, 700, 1.9, 5],
		["assistant_skill", "Assistant Training", "Assistants catch faster and better fish.", 5, 1200, 1.8, 7],
	]
	var out := {}
	for r in rows:
		var u := DataTypes.Upgrade.new()
		u.id = r[0]
		u.name = r[1]
		u.desc = r[2]
		u.max_level = r[3]
		u.base_cost = r[4]
		u.growth = r[5]
		u.level_req = r[6]
		out[u.id] = u
	return out


## Every water type in game order (for the collection, assistants and the Luck tab).
const WATER_ORDER: Array[String] = ["shore", "lake", "river", "ocean", "swamp", "reef", "arctic", "deep", "ember",
	"blossom", "crystal", "starfall", "storm", "dune", "ghost", "jungle", "cloud",
	"cave_storm", "cave_dune", "cave_ghost", "cave_jungle", "cave_cloud", "hollow", "hollow_deep",
	"atlantis_shallows", "atlantis_ruins", "atlantis_reef", "atlantis_abyss"]

## The four waters of Sunken Atlantis (the assistants never fish them).
const ATLANTIS_WATERS: Array[String] = ["atlantis_shallows", "atlantis_ruins", "atlantis_reef", "atlantis_abyss"]

## The cave pools (they belong to their island: same permit, but the assistants never fish them).
const CAVE_WATERS: Array[String] = ["cave_storm", "cave_dune", "cave_ghost", "cave_jungle", "cave_cloud"]


## Which location id unlocks a water type.
static func location_for_water(water: String) -> String:
	match water:
		"shore": return "cove"
		"lake", "river": return "mirror_lake"
		"ocean": return "open_sea"
		"swamp": return "mangrove"
		"arctic": return "frostfin"
		"deep": return "abyss"
		"reef": return "coral_atoll"
		"ember": return "ember_isle"
		"blossom": return "blossom_isle"
		"crystal": return "crystal_isle"
		"starfall": return "starfall_isle"
		"storm": return "stormbreak_isle"
		"dune": return "sunscar_dunes"
		"ghost": return "wraith_isle"
		"jungle": return "emerald_canopy"
		"cloud": return "cloudreach_isle"
		"hollow", "hollow_deep": return "hollowmaw_isle"
		"atlantis_shallows", "atlantis_ruins", "atlantis_reef", "atlantis_abyss": return "sunken_atlantis"
		"cave_storm": return "stormbreak_isle"
		"cave_dune": return "sunscar_dunes"
		"cave_ghost": return "wraith_isle"
		"cave_jungle": return "emerald_canopy"
		"cave_cloud": return "cloudreach_isle"
	return "cove"
