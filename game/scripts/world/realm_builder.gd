class_name RealmBuilder
extends RefCounted
## Builds the Hollow Deep (see Terrain.REALM_* and Hollow): the floor of the underground lake
## with its four islands, the lake surface, the rock dome with glowing "stars", lights, each
## island's scenery, the Warden, the three question stones, the Seal with its sockets, the
## God Rod chest and the way out. All of it lives far outside the normal map.

const CELL := 3.0
const DOME_SLICES := 32
const DOME_STACKS := 10
const DOME_H := 74.0

var world: Node3D
var pois: PoiBuilder
var root: Node3D
var stones: Dictionary = {}           ## key id -> Node3D
var seal_gems: Array = []             ## three sockets, in Hollow.ORDER
var seal_rocks: Node3D
var seal_body: StaticBody3D
var exit_glow: MeshInstance3D
var seal_it: Interactable
var exit_it: Interactable
var warden_it: Interactable
var _broken := false
var _was_closed := false


func build(w: Node3D, p: PoiBuilder) -> void:
	world = w
	pois = p
	root = Node3D.new()
	root.name = "HollowDeep"
	world.add_child(root)
	_floor()
	_water()
	_dome()
	_lights()
	_islands()
	_gate()
	apply_state()
	var cb := func(): apply_state()
	Game.items_changed.connect(cb)
	world.tree_exiting.connect(func(): Game.items_changed.disconnect(cb))


# ---- the lake floor and the islands -------------------------------------------------

func _floor() -> void:
	var half := Terrain.REALM_R
	var n := int(ceil(half * 2.0 / CELL)) + 1
	var x0 := Terrain.REALM_C.x - half
	var z0 := Terrain.REALM_C.y - half
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			hs[j * n + i] = Terrain.height_at(x0 + i * CELL, z0 + j * CELL)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for j in n - 1:
		for i in n - 1:
			var xa := x0 + i * CELL
			var za := z0 + j * CELL
			if Vector2(xa + CELL * 0.5, za + CELL * 0.5).distance_to(Terrain.REALM_C) > Terrain.REALM_R - 4.0:
				continue
			var a := Vector3(xa, hs[j * n + i], za)
			var b := Vector3(xa + CELL, hs[j * n + i + 1], za)
			var c := Vector3(xa + CELL, hs[(j + 1) * n + i + 1], za + CELL)
			var d := Vector3(xa, hs[(j + 1) * n + i], za + CELL)
			var col := Terrain.biome_color(xa + CELL * 0.5, za + CELL * 0.5, (a.y + b.y + c.y + d.y) * 0.25)
			for tri in [[a, b, c], [a, c, d]]:      # clockwise seen from above = front face up
				for v: Vector3 in tri:
					st.set_color(col)
					st.add_vertex(v)
					faces.append(v)
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "RealmFloor"
	mi.mesh = mesh
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)


func _water() -> void:
	var disc := MeshInstance3D.new()
	disc.name = "RealmWater"
	var cm := CylinderMesh.new()
	cm.top_radius = Terrain.REALM_R - 8.0
	cm.bottom_radius = Terrain.REALM_R - 8.0
	cm.height = 0.04
	cm.radial_segments = 40
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.06, 0.28, 0.34, 0.82)
	mat.emission_enabled = true
	mat.emission = Color(0.05, 0.4, 0.45)
	mat.emission_energy_multiplier = 0.25
	mat.roughness = 0.12
	mat.metallic = 0.25
	cm.material = mat
	disc.mesh = cm
	disc.position = Vector3(Terrain.REALM_C.x, Terrain.REALM_LEVEL, Terrain.REALM_C.y)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)


func _dome() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := Terrain.REALM_R - 2.0
	var tmax := 1.75
	for si in DOME_STACKS:
		var t0 := tmax * float(si) / DOME_STACKS
		var t1 := tmax * float(si + 1) / DOME_STACKS
		for sj in DOME_SLICES:
			var p0 := TAU * float(sj) / DOME_SLICES
			var p1 := TAU * float(sj + 1) / DOME_SLICES
			var a := _dp(r, t0, p0, si, sj)
			var b := _dp(r, t0, p1, si, sj + 1)
			var c := _dp(r, t1, p1, si + 1, sj + 1)
			var d := _dp(r, t1, p0, si + 1, sj)
			var n := Util.hash01(si * 17 + sj * 131 + 5)
			var col := Color("2e2c36").lerp(Color("1a1920"), n)
			for tri in [[a, b, c], [a, c, d]]:
				for v: Vector3 in tri:
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "RealmDome"
	mi.mesh = mesh
	mi.position = Vector3(Terrain.REALM_C.x, 0, Terrain.REALM_C.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# glowing crystal "stars" hanging from the ceiling
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var stars := MeshBuilder.new()
	for i in 150:
		var th := rng.randf_range(0.05, 1.25)
		var ph := rng.randf() * TAU
		var pt := _dp(r - 1.5, th, ph, 3, 3)
		var col := Color("7affd8").lerp(Color("9ac8ff"), rng.randf())
		stars.cone(pt, rng.randf_range(0.4, 1.1), -rng.randf_range(2.0, 6.0), 5, col)
	var smi := MeshInstance3D.new()
	smi.name = "CeilingCrystals"
	smi.mesh = IslandDecor._magic_mesh(stars, 1.7)
	smi.position = Vector3(Terrain.REALM_C.x, 0, Terrain.REALM_C.y)
	root.add_child(smi)


func _dp(r: float, theta: float, phi: float, si: int, sj: int) -> Vector3:
	var bump := 1.0 + (Util.hash01(si * 131 + (sj % DOME_SLICES) * 7919) - 0.5) * 0.06
	return Vector3(r * bump * sin(theta) * cos(phi), DOME_H * bump * cos(theta), r * bump * sin(theta) * sin(phi))


func _lights() -> void:
	var l := OmniLight3D.new()
	l.name = "RealmGlow"
	l.position = Vector3(Terrain.REALM_C.x, 46.0, Terrain.REALM_C.y)
	l.light_color = Color("8affe0")
	l.omni_range = 120.0
	l.light_energy = 0.9
	l.shadow_enabled = false
	root.add_child(l)
	var cols := {"gate": Color("ffe9a0"), "tide": Color("5ac8ff"), "ember": Hollow.EMBER_FLAME_COLOR, "echo": Color("c08aff")}
	for isl: Dictionary in Terrain.REALM_ISLANDS:
		var c: Vector2 = isl["c"]
		var o := OmniLight3D.new()
		o.name = "IslandLight_" + String(isl["id"])
		o.position = Vector3(c.x, 9.0, c.y)
		o.light_color = cols[isl["id"]]
		o.omni_range = 42.0
		o.light_energy = 1.3
		o.shadow_enabled = false
		root.add_child(o)


# ---- scenery -------------------------------------------------------------------------

func _islands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for isl: Dictionary in Terrain.REALM_ISLANDS:
		var id: String = isl["id"]
		var c: Vector2 = isl["c"]
		var r: float = isl["r"]
		var rocks := MeshBuilder.new()
		var glow := MeshBuilder.new()
		var shapes: Array = []
		var theme := {"gate": Color("ffe9a0"), "tide": Color("5ac8ff"), "ember": Color("ff9a6a"), "echo": Color("c08aff")}[id] as Color
		for i in 16:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(r * 0.45, r * 0.9)
			var p := c + Vector2.from_angle(a) * rr
			if p.distance_to(Hollow.SEAL_POS) < 9.0 or p.distance_to(Hollow.WARDEN_POS) < 4.0 or p.distance_to(Hollow.CHEST_POS) < 4.0 or p.distance_to(Hollow.ARRIVAL_POS) < 5.0:
				continue
			if id == "tide" and absf(p.distance_to(c + Vector2(6, 0)) - 11.0) < 3.0:
				continue     # keep the ring of spires readable
			var h := Terrain.height_at(p.x, p.y)
			if h < 1.8:
				continue
			var s := rng.randf_range(0.6, 1.6)
			if i % 2 == 0:
				glow.cone(Vector3(p.x, h, p.y), s * 0.45, s * 2.6, 5, theme.lerp(Color.WHITE, 0.25))
			else:
				rocks.cone(Vector3(p.x, h, p.y), s * 0.8, s * 1.8, 6, Color("4a4f58"))
				shapes.append([Vector3(p.x, h + s * 0.7, p.y), Vector3(s * 1.2, s * 1.4, s * 1.2)])
		var rmi := MeshInstance3D.new()
		rmi.name = "Rocks_" + id
		rmi.mesh = rocks.build()
		root.add_child(rmi)
		if not shapes.is_empty():
			IslandDecor._body(rmi, shapes)
		var gmi := MeshInstance3D.new()
		gmi.name = "Crystals_" + id
		gmi.mesh = IslandDecor._magic_mesh(glow, 1.6)
		root.add_child(gmi)
		var title := Props.label(["ARRIVAL ISLE", "TIDE ISLE", "EMBER ISLE", "ECHO ISLE"][["gate", "tide", "ember", "echo"].find(id)], 0.9, theme, 12)
		title.position = Vector3(c.x, 15.0, c.y)
		root.add_child(title)
	_tide_ring()
	_ember_brazier()
	_echo_stones()
	for k in Hollow.KEYS:
		_stone(k)


func _tide_ring() -> void:
	var c: Vector2 = (Terrain.realm_island("tide")["c"] as Vector2) + Vector2(6, 0)
	var b := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var shapes: Array = []
	for i in Hollow.TIDE_SPIRES:
		var a := TAU * float(i) / float(Hollow.TIDE_SPIRES)
		var p := c + Vector2.from_angle(a) * 11.0
		var h := Terrain.height_at(p.x, p.y)
		b.cone(Vector3(p.x, h, p.y), 1.1, 5.0, 6, Color("3f5f78"))
		glow.cone(Vector3(p.x, h + 4.2, p.y), 0.55, 2.4, 6, Color("7ad8ff"))
		shapes.append([Vector3(p.x, h + 2.2, p.y), Vector3(1.6, 4.4, 1.6)])
	var mi := MeshInstance3D.new()
	mi.name = "TideSpires"
	mi.mesh = b.build()
	root.add_child(mi)
	IslandDecor._body(mi, shapes)
	var gi := MeshInstance3D.new()
	gi.name = "TideSpireTips"
	gi.mesh = IslandDecor._magic_mesh(glow, 2.4)
	root.add_child(gi)


func _ember_brazier() -> void:
	var c: Vector2 = Terrain.realm_island("ember")["c"]
	var h := Terrain.height_at(c.x, c.y)
	var b := MeshBuilder.new()
	b.cylinder(Vector3(c.x, h, c.y), 2.2, 1.8, 0.8, 8, Color("4a4048"))
	b.cylinder(Vector3(c.x, h + 0.8, c.y), 0.7, 0.9, 2.6, 8, Color("5a4e58"))
	b.cylinder(Vector3(c.x, h + 3.4, c.y), 1.8, 1.0, 0.7, 8, Color("3a3238"))
	var mi := MeshInstance3D.new()
	mi.name = "EmberBrazier"
	mi.mesh = b.build()
	root.add_child(mi)
	IslandDecor._body(mi, [[Vector3(c.x, h + 1.8, c.y), Vector3(3.6, 3.6, 3.6)]])
	var fl := MeshBuilder.new()
	fl.cone(Vector3(c.x, h + 4.1, c.y), 1.1, 3.2, 7, Hollow.EMBER_FLAME_COLOR)
	fl.cone(Vector3(c.x + 0.4, h + 4.1, c.y), 0.6, 2.2, 6, Hollow.EMBER_FLAME_COLOR.lightened(0.35))
	var fmesh := ArrayMesh.new()
	fl.add_surface(fmesh, MeshBuilder.glow_material(3.0))
	var fmi := MeshInstance3D.new()
	fmi.name = "EmberFlame"
	fmi.mesh = fmesh
	root.add_child(fmi)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(c.x, h + 5.0, c.y)
	lamp.light_color = Hollow.EMBER_FLAME_COLOR
	lamp.omni_range = 26.0
	lamp.light_energy = 1.6
	lamp.shadow_enabled = false
	root.add_child(lamp)
	# a few small red/green/white braziers elsewhere so the colour question has distractors
	var cols := [Color("ff4a3a"), Color("5aff7a"), Color("ffffff")]
	for i in cols.size():
		var p := c + Vector2.from_angle(PI * (0.4 + 0.6 * float(i))) * 13.0
		var ph := Terrain.height_at(p.x, p.y)
		if ph < 1.8:
			continue
		var tb := MeshBuilder.new()
		tb.cylinder(Vector3(p.x, ph, p.y), 0.5, 0.4, 1.0, 6, Color("4a4048"))
		tb.cone(Vector3(p.x, ph + 1.0, p.y), 0.3, 0.8, 6, cols[i] as Color)
		var tm := MeshInstance3D.new()
		tm.name = "EmberTorch%d" % i
		tm.mesh = IslandDecor._magic_mesh(tb, 1.2)
		root.add_child(tm)


func _echo_stones() -> void:
	var c: Vector2 = Terrain.realm_island("echo")["c"]
	var b := MeshBuilder.new()
	var shapes: Array = []
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		var p := c + Vector2.from_angle(a) * 10.0
		var h := Terrain.height_at(p.x, p.y)
		b.box(Vector3(p.x, h + 1.8, p.y), Vector3(1.4, 3.6, 0.7), Color("5a5470"))
		shapes.append([Vector3(p.x, h + 1.8, p.y), Vector3(1.4, 3.6, 1.4)])
	var mi := MeshInstance3D.new()
	mi.name = "EchoStones"
	mi.mesh = b.build()
	root.add_child(mi)
	IslandDecor._body(mi, shapes)


func _stone(k: String) -> void:
	var st: Dictionary = Hollow.STONES[k]
	var col: Color = Hollow.KEY_COLORS[k]
	var node := Node3D.new()
	node.name = "HollowStone_" + k
	node.position = pois._pos(st["pos"])
	var mb := MeshBuilder.new()
	mb.cylinder(Vector3.ZERO, 1.4, 1.2, 0.5, 8, Color("4d5260"))
	mb.cylinder(Vector3(0, 0.5, 0), 0.9, 0.5, 2.8, 6, Color("7a8094"))
	mb.cone(Vector3(0, 3.3, 0), 0.5, 0.9, 6, Color("9aa0b8"))
	var glow := MeshBuilder.new()
	glow.ellipsoid(Vector3(0, 1.9, 0.45), Vector3(0.3, 0.55, 0.08), col, col.lightened(0.3), 8, 5)
	glow.ellipsoid(Vector3(0, 1.1, 0.6), Vector3(0.22, 0.22, 0.08), col, col.lightened(0.3), 8, 5)
	var smi := MeshInstance3D.new()
	smi.mesh = mb.build()
	node.add_child(smi)
	var gm := ArrayMesh.new()
	glow.add_surface(gm, MeshBuilder.glow_material(3.0))
	var gmi := MeshInstance3D.new()
	gmi.name = "Glyph"
	gmi.mesh = gm
	node.add_child(gmi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 3.6, 2.0)
	cs.shape = box
	cs.position = Vector3(0, 1.8, 0)
	body.add_child(cs)
	node.add_child(body)
	var lab := Props.label(String(st["name"]).to_upper(), 0.6, col, 12)
	lab.position = Vector3(0, 4.6, 0)
	node.add_child(lab)
	node.add_child(_beam(col, 40.0))
	var it := Interactable.new().setup("Examine the %s" % st["name"], "hollow_stone", 3.4, {"id": k})
	it.position = Vector3(0, 1.0, 1.8)
	node.add_child(it)
	root.add_child(node)
	stones[k] = node


func _beam(col: Color, h: float) -> MeshInstance3D:
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.2
	bcm.bottom_radius = 0.9
	bcm.height = h
	bcm.radial_segments = 10
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(col.r, col.g, col.b, 0.28)
	bcm.material = bmat
	beam.mesh = bcm
	beam.position = Vector3(0, h * 0.5, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visibility_range_end = 300.0
	return beam


# ---- the arrival island: Warden, Seal, chest, way out ------------------------------------

func _gate() -> void:
	var wp := pois._pos(Hollow.WARDEN_POS)
	var warden := pois.village._npc("The Warden", "Keeper of the Seal", wp, 0.4, Color("1f4a50"), Color("16303a"), Color("9affe0"), "hood")
	warden.name = "Warden"
	warden_it = Interactable.new().setup("Speak with the Warden", "hollow_warden", 3.4, {})
	warden_it.position = wp + Vector3(0, 1.0, 0)
	world.add_child(warden_it)
	# the Seal: a slab with three sockets in front of a heap of boulders, over the tunnel
	var sp := Hollow.SEAL_POS
	var sy := Terrain.height_at(sp.x, sp.y)
	seal_rocks = Node3D.new()
	seal_rocks.name = "SealRocks"
	seal_rocks.position = Vector3(sp.x, sy, sp.y)
	var sb := MeshBuilder.new()
	sb.box(Vector3(0, 4.0, 0), Vector3(11.0, 8.0, 1.6), Color("4a505c"))
	sb.box(Vector3(0, 8.4, 0), Vector3(12.6, 1.2, 2.2), Color("5a6070"))
	for i in 9:
		var bx := (float(i) - 4.0) * 1.5
		sb.sphere(Vector3(bx, 1.2 + float(i % 3) * 1.3, 1.4 + float(i % 2) * 0.5), 1.5 + 0.3 * float(i % 3), Color("565c68").lerp(Color("373c46"), float(i % 4) * 0.25), 7, 5, Vector3(1.1, 0.9, 1.0))
	var smi := MeshInstance3D.new()
	smi.mesh = sb.build()
	seal_rocks.add_child(smi)
	seal_body = StaticBody3D.new()
	var scs := CollisionShape3D.new()
	var sbox := BoxShape3D.new()
	sbox.size = Vector3(12.6, 9.0, 4.6)
	scs.shape = sbox
	scs.position = Vector3(0, 4.5, 0.8)
	seal_body.add_child(scs)
	seal_rocks.add_child(seal_body)
	var rl := Props.label("THE SEAL", 0.9, Color("9affe0"), 12)
	rl.position = Vector3(0, 11.0, 0)
	seal_rocks.add_child(rl)
	root.add_child(seal_rocks)
	for i in Hollow.ORDER.size():
		var k: String = Hollow.ORDER[i]
		var col: Color = Hollow.KEY_COLORS[k]
		var gm := MeshBuilder.new()
		gm.ellipsoid(Vector3.ZERO, Vector3(0.45, 0.6, 0.2), col, col.lightened(0.3), 8, 5)
		var gmesh := ArrayMesh.new()
		gm.add_surface(gmesh, MeshBuilder.glow_material(3.4))
		var gem := MeshInstance3D.new()
		gem.name = "SealGem_" + k
		gem.mesh = gmesh
		gem.position = Vector3(sp.x + (float(i) - 1.0) * 2.6, sy + 4.4, sp.y - 0.95)
		gem.visible = false
		root.add_child(gem)
		seal_gems.append(gem)
	# the dark way out, revealed when the Seal breaks
	var eg := MeshBuilder.new()
	eg.box(Vector3(0, 3.6, 0), Vector3(8.0, 7.2, 0.3), Color("9affe0"))
	var egm := ArrayMesh.new()
	eg.add_surface(egm, MeshBuilder.glow_material(1.4))
	exit_glow = MeshInstance3D.new()
	exit_glow.name = "TunnelLight"
	exit_glow.mesh = egm
	exit_glow.position = Vector3(sp.x, sy, sp.y + 0.2)
	root.add_child(exit_glow)
	var front := pois._pos(sp - Vector2(0, 3.2), 1.0)
	seal_it = Interactable.new().setup("Examine the Seal", "hollow_seal", 4.2, {})
	seal_it.position = front
	world.add_child(seal_it)
	exit_it = Interactable.new().setup(Hollow.EXIT_PROMPT, "hollow_exit", 4.2, {})
	exit_it.position = front + Vector3(0, 0, 0.5)
	world.add_child(exit_it)
	pois._chest("hollow_vault", Hollow.CHEST_POS, "relic", "hollow_vault", "Open the chest of the Hollow God")


## Shows the state of the mystery (called whenever items change).
func apply_state() -> void:
	for k in stones:
		var n: Node3D = stones[k]
		var held := Hollow.has_key(k)
		(n.get_node("Glyph") as MeshInstance3D).visible = not held
		(n.get_node("Beam") as MeshInstance3D).visible = not held
	var placed := Hollow.placed_list()
	for i in seal_gems.size():
		(seal_gems[i] as MeshInstance3D).visible = placed.has(Hollow.ORDER[i]) or Hollow.seal_open()
	var open := Hollow.seal_open()
	if seal_rocks != null:
		seal_body.collision_layer = 0 if open else 1
		seal_body.collision_mask = 0
		if open and not _broken:
			_broken = true
			if seal_rocks.is_inside_tree() and _was_closed:
				_crumble()
			else:
				seal_rocks.visible = false
		elif not open:
			_broken = false
			seal_rocks.visible = true
			seal_rocks.scale = Vector3.ONE
			seal_rocks.position.y = Terrain.height_at(Hollow.SEAL_POS.x, Hollow.SEAL_POS.y)
		_was_closed = not open
	if exit_glow != null:
		exit_glow.visible = open
	if seal_it != null:
		pois._set_use(seal_it, not open)
		pois._set_use(exit_it, open)
		# the gems stay lit on the broken slab's remains? no: the slab is gone once open
		for g in seal_gems:
			(g as MeshInstance3D).visible = (g as MeshInstance3D).visible and not open
	var v: Node3D = pois.chest_nodes.get("hollow_vault")
	if v != null:
		var fin := Hollow.done()
		v.visible = open
		(v.get_node("Lid") as Node3D).rotation.x = -1.9 if fin else 0.0
		(v.get_node("Beam") as Node3D).visible = open and not fin
		pois._set_use(v.get_node("Use") as Interactable, open and not fin)


## The rocks of the Seal sink and crumble when the third key is placed.
func _crumble() -> void:
	Sfx.play("thunder", 0.9)
	var dust := CPUParticles3D.new()
	dust.position = Vector3(0, 3.0, 1.0)
	dust.amount = 60
	dust.lifetime = 2.2
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.direction = Vector3(0, 1, 0.6)
	dust.spread = 70.0
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 6.0
	dust.gravity = Vector3(0, -2.0, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.72, 0.76, 0.5)
	sm.material = m
	dust.mesh = sm
	dust.emitting = true
	seal_rocks.add_child(dust)
	var tw := seal_rocks.create_tween()
	tw.tween_property(seal_rocks, "position:y", seal_rocks.position.y - 9.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): if is_instance_valid(seal_rocks): seal_rocks.visible = false)
