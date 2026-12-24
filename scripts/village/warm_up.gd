extends Node3D
## The browser compiles each kind of surface the first time it is drawn, and on a laptop that can stop the game for a
## moment. While the village opens, this draws one of each kind right in front of the camera, one a frame and far too
## small to see, so nothing is left to compile when you turn round and meet your first bird or cloud.
const Clay := preload("res://scripts/render/clay.gd")
const FLAGS := ["transparency", "shading_mode", "vertex_color_use_as_albedo", "vertex_color_is_srgb", "blend_mode", "cull_mode", "depth_draw_mode", "no_depth_test", "diffuse_mode", "specular_mode",
	"emission_enabled", "normal_enabled", "rim_enabled", "billboard_mode", "texture_filter", "disable_receive_shadows", "disable_fog", "grow", "proximity_fade_enabled", "distance_fade_mode"]

var _todo: Array = [] # [material, drawn as many copies], or something to draw as it is
var _now: Node3D


## Materials with the same answer share one compiled shader.
static func kind(m: Material) -> String:
	if m is ShaderMaterial: return str(m.shader.get_rid().get_id())
	return " ".join(FLAGS.map(func(f): return str(m.get(f))))


## Every kind of surface under a node: { kind + "many": [material, many, how often] }
static func kinds(under: Node) -> Dictionary:
	var out := {}
	var note := func(m: Material, many: bool) -> void:
		while m:
			var k := kind(m) + (" many" if many else "")
			if out.has(k): out[k][2] += 1
			else: out[k] = [m, many, 1]
			m = m.next_pass
	for g in under.find_children("*", "GeometryInstance3D", true, false):
		if g is MeshInstance3D and g.material_override: note.call(g.material_override, false) # also when its shape is still empty, like the kite's string
		elif g is MeshInstance3D and g.mesh:
			for i in g.mesh.get_surface_count(): note.call(g.get_active_material(i), false)
		elif g is MultiMeshInstance3D: note.call(g.material_override, true)
		elif g is CPUParticles3D and g.mesh: note.call(g.material_override if g.material_override else g.mesh.surface_get_material(0), true)
	return out


## And what is not there yet (tests/shader_kinds.gd goes through it all): the many copies in clay of the games, and words, over
## somebody's head (smaller when far) and on a board (of one size however far).
static func to_come() -> Array:
	var out: Array = [[Clay.mat(), true]]
	for same in [false, true]:
		var words := Label3D.new(); words.text = "."; words.billboard = BaseMaterial3D.BILLBOARD_ENABLED; words.no_depth_test = true; words.fixed_size = same; words.pixel_size = 0.00001; out.append(words)
	return out


func start(under: Node, more := []) -> void:
	_todo = kinds(under).values() + more


## Draws the next one; false when there is nothing left.
func step() -> bool:
	if _now: _now.queue_free(); _now = null
	if _todo.is_empty(): return false
	if _todo[-1] is Node3D: _now = _todo.pop_back(); add_child(_now); return true
	var it: Array = _todo.pop_back(); var speck := QuadMesh.new(); speck.size = Vector2.ONE * 0.0005
	if it[1]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = speck; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D.IDENTITY)
		_now = MultiMeshInstance3D.new(); _now.multimesh = mm
	else:
		_now = MeshInstance3D.new(); _now.mesh = speck
	_now.material_override = it[0]; add_child(_now)
	return true
