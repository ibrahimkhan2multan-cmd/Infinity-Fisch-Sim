class_name GearDB
extends RefCounted
## Fishing rods and baits.

static func build_rods() -> Dictionary:
	var rows: Array = [
		# id, name, price, level, luck, lure, control, resilience, range, size_bonus, colour, desc
		["twig_rod", "Twig Rod", 0, 1, 0.00, 1.00, 0.30, 0.10, 16.0, 0.00, "8b5a2b", "A bendy stick with string. Everyone starts somewhere."],
		["driftwood_rod", "Driftwood Pole", 60, 2, 0.07, 1.07, 0.33, 0.12, 18.0, 0.015, "b59a6e", "Sun-bleached and sturdier than it looks."],
		["bamboo_rod", "Bamboo Rod", 120, 2, 0.15, 1.15, 0.37, 0.15, 20.0, 0.03, "c9b46a", "Light, springy and surprisingly good."],
		["willow_rod", "Willow Whip", 250, 3, 0.22, 1.22, 0.40, 0.20, 22.0, 0.045, "7fa06a", "Supple lakeside wood that loves a quiet morning."],
		["fiberglass_rod", "Fiberglass Rod", 400, 4, 0.30, 1.30, 0.44, 0.25, 24.0, 0.06, "3fa7a0", "Dependable all-round rod for serious anglers."],
		["surf_rod", "Surfcaster", 800, 5, 0.45, 1.40, 0.48, 0.30, 26.0, 0.08, "e0c15a", "A long steel-tipped rod for launching casts past the breakers."],
		["carbon_rod", "Carbon Pro Rod", 1500, 7, 0.60, 1.50, 0.52, 0.35, 28.0, 0.10, "30343b", "Stiff, strong and sensitive. A real step up."],
		["root_rod", "Mangrove Rootrod", 2800, 8, 0.75, 1.60, 0.55, 0.40, 31.0, 0.12, "6b4a2a", "Carved from a bog root. Tough as the swamp itself."],
		["reef_rod", "Reef Hunter", 5000, 10, 0.90, 1.70, 0.58, 0.45, 34.0, 0.14, "ff7a59", "Built to reach the open sea and haul big fish."],
		["coral_rod", "Coral Siren", 9000, 12, 1.10, 1.80, 0.61, 0.50, 36.0, 0.16, "ff9ad0", "Singing coral threads that fish cannot resist."],
		["frost_rod", "Frost Caster", 14000, 14, 1.30, 1.90, 0.64, 0.55, 38.0, 0.18, "9ad6ff", "Never freezes. Fine control in any water."],
		["storm_rod", "Storm Caller", 24000, 16, 1.55, 2.00, 0.67, 0.60, 40.0, 0.21, "5a6fd0", "Crackles with static. Fish bite harder in a storm."],
		["abyss_rod", "Abyss Reaper", 40000, 18, 1.80, 2.10, 0.70, 0.65, 42.0, 0.24, "6a3aa8", "Forged for monsters from the trench."],
		["tide_rod", "Tidewarden", 60000, 20, 2.00, 2.20, 0.73, 0.70, 44.0, 0.27, "2fd0b8", "Blessed by the tides. Calm in the roughest water."],
		["ember_rod", "Ember Drake", 95000, 22, 2.20, 2.30, 0.75, 0.74, 46.0, 0.29, "ff5a2a", "Hot as the volcano that made it."],
		["infinity_rod", "Golden Infinity Rod", 150000, 25, 2.50, 2.50, 0.78, 0.80, 48.0, 0.32, "ffcf3a", "A golden rod. Legends bite for this one."],
		# Beyond the Golden Infinity: rods for the late islands (Blossom, Crystal, Starfall).
		["blossom_rod", "Blossom Lance", 240000, 27, 3.00, 2.65, 0.81, 0.83, 48.0, 0.38, "ff9ac8", "Cherry-wood and silk thread. Petals drift around the line."],
		["prism_rod", "Prism Spire", 360000, 30, 3.50, 2.80, 0.84, 0.86, 48.0, 0.45, "8ae8ff", "A shard of living crystal that bends the light and the fish."],
		["starlance_rod", "Starfall Lance", 520000, 33, 4.10, 2.95, 0.87, 0.89, 48.0, 0.53, "ffe27a", "Forged from a fallen star. Mythic fish feel it from afar."],
		["nova_rod", "Nova Caster", 780000, 36, 4.80, 3.10, 0.90, 0.92, 48.0, 0.62, "ffb0ff", "It burns like a young star. Celestial fish rise to meet it."],
		["cosmos_rod", "Cosmos Weaver", 1200000, 39, 5.60, 3.25, 0.93, 0.95, 48.0, 0.75, "b9a2ff", "The last rod. It fishes the spaces between the stars."],
	]
	var out := {}
	for r in rows:
		var rod := DataTypes.Rod.new()
		rod.id = r[0]
		rod.name = r[1]
		rod.price = r[2]
		rod.level_req = r[3]
		rod.luck = r[4]
		rod.lure = r[5]
		rod.control = r[6]
		rod.resilience = r[7]
		rod.cast_range = r[8]
		rod.size_bonus = r[9]
		rod.color = Color(r[10])
		rod.desc = r[11]
		out[rod.id] = rod
	var shop := out.duplicate()   # only the rods that are sold; the secret rods are measured against these
	out["relic_rod"] = _relic_rod(shop)
	out["regalia_rod"] = _regalia_rod(shop)
	out["god_rod"] = _god_rod(shop)
	for r in CAVE_RODS:
		var cr := DataTypes.Rod.new()
		cr.id = r[0]
		cr.name = r[1]
		cr.price = 99999999
		cr.level_req = 1
		cr.secret = true
		cr.luck = r[2]
		cr.lure = r[3]
		cr.size_bonus = r[4]
		cr.control = r[5]
		cr.resilience = r[6]
		cr.cast_range = MAX_CAST_RANGE
		cr.color = Color(r[7])
		cr.desc = r[8]
		out[cr.id] = cr
	return out


## The rods found in the cave chests (not sold anywhere): better than any shop rod, far below
## the Relic (3x) and the Regalia (6x). id, name, luck, lure, size, control, resilience, colour, desc
const CAVE_RODS := [
	["thunderbolt_rod", "Thunderbolt", 6.0, 3.35, 3.4, 0.94, 0.96, "6ab8ff", "Pulled from the Thunder Grotto. A bolt of lightning in rod form."],
	["sunspear_rod", "Sunspear", 6.4, 3.50, 3.6, 0.95, 0.97, "ffc84a", "Rests in the Scarab Tomb. It burns like noon."],
	["wraithlight_rod", "Wraithlight", 6.8, 3.65, 3.8, 0.95, 0.98, "7affc8", "A pale light from the Catacomb Pool. The fish come willingly."],
	["worldroot_rod", "Worldroot", 7.2, 3.80, 4.0, 0.96, 0.98, "7aff6a", "Grown, not made, in the Root Cavern."],
	["aether_rod", "Aether Reed", 7.6, 3.95, 4.2, 0.97, 1.0, "d8ecff", "Kept in the Sky Cavern. It weighs nothing and catches everything."],
]


## No rod can cast further than this, whatever its stats: the cast must stay in the water you
## are standing at, never reach the far-off water of another island.
const MAX_CAST_RANGE := 48.0


## The secret reward of the island mystery: 200 % better (3x) than the best rod in the shops.
## Luck, lure and size are exactly 3x; control, resilience and range are capped by what the
## game can use (a reel bar bigger than the track or a 100 % loss shield makes no sense).
## The secret reward of the third mystery: 500 % better (6x) than the best rod in the shops.
static func _regalia_rod(shop: Dictionary) -> DataTypes.Rod:
	var rod := _relic_rod(shop)
	var base := rod.luck / 3.0
	var lure := rod.lure / 3.0
	var size := rod.size_bonus / 3.0
	rod.id = "regalia_rod"
	rod.name = "Regalia of the Drowned King"
	rod.price = 99999999
	rod.luck = base * 6.0
	rod.lure = lure * 6.0
	rod.size_bonus = size * 6.0
	rod.control = 0.98
	rod.resilience = 1.0
	rod.color = Color("ffd86b")
	rod.desc = "Forged from the five pieces of the Drowned King's regalia. 6x the luck, lure and size of the best rod you can buy."
	return rod


## The reward of the Hollow Seal mystery: 20x the luck, lure and size of the best rod you can buy.
static func _god_rod(shop: Dictionary) -> DataTypes.Rod:
	var rod := _relic_rod(shop)
	rod.id = "god_rod"
	rod.name = "Rod of the Hollow God"
	rod.price = 99999999
	rod.luck = rod.luck / 3.0 * 20.0
	rod.lure = rod.lure / 3.0 * 20.0
	rod.size_bonus = rod.size_bonus / 3.0 * 20.0
	rod.control = 1.0
	rod.resilience = 1.0
	rod.cast_range = GearDB.MAX_CAST_RANGE
	rod.color = Color("fff3a0")
	rod.desc = "Won in the Hollow Deep. 20x the luck, lure and size of the best rod you can buy."
	return rod


static func _relic_rod(shop: Dictionary) -> DataTypes.Rod:
	var best_luck := 0.0
	var best_lure := 0.0
	var best_size := 0.0
	var best_range := 0.0
	for r in shop.values():
		best_luck = maxf(best_luck, r.luck)
		best_lure = maxf(best_lure, r.lure)
		best_size = maxf(best_size, r.size_bonus)
		best_range = maxf(best_range, r.cast_range)
	var rod := DataTypes.Rod.new()
	rod.id = "relic_rod"
	rod.name = "Relic of the Three Keys"
	rod.price = 9999999
	rod.level_req = 1
	rod.secret = true
	rod.luck = best_luck * 3.0
	rod.lure = best_lure * 3.0
	rod.size_bonus = best_size * 3.0
	rod.control = 0.95
	rod.resilience = 1.0
	rod.cast_range = minf(best_range * 3.0, MAX_CAST_RANGE)
	rod.color = Color("7fffe0")
	rod.desc = "An ancient rod from the island's secret vault. 3x the luck, lure and size of the best rod you can buy."
	return rod



static func build_baits() -> Dictionary:
	var rows: Array = [
		# id, name, price, luck, lure, night_bonus, desc
		["worm", "Earthworm", 5, 0.05, 1.10, 0.0, "Classic. Fish can't resist."],
		["shrimp", "Fresh Shrimp", 15, 0.15, 1.20, 0.0, "A tasty treat for sea and river fish."],
		["glow_lure", "Glow Lure", 25, 0.30, 1.35, 0.35, "Shines in the dark - extra luck at night."],
		["golden_bait", "Golden Bait", 90, 0.80, 1.50, 0.0, "Rare fish go wild for it."],
		# Late-game baits (the Tackle Shop sells them all; the price per cast is high).
		["petal_bait", "Blossom Nectar", 220, 1.30, 1.65, 0.0, "Sweet as a spring grove. Rare fish crowd the line."],
		["prism_larva", "Prism Larva", 400, 1.70, 1.75, 0.0, "A glittering grub from Crystal Isle. Strong luck."],
		["moon_lure", "Moonlight Lure", 650, 1.10, 1.85, 1.60, "Silver light for night fishing: huge luck after dark."],
		["star_bait", "Stardust Bait", 1000, 2.60, 2.00, 0.0, "Dusted with fallen stars. Mythic fish take notice."],
		["void_bait", "Void Pearl Bait", 2000, 3.60, 2.20, 0.0, "A pearl that swallows light. The deepest fish cannot resist."],
		["cosmic_chum", "Cosmic Chum", 4000, 5.00, 2.30, 0.0, "Pure starstuff. The best bait there is."],
	]
	var out := {}
	for r in rows:
		var b := DataTypes.Bait.new()
		b.id = r[0]
		b.name = r[1]
		b.price = r[2]
		b.luck = r[3]
		b.lure = r[4]
		b.night_bonus = r[5]
		b.desc = r[6]
		out[b.id] = b
	return out
