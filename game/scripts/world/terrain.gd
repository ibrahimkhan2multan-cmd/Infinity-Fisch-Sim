class_name Terrain
extends RefCounted
## Analytic world description: height, water level, water type and biome at any
## (x, z). The meshes, collision, props, walking limits and fishing spot checks
## all query these functions, so they can never disagree.
##
## Layout (metres, +x east, +z south):
##   main continent  : ellipse around (0,-10)  - Driftwood Village (south), Mirror Lake (north),
##                     Silverrun River (north-east -> east coast), Cannery district (east)
##   Mangrove Bog    : island south-east        (ferry)
##   Frostfin Isle   : island north-west        (ferry)
##   Trench Platform : small island far south-west (ferry)

const WORLD_HALF := 640.0
const SEA_LEVEL := 0.0

const VILLAGE := Vector2(-20, 58)
const VILLAGE_R := 40.0
const VILLAGE_Y := 3.2
const FACTORY := Vector2(112, 14)
const FACTORY_R := 32.0
const FACTORY_Y := 3.6
const HAMLET := Vector2(-24, -60)
const HAMLET_R := 15.0
const HAMLET_Y := 4.6

const LAKE_C := Vector2(30, -72)
const LAKE_R := 34.0
const LAKE_LEVEL := 1.5

const BOG := Vector2(235, 190)
const BOG_R := 55.0
const FROST := Vector2(-255, -205)
const FROST_R := 50.0
const TRENCH := Vector2(-290, 250)
const TRENCH_R := 42.0
const CORAL := Vector2(300, -195)
const CORAL_R := 46.0
const EMBER := Vector2(45, -335)
const EMBER_R := 46.0
## The three late-game islands (big, far out): Blossom Isle east, Crystal Isle west and
## Starfall Isle far south. Each is much larger than the first five islands.
const BLOSSOM := Vector2(440, 20)
const BLOSSOM_R := 78.0
const BLOSSOM_HILL := Vector2(484, 8)      ## the pagoda hill, on the side away from the pier
const CRYSTAL := Vector2(-450, 30)
const CRYSTAL_R := 78.0
const STARFALL := Vector2(120, 440)
const STARFALL_R := 128.0                  ## the biggest island: a wide plain, an observatory hill and room for the mystery
const STARFALL_HILL := Vector2(150, 512)   ## the observatory hill, on the side away from the pier
const STARFALL_DAIS_Y := 4.4
const STARFALL_WATER_R := 190.0
## Five more late-game islands in the outer corners of the world. The id doubles as the water type.
const EXTRA_R := 64.0
const EXTRA_WATER_R := 100.0
const EXTRA := [
	{"id": "storm", "c": Vector2(-180, -545)},
	{"id": "dune", "c": Vector2(520, -420)},
	{"id": "ghost", "c": Vector2(-548, -430)},
	{"id": "jungle", "c": Vector2(-520, 440)},
	{"id": "cloud", "c": Vector2(530, 430)},
	{"id": "hollow", "c": Vector2(200, -550)},     ## Hollowmaw Isle: the tunnel to the Hollow Deep (no cave of its own)
]
const NEW_ISLAND_WATER_R := 130.0          ## radius of the fishing-water zone around the big islands
const ISLAND_Y := 2.6

const RIVER := [Vector2(62, -68), Vector2(85, -60), Vector2(105, -48), Vector2(126, -40),
	Vector2(142, -24), Vector2(158, -14), Vector2(178, -8)]
const RIVER_HALF := 3.4
const RIVER_WL_START := 1.5
const RIVER_WL_END := 0.35

static var _hills := FastNoiseLite.new()
static var _coast := FastNoiseLite.new()
static var _inited := false
## Oriented rectangles (piers, docks) where walking over water is allowed:
## {"c": Vector2, "yaw": float, "hl": half-length along local Z, "hw": half-width}
static var walk_zones: Array = []


static func init_noise() -> void:
	if _inited:
		return
	_inited = true
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.seed = 1337
	_hills.frequency = 0.011
	_hills.fractal_octaves = 3
	_coast.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_coast.seed = 99
	_coast.frequency = 0.016
	_coast.fractal_octaves = 2


## Signed "inland distance" in metres: >0 land, <0 sea.
static func signed_dist(x: float, z: float) -> float:
	var qx := x / 175.0
	var qz := (z + 10.0) / 130.0
	var best := (1.0 - sqrt(qx * qx + qz * qz)) * 140.0
	best = maxf(best, BOG_R - Vector2(x, z).distance_to(BOG))
	best = maxf(best, FROST_R - Vector2(x, z).distance_to(FROST))
	best = maxf(best, TRENCH_R - Vector2(x, z).distance_to(TRENCH))
	best = maxf(best, CORAL_R - Vector2(x, z).distance_to(CORAL))
	best = maxf(best, EMBER_R - Vector2(x, z).distance_to(EMBER))
	best = maxf(best, BLOSSOM_R - Vector2(x, z).distance_to(BLOSSOM))
	best = maxf(best, CRYSTAL_R - Vector2(x, z).distance_to(CRYSTAL))
	best = maxf(best, STARFALL_R - Vector2(x, z).distance_to(STARFALL))
	for e: Dictionary in EXTRA:
		best = maxf(best, EXTRA_R - Vector2(x, z).distance_to(e["c"]))
	return best + _coast.get_noise_2d(x, z) * 14.0


## Nearest point info on the river polyline: returns [distance, t(0..1)].
static func river_info(x: float, z: float) -> Array:
	var p := Vector2(x, z)
	var best_d := 1e9
	var best_t := 0.0
	var n := RIVER.size() - 1
	for i in n:
		var a: Vector2 = RIVER[i]
		var b: Vector2 = RIVER[i + 1]
		var ab := b - a
		var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * u)
		if d < best_d:
			best_d = d
			best_t = (float(i) + u) / n
	return [best_d, best_t]


static func river_level(t: float) -> float:
	return lerpf(RIVER_WL_START, RIVER_WL_END, t)


static func height_at(x: float, z: float) -> float:
	if in_realm(x, z):
		return realm_height(x, z)
	if in_atlantis(x, z):
		return atlantis_height(x, z)
	var sd := signed_dist(x, z)
	if sd < -95.0:
		return -70.0     # open deep sea: nothing (lake, river, plateaus) reaches this far out
	var h: float
	if sd > 0.0:
		h = smoothstep(0.0, 14.0, sd) * 4.2
		h += _hills.get_noise_2d(x, z) * smoothstep(18.0, 70.0, sd) * 9.0 + smoothstep(18.0, 70.0, sd) * 2.0
	else:
		h = maxf(-70.0, sd * 0.8)
	var p := Vector2(x, z)
	# flat building plateaus
	h = _flatten(h, p, VILLAGE, VILLAGE_R, VILLAGE_Y)
	h = _flatten(h, p, FACTORY, FACTORY_R, FACTORY_Y)
	h = _flatten(h, p, HAMLET, HAMLET_R, HAMLET_Y)
	h = _flatten(h, p, BOG, 30.0, ISLAND_Y)
	h = _flatten(h, p, FROST, 28.0, ISLAND_Y)
	h = _flatten(h, p, TRENCH, 26.0, ISLAND_Y)
	h = _flatten(h, p, CORAL, 28.0, ISLAND_Y)
	h = _flatten(h, p, EMBER, 28.0, ISLAND_Y)
	h = _flatten(h, p, BLOSSOM, 44.0, ISLAND_Y)
	h = _flatten(h, p, CRYSTAL, 44.0, ISLAND_Y)
	h = _flatten(h, p, STARFALL, 58.0, ISLAND_Y)
	h = _flatten(h, p, STARFALL, 22.0, STARFALL_DAIS_Y)     # raised marble dais for the temple
	for e: Dictionary in EXTRA:
		h = _flatten(h, p, e["c"], 44.0, ISLAND_Y)
	for cv: Dictionary in caves():
		h = _flatten(h, p, cv["c"], CAVE_R + 3.0, ISLAND_Y)
		var dpool := p.distance_to(cv["pool"])
		if dpool < CAVE_POOL_R + 3.0:
			h = lerpf(h, CAVE_POOL_FLOOR, 1.0 - smoothstep(CAVE_POOL_R - 1.0, CAVE_POOL_R + 2.5, dpool))
	var dsh := p.distance_to(STARFALL_HILL)
	if dsh < 50.0:
		h += 9.0 * exp(-(dsh * dsh) / (2.0 * 14.0 * 14.0))   # the observatory hill
	var dh := p.distance_to(BLOSSOM_HILL)
	if dh < 40.0:
		h += 7.0 * exp(-(dh * dh) / (2.0 * 11.0 * 11.0))   # the pagoda hill
	# lake basin
	var dl := p.distance_to(LAKE_C)
	if dl < LAKE_R + 12.0:
		var k := 1.0 - smoothstep(LAKE_R - 10.0, LAKE_R + 8.0, dl)
		h = lerpf(h, -3.5, k)
	# river channel
	var ri := river_info(x, z)
	var rd: float = ri[0]
	if rd < RIVER_HALF + 6.0:
		var wl := river_level(ri[1])
		var bed := wl - 1.4
		if rd <= RIVER_HALF:
			h = bed
		else:
			var k2 := smoothstep(RIVER_HALF, RIVER_HALF + 6.0, rd)
			h = lerpf(bed, maxf(h, wl + 0.45), k2)
			h = maxf(h, bed)
	return h


static func _flatten(h: float, p: Vector2, c: Vector2, r: float, y: float) -> float:
	var d := p.distance_to(c)
	if d >= r + 16.0:
		return h
	return lerpf(h, y, 1.0 - smoothstep(r, r + 16.0, d))


## Surface height of the water at this point, or -INF when it is dry land.
static func water_level_at(x: float, z: float) -> float:
	var h := height_at(x, z)
	if in_realm(x, z):
		return REALM_LEVEL if h < REALM_LEVEL else -INF
	if in_atlantis(x, z):
		return ATL_LEVEL if h < ATL_LEVEL else -INF
	var p := Vector2(x, z)
	for cv: Dictionary in caves():
		if p.distance_to(cv["pool"]) < CAVE_POOL_R + 1.0 and h < CAVE_POOL_LEVEL:
			return CAVE_POOL_LEVEL
	if p.distance_to(LAKE_C) < LAKE_R + 4.0 and h < LAKE_LEVEL:
		return LAKE_LEVEL
	var ri := river_info(x, z)
	if ri[0] < RIVER_HALF + 3.0:
		var wl := river_level(ri[1])
		if h < wl:
			return wl
	if h < SEA_LEVEL:
		return SEA_LEVEL
	return -INF


## "" if not water, otherwise: shore | ocean | lake | river | swamp | arctic | deep | reef | ember | blossom | crystal | starfall
const SHORE_DEPTH := 30.0
const PIER_TIP := Vector2(-20.0, 152.0)
const PIER_COVE_R := 24.0


static func water_type_at(x: float, z: float) -> String:
	var h := height_at(x, z)
	if in_realm(x, z):
		return "hollow_deep" if h < REALM_LEVEL else ""
	if in_atlantis(x, z):
		return atlantis_water(x, z) if h < ATL_LEVEL else ""
	var p := Vector2(x, z)
	for cv: Dictionary in caves():
		if p.distance_to(cv["pool"]) < CAVE_POOL_R + 1.0 and h < CAVE_POOL_LEVEL:
			return cv["water"]
	if p.distance_to(LAKE_C) < LAKE_R + 4.0 and h < LAKE_LEVEL:
		return "lake"
	var ri := river_info(x, z)
	if ri[0] < RIVER_HALF + 3.0 and h < river_level(ri[1]):
		return "river"
	if h >= SEA_LEVEL:
		return ""
	if p.distance_to(BOG) < 100.0:
		return "swamp"
	if p.distance_to(FROST) < 100.0:
		return "arctic"
	if p.distance_to(TRENCH) < 130.0:
		return "deep"
	if p.distance_to(CORAL) < 100.0:
		return "reef"
	if p.distance_to(EMBER) < 100.0:
		return "ember"
	if p.distance_to(BLOSSOM) < NEW_ISLAND_WATER_R:
		return "blossom"
	if p.distance_to(CRYSTAL) < NEW_ISLAND_WATER_R:
		return "crystal"
	if p.distance_to(STARFALL) < STARFALL_WATER_R:
		return "starfall"
	for e: Dictionary in EXTRA:
		if p.distance_to(e["c"]) < EXTRA_WATER_R:
			return e["id"]
	# Starter cove: everything a basic rod can reach from the beach, plus the water
	# around the village pier tip. Only long casts out to deep water are "ocean".
	if -h < SHORE_DEPTH or p.distance_to(PIER_TIP) < PIER_COVE_R:
		return "shore"
	return "ocean"


## 0 (beach shallows) .. 1 (deepest water of its kind) at a water point. The deeper the
## water you cast into, the better the fish: this is what makes long piers worthwhile.
static func depth_quality(x: float, z: float) -> float:
	var wl := water_level_at(x, z)
	if wl == -INF:
		return 0.0
	var wt := water_type_at(x, z)
	var norm := 5.0 if (wt == "lake" or wt == "river" or wt.begins_with("cave_")) else (6.0 if (wt == "hollow_deep" or wt.begins_with("atlantis_")) else 70.0)
	return clampf((wl - height_at(x, z)) / norm, 0.0, 1.0)


static func depth_label(q: float) -> String:
	if q < 0.2:
		return "shallow"
	if q < 0.5:
		return "open"
	return "deep"


## Can the player stand here? (They may wade up to ~0.9 m of water.)
static func walkable(x: float, z: float) -> bool:
	if in_realm(x, z):
		return Vector2(x, z).distance_to(REALM_C) < REALM_WALK_R and height_at(x, z) > REALM_LEVEL - 0.9
	if in_atlantis(x, z):
		return Vector2(x, z).distance_to(ATL_C) < ATL_WALK_R and height_at(x, z) > ATL_LEVEL - 0.9
	if absf(x) > WORLD_HALF - 6.0 or absf(z) > WORLD_HALF - 6.0:
		return false
	if on_walk_zone(x, z):
		return true
	var wl := water_level_at(x, z)
	if wl == -INF:
		return true
	return height_at(x, z) > wl - 0.9


## Deep enough to swim, but only in the lake, the river and the shallow sea around the
## main island - never the open ocean between islands (those need the ferry).
const SWIM_MAX_DEPTH := 7.0

static func swimmable(x: float, z: float) -> bool:
	if in_realm(x, z):
		return Vector2(x, z).distance_to(REALM_C) < REALM_WALK_R and height_at(x, z) <= REALM_LEVEL - 0.9
	if in_atlantis(x, z):
		return Vector2(x, z).distance_to(ATL_C) < ATL_WALK_R and height_at(x, z) <= ATL_LEVEL - 0.9
	if absf(x) > WORLD_HALF - 6.0 or absf(z) > WORLD_HALF - 6.0:
		return false
	var wl := water_level_at(x, z)
	if wl == -INF:
		return false
	if wl - height_at(x, z) > SWIM_MAX_DEPTH:
		return false
	var wt := water_type_at(x, z)
	return wt == "lake" or wt == "river" or wt == "shore"


## Can the player be at (x, z) on foot or swimming?
static func passable(x: float, z: float) -> bool:
	return walkable(x, z) or swimmable(x, z)


static func add_walk_zone(start: Vector2, yaw: float, length: float, width: float, active := true) -> int:
	# pier runs from `start` along local +Z rotated by yaw; returns the zone index
	var dir := Vector2(sin(yaw), cos(yaw))
	walk_zones.append({"c": start + dir * length * 0.5, "yaw": yaw, "hl": length * 0.5, "hw": width * 0.5, "on": active})
	return walk_zones.size() - 1


static func set_walk_zone_active(index: int, active: bool) -> void:
	if index >= 0 and index < walk_zones.size():
		walk_zones[index]["on"] = active


static func on_walk_zone(x: float, z: float) -> bool:
	for zn in walk_zones:
		if not zn.get("on", true):
			continue
		var d := Vector2(x, z) - (zn["c"] as Vector2)
		var yaw: float = zn["yaw"]
		var along := d.x * sin(yaw) + d.y * cos(yaw)
		var across := d.x * cos(yaw) - d.y * sin(yaw)
		if absf(along) <= float(zn["hl"]) and absf(across) <= float(zn["hw"]):
			return true
	return false


## Dirt roads that link the village to everything else on the main island.
const PATHS := [
	[Vector2(-20, 70), Vector2(20, 62), Vector2(60, 56), Vector2(85, 54), Vector2(100, 34), Vector2(112, 14)],   # farm + cannery
	[Vector2(-20, 46), Vector2(-24, 10), Vector2(-24, -30), Vector2(-24, -52)],                                   # lake hamlet
	[Vector2(-20, 46), Vector2(-50, 30), Vector2(-84, 8), Vector2(-96, -14)],                                      # old ruins
	[Vector2(-40, 62), Vector2(-90, 40), Vector2(-120, 5), Vector2(-139, -17)],                                    # west hut
	[Vector2(-10, 70), Vector2(30, 85), Vector2(60, 94), Vector2(70, 98)],                                         # lighthouse
	[Vector2(112, 14), Vector2(120, -30), Vector2(126, -78)],                                                      # riverside camp
]


## Landmarks that keep trees/rocks away from them (see PoiBuilder).
const POI_CLEARINGS := [Vector2(85, 54), Vector2(70, 98), Vector2(126, -78), Vector2(-84, -20), Vector2(-139, -17)]


## Rune stones and the hermit's spot (see Mystery): trees and rocks keep away from them.
const MYSTERY_CLEARINGS := [Vector2(70, -105), Vector2(-118, 71), Vector2(150, 35), Vector2(-108, 8)]


## Distance to the nearest dirt road (metres).
static func path_dist(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for path: Array in PATHS:
		for i in path.size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


## ---- the five caves (one on each outer island, see CaveBuilder) ----
const CAVE_DIST := 47.0        ## from the island centre to the middle of the cave
const CAVE_R := 10.0           ## inner radius of the rock dome
const CAVE_POOL_R := 4.2
const CAVE_POOL_FLOOR := ISLAND_Y - 3.4
const CAVE_POOL_LEVEL := ISLAND_Y - 0.7
const CAVE_SIDES := {"storm": 1.0, "dune": -1.0, "ghost": 1.0, "jungle": -1.0, "cloud": 1.0}
static var _caves: Array = []


## One entry per cave: {id, water, island, c (dome centre), e (unit vector from the dome to
## the island centre = the way in), pool (centre of the pool), side (unit vector across)}.
static func caves() -> Array:
	if not _caves.is_empty():
		return _caves
	for ex: Dictionary in EXTRA:
		if not CAVE_SIDES.has(ex["id"]):
			continue     # Hollowmaw Isle has a tunnel, not a cave
		var c: Vector2 = ex["c"]
		var home_dir := (Vector2(-20, 100) - c).normalized()
		var cc := c + (-home_dir).rotated(deg_to_rad(80.0) * float(CAVE_SIDES[ex["id"]])) * CAVE_DIST
		var e := (c - cc).normalized()
		_caves.append({"id": ex["id"], "water": "cave_" + String(ex["id"]), "island": c, "c": cc, "e": e,
			"pool": cc - e * 3.2, "side": Vector2(-e.y, e.x)})
	return _caves


## The cave whose dome contains this point (empty dictionary when outside every cave).
static func cave_at(p: Vector2, margin := 0.0) -> Dictionary:
	for cv: Dictionary in caves():
		if p.distance_to(cv["c"]) < CAVE_R + margin:
			return cv
	return {}


## Ground colour of the five extra islands.
static func _extra_color(id: String, x: float, z: float, h: float) -> Color:
	var n := Util.hash01(int(floor(x / 5.0)) * 6151 + int(floor(z / 5.0)) * 32749)
	if h < 1.6:
		return Color("d9cfae")
	match id:
		"storm": return Color("55606a").lerp(Color("3d4650"), n * 0.8)
		"dune": return Color("e3c07a").lerp(Color("d1a65a"), n * 0.7)
		"ghost": return Color("9aa5a8").lerp(Color("7e8a90"), n * 0.7)
		"jungle": return Color("2f8a3a").lerp(Color("246b30"), n * 0.8)
		"cloud": return Color("f4f7ff").lerp(Color("dfe8fa"), n * 0.8)
		"hollow": return Color("4a5560").lerp(Color("353e46"), n * 0.8)
	return Color("888888")


## Centre of one of the five extra islands (Vector2.ZERO if the id is unknown).
static func extra_center(id: String) -> Vector2:
	for e: Dictionary in EXTRA:
		if e["id"] == id:
			return e["c"]
	return Vector2.ZERO


static func biome_color(x: float, z: float, h: float) -> Color:
	var p := Vector2(x, z)
	if in_realm(x, z):
		return realm_color(x, z, h)
	if in_atlantis(x, z):
		return atlantis_color(x, z, h)
	var snow := p.distance_to(FROST) < FROST_R + 18.0 and h > 0.9
	var bog := p.distance_to(BOG) < BOG_R + 18.0 and h > -2.0
	if h < -0.4:
		return Color("c9b88c") if h > -3.0 else Color("6f7f8a")
	if p.distance_to(BLOSSOM) < BLOSSOM_R + 16.0 and h > 0.9:
		# soft green meadow with drifting patches of pink petals
		var petal := Util.hash01(int(floor(x / 6.0)) * 7919 + int(floor(z / 6.0)) * 104729) < 0.32
		if h < 1.6:
			return Color("e9d7c0")
		return Color("e8b4cc") if petal else Color("a5d68c")
	if p.distance_to(CRYSTAL) < CRYSTAL_R + 16.0 and h > 0.9:
		var shade := Util.hash01(int(floor(x / 5.0)) * 6151 + int(floor(z / 5.0)) * 32749)
		return Color("7466b4").lerp(Color("55498f"), shade * 0.8)
	if p.distance_to(STARFALL) < STARFALL_R + 16.0 and h > 0.9:
		var tile := (int(floor(x / 4.0)) + int(floor(z / 4.0))) % 2 == 0
		return Color("8089b4") if tile else Color("6f79a6")
	if not cave_at(p, 1.0).is_empty():
		return Color("4a4650").lerp(Color("37333c"), Util.hash01(int(floor(x / 2.0)) * 6151 + int(floor(z / 2.0)) * 32749))
	for e: Dictionary in EXTRA:
		if p.distance_to(e["c"]) < EXTRA_R + 16.0 and h > 0.9:
			return _extra_color(e["id"], x, z, h)
	if p.distance_to(EMBER) < EMBER_R + 16.0 and h > 0.9:
		return Color("5c524d") if h > 1.6 else Color("4a403c")
	if p.distance_to(CORAL) < CORAL_R + 16.0 and h > 0.9:
		return Color("f2e6b4") if h > 1.6 else Color("e8d89a")
	if snow:
		return Color("eef6fb") if h > 1.2 else Color("c9d8e0")
	if h < 1.0:
		return Color("e3d49c")  # sand
	if bog:
		return Color("55663a") if h < 3.0 else Color("46572f")
	if p.distance_to(TRENCH) < TRENCH_R + 10.0:
		return Color("6d6a66")
	var rd: float = river_info(x, z)[0]
	if rd < RIVER_HALF + 3.0 or p.distance_to(LAKE_C) < LAKE_R + 5.0:
		return Color("c6b985")
	# village plazas
	for c in [VILLAGE, FACTORY, HAMLET]:
		var r := VILLAGE_R if c == VILLAGE else (FACTORY_R if c == FACTORY else HAMLET_R)
		if p.distance_to(c) < r * 0.62:
			return Color("a9a089") if c != FACTORY else Color("8f9296")
	if h > 9.5:
		return Color("8a8f86")  # rock
	var t := clampf((h - 1.0) / 9.0, 0.0, 1.0)
	var grass := Color("4f9440").lerp(Color("37742f"), t)
	var pd := path_dist(x, z)
	if pd < 3.4:
		return grass.lerp(Color("b59a6a"), smoothstep(3.4, 1.4, pd))
	return grass


## ---- The Hollow Deep: a sealed underground lake with four islands (see Hollow, RealmBuilder) ----
## It lies far outside the normal map (nothing else is there) and has its own height field.
## Every Terrain query (height, water, walking, swimming, fishing) answers for it too.
const REALM_C := Vector2(0, 1500)
const REALM_R := 128.0             ## the height field of the realm covers this radius
const REALM_WALK_R := 112.0        ## nobody walks or swims past this (the cave wall)
const REALM_LEVEL := 0.0           ## lake surface
const REALM_FLOOR := -6.0          ## lake bottom (swimmable: under 7 m deep)
const REALM_ISLANDS := [
	{"id": "gate", "c": Vector2(0, 1562), "r": 24.0},       ## arrival: the Warden, the Seal and the way out
	{"id": "tide", "c": Vector2(-64, 1490), "r": 17.0},     ## Tide Isle (west)
	{"id": "ember", "c": Vector2(64, 1490), "r": 17.0},     ## Ember Isle (east)
	{"id": "echo", "c": Vector2(0, 1430), "r": 17.0},       ## Echo Isle (north)
]


static func in_realm(x: float, z: float) -> bool:
	return z > REALM_C.y - REALM_R - 2.0 and Vector2(x, z).distance_to(REALM_C) < REALM_R


static func realm_island(id: String) -> Dictionary:
	for isl: Dictionary in REALM_ISLANDS:
		if isl["id"] == id:
			return isl
	return {}


static func realm_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d0 := p.distance_to(REALM_C)
	# lake bed with gentle ripples
	var h := REALM_FLOOR + (_hills.get_noise_2d(x * 1.7, z * 1.7) * 0.5 + 0.5) * 1.2
	for isl: Dictionary in REALM_ISLANDS:
		var r: float = isl["r"]
		var d := p.distance_to(isl["c"])
		if d < r + 12.0:
			var k := 1.0 - smoothstep(r - 2.0, r + 9.0, d)
			h = maxf(h, lerpf(REALM_FLOOR, ISLAND_Y + 0.4 * (1.0 - smoothstep(0.0, r, d)), k))
	# the cave wall: the lake bed climbs into rock near the rim
	if d0 > REALM_WALK_R - 6.0:
		h = maxf(h, lerpf(h, 12.0, smoothstep(REALM_WALK_R - 6.0, REALM_R - 4.0, d0)))
	return h


static func realm_color(x: float, z: float, h: float) -> Color:
	var n := Util.hash01(int(floor(x / 3.0)) * 6151 + int(floor(z / 3.0)) * 32749)
	if h < REALM_LEVEL - 1.5:
		return Color("1c2a34").lerp(Color("142029"), n)
	if h < REALM_LEVEL + 0.6:
		return Color("36454a")
	if Vector2(x, z).distance_to(REALM_C) > REALM_WALK_R - 8.0:
		return Color("3a3640").lerp(Color("2a2730"), n)
	return Color("4f5a63").lerp(Color("3d4750"), n * 0.9)


## ---- Sunken Atlantis: a drowned city under a glass dome, reached through the village portal ----
## Like the Hollow Deep it lies far outside the normal map, with its own height field. Four
## districts (islands) sit in a shallow sea; the water around each one has its own fish.
const ATL_C := Vector2(0, 2000)
const ATL_R := 150.0               ## the height field covers this radius
const ATL_WALK_R := 134.0          ## nobody walks or swims past this (the dome wall)
const ATL_LEVEL := 0.0             ## sea surface
const ATL_FLOOR := -6.5            ## sea bed (swimmable: under 7 m deep)
const ATL_ZONES := [
	{"id": "plaza", "c": Vector2(0, 2078), "r": 28.0, "water": "atlantis_shallows", "name": "Lantern Plaza"},
	{"id": "forum", "c": Vector2(-84, 2000), "r": 26.0, "water": "atlantis_ruins", "name": "Sunken Forum"},
	{"id": "reef", "c": Vector2(84, 2000), "r": 26.0, "water": "atlantis_reef", "name": "Pearl Reef"},
	{"id": "throne", "c": Vector2(0, 1922), "r": 28.0, "water": "atlantis_abyss", "name": "Abyssal Throne"},
]


static func in_atlantis(x: float, z: float) -> bool:
	return z > ATL_C.y - ATL_R - 2.0 and Vector2(x, z).distance_to(ATL_C) < ATL_R


static func atlantis_zone(id: String) -> Dictionary:
	for zn: Dictionary in ATL_ZONES:
		if zn["id"] == id:
			return zn
	return {}


## The district nearest to this point (its water decides which fish bite).
static func atlantis_nearest_zone(x: float, z: float) -> Dictionary:
	var best: Dictionary = ATL_ZONES[0]
	var bd := 1e9
	for zn: Dictionary in ATL_ZONES:
		var d := Vector2(x, z).distance_to(zn["c"]) - float(zn["r"])
		if d < bd:
			bd = d
			best = zn
	return best


static func atlantis_water(x: float, z: float) -> String:
	return atlantis_nearest_zone(x, z)["water"]


static func atlantis_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var d0 := p.distance_to(ATL_C)
	var h := ATL_FLOOR + (_hills.get_noise_2d(x * 1.3, z * 1.3) * 0.5 + 0.5) * 1.2
	for zn: Dictionary in ATL_ZONES:
		var r: float = zn["r"]
		var d := p.distance_to(zn["c"])
		if d < r + 12.0:
			var k := 1.0 - smoothstep(r - 2.0, r + 9.0, d)
			h = maxf(h, lerpf(ATL_FLOOR, ISLAND_Y + 0.4 * (1.0 - smoothstep(0.0, r, d)), k))
	if d0 > ATL_WALK_R - 6.0:
		h = maxf(h, lerpf(h, 14.0, smoothstep(ATL_WALK_R - 6.0, ATL_R - 4.0, d0)))
	return h


static func atlantis_color(x: float, z: float, h: float) -> Color:
	var n := Util.hash01(int(floor(x / 3.0)) * 6151 + int(floor(z / 3.0)) * 32749)
	if h < ATL_LEVEL - 1.5:
		return Color("2a6a78").lerp(Color("1e5565"), n)
	if h < ATL_LEVEL + 0.6:
		return Color("8ac0c0")
	if Vector2(x, z).distance_to(ATL_C) > ATL_WALK_R - 8.0:
		return Color("2a4a60").lerp(Color("1c3548"), n)
	var zn := atlantis_nearest_zone(x, z)
	match String(zn["id"]):
		"reef": return Color("d8c8b0").lerp(Color("c4a890"), n)
		"forum": return Color("c8ccd4").lerp(Color("aeb4c0"), n * 0.8)
		"throne": return Color("8a94b8").lerp(Color("6e7aa0"), n * 0.8)
	return Color("e4dccb").lerp(Color("cfc6b2"), n * 0.8)
