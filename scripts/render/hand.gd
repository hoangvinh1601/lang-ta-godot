extends Node3D
## A cartoon hand: four fingers that curl to hold, a thumb, a cuff and a sleeve towards the shoulder.

const Clay := preload("res://scripts/render/clay.gd")

var rest := Vector3.ZERO ## where it waits
var floor_y := 0.0       ## what its shade falls on
var _grip := 0.0
var _fingers: Array[Node3D] = []
var _sleeve: MeshInstance3D
var _shade: MeshInstance3D


func _init(skin: Color, sleeve: Color) -> void:
	var m := Clay.mat(skin); scale = Vector3.ONE * 0.85
	var palm := CapsuleMesh.new(); palm.radius = 0.3; palm.height = 0.74; palm.radial_segments = 12; palm.rings = 4; var p := _put(palm, m, Vector3.ZERO, self); p.rotation.x = PI / 2; p.scale = Vector3(1.06, 1, 0.42)
	for i in 4:
		var knuckle := Node3D.new(); knuckle.position = Vector3(-0.235 + i * 0.157, 0.02, -0.3); add_child(knuckle); _fingers.append(knuckle)
		_put(_cap(0.078, 0.4 if i in [1, 2] else 0.34), m, Vector3(0, 0, -0.15), knuckle).rotation.x = PI / 2
	_put(_cap(0.088, 0.36), m, Vector3(0.36, -0.03, -0.08), self).rotation = Vector3(PI / 2, -0.7, 0)
	var cuff := CylinderMesh.new(); cuff.top_radius = 0.23; cuff.bottom_radius = 0.25; cuff.height = 0.16; cuff.radial_segments = 14; _put(cuff, Clay.mat(sleeve.lightened(0.45)), Vector3(0, 0.02, 0.44), self).rotation.x = PI / 2
	var arm := CylinderMesh.new(); arm.top_radius = 0.26; arm.bottom_radius = 0.19; arm.height = 1.0; arm.radial_segments = 12; _sleeve = _put(arm, Clay.mat(sleeve), Vector3.ZERO, self); _sleeve.top_level = true
	_shade = Clay.disc(1.3); _shade.top_level = true; add_child(_shade)


func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = h; c.radial_segments = 8; c.rings = 3; return c


func _put(shape: Mesh, m: Material, at: Vector3, on: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = shape; n.material_override = m; n.position = at; on.add_child(n); return n


## Towards a place, fingers open (0) or closed (1).
func steer(to: Vector3, grip: float, dt: float, quick := 14.0) -> void:
	position = position.lerp(to, minf(1.0, dt * quick)); _grip = lerpf(_grip, grip, minf(1.0, dt * 12.0))
	for f in _fingers: f.rotation.x = -(0.15 + _grip * 1.3)
	_shade.global_position = Vector3(global_position.x, floor_y + 0.115, global_position.z)


## The hand turned from the shoulder (a place in the world) and the sleeve towards it, no longer than `most`.
func reach(shoulder: Vector3, most := INF) -> void:
	rotation.y = atan2(shoulder.x - global_position.x, shoulder.z - global_position.z)
	var wrist := global_transform * Vector3(0, 0.02, 0.5); var way := (shoulder - wrist).limit_length(most)
	_sleeve.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1)), wrist + way / 2.0)
