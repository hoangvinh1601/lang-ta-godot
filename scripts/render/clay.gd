extends RefCounted
## The village's look, for every 3D scene in and outside it: one clay, one sky, one sun, no pictures on anything.
## The clay lights itself in the browser build (assets/shaders/clay.gdshader); the PC build has the engine's sun.

static var _mats := {}


## The PC build on Forward+; the browser and old machines run the light renderer.
static func full() -> bool:
	return str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus" and RenderingServer.get_rendering_device() != null and not OS.has_feature("web")


## One colour of clay. No colour: the points' own, as painted on people and plants.
static func mat(c = null) -> ShaderMaterial:
	if not _mats.has(c):
		var m := ShaderMaterial.new(); m.shader = load("res://assets/shaders/clay_full.gdshader" if full() else "res://assets/shaders/clay.gdshader")
		m.set_shader_parameter("alive", true); m.set_shader_parameter("shadows", 0.0)
		if c != null: m.set_shader_parameter("tint", c)
		_mats[c] = m
	return _mats[c]


## Sky and light over a scene: {env, sun}; sun is null in the browser build.
static func light(on: Node, prefs: Node) -> Dictionary:
	var pc := full(); var env := Environment.new(); var sky := ShaderMaterial.new(); sky.shader = load("res://assets/shaders/sky.gdshader"); sky.set_shader_parameter("full", pc)
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = sky; env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY if pc else Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; on.add_child(we)
	if not pc: return {"env": env, "sun": null}
	# the PC build: real sun shadows, soft contact shadows, bounced light, a little bloom on sunlit walls and water
	env.ambient_light_color = Color("#eef0f4"); env.ambient_light_energy = 0.62
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_light_color = Color("#e0f5f7"); env.fog_depth_begin = 95.0; env.fog_depth_end = 200.0; env.fog_sky_affect = 0.0
	env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6; env.ssao_light_affect = 0.15
	env.ssil_enabled = true; env.ssil_radius = 4.0; env.ssil_intensity = 0.6
	env.glow_enabled = true; env.glow_intensity = 0.3; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#ffe8c4"); sun.light_energy = 1.15; sun.position = Vector3(18, 30, 12); sun.basis = Basis.looking_at(-sun.position)
	sun.shadow_enabled = prefs == null or prefs.shadows(); sun.directional_shadow_max_distance = 60; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.shadow_blur = 1.4
	if prefs:
		var follow := func(): sun.shadow_enabled = prefs.shadows()
		prefs.level_changed.connect(follow); sun.tree_exiting.connect(func(): prefs.level_changed.disconnect(follow))
	on.add_child(sun)
	return {"env": env, "sun": sun}


static var _round: StandardMaterial3D
## A soft round shade under somebody, so nobody seems to float (the PC build's sun does it there).
static func blob(body: Node3D) -> void:
	if full(): return
	var m := disc(1.25); m.position.y = 0.07; body.add_child(m)


## The same shade under everyone of a crowd, in one draw however many they are. Null in the PC build.
static func blobs(most: int, on: Node3D) -> MultiMesh:
	if full(): return null
	var one := disc(1.25); var many := MultiMesh.new(); many.transform_format = MultiMesh.TRANSFORM_3D; many.mesh = one.mesh; many.instance_count = most; many.visible_instance_count = 0
	var m := MultiMeshInstance3D.new(); m.multimesh = many; m.material_override = one.material_override; m.cast_shadow = one.cast_shadow; m.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 20, 400)); on.add_child(m); one.free()
	return many


static func disc(wide: float) -> MeshInstance3D:
	if _round == null:
		_round = StandardMaterial3D.new(); var g := GradientTexture2D.new(); g.width = 64; g.height = 64; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new(); g.gradient.offsets = [0.0, 0.45, 1.0]; g.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
		_round.albedo_texture = g; _round.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _round.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_round.albedo_color = Color(0.13, 0.16, 0.05, 0.42); _round.render_priority = -8 # it lies on the ground: words and water come after it
	var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(wide, wide); m.mesh = q; m.material_override = _round
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## The shade right under something that moves in the air (a rope, a ball): a flat copy of it on the ground. Give it the
## thing's transform every frame. Null in the PC build, whose sun does this.
static func under(thing: Node3D, on: Node3D, ground: Color) -> Node3D:
	if full(): return null
	var flat := Node3D.new(); flat.scale.y = 0.001; flat.position.y = 0.02; on.add_child(flat)
	var twin: Node3D = thing.duplicate(); flat.add_child(twin); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = ground.darkened(0.28)
	for mi in twin.find_children("*", "MeshInstance3D", true, false) + ([twin] if twin is MeshInstance3D else []): mi.material_override = m
	return twin
