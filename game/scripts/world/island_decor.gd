class_name IslandDecor
extends RefCounted
## Scenery for the three big late-game islands: Blossom Isle (cherry blossom, torii gate,
## pagoda hill), Crystal Isle (glowing crystal fields, a giant crystal, a crystal arch) and
## Starfall Isle (marble temple dais, obelisks, floating golden ring, falling stars).
## Everything is baked from MeshBuilder primitives like the rest of the world.

static var _magic: ShaderMaterial = null
static var _dot_tex: GradientTexture2D = null


static func magic_material(strength := 1.6, pulse := 0.3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/magic_glow.gdshader")
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("pulse", pulse)
	return m


static func build(vb: VillageBuilder, id: String, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	match id:
		"blossom": _blossom(vb, center, home_dir, landing)
		"crystal": _crystal(vb, center, home_dir, landing)
		"starfall": _starfall(vb, center, home_dir, landing)
		"storm", "dune", "ghost", "jungle", "cloud", "hollow": IslandDecorExtra.build(vb, id, center, home_dir, landing)


# ---- shared helpers ---------------------------------------------------------------

static func _ground_ok(p: Vector2) -> bool:
	return Terrain.height_at(p.x, p.y) > 1.5 and Terrain.walkable(p.x, p.y) and not Terrain.on_walk_zone(p.x, p.y)


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Collision for a decoration: one StaticBody3D holding box shapes ([local pos, size] pairs).
static func _body(parent: Node3D, shapes: Array) -> void:
	var body := StaticBody3D.new()
	for sh: Array in shapes:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = sh[1]
		cs.shape = box
		cs.position = sh[0]
		body.add_child(cs)
	parent.add_child(body)


static func _mesh_node(vb: VillageBuilder, mesh: Mesh, pos: Vector3, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	vb.world.add_child(mi)
	return mi


## Lamps along the walk from the pier to the plaza, one on each side.
static func _lamp_path(vb: VillageBuilder, landing: Vector2, center: Vector2, until: float, crystal := false) -> void:
	var dir := (center - landing).normalized()
	var side := Vector2(-dir.y, dir.x)
	var lamp: Mesh = Props.lantern_post()
	var d := 8.0
	while d < landing.distance_to(center) - until:
		for sg: float in [-1.0, 1.0]:
			var p: Vector2 = landing + dir * d + side * 3.6 * sg
			if not _ground_ok(p):
				continue
			if crystal:
				var b := MeshBuilder.new()
				b.cylinder(Vector3.ZERO, 0.45, 0.45, 1.5, 6, Color("7ad8ff"))
				b.cone(Vector3(0, 1.5, 0), 0.45, 0.9, 6, Color("c8f4ff"))
				var mi := _mesh_node(vb, _magic_mesh(b), Vector3(p.x, Terrain.height_at(p.x, p.y), p.y))
				mi.name = "CrystalLamp"
			else:
				_mesh_node(vb, lamp, Vector3(p.x, Terrain.height_at(p.x, p.y), p.y))
		d += 9.0


static func _magic_mesh(b: MeshBuilder, strength := 1.8) -> ArrayMesh:
	var mesh := b.build(magic_material(strength))
	return mesh


## Soft round dot used by the particle effects.
static func _dot() -> GradientTexture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_dot_tex = GradientTexture2D.new()
		_dot_tex.gradient = g
		_dot_tex.fill = GradientTexture2D.FILL_RADIAL
		_dot_tex.fill_from = Vector2(0.5, 0.5)
		_dot_tex.fill_to = Vector2(1.0, 0.5)
		_dot_tex.width = 64
		_dot_tex.height = 64
	return _dot_tex


static func _particles(vb: VillageBuilder, pos: Vector3, box: Vector3, col: Color, amount: int,
		gravity: Vector3, speed: float, size: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.gravity = gravity
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color = col
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.visibility_range_end = 260.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vb.world.add_child(p)
	return p


# ---- Blossom Isle -------------------------------------------------------------------

static func _blossom_tree(rng: RandomNumberGenerator) -> MeshBuilder:
	var b := MeshBuilder.new()
	var h := rng.randf_range(3.6, 5.0)
	b.cylinder(Vector3.ZERO, 0.55, 0.32, h, 6, Color("6b4a3a"))
	b.cylinder(Vector3(0, h * 0.55, 0), 0.22, 0.12, h * 0.55, 5, Color("6b4a3a"), Color(0, 0, 0, 0), Basis(Vector3.BACK, 0.7))
	var cols := [Color("ffb6d0"), Color("ffc9dc"), Color("f79ac0"), Color("ffe0ec")]
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf() * 0.6
		var r := 0.0 if i == 0 else rng.randf_range(1.2, 2.1)
		b.sphere(Vector3(cos(a) * r, h + rng.randf_range(0.2, 1.3), sin(a) * r), rng.randf_range(1.5, 2.3), cols[i % cols.size()], 7, 4)
	return b


static func _torii(yaw_dir: Vector2) -> MeshBuilder:
	var b := MeshBuilder.new()
	var red := Color("d8342a")
	var dark := Color("2c2c30")
	for sx in [-1.0, 1.0]:
		b.cylinder(Vector3(sx * 3.2, 0, 0), 0.5, 0.42, 7.0, 8, red)
		b.cylinder(Vector3(sx * 3.2, 0, 0), 0.62, 0.62, 0.5, 8, dark)
	b.box(Vector3(0, 5.2, 0), Vector3(8.4, 0.45, 0.45), red)
	b.box(Vector3(0, 7.2, 0), Vector3(10.2, 0.6, 0.9), dark)
	b.box(Vector3(0, 7.7, 0), Vector3(9.4, 0.35, 0.7), red)
	b.box(Vector3(0, 6.2, 0), Vector3(0.5, 1.9, 0.4), dark)
	return b


static func _pagoda(pos: Vector3, vb: VillageBuilder) -> void:
	var b := MeshBuilder.new()
	b.cylinder(Vector3.ZERO, 8.5, 8.0, 0.9, 8, Color("c9c6bd"))
	var w := 6.2
	var y := 0.9
	for t in StarMystery.PAGODA_ROOFS:
		var wall_h := 3.0
		b.box(Vector3(0, y + wall_h * 0.5, 0), Vector3(w, wall_h, w), Color("f2ece0"))
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * w * 0.5, y + wall_h * 0.5, 0), Vector3(0.35, wall_h, 0.35), Color("a8302a"))
			b.box(Vector3(0, y + wall_h * 0.5, s * w * 0.5), Vector3(0.35, wall_h, 0.35), Color("a8302a"))
		b.pyramid(Vector3(0, y + wall_h, 0), w + 2.8, w + 2.8, 1.7, Color("2f5f6a") if t % 2 == 0 else Color("3a7a86"))
		y += wall_h + 1.1
		w -= 1.1
	b.cylinder(Vector3(0, y, 0), 0.18, 0.1, 3.4, 6, Color("d8b24a"))
	b.sphere(Vector3(0, y + 3.0, 0), 0.4, Color("d8b24a"), 6, 4)
	var mi := _mesh_node(vb, b.build(), pos)
	mi.name = "Pagoda"
	_body(mi, [[Vector3(0, 6.0, 0), Vector3(6.4, 12.0, 6.4)], [Vector3(0, 0.45, 0), Vector3(15.0, 0.9, 15.0)]])


static func _blossom(vb: VillageBuilder, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	_lamp_path(vb, landing, center, 36.0)
	# torii gate over the walk from the pier
	var dir := (center - landing).normalized()
	var gp := landing + dir * 10.0
	var gate := _mesh_node(vb, _torii(dir).build(), Vector3(gp.x, Terrain.height_at(gp.x, gp.y), gp.y), atan2(dir.x, dir.y))
	gate.name = "ToriiGate"
	# pagoda on its hill
	var hp := Terrain.BLOSSOM_HILL
	_pagoda(Vector3(hp.x, Terrain.height_at(hp.x, hp.y), hp.y), vb)
	# cherry blossom grove (one merged mesh, one body of trunk colliders)
	var grove := MeshBuilder.new()
	var trunks: Array = []
	var placed := 0
	var tries := 0
	while placed < 38 and tries < 600:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(40.0, 66.0)
		var p := center + Vector2.from_angle(a) * r
		if not _ground_ok(p) or _dist_to_segment(p, landing, center) < 7.0 or p.distance_to(hp) < 10.0:
			continue
		var y := Terrain.height_at(p.x, p.y)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.35)), Vector3(p.x, y - 0.05, p.y))
		grove.append(_blossom_tree(rng), xf)
		trunks.append([Vector3(p.x, y + 1.5, p.y), Vector3(1.0, 3.0, 1.0)])
		placed += 1
	var gmi := _mesh_node(vb, grove.build(), Vector3.ZERO)
	gmi.name = "BlossomGrove"
	_body(gmi, trunks)
	# falling petals over the whole island
	_particles(vb, Vector3(center.x, 16.0, center.y), Vector3(60, 2, 60), Color(1.0, 0.72, 0.85, 0.85), 90,
		Vector3(0.3, -1.1, 0.15), 0.8, 0.55, 14.0)


# ---- Crystal Isle -------------------------------------------------------------------

static func _crystal_cluster(rng: RandomNumberGenerator, size: float) -> MeshBuilder:
	var b := MeshBuilder.new()
	var pal := [Color("8a5aff"), Color("5adcff"), Color("ff6ad8"), Color("6affc8"), Color("b08aff")]
	var n := rng.randi_range(3, 6)
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.5
		var off := Vector3(cos(a), 0, sin(a)) * (0.0 if i == 0 else rng.randf_range(0.6, 1.5)) * size
		var tilt := Basis(Vector3(-sin(a), 0, cos(a)), 0.0 if i == 0 else rng.randf_range(0.15, 0.45))
		var hh := size * (rng.randf_range(2.6, 3.4) if i == 0 else rng.randf_range(1.3, 2.4))
		var rr := size * rng.randf_range(0.3, 0.45)
		var col: Color = pal[rng.randi() % pal.size()]
		b.cylinder(off, rr, rr, hh * 0.7, 6, col.darkened(0.1), col, tilt)
		b.cylinder(off + tilt * Vector3.UP * hh * 0.7, rr, 0.0, hh * 0.3, 6, col.lightened(0.25), Color(0, 0, 0, 0), tilt)
	return b


static func _crystal(vb: VillageBuilder, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7777
	_lamp_path(vb, landing, center, 36.0, true)
	var field := MeshBuilder.new()
	var shapes: Array = []
	var placed := 0
	var tries := 0
	while placed < 46 and tries < 800:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(40.0, 68.0)
		var p := center + Vector2.from_angle(a) * r
		if not _ground_ok(p) or _dist_to_segment(p, landing, center) < 8.0:
			continue
		var y := Terrain.height_at(p.x, p.y)
		var sz := rng.randf_range(0.8, 2.1)
		field.append(_crystal_cluster(rng, sz), Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, y - 0.1, p.y)))
		shapes.append([Vector3(p.x, y + sz * 1.5, p.y), Vector3(sz * 1.6, sz * 3.0, sz * 1.6)])
		placed += 1
	var fmi := _mesh_node(vb, _magic_mesh(field, 1.7), Vector3.ZERO)
	fmi.name = "CrystalField"
	_body(fmi, shapes)
	# the Great Crystal, opposite the pier
	var gp := center - home_dir * 52.0
	var gc := MeshBuilder.new()
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 31
	gc.append(_crystal_cluster(rng2, 5.5), Transform3D.IDENTITY)
	var gmi := _mesh_node(vb, _magic_mesh(gc, 2.2), Vector3(gp.x, Terrain.height_at(gp.x, gp.y) - 0.2, gp.y))
	gmi.name = "GreatCrystal"
	_body(gmi, [[Vector3(0, 8.0, 0), Vector3(8.0, 16.0, 8.0)]])
	# a ring of prism pillars around the Great Crystal (the Prism Stone's riddle counts them)
	var ring := MeshBuilder.new()
	var ring_shapes: Array = []
	var pcols := [Color("8a5aff"), Color("5adcff"), Color("ff6ad8"), Color("6affc8")]
	for i in StarMystery.CRYSTAL_PILLARS:
		var pa := TAU * float(i) / float(StarMystery.CRYSTAL_PILLARS)
		var pw := gp + Vector2.from_angle(pa) * 12.5
		var po := Vector3(pw.x - gp.x, Terrain.height_at(pw.x, pw.y) - Terrain.height_at(gp.x, gp.y) - 0.5, pw.y - gp.y)
		var pc: Color = pcols[i % pcols.size()]
		ring.cylinder(po, 1.3, 1.1, 7.5, 6, pc.darkened(0.1), pc)
		ring.cylinder(po + Vector3(0, 7.5, 0), 1.1, 0.0, 2.8, 6, pc.lightened(0.3))
		ring_shapes.append([po + Vector3(0, 4.2, 0), Vector3(2.4, 8.4, 2.4)])
	var rmi := _mesh_node(vb, _magic_mesh(ring, 2.0), Vector3(gp.x, Terrain.height_at(gp.x, gp.y), gp.y))
	rmi.name = "PrismPillars"
	_body(rmi, ring_shapes)
	# a crystal arch over the walk from the pier
	var dir := (center - landing).normalized()
	var side := Vector2(-dir.y, dir.x)
	var ap := landing + dir * 11.0
	var arch := MeshBuilder.new()
	for sg: float in [-1.0, 1.0]:
		var base: Vector3 = Vector3(side.x, 0, side.y) * 4.4 * sg
		var lean := Basis(Vector3(dir.x, 0, dir.y), -0.42 * sg)
		arch.cylinder(base, 0.9, 0.5, 11.0, 6, Color("8a5aff"), Color("5adcff"), lean)
	var ay := Terrain.height_at(ap.x, ap.y)
	var amesh := _mesh_node(vb, _magic_mesh(arch, 2.0), Vector3(ap.x, ay, ap.y))
	amesh.name = "CrystalArch"
	# drifting light motes
	_particles(vb, Vector3(center.x, 8.0, center.y), Vector3(58, 6, 58), Color(0.55, 0.85, 1.0, 0.8), 80,
		Vector3(0, 0.25, 0), 0.5, 0.45, 12.0)
	_particles(vb, Vector3(center.x, 6.0, center.y), Vector3(58, 5, 58), Color(0.85, 0.5, 1.0, 0.7), 50,
		Vector3(0, 0.2, 0), 0.4, 0.55, 14.0)


# ---- Starfall Isle ------------------------------------------------------------------

static func _starfall(vb: VillageBuilder, center: Vector2, home_dir: Vector2, landing: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	_lamp_path(vb, landing, center, 40.0)
	var base_y := Terrain.STARFALL_DAIS_Y
	var cy := Terrain.height_at(center.x, center.y)
	# the temple sits behind the plaza, away from the pier
	var tp := StarMystery.temple_pos()
	var temple := MeshBuilder.new()
	var marble := Color("f4f6ff")
	var gold := Color("e8c24a")
	temple.cylinder(Vector3.ZERO, 17.0, 16.0, 0.8, 16, Color("dfe4f5"))
	temple.cylinder(Vector3(0, 0.8, 0), 15.0, 14.5, 0.6, 16, marble)
	var cols: Array = []
	var nc := StarMystery.TEMPLE_COLUMNS
	for i in nc:
		var a := TAU * i / float(nc)
		var pc := Vector3(cos(a) * 12.5, 1.4, sin(a) * 12.5)
		temple.cylinder(pc, 0.95, 0.8, 9.0, 8, marble)
		temple.cylinder(pc + Vector3(0, 9.0, 0), 1.25, 1.25, 0.5, 8, gold)
		temple.cylinder(pc, 1.25, 1.25, 0.5, 8, gold)
		cols.append([Vector3(pc.x, 5.9, pc.z), Vector3(1.9, 9.0, 1.9)])
	for i in nc:
		var a0 := TAU * i / float(nc)
		var a1 := TAU * (i + 1) / float(nc)
		var m := Vector3(cos(a0) + cos(a1), 0, sin(a0) + sin(a1)) * 0.5 * 12.5
		var ang := atan2(m.x, m.z)
		var ln := 2.0 * 12.5 * sin(PI / float(nc))
		temple.box(Vector3(m.x, 11.2, m.z), Vector3(1.1, 0.9, ln + 0.4), marble.darkened(0.04), Basis(Vector3.UP, ang + PI * 0.5))
	temple.sphere(Vector3(0, 11.6, 0), 12.6, gold, 16, 6, Vector3(1, 0.42, 1))
	temple.cylinder(Vector3(0, 16.4, 0), 0.9, 0.2, 3.0, 8, gold)
	# altar
	temple.cylinder(Vector3(0, 1.4, 0), 2.6, 2.2, 1.6, 10, Color("dfe4f5"))
	var tmi := _mesh_node(vb, temple.build(), Vector3(tp.x, base_y, tp.y))
	tmi.name = "StarTemple"
	_body(tmi, cols + [[Vector3(0, 2.2, 0), Vector3(5.2, 2.4, 5.2)]])
	# the star orb floating over the altar
	var orb := MeshBuilder.new()
	orb.sphere(Vector3.ZERO, 1.5, Color("fff6c8"), 10, 6)
	orb.sphere(Vector3.ZERO, 0.9, Color("ffffff"), 8, 5)
	var omi := _mesh_node(vb, orb.build(magic_material(3.2, 0.5)), Vector3(tp.x, base_y + 5.6, tp.y))
	omi.name = "StarOrb"
	omi.set_script(preload("res://scripts/world/bob.gd"))
	omi.set_process(true)
	# floating golden ring turning above the temple
	var ring_root := Node3D.new()
	ring_root.set_script(preload("res://scripts/world/spin_y.gd"))
	ring_root.position = Vector3(tp.x, base_y + 27.0, tp.y)
	vb.world.add_child(ring_root)
	var ring := MeshBuilder.new()
	for i in 20:
		var a := TAU * i / 20.0
		ring.box(Vector3(cos(a) * 11.0, 0, sin(a) * 11.0), Vector3(1.0, 0.7, 3.6), Color("ffd96a"), Basis(Vector3.UP, a + PI * 0.5))
	for i in 5:
		var a := TAU * i / 5.0
		ring.sphere(Vector3(cos(a) * 11.0, 1.4, sin(a) * 11.0), 0.9, Color("fff6c8"), 6, 4)
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring.build(magic_material(2.4, 0.35))
	ring_root.add_child(rmi)
	# star obelisks: four around the plaza and eight more on the wide plain
	var obelisks: Array = []
	for i in 4:
		obelisks.append(center + Vector2.from_angle(TAU * (float(i) + 0.5) / 4.0 + 0.3) * 46.0)
	for i in 8:
		obelisks.append(center + Vector2.from_angle(TAU * float(i) / 8.0 + 0.2) * 100.0)
	for op: Vector2 in obelisks:
		if not _ground_ok(op) or _dist_to_segment(op, landing, center) < 8.0 or op.distance_to(Terrain.STARFALL_HILL) < 22.0:
			continue
		var ob := MeshBuilder.new()
		ob.box(Vector3(0, 1.0, 0), Vector3(3.0, 2.0, 3.0), Color("dfe4f5"))
		ob.cylinder(Vector3(0, 2.0, 0), 1.0, 0.55, 11.0, 4, marble, Color(0, 0, 0, 0), Basis(Vector3.UP, PI * 0.25))
		var oy := Terrain.height_at(op.x, op.y)
		var obm := _mesh_node(vb, ob.build(), Vector3(op.x, oy, op.y))
		obm.name = "Obelisk"
		_body(obm, [[Vector3(0, 6.0, 0), Vector3(3.0, 12.0, 3.0)]])
		var tip := MeshBuilder.new()
		tip.sphere(Vector3.ZERO, 0.9, Color("fff0a8"), 8, 5)
		var tm := _mesh_node(vb, tip.build(magic_material(3.0, 0.5)), Vector3(op.x, oy + 13.2, op.y))
		tm.set_script(preload("res://scripts/world/bob.gd"))
		tm.set_process(true)
	# Astra's observatory on the hill at the far side of the island
	var hp := Terrain.STARFALL_HILL
	var hy := Terrain.height_at(hp.x, hp.y)
	var obs := MeshBuilder.new()
	obs.cylinder(Vector3(0, -2.0, 0), 8.5, 7.6, 2.8, 12, Color("c9cfe6"))
	obs.cylinder(Vector3.ZERO, 6.4, 6.0, 6.5, 12, marble)
	obs.sphere(Vector3(0, 6.4, 0), 6.3, gold, 14, 7, Vector3(1, 0.85, 1))
	obs.box(Vector3(0, 9.4, 4.6), Vector3(2.0, 6.0, 4.0), Color("1c2040"))
	obs.cylinder(Vector3(0, 9.0, 5.2), 0.55, 0.7, 5.5, 8, Color("e8c24a"), Color(0, 0, 0, 0), Basis(Vector3.RIGHT, -1.05))
	obs.sphere(Vector3(0, 12.2, 8.0), 0.8, Color("fff0a8"), 8, 5)
	var omi2 := _mesh_node(vb, obs.build(), Vector3(hp.x, hy, hp.y))
	omi2.name = "Observatory"
	_body(omi2, [[Vector3(0, 3.5, 0), Vector3(12.0, 8.0, 12.0)]])
	# glowing star-flowers scattered over the plain
	var flowers := MeshBuilder.new()
	var fplaced := 0
	var ftries := 0
	while fplaced < 70 and ftries < 500:
		ftries += 1
		var fp := center + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 112.0)
		if not _ground_ok(fp) or _dist_to_segment(fp, landing, center) < 5.0 or fp.distance_to(Terrain.STARFALL_HILL) < 14.0:
			continue
		var fy := Terrain.height_at(fp.x, fp.y)
		var fcol := Color("ffe9a0") if fplaced % 3 != 0 else Color("b8c8ff")
		flowers.cylinder(Vector3(fp.x, fy, fp.y), 0.07, 0.05, 0.9, 4, Color("6a7aa8"))
		flowers.sphere(Vector3(fp.x, fy + 1.0, fp.y), 0.32, fcol, 6, 4)
		fplaced += 1
	var fmi := _mesh_node(vb, _magic_mesh(flowers, 2.4), Vector3.ZERO)
	fmi.name = "StarFlowers"
	# falling stars and drifting stardust
	_particles(vb, Vector3(center.x, 40.0, center.y), Vector3(110, 2, 110), Color(1.0, 0.96, 0.75, 0.9), 90,
		Vector3(0.6, -3.2, 0.0), 1.0, 0.7, 12.0)
	_particles(vb, Vector3(center.x, 10.0, center.y), Vector3(100, 8, 100), Color(0.75, 0.8, 1.0, 0.6), 80,
		Vector3(0, 0.15, 0), 0.4, 0.4, 12.0)
