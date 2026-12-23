extends Node3D
## What is round and over the village: sky and light, the moving water, clouds, swallows, butterflies, kitchen smoke.
const World := preload("res://scripts/village/world.gd")
var env: Environment
var sun: DirectionalLight3D # the PC build only; the browser build's clay lights itself (clay.gdshader)
var _full: bool; var world: World; var data: Dictionary


func _init(village: World, d: Dictionary, prefs: Node) -> void:
	world = village; data = d; _full = world.full
	_light(prefs); _waters(); _sky_life(); _smoke()


func _ready() -> void:
	if _full: get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA


func _light(prefs: Node) -> void:
	env = Environment.new(); env.background_color = Color("#2b1d13"); var sky := ShaderMaterial.new(); sky.shader = load("res://assets/shaders/sky.gdshader"); sky.set_shader_parameter("full", _full)
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = sky; env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY if _full else Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	if not _full: return
	# the PC build: real sun shadows, soft contact shadows, bounced light, a little bloom on sunlit walls and water
	env.ambient_light_color = Color("#eef0f4"); env.ambient_light_energy = 0.62
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_light_color = Color("#f1ead0"); env.fog_depth_begin = 60.0; env.fog_depth_end = 190.0; env.fog_sky_affect = 0.0
	env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6; env.ssao_light_affect = 0.15
	env.ssil_enabled = true; env.ssil_radius = 4.0; env.ssil_intensity = 0.6
	env.glow_enabled = true; env.glow_intensity = 0.3; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	sun = DirectionalLight3D.new(); sun.light_color = Color("#ffe8c4"); sun.light_energy = 1.15; sun.position = Vector3(18, 30, 12); sun.basis = Basis.looking_at(-sun.position)
	sun.shadow_enabled = prefs == null or prefs.shadows(); sun.directional_shadow_max_distance = 60; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.shadow_blur = 1.4
	if prefs: prefs.level_changed.connect(func(): sun.shadow_enabled = sun.shadow_enabled and prefs.shadows())


## Moving water: the river, the canal of the rice field, the two ponds; and the sea round the island.
func _waters() -> void:
	var R: float = data.LAND; var rv: Dictionary = data.RIVER
	_water(Vector2(rv.x1 - rv.x0, R * 2.1), Vector3((rv.x0 + rv.x1) / 2, 0.05, 0), Vector2(0, 0.3))
	for p in data.PROPS:
		if p.kind == "field": _water(Vector2(1.8, p.d + 2), Vector3(p.x - p.w / 2 - 1.8, 0.05, p.z), Vector2(0, 0.25))
		elif p.kind in ["pond", "chua"]: _water(Vector2.ONE * (11.0 if p.kind == "pond" else 9.2), Vector3(p.x, 0.06, p.z), Vector2.ZERO, true)
	var sea := PlaneMesh.new(); sea.size = Vector2(600, 600); var s := world.group([[world.shape(sea, "#2fa8dc"), Transform3D(Basis(), Vector3(0, -0.7, 0))]]); s.material_override = world.land; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(s)


var _water_mats := {}
func _water(size: Vector2, at: Vector3, flow: Vector2, round := false) -> void:
	var m := MeshInstance3D.new()
	if round: var c := CylinderMesh.new(); c.top_radius = size.x / 2; c.bottom_radius = size.x / 2; c.height = 0.01; c.radial_segments = 40; c.rings = 0; m.mesh = c
	else: var q := PlaneMesh.new(); q.size = size; m.mesh = q
	if not _water_mats.has(flow): var w := ShaderMaterial.new(); w.shader = load("res://assets/shaders/water.gdshader" if _full else "res://assets/shaders/water_light.gdshader"); w.set_shader_parameter("flow", flow); _water_mats[flow] = w
	m.material_override = _water_mats[flow]; m.position = at; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m)


## What only the Godot build has overhead and in the air: slow clouds that drift round the village, a few
## swallows wheeling over the fields and butterflies round you. One draw call each.
var _clouds: Node3D; var _birds: MultiMeshInstance3D; var _bird_paths: Array = []
func _sky_life() -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var puff := SphereMesh.new(); puff.radial_segments = 10; puff.rings = 6
	var arr := puff.get_mesh_arrays()
	for c in 14: # a cloud is four to six flattened puffs side by side
		var a := TAU * c / 14.0 + rng.randf() * 0.3; var r := rng.randf_range(70, 150)
		var base := Vector3(cos(a) * r, rng.randf_range(42, 60), sin(a) * r)
		for k in rng.randi_range(4, 6):
			var sz := rng.randf_range(4.0, 7.5)
			var x := Transform3D(Basis().scaled(Vector3(sz * 1.5, sz * 0.7, sz)), base + Vector3(k * 4.5 - 10 + rng.randf() * 2, rng.randf() * 2.5, rng.randf_range(-3, 3)))
			for i in arr[Mesh.ARRAY_INDEX]:
				st.set_color(Color("#c9dbe8").lerp(Color.WHITE, smoothstep(-0.6, 0.5, Vector3(arr[Mesh.ARRAY_NORMAL][i]).y)))
				st.add_vertex(x * Vector3(arr[Mesh.ARRAY_VERTEX][i]))
	var cm := StandardMaterial3D.new(); cm.vertex_color_use_as_albedo = true; cm.vertex_color_is_srgb = true
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.disable_fog = true
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = cm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds = Node3D.new(); _clouds.add_child(m); add_child(_clouds)
	# swallows: a flat V with a wing beat in the vertex shader, moved along circles in tick()
	var bm := ArrayMesh.new(); var v := PackedVector3Array([Vector3(0, 0, 0.25), Vector3(-0.9, 0.15, -0.2), Vector3(0, 0, -0.15), Vector3(0, 0, 0.25), Vector3(0, 0, -0.15), Vector3(0.9, 0.15, -0.2)])
	var ba := []; ba.resize(Mesh.ARRAY_MAX); ba[Mesh.ARRAY_VERTEX] = v; bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ba)
	var sh := Shader.new(); sh.code = "shader_type spatial; render_mode unshaded, cull_disabled; void vertex() { float s = sin(TIME * 14.0 + float(INSTANCE_ID) * 1.7); VERTEX.y += abs(VERTEX.x) * s * 0.6; } void fragment() { ALBEDO = vec3(0.16, 0.17, 0.22); }"
	var bmat := ShaderMaterial.new(); bmat.shader = sh
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bm; mm.instance_count = 9
	_birds = MultiMeshInstance3D.new(); _birds.multimesh = mm; _birds.material_override = bmat; _birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_birds)
	for i in 9: _bird_paths.append({"c": Vector3([-44, 10, 50][i % 3], 0, [-6, 30, -20][i % 3]), "r": rng.randf_range(10, 22), "h": rng.randf_range(11, 17), "w": rng.randf_range(0.35, 0.6) * (1 if i % 2 else -1), "a": rng.randf() * TAU})
	# butterflies: small bright wings that flutter round you wherever you walk
	var fly := CPUParticles3D.new(); var q := SurfaceTool.new(); q.begin(Mesh.PRIMITIVE_TRIANGLES) # rounded wings, darker at the tips, on a dark body
	for side in [-1.0, 1.0]:
		for lobe in [[Vector3(0.004, 0, 0.02), Vector3(0.045, 0, 0.085), Vector3(0.095, 0, 0.09), Vector3(0.115, 0, 0.055), Vector3(0.085, 0, 0.01), Vector3(0.004, 0, 0.0)],
				[Vector3(0.004, 0, 0.0), Vector3(0.07, 0, -0.005), Vector3(0.085, 0, -0.04), Vector3(0.055, 0, -0.075), Vector3(0.02, 0, -0.05)]]:
			for k in range(1, lobe.size() - 1):
				for v2: Vector3 in [lobe[0], lobe[k], lobe[k + 1]]: q.set_color(Color.WHITE.darkened(smoothstep(0.06, 0.115, v2.x) * 0.45)); q.add_vertex(Vector3(v2.x * side, 0, v2.z))
	for v2 in [Vector3(0, 0.004, 0.06), Vector3(-0.01, 0.004, 0), Vector3(0.01, 0.004, 0), Vector3(0, 0.004, -0.05), Vector3(0.01, 0.004, 0), Vector3(-0.01, 0.004, 0)]: q.set_color(Color(0.12, 0.1, 0.1)); q.add_vertex(v2)
	var fsh := Shader.new(); fsh.code = "shader_type spatial; render_mode unshaded, cull_disabled; void vertex() { VERTEX.y += abs(VERTEX.x) * sin(TIME * 16.0 + float(INSTANCE_ID) * 2.3) * 0.9; } void fragment() { ALBEDO = COLOR.rgb; }"
	var fm := ShaderMaterial.new(); fm.shader = fsh
	fly.mesh = q.commit(); fly.material_override = fm; fly.amount = 10; fly.lifetime = 7.0; fly.preprocess = 7.0; fly.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fly.emission_box_extents = Vector3(9, 0.6, 9); fly.gravity = Vector3.ZERO; fly.direction = Vector3(1, 0.3, 0); fly.spread = 180
	fly.initial_velocity_min = 0.4; fly.initial_velocity_max = 1.1; fly.local_coords = false
	fly.scale_amount_curve = Curve.new(); fly.scale_amount_curve.add_point(Vector2(0, 0)); fly.scale_amount_curve.add_point(Vector2(0.1, 1)); fly.scale_amount_curve.add_point(Vector2(0.9, 1)); fly.scale_amount_curve.add_point(Vector2(1, 0))
	var g := Gradient.new(); g.set_color(0, Color("#ffd54a")); g.set_color(1, Color("#ff8fb1")); g.add_point(0.5, Color("#8fc8ff"))
	fly.color_initial_ramp = g; fly.particle_flag_align_y = false
	fly.position = Vector3(0, 1.0, 0); fly.name = "butterflies"; _butterflies = fly; add_child(fly)
var _butterflies: CPUParticles3D


## The sky turns slowly round the village; the butterflies stay with you.
func tick(dt: float, pos: Vector3) -> void:
	_clouds.rotation.y += dt * 0.004 # the whole sky turns slowly round the village
	_butterflies.position = pos + Vector3(0, 1.0, 0)
	for i in _bird_paths.size():
		var b: Dictionary = _bird_paths[i]; b.a += dt * b.w
		var at: Vector3 = b.c + Vector3(cos(b.a) * b.r, b.h + sin(b.a * 3.0) * 1.2, sin(b.a) * b.r)
		var tangent := Vector3(-sin(b.a), 0, cos(b.a)) * signf(b.w)
		_birds.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(-tangent, Vector3.UP), at))


## Khói bếp: a thin smoke from a few kitchens in the late afternoon.
func _smoke() -> void:
	var houses: Array = data.PROPS.filter(func(p): return p.kind == "house")
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.92, 0.9, 0.86, 0.35); mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var puff := GradientTexture2D.new(); puff.width = 64; puff.height = 64; puff.fill = GradientTexture2D.FILL_RADIAL; puff.fill_from = Vector2(0.5, 0.5); puff.fill_to = Vector2(1.0, 0.5)
	puff.gradient = Gradient.new(); puff.gradient.offsets = [0.0, 0.55, 1.0]; puff.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)]; mat.albedo_texture = puff # round soft puffs, not squares
	var q := QuadMesh.new(); q.size = Vector2(1.2, 1.2); q.material = mat
	for i in range(0, houses.size(), 3):
		var h: Dictionary = houses[i]
		var p := CPUParticles3D.new(); p.mesh = q; p.amount = 10; p.lifetime = 5.0; p.preprocess = 5.0
		p.direction = Vector3(0.2, 1, 0); p.spread = 12; p.initial_velocity_min = 0.6; p.initial_velocity_max = 0.9; p.gravity = Vector3(0.15, 0.1, 0)
		p.scale_amount_min = 0.6; p.scale_amount_max = 1.6
		var curve := Curve.new(); curve.add_point(Vector2(0, 0.5)); curve.add_point(Vector2(1, 2.2)); p.scale_amount_curve = curve
		p.position = Vector3(h.x + 1.8, 5.6, h.z - 1.0); p.visibility_range_begin = 16.0; add_child(p) # not right in front of the lens
