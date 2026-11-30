class_name NavLine
extends Node3D
## The golden guide line: marching dots from you towards the dock you picked in the Ferry panel,
## plus a light pillar over the destination. Game.flags["nav"] holds the chosen dock id.

const GAP := 5.0
const MAX_DOTS := 70

var player: Player
var village: VillageBuilder
var active := false
var status := ""              ## "Ember Isle - 312 m, ahead-right"
var distance := 0.0
var target_id := ""

var _mm: MultiMesh
var _mmi: MultiMeshInstance3D
var _beam: MeshInstance3D


func _ready() -> void:
	name = "NavLine"
	var dot := SphereMesh.new()
	dot.radius = 0.38
	dot.height = 0.76
	dot.radial_segments = 8
	dot.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ffd23a")
	mat.disable_fog = true
	dot.material = mat
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.mesh = dot
	_mm.instance_count = MAX_DOTS
	_mm.visible_instance_count = 0
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = _mm
	_mmi.top_level = true
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 90.0
	cyl.radial_segments = 8
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1.0, 0.82, 0.2, 0.32)
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.disable_fog = true
	cyl.material = bm
	_beam = MeshInstance3D.new()
	_beam.mesh = cyl
	_beam.top_level = true
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.visible = false
	add_child(_beam)


## The dock a destination id sails to (water side of its berth), or Vector3.ZERO.
func target_pos() -> Vector3:
	if village == null or not village.boat_berths.has(target_id):
		return Vector3.ZERO
	return village.boat_berths[target_id]["pos"]


func _process(_delta: float) -> void:
	target_id = str(Game.flags.get("nav", ""))
	active = target_id != "" and player != null and village != null and village.boat_berths.has(target_id)
	_mmi.visible = active
	_beam.visible = false
	if not active:
		status = ""
		_mm.visible_instance_count = 0
		return
	var to := target_pos()
	var from := player.global_position
	var d := Vector2(to.x - from.x, to.z - from.z)
	distance = d.length()
	if distance < 12.0 and player.boating:
		status = "%s - dock here!" % _name()
	else:
		status = "%s - %d m, %s" % [_name(), int(distance), _bearing(d)]
	if distance < 1.0:
		_mm.visible_instance_count = 0
		return
	var dir := d / distance
	var phase := fmod(Time.get_ticks_msec() * 0.004, GAP)
	var n := 0
	for i in MAX_DOTS:
		var along := 3.0 + i * GAP + phase
		if along > distance - 2.0:
			break
		var x := from.x + dir.x * along
		var z := from.z + dir.y * along
		var y := maxf(Terrain.height_at(x, z), Terrain.SEA_LEVEL) + 1.2
		_mm.set_instance_transform(n, Transform3D(Basis(), Vector3(x, y, z)))
		n += 1
	_mm.visible_instance_count = n
	_beam.visible = distance > 25.0
	_beam.global_position = Vector3(to.x, 40.0, to.z)


func _name() -> String:
	if village != null and village.destinations.has(target_id):
		return str(village.destinations[target_id]["name"])
	return target_id


## Direction of the target relative to where the camera looks.
func _bearing(d: Vector2) -> String:
	var fwd := player.aim_dir()
	var ang := wrapf(atan2(d.x, d.y) - atan2(fwd.x, fwd.z), -PI, PI)   # 0 = straight ahead, + = to the left
	var names := ["ahead", "ahead-left", "left", "behind-left", "behind", "behind-right", "right", "ahead-right"]
	var idx := int(roundf(ang / (PI / 4.0))) % 8
	if idx < 0:
		idx += 8
	return names[idx]
