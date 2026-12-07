class_name CaveDB
extends RefCounted
## The five caves, one on each outer island (built by CaveBuilder). Each has a fishing pool
## with its own 8 fish, and a treasure chest on a high ledge that only a good jump reaches.
## The chest holds a rod and a charm that exist nowhere else.

## island id, cave name, light colour, ledge height (m), rod id, charm id, how to reach it
const ROWS := [
	["storm", "Thunder Grotto", "6ab8ff", 2.2, "thunderbolt_rod", "stormglass", "Needs Spring Boots level 5."],
	["dune", "Scarab Tomb", "ffc84a", 3.0, "sunspear_rod", "scarab_amulet", "Needs Spring Boots level 8."],
	["ghost", "Catacomb Pool", "7affc8", 3.4, "wraithlight_rod", "soul_lantern", "Needs Spring Boots level 10 (or Air Steps with some Spring Boots)."],
	["jungle", "Root Cavern", "7aff6a", 5.0, "worldroot_rod", "jade_idol", "Needs an extra mid-air jump (Air Steps 1) and Spring Boots level 8."],
	["cloud", "Sky Cavern", "d8ecff", 7.0, "aether_rod", "cloudheart", "Needs two extra mid-air jumps (Air Steps 2) and Spring Boots level 6."],
]


static func ids() -> Array:
	var out: Array = []
	for r in ROWS:
		out.append(r[0])
	return out


static func row(island: String) -> Array:
	for r in ROWS:
		if r[0] == island:
			return r
	return []


static func chest_id(island: String) -> String:
	return "k_" + island


static func water(island: String) -> String:
	return "cave_" + island


static func opened(island: String) -> bool:
	return Game.chest_is_open(chest_id(island))
