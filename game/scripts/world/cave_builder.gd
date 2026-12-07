class_name CaveBuilder
extends RefCounted
## Builds the five caves (see Terrain.caves and CaveDB): a rock dome with a cave mouth facing
## the island, an open skylight, a glowing fishing pool, stalactites and crystals, and a stone
## ledge with a treasure chest that only a high jump reaches. The floor and the pool hollow
## are part of the terrain; the dome is a hollow shell with collision.

const SLICES := 28
const STACKS := 9
const MOUTH_HALF := 0.55        ## half width of the cave mouth (radians around the way in)
const MOUTH_TOP := 0.86         ## the mouth reaches up to this polar angle from the top (radians)
const SKYLIGHT := 0.30          ## polar angle of the open skylight
const LEDGE_SIZE := 2.6

var world: Node3D
var ledge_tops: Dictionary = {}   ## island id -> world y of the ledge top


func build(w: Node3D, pois: PoiBuilder) -> void:
	world = w
	for cv: Dictionary in Terrain.caves():
		_build_cave(cv, pois)


## World position of the ledge centre of a cave (x, z).
static func ledge_xz(cv: Dictionary) -> Vector2:
	return cv["c"] + cv["e"] * 0.5 + cv["side"] * 6.8


func _build_cave(cv: Dictionary, pois: PoiBuilder) -> void:
	var row := CaveDB.row(cv["id"])
	var theme := Color(String(row[2]))
	var c: Vector2 = cv["c"]
	var y0 := Terrain.ISLAND_Y
	var root := Node3D.new()
	root.name = "Cave_" + String(cv["id"])
	root.position = Vector3(c.x, y0, c.y)
	world.add_child(root)
	_dome(root, cv, theme)
	_pool(root, cv, theme)
	_decor(root, cv, theme)
	# light inside: one warm-tinted lamp under the roof and a glow over the pool
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 5.5, 0)
	lamp.light_color = theme.lerp(Color.WHITE, 0.45)
	lamp.omni_range = 22.0
	lamp.light_energy = 1.5
	root.add_child(lamp)
	var pl: Vector2 = cv["pool"] - c
	var glow := OmniLight3D.new()
	glow.position = Vector3(pl.x, 0.6, pl.y)
	glow.light_color = theme
	glow.omni_range = 9.0
	glow.light_energy = 1.2
	root.add_child(glow)
	# the name above the dome
	var label := Props.label(String(row[1]).to_upper(), 0.8, theme.lerp(Color.WHITE, 0.4), 12)
	label.position = Vector3(0, Terrain.CAVE_R + 3.5, 0)
	root.add_child(label)
	# the ledge and its chest
	var lp := ledge_xz(cv)
	var h: float = row[3]
	var ledge := MeshBuilder.new()
	ledge.box(Vector3(0, h * 0.5, 0), Vector3(LEDGE_SIZE, h, LEDGE_SIZE), Color("5a5560"))
	ledge.box(Vector3(0, h + 0.05, 0), Vector3(LEDGE_SIZE + 0.2, 0.12, LEDGE_SIZE + 0.2), Color("7a7482"))
	var lmi := MeshInstance3D.new()
	lmi.mesh = ledge.build()
	lmi.position = Vector3(lp.x - c.x, 0, lp.y - c.y)
	lmi.name = "Ledge"
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(LEDGE_SIZE, h, LEDGE_SIZE)
	cs.shape = bs
	cs.position = Vector3(0, h * 0.5, 0)
	body.add_child(cs)
	lmi.add_child(body)
	root.add_child(lmi)
	ledge_tops[cv["id"]] = y0 + h
	pois._chest(CaveDB.chest_id(cv["id"]), lp, "cave:" + String(cv["id"]), "chest", "Open the cave chest")
	var chest: Node3D = pois.chest_nodes[CaveDB.chest_id(cv["id"])]
	chest.position.y = y0 + h
	chest.rotation.y = atan2(float(cv["e"].x), float(cv["e"].y))


# ---- the rock dome -----------------------------------------------------------------

func _dome(root: Node3D, cv: Dictionary, theme: Color) -> void:
	var e: Vector2 = cv["e"]
	var way_in := atan2(e.y, e.x)
	var r := Terrain.CAVE_R
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for si in STACKS:
		var t0 := lerpf(SKYLIGHT, PI * 0.5 + 0.12, float(si) / STACKS)
		var t1 := lerpf(SKYLIGHT, PI * 0.5 + 0.12, float(si + 1) / STACKS)
		for sj in SLICES:
			var p0 := TAU * float(sj) / SLICES
			var p1 := TAU * float(sj + 1) / SLICES
			var mid_t := (t0 + t1) * 0.5
			var mid_p := (p0 + p1) * 0.5
			if absf(angle_difference(mid_p, way_in)) < MOUTH_HALF and mid_t > MOUTH_TOP:
				continue     # the cave mouth
			var a := _pt(r, t0, p0, si, sj)
			var b := _pt(r, t0, p1, si, sj + 1)
			var c := _pt(r, t1, p1, si + 1, sj + 1)
			var d := _pt(r, t1, p0, si + 1, sj)
			var col := _rock(si, sj, theme)
			for tri in [[a, b, c], [a, c, d]]:
				for v: Vector3 in tri:
					st.set_color(col)
					st.add_vertex(v)
					faces.append(v)
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "RockDome"
	mi.mesh = mesh
	root.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	root.add_child(body)


func _pt(r: float, theta: float, phi: float, si: int, sj: int) -> Vector3:
	# a little lumpiness so the dome does not look like a perfect bowl
	var bump := 1.0 + (Util.hash01(si * 131 + (sj % SLICES) * 7919) - 0.5) * 0.12
	return Vector3(r * bump * sin(theta) * cos(phi), r * bump * cos(theta), r * bump * sin(theta) * sin(phi))


func _rock(si: int, sj: int, theme: Color) -> Color:
	var n := Util.hash01(si * 7 + sj * 131 + 17)
	return Color("5a5560").lerp(Color("3a3640"), n).lerp(theme, 0.10 + 0.08 * n)


# ---- the pool, stalactites and crystals ------------------------------------------

func _pool(root: Node3D, cv: Dictionary, theme: Color) -> void:
	var pl: Vector2 = cv["pool"] - cv["c"]
	var disc := MeshInstance3D.new()
	disc.name = "CavePool"
	var cm := CylinderMesh.new()
	cm.top_radius = Terrain.CAVE_POOL_R + 1.0
	cm.bottom_radius = Terrain.CAVE_POOL_R + 1.0
	cm.height = 0.02
	cm.radial_segments = 24
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(theme.r * 0.35, theme.g * 0.55, theme.b * 0.7, 0.78)
	mat.emission_enabled = true
	mat.emission = theme
	mat.emission_energy_multiplier = 0.35
	mat.roughness = 0.1
	mat.metallic = 0.3
	cm.material = mat
	disc.mesh = cm
	disc.position = Vector3(pl.x, Terrain.CAVE_POOL_LEVEL - Terrain.ISLAND_Y, pl.y)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(disc)


func _decor(root: Node3D, cv: Dictionary, theme: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + String(cv["id"]).hash() % 1000
	var rocks := MeshBuilder.new()
	var glow := MeshBuilder.new()
	var r := Terrain.CAVE_R
	var pl: Vector2 = cv["pool"] - cv["c"]
	var e: Vector2 = cv["e"]
	for i in 26:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(2.0, r - 1.2)
		var pos := Vector2(cos(a), sin(a)) * rr
		if absf(angle_difference(a, atan2(e.y, e.x))) < 0.7 and rr > 5.0:
			continue     # keep the mouth clear
		var ground := Terrain.height_at(root.position.x + pos.x, root.position.z + pos.y) - Terrain.ISLAND_Y
		if pos.distance_to(pl) < Terrain.CAVE_POOL_R + 1.2 or ground < -0.3:
			continue
		var h := rng.randf_range(0.5, 1.6)
		if i % 3 == 0:
			glow.cone(Vector3(pos.x, ground, pos.y), rng.randf_range(0.2, 0.4), h * 1.4, 5, theme.lerp(Color.WHITE, 0.3))
		else:
			rocks.cone(Vector3(pos.x, ground, pos.y), rng.randf_range(0.3, 0.7), h, 6, Color("4a4650"))
	# stalactites under the roof
	for i in 30:
		var a2 := rng.randf() * TAU
		var rr2 := rng.randf_range(1.0, r * 0.75)
		var top := sqrt(maxf(1.0, r * r - rr2 * rr2)) - 0.3
		rocks.cone(Vector3(cos(a2) * rr2, top, sin(a2) * rr2), rng.randf_range(0.25, 0.6), -rng.randf_range(0.8, 2.2), 6, Color("48444e"))
	var mi := MeshInstance3D.new()
	mi.name = "CaveRocks"
	mi.mesh = rocks.build()
	root.add_child(mi)
	var gi := MeshInstance3D.new()
	gi.name = "CaveCrystals"
	gi.mesh = IslandDecor._magic_mesh(glow, 1.8)
	root.add_child(gi)
