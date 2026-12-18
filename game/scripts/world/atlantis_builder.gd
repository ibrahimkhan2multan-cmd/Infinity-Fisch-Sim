class_name AtlantisBuilder
extends RefCounted
## Builds Sunken Atlantis (see Terrain.ATL_* and Atlantis): the sea bed with its four districts,
## the sea surface, the glass dome with glowing lights, each district's ruins and coral, the
## Archivist and his technology console, the return portal - and the Atlantis Portal arch in
## Driftwood Village that leads here. The city lies far outside the normal map.

const CELL := 3.0
const DOME_SLICES := 32
const DOME_STACKS := 10
const DOME_H := 80.0
const THEME := {"plaza": Color("ffe9a0"), "forum": Color("a8c8ff"), "reef": Color("ff9ac8"), "throne": Color("c0a0ff")}

var world: Node3D
var root: Node3D
var village_portal: Node3D
var return_portal: Node3D
var archivist: Npc
var enter_it: Interactable
var exit_it: Interactable
var tech_it: Interactable
var boss_it: Interactable
var lair: Node3D
var fx: AtlantisFx


func build(w: Node3D) -> void:
	world = w
	root = Node3D.new()
	root.name = "SunkenAtlantis"
	world.add_child(root)
	_floor()
	_water()
	_dome()
	_lights()
	for zn: Dictionary in Terrain.ATL_ZONES:
		_zone(zn)
	_plaza_services()
	_portals()
	_lair()
	fx = AtlantisFx.new()
	fx.visible = false
	root.add_child(fx)


# ---- sea bed, sea surface, glass dome ------------------------------------------------

func _floor() -> void:
	var half := Terrain.ATL_R
	var n := int(ceil(half * 2.0 / CELL)) + 1
	var x0 := Terrain.ATL_C.x - half
	var z0 := Terrain.ATL_C.y - half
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
			if Vector2(xa + CELL * 0.5, za + CELL * 0.5).distance_to(Terrain.ATL_C) > Terrain.ATL_R - 4.0:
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
	mi.name = "AtlantisFloor"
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
	disc.name = "AtlantisWater"
	var cm := CylinderMesh.new()
	cm.top_radius = Terrain.ATL_R - 8.0
	cm.bottom_radius = Terrain.ATL_R - 8.0
	cm.height = 0.04
	cm.radial_segments = 40
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.1, 0.5, 0.62, 0.78)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.55, 0.6)
	mat.emission_energy_multiplier = 0.3
	mat.roughness = 0.1
	mat.metallic = 0.3
	cm.material = mat
	disc.mesh = cm
	disc.position = Vector3(Terrain.ATL_C.x, Terrain.ATL_LEVEL, Terrain.ATL_C.y)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)


func _dome() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := Terrain.ATL_R - 2.0
	var tmax := 1.75
	for si in DOME_STACKS:
		var t0 := tmax * float(si) / DOME_STACKS
		var t1 := tmax * float(si + 1) / DOME_STACKS
		for sj in DOME_SLICES:
			var p0 := TAU * float(sj) / DOME_SLICES
			var p1 := TAU * float(sj + 1) / DOME_SLICES
			var a := _dp(r, t0, p0)
			var b := _dp(r, t0, p1)
			var c := _dp(r, t1, p1)
			var d := _dp(r, t1, p0)
			var n := Util.hash01(si * 17 + sj * 131 + 9)
			var col := Color("1d5a78").lerp(Color("0f3a58"), n)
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
	mi.name = "AtlantisDome"
	mi.mesh = mesh
	mi.position = Vector3(Terrain.ATL_C.x, 0, Terrain.ATL_C.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	# glowing jellyfish-lamps hanging from the dome and tall light shafts
	var rng := RandomNumberGenerator.new()
	rng.seed = 2468
	var lamps := MeshBuilder.new()
	for i in 130:
		var th := rng.randf_range(0.05, 1.3)
		var ph := rng.randf() * TAU
		var pt := _dp(r - 1.5, th, ph)
		var col := Color("7affff").lerp(Color("ffb0f0"), rng.randf())
		lamps.cone(pt, rng.randf_range(0.5, 1.3), -rng.randf_range(2.0, 6.5), 6, col)
	var lmi := MeshInstance3D.new()
	lmi.name = "DomeLamps"
	lmi.mesh = IslandDecor._magic_mesh(lamps, 1.8)
	lmi.position = Vector3(Terrain.ATL_C.x, 0, Terrain.ATL_C.y)
	root.add_child(lmi)


func _dp(r: float, theta: float, phi: float) -> Vector3:
	return Vector3(r * sin(theta) * cos(phi), DOME_H * cos(theta), r * sin(theta) * sin(phi))


func _lights() -> void:
	var l := OmniLight3D.new()
	l.name = "AtlantisGlow"
	l.position = Vector3(Terrain.ATL_C.x, 50.0, Terrain.ATL_C.y)
	l.light_color = Color("a0fff0")
	l.omni_range = 140.0
	l.light_energy = 1.1
	l.shadow_enabled = false
	root.add_child(l)
	for zn: Dictionary in Terrain.ATL_ZONES:
		var c: Vector2 = zn["c"]
		var o := OmniLight3D.new()
		o.name = "ZoneLight_" + String(zn["id"])
		o.position = Vector3(c.x, 10.0, c.y)
		o.light_color = THEME[zn["id"]]
		o.omni_range = 46.0
		o.light_energy = 1.4
		o.shadow_enabled = false
		root.add_child(o)


# ---- the four districts --------------------------------------------------------------

func _keep_clear(p: Vector2) -> bool:
	for q: Vector2 in [Atlantis.ARRIVAL_POS, Atlantis.RETURN_POS, Atlantis.ARCHIVIST_POS, Atlantis.CONSOLE_POS]:
		if p.distance_to(q) < 4.5:
			return true
	return false


func _column(b: MeshBuilder, shapes: Array, p: Vector2, h: float, tall: float, col: Color) -> void:
	b.cylinder(Vector3(p.x, h, p.y), 1.15, 1.15, 0.5, 8, col.darkened(0.1))
	b.cylinder(Vector3(p.x, h + 0.5, p.y), 0.8, 0.7, tall, 8, col)
	if tall > 4.0:
		b.cylinder(Vector3(p.x, h + 0.5 + tall, p.y), 1.1, 1.1, 0.5, 8, col.lightened(0.1))
	shapes.append([Vector3(p.x, h + (tall + 1.0) * 0.5, p.y), Vector3(1.8, tall + 1.0, 1.8)])


func _zone(zn: Dictionary) -> void:
	var id: String = zn["id"]
	var c: Vector2 = zn["c"]
	var r: float = zn["r"]
	var theme: Color = THEME[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + id.hash() % 1000
	var stone := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var shapes: Array = []
	match id:
		"plaza":
			for i in 8:
				var p := c + Vector2.from_angle(TAU * float(i) / 8.0 + 0.2) * (r - 7.0)
				if _keep_clear(p):
					continue
				var h := Terrain.height_at(p.x, p.y)
				_column(stone, shapes, p, h, 5.5, Color("e8e2d2"))
				glow.sphere(Vector3(p.x, h + 7.6, p.y), 0.55, theme, 6, 4)
			# the central statue of the Lantern Titan
			var h0 := Terrain.height_at(c.x, c.y)
			stone.cylinder(Vector3(c.x, h0, c.y), 4.0, 3.4, 0.9, 10, Color("d8d0bc"))
			stone.cylinder(Vector3(c.x, h0 + 0.9, c.y), 1.3, 0.9, 4.5, 8, Color("e8e2d2"))
			shapes.append([Vector3(c.x, h0 + 3.0, c.y), Vector3(5.0, 6.0, 5.0)])
			glow.sphere(Vector3(c.x, h0 + 6.2, c.y), 1.1, theme, 8, 5)
		"forum":
			for row in 2:
				for k in 6:
					var p := c + Vector2(-14.0 + 5.6 * float(k), -8.0 + 16.0 * float(row))
					var h := Terrain.height_at(p.x, p.y)
					if h < 1.8:
						continue
					_column(stone, shapes, p, h, rng.randf_range(1.5, 7.0), Color("c4c8d2"))
			for k in 4:                                    # steps of the council hall
				var h := Terrain.height_at(c.x, c.y)
				stone.box(Vector3(c.x, h + 0.3 + 0.35 * float(k), c.y + 18.0 - 2.2 * float(k)), Vector3(16.0 - 2.0 * float(k), 0.7, 2.2), Color("b4b8c4"))
			glow.cone(Vector3(c.x, Terrain.height_at(c.x, c.y), c.y), 0.9, 5.0, 6, theme)
		"reef":
			for i in 34:
				var a := rng.randf() * TAU
				var rr := rng.randf_range(r * 0.25, r * 0.92)
				var p := c + Vector2.from_angle(a) * rr
				if _keep_clear(p):
					continue
				var h := Terrain.height_at(p.x, p.y)
				if h < 1.8:
					continue
				var s := rng.randf_range(0.7, 2.0)
				var cols := [Color("ff7aa8"), Color("ff9a5a"), Color("c08aff"), Color("5affc8")]
				if i % 3 == 0:
					glow.cone(Vector3(p.x, h, p.y), s * 0.22, s * 4.5, 5, Color("5affa8"))     # glowing kelp
				else:
					stone.cone(Vector3(p.x, h, p.y), s * 0.9, s * 2.0, 6, cols[i % 4])
					shapes.append([Vector3(p.x, h + s * 0.8, p.y), Vector3(s * 1.3, s * 1.6, s * 1.3)])
		"throne":
			var h := Terrain.height_at(c.x, c.y)
			for k in 3:
				stone.box(Vector3(c.x, h + 0.4 + 0.8 * float(k), c.y), Vector3(12.0 - 3.0 * float(k), 0.8, 10.0 - 2.0 * float(k)), Color("8a90b0").lightened(0.06 * k))
			stone.box(Vector3(c.x, h + 4.2, c.y - 3.4), Vector3(4.0, 5.0, 1.2), Color("9aa0c0"))      # the high back
			stone.box(Vector3(c.x - 2.2, h + 3.2, c.y - 1.2), Vector3(0.8, 2.0, 4.0), Color("9aa0c0"))
			stone.box(Vector3(c.x + 2.2, h + 3.2, c.y - 1.2), Vector3(0.8, 2.0, 4.0), Color("9aa0c0"))
			shapes.append([Vector3(c.x, h + 1.6, c.y), Vector3(12.0, 3.2, 10.0)])
			# the trident
			stone.cylinder(Vector3(c.x + 7.0, h, c.y + 2.0), 0.25, 0.25, 9.0, 6, Color("d8c070"))
			glow.cone(Vector3(c.x + 7.0, h + 9.0, c.y + 2.0), 0.35, 2.4, 5, Color("ffe070"))
			glow.cone(Vector3(c.x + 6.0, h + 8.6, c.y + 2.0), 0.28, 1.8, 5, Color("ffe070"))
			glow.cone(Vector3(c.x + 8.0, h + 8.6, c.y + 2.0), 0.28, 1.8, 5, Color("ffe070"))
			for i in 8:
				var p := c + Vector2.from_angle(TAU * float(i) / 8.0 + 0.4) * (r - 4.0)
				var hh := Terrain.height_at(p.x, p.y)
				if hh < 1.8:
					continue
				_column(stone, shapes, p, hh, 6.0, Color("8a90b0"))
				glow.sphere(Vector3(p.x, hh + 7.7, p.y), 0.5, theme, 6, 4)
	var smi := MeshInstance3D.new()
	smi.name = "Ruins_" + id
	smi.mesh = stone.build()
	root.add_child(smi)
	if not shapes.is_empty():
		IslandDecor._body(smi, shapes)
	if not glow.is_empty():
		var gmi := MeshInstance3D.new()
		gmi.name = "Glow_" + id
		gmi.mesh = IslandDecor._magic_mesh(glow, 2.0)
		root.add_child(gmi)
	var title := Props.label(String(zn["name"]).to_upper(), 0.9, theme, 12)
	title.position = Vector3(c.x, 17.0, c.y)
	root.add_child(title)


# ---- the Archivist and the portals ----------------------------------------------------

func _plaza_services() -> void:
	var ap := Atlantis.ARCHIVIST_POS
	archivist = Npc.new()
	archivist.setup(Color("1f6a8a"), Color("e8e0c8"), Color("e0b08a"), Color("ffd24a"), "hood")
	archivist.init_npc("The Archivist", "Atlantean Technology", PI)
	archivist.position = Vector3(ap.x, Terrain.height_at(ap.x, ap.y), ap.y)
	world.add_child(archivist)
	var cp := Atlantis.CONSOLE_POS
	var ch := Terrain.height_at(cp.x, cp.y)
	var cb := MeshBuilder.new()
	cb.box(Vector3(cp.x, ch + 0.6, cp.y), Vector3(2.4, 1.2, 1.2), Color("5a7a98"))
	var cg := MeshBuilder.new()
	cg.box(Vector3(cp.x, ch + 1.3, cp.y), Vector3(2.0, 0.2, 0.9), Color("5affff"))
	var cmi := MeshInstance3D.new()
	cmi.name = "TechConsole"
	cmi.mesh = cb.build()
	root.add_child(cmi)
	IslandDecor._body(cmi, [[Vector3(cp.x, ch + 0.6, cp.y), Vector3(2.4, 1.2, 1.2)]])
	var cgi := MeshInstance3D.new()
	cgi.name = "TechConsoleGlow"
	cgi.mesh = IslandDecor._magic_mesh(cg, 2.4)
	root.add_child(cgi)
	var lab := Props.label("ATLANTEAN TECHNOLOGY", 0.7, Color("7affff"), 12)
	lab.position = Vector3(cp.x, ch + 3.6, cp.y)
	root.add_child(lab)
	tech_it = Interactable.new().setup("Atlantean Technology", "atlantis_tech", 4.2, {})
	tech_it.position = Vector3(cp.x, ch + 1.0, cp.y + 1.8)
	world.add_child(tech_it)


## A stone ring with a glowing, slowly turning gate. `yaw` is the direction it faces.
func portal_arch(pos: Vector3, yaw: float, theme: Color, label_text: String, parent: Node3D) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	node.rotation.y = yaw
	var stone := MeshBuilder.new()
	var segs := 16
	var rad := 3.4
	for i in segs:
		var a := TAU * float(i) / float(segs)
		var cx := cos(a) * rad
		var cy := 3.6 + sin(a) * rad
		if cy < 0.4:
			continue
		stone.box(Vector3(cx, cy, 0), Vector3(1.1, 1.1, 1.0), Color("b8bcc8").lerp(theme, 0.15 * float(i % 2)), Basis(Vector3.BACK, a))
	stone.box(Vector3(-rad, 0.5, 0), Vector3(1.5, 1.0, 1.4), Color("9a9eac"))
	stone.box(Vector3(rad, 0.5, 0), Vector3(1.5, 1.0, 1.4), Color("9a9eac"))
	var smi := MeshInstance3D.new()
	smi.mesh = stone.build()
	node.add_child(smi)
	var body := StaticBody3D.new()
	for sx in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.4, 7.0, 1.4)
		cs.shape = bx
		cs.position = Vector3(sx * rad, 3.5, 0)
		body.add_child(cs)
	node.add_child(body)
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 3.6, 0)
	node.add_child(pivot)
	var swirl := MeshBuilder.new()
	for i in 6:
		var a := TAU * float(i) / 6.0
		swirl.box(Vector3(cos(a) * 1.4, sin(a) * 1.4, 0), Vector3(2.6, 0.35, 0.12), theme.lerp(Color.WHITE, 0.3), Basis(Vector3.BACK, a))
	var wmi := MeshInstance3D.new()
	wmi.name = "PortalSwirl"
	wmi.mesh = IslandDecor._magic_mesh(swirl, 2.6)
	pivot.add_child(wmi)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 2.9
	dm.bottom_radius = 2.9
	dm.height = 0.06
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(theme.r, theme.g, theme.b, 0.35)
	mat.emission_enabled = true
	mat.emission = theme
	mat.emission_energy_multiplier = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dm.material = mat
	disc.mesh = dm
	disc.rotation.x = PI * 0.5
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(disc)
	parent.add_child(node)
	var tw := pivot.create_tween().set_loops()
	tw.tween_property(pivot, "rotation:z", TAU, 7.0).from(0.0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.6, 1.5)
	lamp.light_color = theme
	lamp.omni_range = 16.0
	lamp.light_energy = 1.6
	lamp.shadow_enabled = false
	node.add_child(lamp)
	var lab := Props.label(label_text, 0.8, theme.lerp(Color.WHITE, 0.4), 12)
	lab.position = Vector3(0, 8.0, 0)
	node.add_child(lab)
	return node


func _portals() -> void:
	# the way out: south edge of Lantern Plaza, facing north into the city
	var rp := Atlantis.RETURN_POS
	return_portal = portal_arch(Vector3(rp.x, Terrain.height_at(rp.x, rp.y), rp.y), PI, Color("7affff"), "PORTAL HOME", root)
	exit_it = Interactable.new().setup("Return through the portal", "atlantis_exit", 4.6, {})
	exit_it.position = Vector3(rp.x, Terrain.height_at(rp.x, rp.y) + 1.0, rp.y - 2.4)
	world.add_child(exit_it)
	# the way in: a free spot east of the village plaza, facing the plaza
	var vp := Atlantis.PORTAL_POS
	var vh := Terrain.height_at(vp.x, vp.y)
	var face := (Terrain.VILLAGE + Vector2(0, 6) - vp).normalized()
	village_portal = portal_arch(Vector3(vp.x, vh, vp.y), atan2(face.x, face.y), Color("5ac8ff"), "ATLANTIS PORTAL", world)
	village_portal.name = "AtlantisPortal"
	enter_it = Interactable.new().setup("Enter the Atlantis Portal", "atlantis_enter", 4.6, {})
	var front := Vector2(vp.x, vp.y) + face * 2.6
	enter_it.position = Vector3(front.x, vh + 1.0, front.y)
	world.add_child(enter_it)


# ---- the Abyssal Leviathan's lair (Abyssal Throne) -----------------------------------------

## Glowing eyes and fins in the dark water north of the Throne, and the challenge stone.
func _lair() -> void:
	var zn := Terrain.atlantis_zone("throne")
	var c: Vector2 = zn["c"]
	lair = Node3D.new()
	lair.name = "LeviathanLair"
	lair.position = Vector3(c.x, Terrain.ATL_LEVEL, c.y - 46.0)
	root.add_child(lair)
	var body := MeshBuilder.new()
	for i in 7:
		var fx := (float(i) - 3.0) * 4.0
		body.cone(Vector3(fx, -0.4, 0), 1.5, 3.4 + 0.5 * float(3 - absi(i - 3)), 5, Color("1a4a6a"))
	var bmi := MeshInstance3D.new()
	bmi.name = "LeviathanFins"
	bmi.mesh = body.build()
	lair.add_child(bmi)
	var eyes := MeshBuilder.new()
	eyes.sphere(Vector3(-4.5, 1.4, 8.0), 0.9, Color("ff5050"), 8, 5)
	eyes.sphere(Vector3(4.5, 1.4, 8.0), 0.9, Color("ff5050"), 8, 5)
	var emi := MeshInstance3D.new()
	emi.name = "LeviathanEyes"
	emi.mesh = IslandDecor._magic_mesh(eyes, 3.0)
	lair.add_child(emi)
	var tw := lair.create_tween().set_loops()
	tw.tween_property(lair, "position:y", Terrain.ATL_LEVEL - 0.5, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(lair, "position:y", Terrain.ATL_LEVEL + 0.1, 3.0).set_trans(Tween.TRANS_SINE)
	var lab := Props.label("THE ABYSSAL LEVIATHAN", 0.9, Color("ff8a8a"), 12)
	lab.position = Vector3(0, 7.0, 6.0)
	lair.add_child(lab)
	# the challenge stone on the throne dais
	var sp := c + Vector2(0, 8.0)
	var sh := Terrain.height_at(sp.x, sp.y)
	boss_it = Interactable.new().setup("Challenge the Abyssal Leviathan", "atlantis_boss", 4.4, {})
	boss_it.position = Vector3(sp.x, sh + 1.0, sp.y)
	world.add_child(boss_it)
	var sm := MeshBuilder.new()
	sm.cylinder(Vector3(sp.x, sh, sp.y), 1.2, 0.9, 1.1, 8, Color("5a6078"))
	var sg := MeshBuilder.new()
	sg.cone(Vector3(sp.x, sh + 1.1, sp.y), 0.5, 1.2, 6, Color("ff5a5a"))
	var smi := MeshInstance3D.new()
	smi.name = "ChallengeStone"
	smi.mesh = sm.build()
	root.add_child(smi)
	IslandDecor._body(smi, [[Vector3(sp.x, sh + 0.55, sp.y), Vector3(2.4, 1.1, 2.4)]])
	var sgi := MeshInstance3D.new()
	sgi.name = "ChallengeStoneGlow"
	sgi.mesh = IslandDecor._magic_mesh(sg, 2.6)
	root.add_child(sgi)
