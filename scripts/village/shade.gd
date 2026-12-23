extends SubViewport
## The shadows of the village in the browser build: a picture of how far everything is from the sun, drawn once when you
## have walked five metres, not again every frame. The clay shader looks each point up in it. (The PC build uses the
## engine's own shadows.)
const SPAN := 68.0                               # metres across
const FAR := 90.0
const SUN := Vector3(18, 30, 12)
const World := preload("res://scripts/village/world.gd")
var world: World
var _eye := Camera3D.new()
var _mid := Vector2(INF, INF)
var _mats: Array[ShaderMaterial] = []


func _init(w: World) -> void:
	world = w; size = Vector2i(2048, 2048); own_world_3d = true; render_target_update_mode = SubViewport.UPDATE_DISABLED; msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	for k in 2:
		var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/shade.gdshader"); m.set_shader_parameter("slim", 0.14 * k); _mats.append(m)
	world.others = _mats
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.WHITE
	_eye.environment = env; _eye.projection = Camera3D.PROJECTION_ORTHOGONAL; _eye.size = SPAN; _eye.near = 0.5; _eye.far = FAR; add_child(_eye)
	_eye.look_at_from_position(SUN, Vector3.ZERO)
	for m in [world.clay, world.land]: m.set_shader_parameter("shade", get_texture())


## Everything stands: take its meshes in (the same ones, not copies).
func fill() -> void:
	for o in world.casts:
		var c := MeshInstance3D.new(); c.mesh = o.mesh; c.material_override = _mats[1 if world.slim.has(o) else 0]; add_child(c)
	redo()


func redo() -> void: _mid = Vector2(INF, INF)


## The picture follows what the camera looks at, in whole pixels, so the edges of shadows stand still.
func follow(x: float, z: float) -> void:
	if Vector2(x, z).distance_to(_mid) < 5.0: return
	_mid = Vector2(x, z)
	var b := _eye.global_basis if _eye.is_inside_tree() else _eye.basis; var px := SPAN / size.x; var at := Vector3(x, 0, z)
	at += b.x * (snappedf(at.dot(b.x), px) - at.dot(b.x)) + b.y * (snappedf(at.dot(b.y), px) - at.dot(b.y))
	_eye.position = at + SUN.normalized() * 45.0
	var o := _eye.position
	var row := func(v: Vector3, k: float, add: float) -> Vector4: return Vector4(v.x * k, v.y * k, v.z * k, add - v.dot(o) * k)
	world._tell("shade_x", row.call(b.x, 1.0 / SPAN, 0.5)); world._tell("shade_y", row.call(b.y, -1.0 / SPAN, 0.5)); world._tell("shade_z", row.call(-b.z, 1.0 / FAR, 0.0))
	render_target_update_mode = SubViewport.UPDATE_ONCE
