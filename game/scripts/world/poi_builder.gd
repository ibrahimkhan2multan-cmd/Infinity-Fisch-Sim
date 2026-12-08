class_name PoiBuilder
extends RefCounted
## Places of interest outside the village: a farmstead with a windmill, a lighthouse,
## a riverside camp, old ruins on the hill, a west-coast hut, signposts, seagulls and
## twelve hidden treasure chests worth finding. Everything stands on ground that the
## player can actually reach on foot (checked by the unit tests).

## id, position, reward kind (see GameState.open_chest)
const CHESTS := [
	["c01", Vector2(32, 25), "coins"],
	["c02", Vector2(60, 95), "feed"],
	["c03", Vector2(154, -2), "charm:shell"],
	["c04", Vector2(-56, -113), "coins:big"],
	["c05", Vector2(17, -128), "bait"],
	["c06", Vector2(96, -81), "charm:clover"],
	["c07", Vector2(-72, -27), "xp"],
	["c08", Vector2(-79, 71), "coins"],
	["c09", Vector2(-162, -24), "charm:knot"],
	["c10", Vector2(128, 65), "bait"],
	["c11", Vector2(-127, -91), "charm:coin"],
	["c12", Vector2(-149, 50), "coins:big"],
]

var world: Node3D
var village: VillageBuilder
var chest_nodes: Dictionary = {}     # id -> Node3D (for opened/closed visuals)
var flocks: Array[Flock] = []


func build(p_world: Node3D, p_village: VillageBuilder) -> void:
	world = p_world
	village = p_village
	_farmstead(Vector2(85, 54))
	_lighthouse(Vector2(70, 98))
	_camp(Vector2(126, -78))
	_ruins(Vector2(-84, -20))
	_west_hut(Vector2(-139, -17))
	_signposts()
	for c in CHESTS:
		_chest(c[0], c[1], c[2])
	apply_chest_state()
	_mystery()
	_star_mystery()
	_regalia_mystery()
	apply_mystery_state()
	var cb := func(): apply_mystery_state()
	Game.items_changed.connect(cb)
	world.tree_exiting.connect(func(): Game.items_changed.disconnect(cb))


func apply_chest_state() -> void:
	for id in chest_nodes:
		if id == "vault" or id == "star_vault" or id == "hollow_vault":
			continue     # the mystery rewards are driven by apply_mystery_state
		var n: Node3D = chest_nodes[id]
		var open := Game.chest_is_open(id)
		(n.get_node("Lid") as Node3D).rotation.x = -1.9 if open else 0.0
		(n.get_node("Beam") as Node3D).visible = not open
		var it := n.get_node("Use") as Interactable
		it.set_deferred("monitorable", not open)


# ---- helpers ---------------------------------------------------------------------

func _gy(x: float, z: float) -> float:
	return Terrain.height_at(x, z)


func _pos(p: Vector2, dy := 0.0) -> Vector3:
	return Vector3(p.x, _gy(p.x, p.y) + dy, p.y)


func _mesh(mb: MeshBuilder, pos: Vector3, yaw := 0.0, collide := Vector3.ZERO) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build()
	mi.position = pos
	mi.rotation.y = yaw
	world.add_child(mi)
	if collide != Vector3.ZERO:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = collide
		cs.shape = box
		cs.position = Vector3(0, collide.y * 0.5, 0)
		body.add_child(cs)
		mi.add_child(body)
	return mi


func _sign(text: String, at: Vector3, yaw := 0.0, size := 0.6) -> void:
	var post := MeshBuilder.new()
	post.tube([Vector3(0, 0, 0), Vector3(0, 2.3, 0)], [0.09, 0.08], Color("6b4a2b"), Color("5a3b20"), 6, false, true)
	post.box(Vector3(0, 2.2, 0), Vector3(2.6, 0.55, 0.08), Color("a07a4a"))
	_mesh(post, at, yaw)
	var l := Props.label(text, size * 0.7, Color("fff3d0"), 10)
	l.position = at + Vector3(0, 2.2, 0.12).rotated(Vector3.UP, yaw)
	l.rotation.y = yaw
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	world.add_child(l)
	var l2 := l.duplicate() as Label3D
	l2.position = at + Vector3(0, 2.2, -0.12).rotated(Vector3.UP, yaw)
	l2.rotation.y = yaw + PI
	world.add_child(l2)


func _talk(at: Vector3, who: String, lines: Array) -> void:
	var it := Interactable.new().setup("Talk to %s" % who, "talk", 3.2, {"who": who, "lines": lines, "i": 0})
	it.position = at + Vector3(0, 1.0, 0)
	world.add_child(it)


func _fence(a: Vector2, b: Vector2) -> void:
	var mb := MeshBuilder.new()
	var d := b - a
	var n := maxi(2, int(d.length() / 2.0))
	var yaw := atan2(d.x, d.y)
	for i in n + 1:
		var p := a + d * (float(i) / n)
		var y := _gy(p.x, p.y)
		mb.tube([Vector3(p.x, y, p.y), Vector3(p.x, y + 1.1, p.y)], [0.07, 0.06], Color("7a5a38"), Color("6b4a2b"), 5, false, true)
	for k in [0.4, 0.85]:
		for i in n:
			var p0 := a + d * (float(i) / n)
			var p1 := a + d * (float(i + 1) / n)
			var m := (p0 + p1) * 0.5
			mb.box(Vector3(m.x, _gy(m.x, m.y) + k, m.y), Vector3(0.06, 0.08, d.length() / n), Color("8a6a42"),
				Basis(Vector3.UP, yaw))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.build()
	world.add_child(mi)


# ---- farmstead --------------------------------------------------------------------

func _farmstead(c: Vector2) -> void:
	var barn := village._building("", c + Vector2(-9, 2), village._face(c + Vector2(-9, 2), c), 11, 8, 4.4,
		Color("a8422f"), Color("5a3a2a"), {})
	barn.name = "Barn"
	# windmill: tapered stone tower, cap, four sails
	var wm := MeshBuilder.new()
	wm.cylinder(Vector3.ZERO, 2.6, 1.7, 8.5, 10, Color("d9cfb8"), Color("c4b89c"))
	wm.cone(Vector3(0, 8.5, 0), 2.1, 2.6, 10, Color("7a4a2e"))
	wm.box(Vector3(0, 1.1, 2.55), Vector3(1.2, 2.2, 0.3), Color("6b4a2b"))
	var tower := _mesh(wm, _pos(c + Vector2(8, -6)), 0.5, Vector3(4.6, 9.0, 4.6))
	tower.name = "Windmill"
	var sails := Spinner.new()
	sails.speed = 0.55
	sails.position = Vector3(0, 8.2, 2.1)
	var sb := MeshBuilder.new()
	sb.cylinder(Vector3(0, 0, -0.4), 0.22, 0.22, 0.9, 6, Color("4a3a2a"), Color(0, 0, 0, 0), Basis(Vector3.RIGHT, PI * 0.5))
	for i in Mystery.WINDMILL_SAILS:
		var a := i * TAU / float(Mystery.WINDMILL_SAILS)
		var dir := Vector3(sin(a), cos(a), 0)
		sb.box(dir * 3.4, Vector3(0.18, 6.2, 0.1), Color("6b4a2b"), Basis(Vector3.BACK, -a))
		sb.box(dir * 3.9 + Vector3(sin(a + PI * 0.5), cos(a + PI * 0.5), 0) * 0.55, Vector3(1.0, 4.0, 0.06), Color("efe7d4"),
			Basis(Vector3.BACK, -a))
	var smi := MeshInstance3D.new()
	smi.mesh = sb.build()
	sails.add_child(smi)
	tower.add_child(sails)
	# fields: crop rows inside fences
	var field := MeshBuilder.new()
	for fx in range(-1, 2):
		var base := c + Vector2(fx * 9.0 - 2.0, 14.0)
		for row in 8:
			var rp := base + Vector2(0, row * 1.0 + 0.6)
			for k in 10:
				var p := rp + Vector2(k * 0.9 - 4.0, 0)
				var y := _gy(p.x, p.y)
				field.ellipsoid(Vector3(p.x, y + 0.3, p.y), Vector3(0.15, 0.34, 0.15),
					Color("e6c75a") if fx == 0 else (Color("6bb04a") if fx == -1 else Color("c97a3a")),
					Color("5a8a35"), 6, 3)
	var fi := MeshInstance3D.new()
	fi.mesh = field.build()
	world.add_child(fi)
	_fence(c + Vector2(-13, 11), c + Vector2(13, 11))
	_fence(c + Vector2(13, 11), c + Vector2(13, 24))
	_fence(c + Vector2(-13, 11), c + Vector2(-13, 24))
	_fence(c + Vector2(-13, 24), c + Vector2(13, 24))
	# scarecrow
	var sc := MeshBuilder.new()
	sc.tube([Vector3(0, 0, 0), Vector3(0, 1.9, 0)], [0.06, 0.05], Color("6b4a2b"), Color("6b4a2b"), 5, false, true)
	sc.box(Vector3(0, 1.5, 0), Vector3(1.5, 0.08, 0.08), Color("6b4a2b"))
	sc.box(Vector3(0, 1.2, 0), Vector3(0.5, 0.6, 0.3), Color("3a6ea5"))
	sc.ellipsoid(Vector3(0, 1.9, 0), Vector3(0.2, 0.22, 0.2), Color("e8cf86"), Color("e8cf86"), 7, 4)
	sc.cone(Vector3(0, 2.05, 0), 0.34, 0.3, 8, Color("a0782a"))
	_mesh(sc, _pos(c + Vector2(0, 17)), 0.3)
	# farmer + fish stand
	var sp := _pos(c + Vector2(3, 4))
	village._prop(Props.stall(Color("c9893a")), sp, village._face(c + Vector2(3, 4), c + Vector2(3, 12)), Vector3(3.2, 1.2, 1.3))
	village._interact_at(sp + Vector3(0, 1.0, 2.2), "Farm Fish Stand (sell fish)", "market", 3.6)
	var farmer := village._npc("Farmer Bea", "Windmill Farm", sp + Vector3(1.8, 0, 1.0), 2.8, Color("5a9a4a"), Color("5a4a3a"),
		Color("e8cf86"), "straw")
	_talk(farmer.position, "Farmer Bea", [
		"The deeper you cast, the better the fish bite. Buy the Longer Pier at the General Store!",
		"Charms are worth a fortune - I heard there are chests hidden all over the island.",
		"Calm charms slow the fish down in the reel bar. Great for beginners.",
		"They say a hermit lives out west, past the ruins, and speaks only in riddles.",
	])
	var lab := Props.label("WINDMILL FARM", 0.9, Color("ffe6a0"), 14)
	lab.position = _pos(c + Vector2(0, 0), 9.5)
	world.add_child(lab)


# ---- lighthouse ---------------------------------------------------------------------

func _lighthouse(c: Vector2) -> void:
	var mb := MeshBuilder.new()
	mb.cylinder(Vector3.ZERO, 3.6, 3.3, 1.2, 12, Color("8a8f86"))
	for i in 5:
		var r0 := lerpf(2.9, 1.9, i / 5.0)
		var r1 := lerpf(2.9, 1.9, (i + 1) / 5.0)
		mb.cylinder(Vector3(0, 1.2 + i * 3.0, 0), r0, r1, 3.0, 12, Color("f2eee6") if i % 2 == 0 else Color("c6392f"))
	mb.cylinder(Vector3(0, 16.2, 0), 2.5, 2.5, 0.35, 12, Color("2c2c30"))
	mb.cylinder(Vector3(0, 16.55, 0), 1.6, 1.6, 0.15, 12, Color("2c2c30"))
	for i in 8:
		var a := i * TAU / 8.0
		mb.tube([Vector3(sin(a) * 2.35, 16.55, cos(a) * 2.35), Vector3(sin(a) * 2.35, 17.5, cos(a) * 2.35)], [0.05, 0.04],
			Color("2c2c30"), Color("2c2c30"), 4, false, true)
	mb.cone(Vector3(0, 19.0, 0), 2.1, 1.7, 12, Color("c6392f"))
	mb.box(Vector3(0, 0.9, 3.4), Vector3(1.3, 2.0, 0.4), Color("6b4a2b"))
	var glow := MeshBuilder.new()
	glow.ellipsoid(Vector3(0, 17.9, 0), Vector3(1.2, 1.0, 1.2), Color("fff0b0"), Color("ffc860"), 10, 6)
	var mesh := mb.build()
	glow.add_surface(mesh, MeshBuilder.glow_material(3.5))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = _pos(c)
	world.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 3.3
	cyl.height = 18.0
	cs.shape = cyl
	cs.position = Vector3(0, 9.0, 0)
	body.add_child(cs)
	mi.add_child(body)
	mi.name = "Lighthouse"
	var lab := Props.label("LIGHTHOUSE", 1.0, Color("ffd36a"), 14)
	lab.position = _pos(c, 23.0)
	world.add_child(lab)
	var fl := Flock.new().setup(_pos(c, 6.0), 26.0)
	world.add_child(fl)
	flocks.append(fl)
	var keeper := village._npc("Keeper Odd", "Lighthouse Keeper", _pos(c + Vector2(4.5, 5)), 3.6, Color("2f6f8a"), Color("2f3a4a"),
		Color("f5f0e0"))
	_talk(keeper.position, "Keeper Odd", [
		"Swim out from the beach? You can - but the open ocean beyond is only for ferries.",
		"Rare fish live in the deep water. A longer pier gets you there without a boat.",
		"Auto fishing is lazy but weak: your rod and luck decide how good its catches can be.",
	])


# ---- riverside camp -------------------------------------------------------------------

func _camp(c: Vector2) -> void:
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		var p := c + Vector2.from_angle(a) * 6.5
		var tent := MeshBuilder.new()
		var cols: Array[Color] = [Color("c9893a"), Color("3a8a6a"), Color("a8386a")]
		var col: Color = cols[i]
		tent.pyramid(Vector3.ZERO, 3.6, 3.2, 2.4, col)
		tent.box(Vector3(0, 0.9, 1.65), Vector3(0.9, 1.5, 0.06), col.darkened(0.45))
		_mesh(tent, _pos(p), village._face(p, c) + PI, Vector3(3.4, 2.0, 3.0))
	# campfire: logs, stones, flames
	var fire := MeshBuilder.new()
	for i in 6:
		var a := i * TAU / 6.0
		fire.ellipsoid(Vector3(sin(a) * 0.85, 0.15, cos(a) * 0.85), Vector3(0.28, 0.2, 0.24), Color("7a7f84"), Color("5a5f64"), 6, 3)
	for i in 3:
		var a := i * PI / 3.0
		fire.box(Vector3(0, 0.22, 0), Vector3(1.2, 0.18, 0.18), Color("5a3a22"), Basis(Vector3.UP, a))
	var fglow := MeshBuilder.new()
	fglow.ellipsoid(Vector3(0, 0.5, 0), Vector3(0.38, 0.55, 0.38), Color("ffcf5a"), Color("ff7a2a"), 8, 5)
	var fmesh := fire.build()
	fglow.add_surface(fmesh, MeshBuilder.glow_material(4.0))
	var fi := MeshInstance3D.new()
	fi.mesh = fmesh
	fi.position = _pos(c)
	world.add_child(fi)
	var sparks := CPUParticles3D.new()
	sparks.position = _pos(c, 0.9)
	sparks.amount = 14
	sparks.lifetime = 1.4
	sparks.direction = Vector3.UP
	sparks.spread = 14.0
	sparks.initial_velocity_min = 0.8
	sparks.initial_velocity_max = 1.6
	sparks.gravity = Vector3(0, 0.3, 0)
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 5
	sm.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ffb347")
	sm.material = mat
	sparks.mesh = sm
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sparks)
	for i in 3:
		var a := i * TAU / 3.0 + 1.3
		var lp := c + Vector2.from_angle(a) * 2.4
		var log := MeshBuilder.new()
		log.cylinder(Vector3.ZERO, 0.28, 0.28, 1.8, 7, Color("7a5a38"), Color(0, 0, 0, 0), Basis(Vector3.RIGHT, PI * 0.5))
		_mesh(log, _pos(lp, 0.3), a + PI * 0.5)
	var camper := village._npc("Ranger Tui", "Riverside Camp", _pos(c + Vector2(2.4, -2.6)), 2.4, Color("5a7a3a"), Color("4a4a3a"),
		Color("3a5a2a"))
	_talk(camper.position, "Ranger Tui", [
		"Look for the beams of light - every glowing chest holds a prize.",
		"Rain and night change which fish bite. Bring the right bait!",
		"If you fall in the river, just swim to the bank - you'll climb out.",
		"Strange rune stones stand in the wild. The hermit west of the ruins knows about them.",
	])
	var lab := Props.label("RIVERSIDE CAMP", 0.8, Color("ffe6a0"), 14)
	lab.position = _pos(c, 6.0)
	world.add_child(lab)


# ---- old ruins -----------------------------------------------------------------------

func _ruins(c: Vector2) -> void:
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in Mystery.RUINS_PILLARS:
		var a := i * TAU / float(Mystery.RUINS_PILLARS)
		var p := c + Vector2.from_angle(a) * 6.0
		var y := _gy(p.x, p.y) - _gy(c.x, c.y)
		var h := rng.randf_range(1.6, 3.4) if i % 3 != 0 else rng.randf_range(0.6, 1.1)
		mb.box(Vector3(p.x - c.x, y + h * 0.5 - 0.1, p.y - c.y), Vector3(0.9, h, 0.9), Color("9a9a92").lerp(Color("7a8a72"), rng.randf() * 0.5),
			Basis(Vector3.UP, a))
	mb.box(Vector3(0, 0.25, 0), Vector3(2.6, 0.5, 2.6), Color("8a8a84"))
	mb.box(Vector3(0, 0.75, 0), Vector3(1.6, 0.5, 1.6), Color("9a9a92"))
	var glow := MeshBuilder.new()
	glow.ellipsoid(Vector3(0, 1.7, 0), Vector3(0.28, 0.36, 0.28), Color("9ae8ff"), Color("4aa8ff"), 8, 5)
	var mesh := mb.build()
	glow.add_surface(mesh, MeshBuilder.glow_material(3.0))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = _pos(c)
	mi.name = "Ruins"
	world.add_child(mi)
	var lab := Props.label("ANCIENT RUINS", 0.8, Color("bfeaff"), 14)
	lab.position = _pos(c, 6.5)
	world.add_child(lab)
	var it := Interactable.new().setup("Touch the shimmering stone", "talk", 3.4, {
		"who": "The stone hums",
		"lines": ["You feel luckier... (Fishing fortune favours the deep.)", "Ancient anglers carved these stones to mark the best waters.",
			"Only a legend-tier rod and strong luck can auto-fish the rarest fish."],
		"i": 0})
	it.position = _pos(c, 1.2)
	world.add_child(it)


# ---- west hut -----------------------------------------------------------------------------

func _west_hut(c: Vector2) -> void:
	var hut := village._building("WESTWATCH HUT", c, village._face(c, c + Vector2(10, 0)), 7, 5, 3.2, Color("9a7a52"),
		Color("3a5a6a"), {"chimney": true})
	hut.name = "WestwatchHut"
	var sp := _pos(c + Vector2(7, 6))
	village._prop(Props.stall(Color("3a6ea5")), sp, 0.0, Vector3(3.2, 1.2, 1.3))
	village._interact_at(sp + Vector3(0, 1.0, 2.2), "Westwatch Fish Stand (sell fish)", "market", 3.6)
	var n := village._npc("Old Marlin", "West Coast Angler", sp + Vector3(-1.6, 0, 1.0), 0.2, Color("8a5a3a"), Color("4a4a5a"),
		Color("c9d6e0"), "cap")
	_talk(n.position, "Old Marlin", [
		"This whole coast is deep water just past the sand. Perfect for big fish.",
		"I once caught a legend here. The trick? A good rod and a lucky charm.",
		"Level up quicker by catching new species - every new fish counts!",
	])
	var lamp := Props.lantern_post()
	village._prop(lamp, _pos(c + Vector2(4, 4)))


# ---- signposts ----------------------------------------------------------------------------

func _signposts() -> void:
	_sign("Windmill Farm >", _pos(Vector2(26, 66)), -1.2)
	_sign("< Ruins  | West Hut", _pos(Vector2(-46, 36)), 2.2)
	_sign("Lake Hamlet ^", _pos(Vector2(-18, 14)), 0.4)
	_sign("Lighthouse >", _pos(Vector2(24, 84)), -0.9)
	_sign("Cannery >", _pos(Vector2(96, 40)), -0.6)
	_sign("Riverside Camp v", _pos(Vector2(121, -24)), 0.2)


# ---- treasure chests ------------------------------------------------------------------------

func _chest(id: String, p: Vector2, kind: String, action := "chest", prompt := "Open treasure chest") -> void:
	var root := Node3D.new()
	root.name = "Chest_" + id
	root.position = _pos(p)
	root.rotation.y = float(id.substr(1).to_int()) * 1.7
	var base := MeshBuilder.new()
	base.box(Vector3(0, 0.3, 0), Vector3(1.1, 0.6, 0.7), Color("8a5a32"))
	base.box(Vector3(0, 0.45, 0.0), Vector3(1.14, 0.1, 0.74), Color("c9a84a"))
	base.box(Vector3(0, 0.3, 0.36), Vector3(0.16, 0.2, 0.04), Color("e8cf86"))
	var bmi := MeshInstance3D.new()
	bmi.mesh = base.build()
	root.add_child(bmi)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.6, -0.35)
	var lb := MeshBuilder.new()
	lb.box(Vector3(0, 0.12, 0.35), Vector3(1.1, 0.24, 0.7), Color("9a6a3a"))
	lb.ellipsoid(Vector3(0, 0.24, 0.35), Vector3(0.55, 0.14, 0.35), Color("9a6a3a"), Color("8a5a32"), 8, 3)
	lb.box(Vector3(0, 0.2, 0.35), Vector3(1.14, 0.06, 0.1), Color("c9a84a"))
	var lmi := MeshInstance3D.new()
	lmi.mesh = lb.build()
	lid.add_child(lmi)
	root.add_child(lid)
	# light beam (visible from afar until opened)
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.5
	cm.height = 22.0
	cm.radial_segments = 10
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var col := Color("ffd36a") if not (kind.begins_with("charm") or kind == "relic" or kind.begins_with("cave")) else Color("9ae8ff")
	bm.albedo_color = Color(col.r, col.g, col.b, 0.22)
	cm.material = bm
	beam.mesh = cm
	beam.position = Vector3(0, 11.0, 0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visibility_range_end = 220.0
	root.add_child(beam)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 0.9, 0.7)
	cs.shape = box
	cs.position = Vector3(0, 0.45, 0)
	body.add_child(cs)
	root.add_child(body)
	var it := Interactable.new().setup(prompt, action, 2.6, {"id": id, "kind": kind})
	it.name = "Use"
	it.position = Vector3(0, 1.0, 0)
	root.add_child(it)
	world.add_child(root)
	chest_nodes[id] = root


# ---- the island mystery (see Mystery) ----------------------------------------------------

var _stones: Dictionary = {}       # key id -> Node3D
var _holes: Dictionary = {}        # hole id -> Node3D
var _hermit_it: Interactable


func _mystery() -> void:
	# Hermit Orrin
	var hp := _pos(Mystery.HERMIT_POS)
	var hermit := village._npc("Hermit Orrin", "Keeper of Secrets", hp, 0.6, Color("4a3a6a"), Color("2a2a3a"), Color("2a1f3a"), "hood")
	hermit.name = "HermitOrrin"
	_hermit_it = Interactable.new().setup("Speak with Hermit Orrin", "hermit", 3.4, {})
	_hermit_it.position = hp + Vector3(0, 1.0, 0)
	world.add_child(_hermit_it)
	village._prop(Props.lantern_post(), _pos(Mystery.HERMIT_POS + Vector2(2.5, 1.5)))
	# rune stones
	for k in Mystery.STONES:
		var st: Dictionary = Mystery.STONES[k]
		var col: Color = Mystery.KEY_COLORS[k]
		var root := Node3D.new()
		root.name = "RuneStone_" + k
		root.position = _pos(st["pos"])
		var mb := MeshBuilder.new()
		mb.box(Vector3(0, 0.25, 0), Vector3(1.9, 0.5, 1.9), Color("6f7077"))
		mb.box(Vector3(0, 1.7, 0), Vector3(1.0, 2.6, 0.55), Color("8a8c92"))
		mb.cone(Vector3(0, 3.0, 0), 0.62, 0.55, 4, Color("8a8c92"))
		var glow := MeshBuilder.new()
		glow.ellipsoid(Vector3(0, 1.8, 0.3), Vector3(0.28, 0.5, 0.06), col, col.lightened(0.3), 8, 5)
		glow.ellipsoid(Vector3(0, 1.1, 0.3), Vector3(0.2, 0.2, 0.06), col, col.lightened(0.3), 8, 5)
		var smi := MeshInstance3D.new()
		smi.mesh = mb.build()
		root.add_child(smi)
		var glyph_mesh := ArrayMesh.new()
		glow.add_surface(glyph_mesh, MeshBuilder.glow_material(3.0))
		var mi := MeshInstance3D.new()
		mi.name = "Glyph"
		mi.mesh = glyph_mesh
		root.add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.9, 3.0, 1.9)
		cs.shape = box
		cs.position = Vector3(0, 1.5, 0)
		body.add_child(cs)
		root.add_child(body)
		var lab := Props.label(String(st["name"]).to_upper(), 0.6, col, 12)
		lab.position = Vector3(0, 4.2, 0)
		root.add_child(lab)
		var it := Interactable.new().setup("Examine the %s" % st["name"], "stone", 3.2, {"id": k})
		it.position = Vector3(0, 1.0, 1.6)
		root.add_child(it)
		world.add_child(root)
		_stones[k] = root
	# keyholes (appear once the hermit's verses are understood)
	for h in Mystery.HOLES:
		var hd: Dictionary = Mystery.HOLES[h]
		var key: String = hd["key"]
		var col: Color = Mystery.KEY_COLORS[key] if key != "" else Color("8a6a4a")
		var root := Node3D.new()
		root.name = "Keyhole_" + h
		root.position = _pos(hd["pos"])
		var mb := MeshBuilder.new()
		mb.cylinder(Vector3.ZERO, 0.55, 0.45, 1.1, 8, Color("7a7c82"))
		mb.cylinder(Vector3(0, 1.1, 0), 0.62, 0.62, 0.14, 8, Color("a9aeb5"))
		var mi := MeshInstance3D.new()
		mi.mesh = mb.build()
		root.add_child(mi)
		var gm := MeshBuilder.new()
		gm.ellipsoid(Vector3(0, 1.4, 0), Vector3(0.24, 0.3, 0.24), col, col.lightened(0.25), 8, 5)
		var gem := MeshInstance3D.new()
		gem.name = "Gem"
		var gmesh := ArrayMesh.new()
		gm.add_surface(gmesh, MeshBuilder.glow_material(3.0))
		gem.mesh = gmesh
		gem.visible = false
		root.add_child(gem)
		var lab := Props.label("KEYHOLE" if key != "" else "RUSTED LOCK", 0.5, col, 11)
		lab.position = Vector3(0, 2.3, 0)
		root.add_child(lab)
		var it := Interactable.new().setup("Use a key here" if key != "" else "Inspect the old lock", "keyhole", 2.8, {"id": h})
		it.name = "Use"
		it.position = Vector3(0, 1.0, 0.8)
		root.add_child(it)
		world.add_child(root)
		_holes[h] = root
	# the vault: a glowing chest inside the ring of ruins, hidden until all keys are placed
	_chest("vault", Mystery.VAULT_POS, "relic", "vault", "Open the sealed vault")


func _set_use(it: Interactable, on: bool) -> void:
	# a disabled collision shape is the reliable way to (un)register an Area3D at runtime
	for c in it.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)


func apply_mystery_state() -> void:
	if _hermit_it == null:
		return
	_apply_star_state()
	_apply_regalia_state()
	for k in _stones:
		var n: Node3D = _stones[k]
		var held := Mystery.has_key(k)
		(n.get_node("Glyph") as MeshInstance3D).visible = not held
	var open := Mystery.doors_open()
	for h in _holes:
		var n: Node3D = _holes[h]
		n.visible = open
		var it := n.get_node("Use") as Interactable
		it.set_deferred("monitorable", open)
		var key: String = Mystery.HOLES[h]["key"]
		(n.get_node("Gem") as MeshInstance3D).visible = key != "" and Mystery.is_placed(key)
	var v: Node3D = chest_nodes.get("vault")
	if v != null:
		var show := Mystery.vault_open()
		v.visible = show
		var fin := Mystery.done()
		(v.get_node("Lid") as Node3D).rotation.x = -1.9 if fin else 0.0
		(v.get_node("Beam") as Node3D).visible = show and not fin
		(v.get_node("Use") as Interactable).set_deferred("monitorable", show and not fin)


# ---- the Starfall Vigil (see StarMystery) ----------------------------------------------------

var _star_stones: Dictionary = {}      # shard id -> Node3D
var _star_gems: Array = []             # three altar sockets, in StarMystery.ORDER
var _astra_it: Interactable
var _altar_it: Interactable


func _star_mystery() -> void:
	var ap := _pos(StarMystery.ASTRA_POS)
	var astra := village._npc("Astra", "Stargazer", ap, 3.3, Color("2a2f6a"), Color("1f2244"), Color("ffe27a"), "hood")
	astra.name = "Astra"
	_astra_it = Interactable.new().setup("Speak with Astra", "astra", 3.4, {})
	_astra_it.position = ap + Vector3(0, 1.0, 0)
	world.add_child(_astra_it)
	for k in StarMystery.SHARDS:
		var st: Dictionary = StarMystery.STONES[k]
		var col: Color = StarMystery.SHARD_COLORS[k]
		var root := Node3D.new()
		root.name = "ShardStone_" + k
		root.position = _pos(st["pos"])
		var mb := MeshBuilder.new()
		mb.cylinder(Vector3.ZERO, 1.4, 1.2, 0.5, 8, Color("5f6280"))
		mb.cylinder(Vector3(0, 0.5, 0), 0.9, 0.5, 2.8, 6, Color("8a8fb4"))
		mb.cone(Vector3(0, 3.3, 0), 0.5, 0.9, 6, Color("a9aed0"))
		var glow := MeshBuilder.new()
		glow.ellipsoid(Vector3(0, 1.9, 0.45), Vector3(0.3, 0.55, 0.08), col, col.lightened(0.3), 8, 5)
		glow.ellipsoid(Vector3(0, 1.1, 0.6), Vector3(0.22, 0.22, 0.08), col, col.lightened(0.3), 8, 5)
		var smi := MeshInstance3D.new()
		smi.mesh = mb.build()
		root.add_child(smi)
		var glyph_mesh := ArrayMesh.new()
		glow.add_surface(glyph_mesh, MeshBuilder.glow_material(3.0))
		var gmi := MeshInstance3D.new()
		gmi.name = "Glyph"
		gmi.mesh = glyph_mesh
		root.add_child(gmi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 3.6, 2.0)
		cs.shape = box
		cs.position = Vector3(0, 1.8, 0)
		body.add_child(cs)
		root.add_child(body)
		var lab := Props.label(String(st["name"]).to_upper(), 0.6, col, 12)
		lab.position = Vector3(0, 4.6, 0)
		root.add_child(lab)
		# a tall beam of light so the stone can be found from across the island (until solved)
		var beam := MeshInstance3D.new()
		beam.name = "Beam"
		var bcm := CylinderMesh.new()
		bcm.top_radius = 0.2
		bcm.bottom_radius = 0.9
		bcm.height = 46.0
		bcm.radial_segments = 10
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.albedo_color = Color(col.r, col.g, col.b, 0.28)
		bcm.material = bmat
		beam.mesh = bcm
		beam.position = Vector3(0, 23.0, 0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visibility_range_end = 300.0
		root.add_child(beam)
		var it := Interactable.new().setup("Examine the %s" % st["name"], "star_stone", 3.4, {"id": k})
		it.position = Vector3(0, 1.0, 1.8)
		root.add_child(it)
		world.add_child(root)
		_star_stones[k] = root
	# the altar of the Star Temple: three sockets on its top, one light per shard
	var tp := StarMystery.temple_pos()
	var base_y := Terrain.STARFALL_DAIS_Y
	_altar_it = Interactable.new().setup("Use the altar of the Star Temple", "altar", 5.4, {})
	_altar_it.position = Vector3(tp.x, base_y + 1.5, tp.y)
	world.add_child(_altar_it)
	for i in StarMystery.ORDER.size():
		var k: String = StarMystery.ORDER[i]
		var col: Color = StarMystery.SHARD_COLORS[k]
		var a := PI * (0.35 + 0.65 * float(i) / float(StarMystery.ORDER.size() - 1))
		var gm := MeshBuilder.new()
		gm.ellipsoid(Vector3(0, 0, 0), Vector3(0.34, 0.5, 0.34), col, col.lightened(0.3), 8, 5)
		var gmesh := ArrayMesh.new()
		gm.add_surface(gmesh, MeshBuilder.glow_material(3.4))
		var gem := MeshInstance3D.new()
		gem.name = "AltarGem_" + k
		gem.mesh = gmesh
		gem.position = Vector3(tp.x + cos(a) * 1.55, base_y + 3.4, tp.y + sin(a) * 1.55)
		gem.visible = false
		world.add_child(gem)
		_star_gems.append(gem)
	# the Heart of the Cosmos chest appears on the dais once the altar opens
	_chest("star_vault", tp + StarMystery.CHEST_OFFSET, "relic", "star_vault", "Take the Heart of the Cosmos")


# ---- the Drowned Regalia (see Regalia) -----------------------------------------------------------

var _maren_it: Interactable
var _maren_beam: MeshInstance3D


func _regalia_mystery() -> void:
	var mp := _pos(Regalia.maren_pos())
	var maren := village._npc("Maren", "Tidecaller", mp, 0.6, Color("1f6f7a"), Color("1a3a4a"), Color("ffd86b"), "hood")
	maren.name = "Maren"
	_maren_it = Interactable.new().setup("Speak with Maren", "maren", 3.4, {})
	_maren_it.position = mp + Vector3(0, 1.0, 0)
	world.add_child(_maren_it)
	# a pale golden beam so she can be found on the platform until the rod is forged
	_maren_beam = MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.2
	bcm.bottom_radius = 0.8
	bcm.height = 40.0
	bcm.radial_segments = 10
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(1.0, 0.85, 0.4, 0.26)
	bcm.material = bmat
	_maren_beam.mesh = bcm
	_maren_beam.position = mp + Vector3(0, 20.0, 0)
	_maren_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_maren_beam.visibility_range_end = 300.0
	world.add_child(_maren_beam)
	# the notice in Driftwood Village that tells you where to start
	_sign("Seeking the Drowned King's regalia?  Ask Maren, Trench Platform (ferry)", _pos(Regalia.NOTICE_POS), 0.4, 0.5)


func _apply_regalia_state() -> void:
	if _maren_beam != null:
		_maren_beam.visible = not Regalia.done()


func _apply_star_state() -> void:
	if _astra_it == null:
		return
	for k in _star_stones:
		(( _star_stones[k] as Node3D).get_node("Glyph") as MeshInstance3D).visible = not StarMystery.has_shard(k)
		(( _star_stones[k] as Node3D).get_node("Beam") as MeshInstance3D).visible = not StarMystery.has_shard(k)
	var placed := StarMystery.placed_list()
	for i in _star_gems.size():
		(_star_gems[i] as MeshInstance3D).visible = placed.has(StarMystery.ORDER[i]) or StarMystery.altar_open()
	var v: Node3D = chest_nodes.get("star_vault")
	if v != null:
		var show := StarMystery.altar_open()
		var fin := StarMystery.done()
		v.visible = show
		(v.get_node("Lid") as Node3D).rotation.x = -1.9 if fin else 0.0
		(v.get_node("Beam") as Node3D).visible = show and not fin
		_set_use(v.get_node("Use") as Interactable, show and not fin)
