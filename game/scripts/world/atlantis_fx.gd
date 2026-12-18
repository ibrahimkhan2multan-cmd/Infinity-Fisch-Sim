class_name AtlantisFx
extends Node3D
## Atmosphere for Sunken Atlantis, scaled by Settings.ambient_fx so weak phones stay smooth:
##   0 Off:  nothing extra.
##   1 Some: 30 drifting light motes around you and 6 floating jellyfish lamps.
##   2 Full: 90 motes, 14 jellyfish, tall light shafts (and colour grading, see SkyController).
## Everything runs only while you are inside Atlantis; the motes are a cheap CPU particle
## emitter that follows you, the jellyfish are a few meshes that bob on tweens.

const MOTES := [1, 30, 90]
const JELLIES := [0, 6, 14]

var motes: CPUParticles3D
var jellies: Array[Node3D] = []
var shafts: Array[MeshInstance3D] = []
var inside := false
var level := 1
var _player: Node3D


func _ready() -> void:
	name = "AtlantisFx"
	motes = CPUParticles3D.new()
	motes.name = "Motes"
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 4
	sm.rings = 2
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.6, 1.0, 1.0, 0.85)
	sm.material = mat
	motes.mesh = sm
	motes.lifetime = 8.0
	motes.preprocess = 4.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(26, 3.0, 26)
	motes.direction = Vector3.UP
	motes.spread = 25.0
	motes.initial_velocity_min = 0.2
	motes.initial_velocity_max = 0.7
	motes.gravity = Vector3.ZERO
	motes.scale_amount_min = 0.6
	motes.scale_amount_max = 1.6
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.emitting = false
	add_child(motes)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1357
	for i in JELLIES[2]:
		var z: Dictionary = Terrain.ATL_ZONES[i % Terrain.ATL_ZONES.size()]
		var zc: Vector2 = z["c"]
		var p := zc + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, 44.0)
		var j := Node3D.new()
		j.name = "Jelly%d" % i
		j.position = Vector3(p.x, rng.randf_range(6.0, 13.0), p.y)
		var mb := MeshBuilder.new()
		var col := Color("7affff").lerp(Color("ff9af0"), rng.randf())
		mb.sphere(Vector3.ZERO, 0.9, col, 8, 4)
		for k in 5:
			var a := TAU * float(k) / 5.0
			mb.cone(Vector3(cos(a) * 0.45, -0.2, sin(a) * 0.45), 0.12, -1.8, 4, col.lightened(0.2))
		var mi := MeshInstance3D.new()
		mi.mesh = IslandDecor._magic_mesh(mb, 1.8)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		j.add_child(mi)
		add_child(j)
		jellies.append(j)
		var tw := j.create_tween().set_loops()
		var y0 := j.position.y
		var dur := rng.randf_range(3.5, 6.0)
		tw.tween_property(j, "position:y", y0 + 1.6, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(j, "position:y", y0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in 6:
		var sh := MeshInstance3D.new()
		sh.name = "Shaft%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 1.5
		cm.bottom_radius = 7.0
		cm.height = 62.0
		cm.radial_segments = 8
		var sm2 := StandardMaterial3D.new()
		sm2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm2.albedo_color = Color(0.3, 0.75, 0.8, 0.07)
		sm2.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.material = sm2
		sh.mesh = cm
		var a := TAU * float(i) / 6.0 + 0.3
		var rr := 30.0 + 40.0 * float(i % 2)
		sh.position = Vector3(Terrain.ATL_C.x + cos(a) * rr, 31.0, Terrain.ATL_C.y + sin(a) * rr)
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sh)
		shafts.append(sh)
	Settings.changed.connect(apply)
	apply()


func _exit_tree() -> void:
	if Settings.changed.is_connected(apply):
		Settings.changed.disconnect(apply)


## Applies Settings.ambient_fx. Safe to call any time.
func apply() -> void:
	level = clampi(Settings.ambient_fx, 0, 2)
	motes.amount = MOTES[level]
	for i in jellies.size():
		jellies[i].visible = i < JELLIES[level]
	for sh in shafts:
		sh.visible = level >= 2
	motes.emitting = level > 0 and inside


func visible_jellies() -> int:
	var n := 0
	for j in jellies:
		if j.visible:
			n += 1
	return n


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	var now_inside := Terrain.in_atlantis(p.x, p.z)
	if now_inside != inside:
		inside = now_inside
		motes.emitting = level > 0 and inside
		visible = inside
	if inside:
		motes.global_position = Vector3(p.x, 3.5, p.z)
