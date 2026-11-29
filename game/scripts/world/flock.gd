class_name Flock
extends Node3D
## A handful of seagulls circling a point. One MultiMesh, updated every frame
## (a few transforms) - far cheaper than one node per bird.

const COUNT := 12

var centre := Vector3.ZERO
var _mm: MultiMesh
var _t := 0.0
var _seeds: Array[Vector3] = []


func setup(p_centre: Vector3, radius: float) -> Flock:
	centre = p_centre
	var b := MeshBuilder.new()
	b.ellipsoid(Vector3.ZERO, Vector3(0.14, 0.12, 0.42), Color("f4f6f8"), Color("d7dde2"), 7, 4)
	b.ellipsoid(Vector3(0, 0.02, 0.4), Vector3(0.09, 0.09, 0.12), Color("f4f6f8"), Color("f4f6f8"), 6, 3)
	b.ellipsoid(Vector3(0, 0.0, 0.52), Vector3(0.03, 0.025, 0.08), Color("f2b33a"), Color("f2b33a"), 5, 3)
	for sx in [-1.0, 1.0]:
		b.ellipsoid(Vector3(sx * 0.5, 0.04, -0.02), Vector3(0.55, 0.025, 0.2), Color("f4f6f8"), Color("aeb7be"), 7, 3,
			Basis(Vector3.BACK, sx * 0.18))
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = b.build()
	_mm.instance_count = COUNT
	var node := MultiMeshInstance3D.new()
	node.multimesh = _mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = radius + 20.0
	add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(p_centre.x) * 7.0 + absf(p_centre.z) * 3.0)
	for i in COUNT:
		# x: radius, y: phase offset, z: speed
		_seeds.append(Vector3(radius * rng.randf_range(0.45, 1.0), rng.randf() * TAU, rng.randf_range(0.18, 0.4)))
	_update()
	return self


func _process(delta: float) -> void:
	_t += delta
	_update()


func _update() -> void:
	for i in COUNT:
		var s: Vector3 = _seeds[i]
		var a := s.y + _t * s.z
		var pos := centre + Vector3(cos(a) * s.x, 7.0 + sin(a * 2.3 + s.y) * 2.0 + float(i % 4) * 1.6, sin(a) * s.x)
		var vel := Vector3(-sin(a), 0, cos(a))
		var yaw := atan2(vel.x, vel.z)
		var flap := sin(_t * 6.0 + s.y * 3.0) * 0.45
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, flap) * Basis(Vector3.RIGHT, 0.08)
		_mm.set_instance_transform(i, Transform3D(basis, pos))
