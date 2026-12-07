class_name PerkDB
extends RefCounted
## Perks: permanent bonuses bought with perk points. Every level gained gives
## POINTS_PER_LEVEL points (so a player who reaches level L has earned
## POINTS_PER_LEVEL * (L - 1) points in total, no matter when they installed the game).

const POINTS_PER_LEVEL := 10
const CATEGORIES := ["Fishing", "Player", "Business"]

## id, name, category index, description of ONE rank, max rank, value per rank
const ROWS := [
	["fortune", "Fortune", 0, "+5% luck", 20, 0.05],
	["quick_bite", "Quick Bite", 0, "+3% lure speed (fish bite sooner)", 15, 0.03],
	["steady_hands", "Steady Hands", 0, "+1.5% reel control", 15, 0.015],
	["strong_line", "Strong Line", 0, "+1.5% line resilience", 15, 0.015],
	["big_catch", "Big Catch", 0, "+3% fish size", 15, 0.03],
	["far_caster", "Far Caster", 0, "+1.5 m cast range (never past the 48 m cap)", 10, 1.5],
	["mutation_strain", "Lucky Strain", 0, "+4% mutation chance (Shiny, Golden, Void ...)", 10, 0.04],
	["fleet_foot", "Fleet Foot", 1, "+2% walking and running speed", 15, 0.02],
	["strong_swimmer", "Strong Swimmer", 1, "+3% swimming speed", 10, 0.03],
	["leaper", "Leaper", 1, "+3% jump power", 10, 0.03],
	["deep_pockets", "Deep Pockets", 1, "+4 backpack slots", 15, 4.0],
	["haggler", "Haggler", 2, "+1% price when you sell fish", 20, 0.01],
	["quick_study", "Quick Study", 2, "+2% experience from everything", 15, 0.02],
	["storekeeper", "Storekeeper", 2, "+5 warehouse and dock-crate slots", 15, 5.0],
]

static var _by_id := {}


class Perk:
	var id := ""
	var name := ""
	var category := 0
	var desc := ""
	var max_rank := 1
	var per_rank := 0.0

	## Points the NEXT rank costs when `rank` ranks are already bought:
	## ranks 1-4 cost 1 each, 5-8 cost 2, 9-12 cost 3 ... so the last ranks are the dear ones.
	func rank_cost(rank: int) -> int:
		return 1 + rank / 4

	func total_cost(rank: int) -> int:
		var c := 0
		for i in rank:
			c += rank_cost(i)
		return c


static func all() -> Dictionary:
	if _by_id.is_empty():
		for r in ROWS:
			var p := Perk.new()
			p.id = r[0]
			p.name = r[1]
			p.category = r[2]
			p.desc = r[3]
			p.max_rank = r[4]
			p.per_rank = r[5]
			_by_id[p.id] = p
	return _by_id


static func get_perk(id: String) -> Perk:
	return all().get(id)


## Cost of every rank of every perk (what it takes to buy absolutely everything).
static func cost_of_everything() -> int:
	var c := 0
	for p: Perk in all().values():
		c += p.total_cost(p.max_rank)
	return c
