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
		["infinity_rod", "Golden Infinity Rod", 150000, 25, 2.50, 2.50, 0.78, 0.80, 48.0, 0.32, "ffcf3a", "The ultimate rod. Legends bite for this one."],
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
	out["relic_rod"] = _relic_rod(out)
	return out


## No rod can cast further than this, whatever its stats: the cast must stay in the water you
## are standing at, never reach the far-off water of another island.
const MAX_CAST_RANGE := 48.0


## The secret reward of the island mystery: 200 % better (3x) than the best rod in the shops.
## Luck, lure and size are exactly 3x; control, resilience and range are capped by what the
## game can use (a reel bar bigger than the track or a 100 % loss shield makes no sense).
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
	rod.price = 999999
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
