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


## Highest rarity that AUTO fishing can bring up. It grows with total luck (rod + bait +
## charms + buffs) up to Legendary, so a starter rod can only auto-catch common and uncommon
## fish; Mythic and beyond need a rod that is itself strong enough (AUTO_ROD_TIERS).
const AUTO_LUCK_PER_TIER := 0.55
const AUTO_LUCK_FACTOR := 0.8   ## auto fishing uses 80 % of your luck


## Every PITY_* casts without that tier add +100 % to its odds (see pick_species).
const PITY_LEGENDARY := 25.0
const PITY_MYTHIC := 40.0


## A rod strong enough for Mythic or better lets auto fishing bring those up too:
## [minimum luck of the rod itself, highest rarity auto fishing can then catch].
## (Blossom rod -> Mythic, Starlance -> Celestial, Nova -> Divine, Cosmos Weaver / relic -> Cosmic.)
const AUTO_ROD_TIERS := [[3.0, 5], [4.1, 6], [4.8, 7], [5.6, 8]]


## Luck alone takes auto fishing up to Legendary (this is the old rule).
static func auto_rarity_cap(luck: float) -> int:
	return clampi(1 + int(maxf(0.0, luck) / AUTO_LUCK_PER_TIER), 1, 4)


## The cap auto fishing really uses: the luck rule above, or higher when the rod itself is
## good enough for Mythic and beyond.
static func auto_rarity_cap_for(total_luck: float, rod_luck: float) -> int:
	var cap := auto_rarity_cap(total_luck)
	for tier in AUTO_ROD_TIERS:
		if rod_luck >= float(tier[0]) - 0.0001:
			cap = maxi(cap, int(tier[1]))
	return cap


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
	var pool := _pool_for(water, max_rarity)
	if pool.is_empty():
		return null
	var weights := species_weights(pool, luck, hour, weather, depth_q, pity)
	var idx := Util.weighted_index(weights, rng)
	return pool[idx] if idx >= 0 else null


static func _pool_for(water: String, max_rarity: int) -> Array:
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
	return pool


## The bite weight of every species in `pool` (same order).
static func species_weights(pool: Array, luck: float, hour: float, weather: String,
		depth_q := -1.0, pity := Vector2.ZERO) -> Array:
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
		# Time of day and weather boost an ordinary fish that likes them. Legendary and above
		# ignore the clock completely (a night fish bites at noon too) and only get a small
		# weather bonus, so a rare fish is never shut out and is not wildly commoner in one
		# water than in another.
		var gate := 1.0
		if sp.rarity < 4:
			match sp.active:
				"night": gate *= 2.2 if night else 0.12
				"day": gate *= 1.6 if not night else 0.15
			if sp.weather != "any" and sp.weather == weather:
				gate *= 2.5
		elif sp.weather != "any" and sp.weather == weather:
			gate *= 1.25
		w *= gate
		# Bad-luck protection: the longer you go without a Legendary (pity.x) or a Mythic
		# (pity.y), the more the odds climb, so nobody can go hundreds of casts empty-handed.
		if sp.rarity == 4:
			w *= minf(1.0 + pity.x / PITY_LEGENDARY, 6.0)
		elif sp.rarity >= 5:
			w *= minf(1.0 + pity.y / PITY_MYTHIC, 8.0 if sp.rarity == 5 else 3.0)
		weights.append(w)
	_apply_high_luck(pool, weights, luck)
	return weights


## Above HIGH_LUCK (1000 % luck) the tiers are re-shaped: Common and Uncommon almost never
## bite, Legendary and Mythic become the everyday catch (more luck pushes the three top
## tiers up). A water with no species of a tier simply has none of it (shore and river have
## no Mythic), the missing share goes to the tiers that do live there. It fades in over the last 100 % before the threshold. Within a tier the
## species keep their relative weights (weather, pity, depth ...).
const HIGH_LUCK := 10.0
const HIGH_LUCK_RAMP := 1.0


## Target share of each of the nine tiers at this luck (sums to 1).
static func high_luck_shares(luck: float) -> Array:
	var u := clampf((luck - HIGH_LUCK) / 10.0, 0.0, 1.0)   # 1000 % .. 2000 %
	var low := [0.005, 0.015, 0.05, 0.12]                  # common .. epic
	var top := [0.03 + 0.05 * u, 0.01 + 0.02 * u, 0.002 + 0.006 * u]   # celestial, divine, cosmic
	var mythic := 0.36
	var legendary: float = 1.0 - 0.19 - mythic - (top[0] + top[1] + top[2])
	var out: Array = low.duplicate()
	out.append(legendary)
	out.append(mythic)
	out.append_array(top)
	return out


static func high_luck_strength(luck: float) -> float:
	return clampf((luck - (HIGH_LUCK - HIGH_LUCK_RAMP)) / HIGH_LUCK_RAMP, 0.0, 1.0)


static func _apply_high_luck(pool: Array, weights: Array, luck: float) -> void:
	var k := high_luck_strength(luck)
	if k <= 0.0:
		return
	var sums := {}
	var total := 0.0
	for i in pool.size():
		var r: int = (pool[i] as DataTypes.FishSpecies).rarity
		sums[r] = float(sums.get(r, 0.0)) + float(weights[i])
		total += float(weights[i])
	if total <= 0.0:
		return
	var shares := high_luck_shares(luck)
	# Common..Epic keep their small absolute shares; the top tiers (Legendary and up) share
	# whatever is left, so a water missing a top tier does not inflate the low tiers.
	var low_sum := 0.0
	var top_present := 0.0
	for r in sums:
		if r < 4:
			low_sum += float(shares[r])
		else:
			top_present += float(shares[r])
	var scale := {}
	for r in sums:
		var base_share: float = float(sums[r]) / total
		var target: float = float(shares[r]) if r < 4 else float(shares[r]) / top_present * (1.0 - low_sum)
		var want: float = lerpf(base_share, target, k)
		scale[r] = want / float(sums[r]) if float(sums[r]) > 0.0 else 1.0
	for i in pool.size():
		weights[i] = float(weights[i]) * float(scale[(pool[i] as DataTypes.FishSpecies).rarity])


## Exact chance (0..1) of each rarity tier for one cast with these conditions. This is the
## same maths the cast uses, shown to the player on the Luck tab.
static func tier_odds(water: String, luck: float, hour: float, weather: String,
		depth_q := -1.0, max_rarity := 99, pity := Vector2.ZERO) -> Array:
	var out: Array = []
	out.resize(Util.RARITY_NAMES.size())
	out.fill(0.0)
	var pool := _pool_for(water, max_rarity)
	if pool.is_empty():
		return out
	var weights := species_weights(pool, luck, hour, weather, depth_q, pity)
	var total := 0.0
	for w in weights:
		total += float(w)
	if total <= 0.0:
		return out
	for i in pool.size():
		out[(pool[i] as DataTypes.FishSpecies).rarity] += float(weights[i]) / total
	return out


static func roll_mutation(luck: float, rng: RandomNumberGenerator = null, bonus := 0.0) -> String:
	var r := (rng.randf() if rng else randf())
	var acc := 0.0
	var boost := (1.0 + clampf(luck, 0.0, 3.0) * 0.35) * (1.0 + maxf(0.0, bonus))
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
		pity := Vector2.ZERO, mutation_bonus := 0.0) -> Dictionary:
	var sp := pick_species(water, luck, hour, weather, rng, depth_q, max_rarity, pity)
	if sp == null:
		return {}
	var w := roll_weight(sp, size_bonus, rng)
	var mutation := roll_mutation(luck, rng, mutation_bonus + GameEvents.mutation_add())
	if mutation == "giant":
		w *= 1.5
	w *= GameEvents.weight_mult()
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
	v *= Rebirth.money_mult() * GameEvents.sell_mult() * Atlantis.sell_mult()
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
