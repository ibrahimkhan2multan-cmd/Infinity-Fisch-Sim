class_name IslandDecorExtra
extends RefCounted
## Scenery for the five outer islands: Stormbreak Isle (lightning rods, black rock spires and
## a beacon tower), Sunscar Dunes (dunes, palms, a sun pyramid), Wraith Isle (graveyard, dead
## trees, ghost lanterns, a crypt), Emerald Canopy (giant trees, a jade temple) and Cloudreach
## Isle (floating stones, white pillars, a sky gate). Baked from MeshBuilder primitives.

static func build(vb: VillageBuilder, id: String, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + id.hash() % 1000
	IslandDecor._lamp_path(vb, landing, center, 30.0, id == "cloud")
	match id:
		"storm": _storm(vb, rng, center, home_dir, landing)
		"dune": _dune(vb, rng, center, home_dir, landing)
		"ghost": _ghost(vb, rng, center, home_dir, landing)
		"jungle": _jungle(vb, rng, center, home_dir, landing)
		"cloud": _cloud(vb, rng, center, home_dir, landing)
		"hollow": _hollow(vb, rng, center, home_dir, landing)


## Scatters merged props (one mesh, one collision body) over the island away from the pier walk.
## `maker(rng)` returns [MeshBuilder, collision size]; `glow` > 0 uses the magic material.
static func _field(vb: VillageBuilder, label: String, center: Vector2, landing: Vector2, rng: RandomNumberGenerator,
		count: int, r_min: float, r_max: float, glow: float, maker: Callable) -> void:
	var field := MeshBuilder.new()
	var shapes: Array = []
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 24:
		tries += 1
		var p := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(r_min, r_max)
		if not IslandDecor._ground_ok(p) or IslandDecor._dist_to_segment(p, landing, center) < 8.0:
			continue
		var y := Terrain.height_at(p.x, p.y)
		var made: Array = maker.call(rng)
		var yaw := rng.randf() * TAU
		field.append(made[0], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y - 0.1, p.y)))
		var size: Vector3 = made[1]
		if size != Vector3.ZERO:
			shapes.append([Vector3(p.x, y + size.y * 0.5, p.y), size])
		placed += 1
	if field.is_empty():
		return
	var mesh: Mesh = IslandDecor._magic_mesh(field, glow) if glow > 0.0 else field.build()
	var mi := IslandDecor._mesh_node(vb, mesh, Vector3.ZERO)
	mi.name = label
	if not shapes.is_empty():
		IslandDecor._body(mi, shapes)


static func _landmark_pos(center: Vector2, home_dir: Vector2, dist: float) -> Vector2:
	return center - home_dir * dist


static func _place(vb: VillageBuilder, b: MeshBuilder, p: Vector2, label: String, shapes: Array, glow := 0.0) -> MeshInstance3D:
	var mesh: Mesh = IslandDecor._magic_mesh(b, glow) if glow > 0.0 else b.build()
	var mi := IslandDecor._mesh_node(vb, mesh, Vector3(p.x, Terrain.height_at(p.x, p.y), p.y))
	mi.name = label
	if not shapes.is_empty():
		IslandDecor._body(mi, shapes)
	return mi


# ---- Stormbreak Isle ----------------------------------------------------------------

static func _storm(vb: VillageBuilder, rng: RandomNumberGenerator, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	_field(vb, "BlackSpires", center, landing, rng, 40, 34.0, 62.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(2.5, 7.0)
		var w := r.randf_range(0.8, 1.7)
		b.cylinder(Vector3.ZERO, w, w * 0.35, h, 5, Color("2c333c"), Color("4a5560"))
		return [b, Vector3(w * 1.6, h, w * 1.6)])
	_field(vb, "LightningRods", center, landing, rng, 14, 30.0, 58.0, 1.8, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(7.0, 11.0)
		b.cylinder(Vector3.ZERO, 0.22, 0.12, h, 6, Color("c8d0d8"))
		b.sphere(Vector3(0, h + 0.3, 0), 0.45, Color("fff3a0"), 6, 4)
		return [b, Vector3(0.6, h, 0.6)])
	# the Storm Beacon, opposite the pier
	var bp := _landmark_pos(center, home_dir, 46.0)
	var t := MeshBuilder.new()
	t.cylinder(Vector3.ZERO, 5.0, 3.4, 16.0, 10, Color("39424d"), Color("56606c"))
	t.cylinder(Vector3(0, 16.0, 0), 4.2, 4.2, 0.8, 10, Color("20262d"))
	t.cylinder(Vector3(0, 16.8, 0), 2.4, 2.4, 2.2, 8, Color("fff3a0"))
	t.cone(Vector3(0, 19.0, 0), 3.4, 2.4, 8, Color("20262d"))
	var beacon := _place(vb, t, bp, "StormBeacon", [[Vector3(0, 9.0, 0), Vector3(9.0, 18.0, 9.0)]])
	var light := OmniLight3D.new()
	light.position = Vector3(0, 17.8, 0)
	light.light_color = Color("fff0a0")
	light.omni_range = 40.0
	light.light_energy = 2.0
	beacon.add_child(light)
	# rain that never stops over the island
	IslandDecor._particles(vb, Vector3(center.x, 26.0, center.y), Vector3(58, 2, 58), Color(0.7, 0.8, 1.0, 0.6), 160,
		Vector3(0, -18.0, 0), 4.0, 0.12, 2.2)
	IslandDecor._particles(vb, Vector3(bp.x, 20.0, bp.y), Vector3(10, 6, 10), Color(1.0, 0.95, 0.55, 0.8), 30,
		Vector3(0, 0.0, 0), 3.0, 0.25, 1.2)


# ---- Sunscar Dunes ------------------------------------------------------------------

static func _dune(vb: VillageBuilder, rng: RandomNumberGenerator, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	_field(vb, "SandDunes", center, landing, rng, 26, 34.0, 62.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var s := r.randf_range(3.0, 6.5)
		b.sphere(Vector3(0, 0, 0), s, Color("e2bd74"), 9, 5, Vector3(1.6, 0.34, 1.0))
		return [b, Vector3.ZERO])
	_field(vb, "DesertPalms", center, landing, rng, 22, 30.0, 58.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(5.0, 7.5)
		b.cylinder(Vector3.ZERO, 0.34, 0.2, h, 6, Color("8a6a3a"))
		b.sphere(Vector3(0, h + 0.3, 0), 2.3, Color("3a9a4a"), 8, 5, Vector3(1, 0.42, 1))
		b.sphere(Vector3(0.9, h, 0.5), 1.6, Color("2f8a40"), 8, 5, Vector3(1, 0.4, 1))
		return [b, Vector3(0.8, h, 0.8)])
	_field(vb, "Cacti", center, landing, rng, 18, 30.0, 60.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(1.6, 3.0)
		b.cylinder(Vector3.ZERO, 0.32, 0.28, h, 6, Color("4a8a4a"))
		b.cylinder(Vector3(0.3, h * 0.45, 0), 0.18, 0.16, h * 0.4, 5, Color("4a8a4a"), Color(0, 0, 0, 0), Basis(Vector3.BACK, -1.1))
		return [b, Vector3(0.7, h, 0.7)])
	# the Sun Pyramid, opposite the pier
	var pp := _landmark_pos(center, home_dir, 44.0)
	var py := MeshBuilder.new()
	py.pyramid(Vector3.ZERO, 22.0, 22.0, 15.0, Color("d9b060"))
	py.pyramid(Vector3(0, 15.0, 0), 3.2, 3.2, 2.2, Color("ffd24a"))
	py.box(Vector3(0, 1.4, 11.2), Vector3(3.2, 2.8, 0.6), Color("2a2418"))
	_place(vb, py, pp, "SunPyramid", [[Vector3(0, 6.0, 0), Vector3(15.0, 12.0, 15.0)]])
	# two obelisks flanking the walk
	var dir := (center - landing).normalized()
	var side := Vector2(-dir.y, dir.x)
	for sg: float in [-1.0, 1.0]:
		var op: Vector2 = landing + dir * 14.0 + side * 6.0 * sg
		if IslandDecor._ground_ok(op):
			var ob := MeshBuilder.new()
			ob.cylinder(Vector3.ZERO, 0.9, 0.5, 7.0, 4, Color("d9b060"))
			ob.pyramid(Vector3(0, 7.0, 0), 1.0, 1.0, 1.0, Color("ffd24a"))
			_place(vb, ob, op, "Obelisk", [[Vector3(0, 3.5, 0), Vector3(1.8, 7.0, 1.8)]])
	IslandDecor._particles(vb, Vector3(center.x, 3.0, center.y), Vector3(58, 2, 58), Color(1.0, 0.85, 0.5, 0.35), 70,
		Vector3(0.6, 0.1, 0.2), 1.2, 0.5, 8.0)


# ---- Wraith Isle --------------------------------------------------------------------

static func _ghost(vb: VillageBuilder, rng: RandomNumberGenerator, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	_field(vb, "Gravestones", center, landing, rng, 50, 34.0, 60.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(0.9, 1.7)
		b.box(Vector3(0, h * 0.5, 0), Vector3(0.9, h, 0.25), Color("8a9296"))
		b.sphere(Vector3(0, h, 0), 0.45, Color("8a9296"), 6, 3, Vector3(1, 0.7, 0.3))
		return [b, Vector3(1.0, h, 0.5)])
	_field(vb, "DeadTrees", center, landing, rng, 26, 32.0, 60.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(4.0, 7.0)
		b.cylinder(Vector3.ZERO, 0.45, 0.14, h, 5, Color("3a3238"))
		b.cylinder(Vector3(0, h * 0.5, 0), 0.2, 0.05, h * 0.55, 4, Color("3a3238"), Color(0, 0, 0, 0), Basis(Vector3.BACK, 0.9))
		b.cylinder(Vector3(0, h * 0.7, 0), 0.16, 0.04, h * 0.4, 4, Color("3a3238"), Color(0, 0, 0, 0), Basis(Vector3.BACK, -0.8))
		return [b, Vector3(0.9, h, 0.9)])
	_field(vb, "GhostLanterns", center, landing, rng, 24, 20.0, 60.0, 2.2, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(2.0, 3.6)
		b.cylinder(Vector3.ZERO, 0.08, 0.08, h, 5, Color("5a5a60"))
		b.sphere(Vector3(0, h + 0.3, 0), 0.38, Color("9affd8"), 6, 4)
		return [b, Vector3.ZERO])
	# the Crypt, opposite the pier
	var cp := _landmark_pos(center, home_dir, 44.0)
	var c := MeshBuilder.new()
	c.box(Vector3(0, 3.0, 0), Vector3(12.0, 6.0, 9.0), Color("8f999c"))
	c.pyramid(Vector3(0, 6.0, 0), 13.5, 10.5, 3.6, Color("4a5560"))
	c.box(Vector3(0, 1.6, 4.6), Vector3(2.6, 3.2, 0.5), Color("1a2024"))
	for sx: float in [-1.0, 1.0]:
		c.cylinder(Vector3(sx * 5.4, 0, 4.9), 0.5, 0.45, 5.0, 6, Color("aab4b6"))
	_place(vb, c, cp, "WraithCrypt", [[Vector3(0, 4.0, 0), Vector3(12.0, 8.0, 9.0)]])
	IslandDecor._particles(vb, Vector3(center.x, 2.2, center.y), Vector3(58, 1.4, 58), Color(0.75, 0.95, 0.9, 0.3), 90,
		Vector3(0, 0.05, 0), 0.5, 3.2, 14.0)
	IslandDecor._particles(vb, Vector3(center.x, 4.0, center.y), Vector3(55, 3, 55), Color(0.55, 1.0, 0.8, 0.8), 40,
		Vector3(0, 0.2, 0), 0.6, 0.4, 10.0)


# ---- Emerald Canopy -----------------------------------------------------------------

static func _jungle(vb: VillageBuilder, rng: RandomNumberGenerator, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	_field(vb, "JungleTrees", center, landing, rng, 44, 32.0, 62.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(7.0, 12.0)
		b.cylinder(Vector3.ZERO, 0.7, 0.4, h, 6, Color("5a4030"))
		var cols := [Color("2f8a3a"), Color("267a34"), Color("3a9a44")]
		for i in 4:
			var a := TAU * i / 4.0 + r.randf()
			var rr := 0.0 if i == 0 else r.randf_range(1.4, 2.6)
			b.sphere(Vector3(cos(a) * rr, h + r.randf_range(0.0, 1.4), sin(a) * rr), r.randf_range(2.2, 3.2), cols[i % 3], 7, 4)
		return [b, Vector3(1.4, h, 1.4)])
	_field(vb, "Ferns", center, landing, rng, 40, 30.0, 62.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		for i in 5:
			var a := TAU * i / 5.0
			b.cylinder(Vector3.ZERO, 0.1, 0.02, r.randf_range(1.2, 1.9), 4, Color("3aa04a"), Color(0, 0, 0, 0), Basis(Vector3(-sin(a), 0, cos(a)), 0.7))
		return [b, Vector3.ZERO])
	# the World Tree, opposite the pier
	var wp := _landmark_pos(center, home_dir, 44.0)
	var w := MeshBuilder.new()
	w.cylinder(Vector3.ZERO, 3.6, 2.2, 22.0, 8, Color("4a3426"), Color("6a4a34"))
	for i in 6:
		var a := TAU * i / 6.0
		w.cylinder(Vector3(cos(a) * 2.6, 0, sin(a) * 2.6), 1.4, 0.2, 5.0, 5, Color("4a3426"), Color(0, 0, 0, 0), Basis(Vector3(-sin(a), 0, cos(a)), -0.5))
	for i in 7:
		var a := TAU * i / 7.0
		var rr := 0.0 if i == 0 else 6.5
		w.sphere(Vector3(cos(a) * rr, 24.0 + (3.0 if i == 0 else 0.0), sin(a) * rr), 7.5 if i == 0 else 6.0, Color("2a8a3a") if i % 2 == 0 else Color("34a044"), 8, 5)
	_place(vb, w, wp, "WorldTree", [[Vector3(0, 10.0, 0), Vector3(7.0, 20.0, 7.0)]])
	# the Jade Temple steps beside it
	var jp := wp + Vector2(home_dir.y, -home_dir.x) * 20.0
	var j := MeshBuilder.new()
	for i in 4:
		var s := 14.0 - 3.0 * i
		j.box(Vector3(0, 0.7 + 1.4 * i, 0), Vector3(s, 1.4, s), Color("6ab894") if i % 2 == 0 else Color("58a080"))
	j.box(Vector3(0, 6.6, 0), Vector3(3.0, 2.6, 3.0), Color("8affc8"))
	_place(vb, j, jp, "JadeTemple", [[Vector3(0, 3.0, 0), Vector3(14.0, 6.0, 14.0)]])
	IslandDecor._particles(vb, Vector3(center.x, 6.0, center.y), Vector3(55, 5, 55), Color(1.0, 0.9, 0.5, 0.7), 60,
		Vector3(0, 0.1, 0), 0.5, 0.25, 10.0)


# ---- Cloudreach Isle ----------------------------------------------------------------

static func _cloud(vb: VillageBuilder, rng: RandomNumberGenerator, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	_field(vb, "CloudPuffs", center, landing, rng, 30, 32.0, 62.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		for i in 3:
			b.sphere(Vector3(r.randf_range(-1.6, 1.6), 0.8 + r.randf_range(0.0, 0.6), r.randf_range(-1.2, 1.2)), r.randf_range(1.3, 2.2), Color("ffffff"), 7, 4, Vector3(1, 0.7, 1))
		return [b, Vector3.ZERO])
	_field(vb, "WhitePillars", center, landing, rng, 16, 30.0, 60.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(3.0, 7.0)
		b.cylinder(Vector3.ZERO, 0.7, 0.6, h, 8, Color("f2f4ff"))
		b.box(Vector3(0, h + 0.2, 0), Vector3(1.8, 0.4, 1.8), Color("dfe4f5"))
		return [b, Vector3(1.5, h, 1.5)])
	# floating stones hovering over the island and its water
	var stones := MeshBuilder.new()
	for i in 14:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(20.0, 70.0)
		var s := rng.randf_range(1.6, 3.6)
		var sp := Vector3(cos(a) * rr, rng.randf_range(10.0, 22.0), sin(a) * rr)
		stones.sphere(sp, s, Color("e6ecfa"), 6, 4, Vector3(1.2, 0.7, 1.0))
		stones.cone(sp - Vector3(0, s * 0.5, 0), s * 0.8, -s * 1.1, 6, Color("c8d2ec"))
	var smi := IslandDecor._mesh_node(vb, stones.build(), Vector3(center.x, 0, center.y))
	smi.name = "FloatingStones"
	# the Sky Gate, opposite the pier
	var gp := _landmark_pos(center, home_dir, 44.0)
	var g := MeshBuilder.new()
	for sx: float in [-1.0, 1.0]:
		g.cylinder(Vector3(sx * 5.0, 0, 0), 1.1, 0.9, 12.0, 8, Color("f4f6ff"))
		g.sphere(Vector3(sx * 5.0, 12.6, 0), 1.3, Color("ffe08a"), 6, 4)
	g.box(Vector3(0, 12.2, 0), Vector3(12.4, 1.1, 1.8), Color("dfe4f5"))
	g.box(Vector3(0, 13.2, 0), Vector3(10.0, 0.8, 1.4), Color("f4f6ff"))
	g.cylinder(Vector3(0, 1.0, 0), 4.0, 4.0, 0.5, 10, Color("dfe4f5"))
	var gmi := _place(vb, g, gp, "SkyGate", [[Vector3(-5.0, 6.0, 0), Vector3(2.4, 12.0, 2.4)], [Vector3(5.0, 6.0, 0), Vector3(2.4, 12.0, 2.4)]])
	gmi.rotation.y = atan2(home_dir.x, home_dir.y)
	IslandDecor._particles(vb, Vector3(center.x, 12.0, center.y), Vector3(60, 8, 60), Color(1.0, 1.0, 1.0, 0.45), 60,
		Vector3(0, 0.15, 0), 0.4, 0.8, 14.0)


# ---- Hollowmaw Isle: grey rock, glowing moss and the tunnel to the Hollow Deep ----------

static func _hollow(vb: VillageBuilder, rng: RandomNumberGenerator, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	_field(vb, "GreySpires", center, landing, rng, 26, 14.0, 60.0, 0.0, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		var h := r.randf_range(2.5, 7.0)
		b.cone(Vector3.ZERO, r.randf_range(0.9, 1.7), h, 6, Color("4c5660").lerp(Color("3a434c"), r.randf()))
		return [b, Vector3(1.6, h * 0.7, 1.6)])
	_field(vb, "GlowMoss", center, landing, rng, 34, 10.0, 60.0, 1.5, func(r: RandomNumberGenerator) -> Array:
		var b := MeshBuilder.new()
		b.sphere(Vector3(0, 0.15, 0), r.randf_range(0.5, 1.0), Color("6affd0"), 6, 4, Vector3(1.4, 0.4, 1.2))
		return [b, Vector3.ZERO])
	# the mountain with the tunnel, on the side away from the pier
	var mp := Hollow.mouth_pos()
	var yaw := atan2(home_dir.x, home_dir.y)
	var m := MeshBuilder.new()
	m.ellipsoid(Vector3(0, 4.0, -13.0), Vector3(17.0, 12.0, 15.0), Color("49535d"), Color("49535d"), 12, 7)
	for sx: float in [-1.0, 1.0]:
		m.cylinder(Vector3(sx * 5.4, 0, -0.6), 1.9, 1.6, 8.0, 7, Color("56616c"))
		m.sphere(Vector3(sx * 5.4, 8.0, -0.6), 2.0, Color("56616c"), 6, 4, Vector3(1, 0.8, 1))
	m.box(Vector3(0, 8.4, -0.6), Vector3(12.6, 2.0, 3.0), Color("56616c"))
	m.box(Vector3(0, 3.6, -3.2), Vector3(8.6, 7.4, 0.5), Color("05080a"))      ## the dark opening
	var mi := _place(vb, m, mp, "HollowmawTunnel", [
		[Vector3(0, 6.0, -13.0), Vector3(30.0, 12.0, 20.0)],
		[Vector3(-5.4, 4.0, -0.6), Vector3(3.6, 8.0, 3.6)], [Vector3(5.4, 4.0, -0.6), Vector3(3.6, 8.0, 3.6)]])
	mi.rotation.y = yaw
	# glowing runes over the opening
	var runes := MeshBuilder.new()
	for i in 5:
		runes.box(Vector3((float(i) - 2.0) * 1.6, 8.5, 1.0), Vector3(0.7, 0.9, 0.12), Color("7affd8"))
	var rmi := _place(vb, runes, mp, "TunnelRunes", [], 2.0)
	rmi.rotation.y = yaw
	# the boulders that fall behind you (hidden until the entrance cinematic)
	var seal := Node3D.new()
	seal.name = "SealBoulders"
	seal.position = Vector3(mp.x, Terrain.height_at(mp.x, mp.y), mp.y)
	seal.rotation.y = yaw
	var bi := 0
	for bx: float in [-3.2, 0.0, 3.2]:
		for by: float in [0.9, 3.2, 5.4]:
			var bm := MeshBuilder.new()
			var bs := 1.5 + 0.35 * float((bi * 7) % 3)
			bm.sphere(Vector3.ZERO, bs, Color("5a646e").lerp(Color("3a424a"), float(bi % 4) * 0.25), 7, 5, Vector3(1.1, 0.9, 1.0))
			var bmi := MeshInstance3D.new()
			bmi.mesh = bm.build()
			bmi.position = Vector3(bx, by, -1.2)
			bmi.name = "Boulder%d" % bi
			seal.add_child(bmi)
			bi += 1
	seal.visible = false
	vb.world.add_child(seal)
	var sign := Props.label("THE HOLLOW TUNNEL  -  permit: level 30, $100,000", 0.62, Color("9affe0"), 12)
	sign.position = Vector3(mp.x, Terrain.height_at(mp.x, mp.y) + 11.2, mp.y)
	vb.world.add_child(sign)
	var fr := Hollow.mouth_front()
	var it := Interactable.new().setup("Enter the tunnel", "hollow_enter", 4.0, {})
	it.name = "TunnelEntrance"
	it.position = Vector3(fr.x, Terrain.height_at(fr.x, fr.y) + 1.0, fr.y)
	vb.world.add_child(it)
