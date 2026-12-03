class_name FishLogic
extends RefCounted
## Pure fishing rules: what bites, how big it is, mutations, genes and value.
## Everything takes explicit inputs (and an optional RNG) so it is unit-testable.

## id -> [display name, value multiplier, base chance]
const MUTATIONS := {
	"shiny": ["Shiny", 1.6, 0.060],
	"albino": ["Albino", 2.2, 0.030],
	"giant": ["Giant", 1.5, 0.025],
	"golden": ["Golden", 3.5, 0.008],
	"void": ["Void", 6.0, 0.002],
}


## Highest rarity (0 common .. 4 legendary) that AUTO fishing can bring up. It grows with
## total luck (rod + bait + charms + buffs), so a starter rod can only auto-catch
## common and uncommon fish, and legends need a top rod with strong luck.
const AUTO_LUCK_PER_TIER := 0.55
const AUTO_LUCK_FACTOR := 0.8   ## auto fishing uses 80 % of your luck


## Every PITY_* casts without that tier add +100 % to its odds (see pick_species).
const PITY_LEGENDARY := 25.0
const PITY_MYTHIC := 40.0


static func auto_rarity_cap(luck: float) -> int:
	return clampi(1 + int(maxf(0.0, luck) / AUTO_LUCK_PER_TIER), 1, 4)


static func is_night(hour: float) -> bool:
	return hour < 5.5 or hour >= 19.5


## Weighted species pick for a water type. Returns a FishSpecies (or null).
## `depth_q` (0 = beach shallows .. 1 = the deepest water of that kind) shifts the odds:
## shallow water favours small common fish, deep water makes rare ones bite far more
## often. A negative value (the default) leaves the odds untouched.
static func depth_weight(rarity: int, depth_q: float) -> float:
	if depth_q < 0.0:
		return 1.0
	return lerpf(0.5, 1.0 + 1.6 * float(rarity), clampf(depth_q, 0.0, 1.0))


static func pick_species(water: String, luck: float, hour: float, weather: String,
		rng: RandomNumberGenerator = null, depth_q := -1.0, max_rarity := 99,
		pity := Vector2.ZERO) -> DataTypes.FishSpecies:
	var pool: Array = Data.fish_for_water(water)
	if max_rarity < 99:
		# auto fishing: nothing rarer than the cap can bite (if a water has nothing that
		# common, fall back to its commonest fish)
		var capped: Array = pool.filter(func(sp: DataTypes.FishSpecies): return sp.rarity <= max_rarity)
		if capped.is_empty() and not pool.is_empty():
			var lowest := 99
			for sp: DataTypes.FishSpecies in pool:
				lowest = mini(lowest, sp.rarity)
			capped = pool.filter(func(sp: DataTypes.FishSpecies): return sp.rarity <= lowest)
		pool = capped
	if pool.is_empty():
		return null
	var weights: Array = []
	var night := is_night(hour)
	# Every tier gets the same chance in every water, however many species of that tier live
	# there (a lake with three common fish does not make its Legendary any rarer than a
	# reef's). The tier's weight is shared between its species.
	var per_tier := {}
	for sp: DataTypes.FishSpecies in pool:
		per_tier[sp.rarity] = int(per_tier.get(sp.rarity, 0)) + 1
	for sp: DataTypes.FishSpecies in pool:
		var w: float = Util.RARITY_WEIGHTS[sp.rarity] / float(per_tier[sp.rarity])
		w *= 1.0 + luck * float(sp.rarity) * 0.6
		w *= depth_weight(sp.rarity, depth_q)
		# Time of day and weather boost a fish that likes them. For ordinary fish the swing is
		# large; for Legendary and above it is kept small (x0.8 .. x1.35) so a rare fish is
		# never shut out by the clock or the weather alone, and is not wildly commoner in
		# one water than in another.
		var gate := 1.0
		match sp.active:
			"night": gate *= 2.2 if night else 0.12
			"day": gate *= 1.6 if not night else 0.15
		if sp.weather != "any" and sp.weather == weather:
			gate *= 2.5
		if sp.rarity >= 4:
			gate = clampf(gate, 0.8, 1.35)
		w *= gate
		# Bad-luck protection: the longer you go without a Legendary (pity.x) or a Mythic
		# (pity.y), the more the odds climb, so nobody can go hundreds of casts empty-handed.
		if sp.rarity == 4:
			w *= minf(1.0 + pity.x / PITY_LEGENDARY, 6.0)
		elif sp.rarity >= 5:
			w *= minf(1.0 + pity.y / PITY_MYTHIC, 8.0 if sp.rarity == 5 else 3.0)
		weights.append(w)
	var idx := Util.weighted_index(weights, rng)
	return pool[idx] if idx >= 0 else null


static func roll_mutation(luck: float, rng: RandomNumberGenerator = null) -> String:
	var r := (rng.randf() if rng else randf())
	var acc := 0.0
	var boost := 1.0 + clampf(luck, 0.0, 3.0) * 0.35
	# Check rarest first so the rare ones are not starved by the common ones.
	for key in ["void", "golden", "giant", "albino", "shiny"]:
		acc += float(MUTATIONS[key][2]) * boost
		if r < acc:
			return key
	return ""


static func roll_weight(sp: DataTypes.FishSpecies, size_bonus: float,
		rng: RandomNumberGenerator = null) -> float:
	var t := pow((rng.randf() if rng else randf()), 1.5)
	return lerpf(sp.min_w, sp.max_w * (1.0 + size_bonus), t)


static func random_genes(rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng else RandomNumberGenerator.new()
	if not rng:
		r.randomize()
	return {
		"size": clampf(r.randfn(1.0, 0.18), 0.5, 1.6),
		"grow": clampf(r.randfn(1.0, 0.15), 0.6, 1.5),
		"fert": clampf(r.randfn(1.0, 0.15), 0.6, 1.5),
		"hue": clampf(r.randfn(0.0, 0.05), -0.15, 0.15),
	}


## Builds a fish instance dictionary (this is what is stored in inventories).
static func make_fish(species_id: String, weight: float, mutation: String = "",
		genes: Dictionary = {}) -> Dictionary:
	var f := {
		"uid": Game.next_uid(),
		"sp": species_id,
		"w": snappedf(weight, 0.001),
		"mut": mutation,
		"g": genes if not genes.is_empty() else random_genes(),
		"fav": false,
	}
	return f


## Rolls a complete caught fish for the current conditions.
static func roll_catch(water: String, luck: float, size_bonus: float, hour: float,
		weather: String, rng: RandomNumberGenerator = null, depth_q := -1.0, max_rarity := 99,
		pity := Vector2.ZERO) -> Dictionary:
	var sp := pick_species(water, luck, hour, weather, rng, depth_q, max_rarity, pity)
	if sp == null:
		return {}
	var w := roll_weight(sp, size_bonus, rng)
	var mutation := roll_mutation(luck, rng)
	if mutation == "giant":
		w *= 1.5
	var f := make_fish(sp.id, w, mutation)
	return f


static func fish_value(f: Dictionary) -> int:
	var sp: DataTypes.FishSpecies = Data.fish.get(f.get("sp", ""))
	if sp == null:
		return 0
	var ratio := maxf(0.15, float(f.get("w", sp.avg_weight())) / sp.avg_weight())
	var v := float(sp.price) * pow(ratio, 0.8)
	var mut: String = f.get("mut", "")
	if MUTATIONS.has(mut):
		v *= float(MUTATIONS[mut][1])
	if f.get("farm", false):
		v *= Hatchery.FARM_VALUE_MULT
	if f.get("stage", "adult") == "fry":
		v *= 0.1
	return maxi(1, int(round(v)))


static func mutation_name(f: Dictionary) -> String:
	var m: String = f.get("mut", "")
	return MUTATIONS[m][0] if MUTATIONS.has(m) else ""


static func display_name(f: Dictionary) -> String:
	var sp: DataTypes.FishSpecies = Data.fish.get(f.get("sp", ""))
	if sp == null:
		return "Unknown fish"
	var mn := mutation_name(f)
	return (mn + " " + sp.name) if mn != "" else sp.name


## Difficulty (0..1) used by the reel minigame for this specific fish.
static func reel_difficulty(f: Dictionary) -> float:
	var sp: DataTypes.FishSpecies = Data.fish.get(f.get("sp", ""))
	if sp == null:
		return 0.3
	var size_part := clampf(float(f.get("w", 0.0)) / maxf(0.001, sp.max_w), 0.0, 1.0) * 0.1
	return clampf(sp.difficulty + size_part, 0.05, 1.0)


## Seconds for a bite given rod/bait/weather/time.
static func bite_wait(lure: float, weather_bite: float, rng: RandomNumberGenerator = null) -> float:
	var base := (rng.randf_range(5.0, 11.0) if rng else randf_range(5.0, 11.0))
	return maxf(1.5, base / maxf(0.2, lure * weather_bite))
