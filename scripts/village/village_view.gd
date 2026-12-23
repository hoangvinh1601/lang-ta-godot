extends Node3D
## Dạo làng: the same village as the web build, read from assets/data/village.json
## (exported by lang-ta-web/tools/export-village.mjs), with the same models: Polygon World pagoda and
## terraces, Quaternius trees and pebbles, Kenney villagers with real walk/idle clips.
## Walk with WASD / arrows or the on-screen stick; drag to turn the camera.

const DATA := "res://assets/data/village.json"
const HAT := 1.0      # nón lá brim: keep it clear of trunks and walls (same as the web build)
const SPEED := 4.2 # a chibi's jog: the run clip at 2.1x keeps the feet planted (tests/_stride.gd)
const SPRINT := 5.8 # Shift
const RUN_CLIP_SPEED := 2.0 # metres a second the run clip covers at 1x
var vel := Vector3.ZERO

var data := {}
var colliders: Array = []
const Follow := preload("res://scripts/village/follow_cam.gd")
const Veil := preload("res://scripts/village/veil.gd")
var follow: Follow   # where the camera stands
var veil: Veil       # the kit's buildings, and how they fade when they are in its way
const WarmUp := preload("res://scripts/village/warm_up.gd")
var _warm_up: WarmUp = null # draws one of every kind of surface while the village opens
var player: Node3D
var anim: AnimationPlayer
var cam: Camera3D
var yaw := PI
var pos := Vector3.ZERO
var face := PI
var stick: Control = null
var prefs: Node = null
var _step := 0.0
var plot_nodes := {} # garden plot id -> the plant growing on it
var pile_nodes := {} # pebble pile id -> its pebbles, hidden while it grows back
var riding := false
var wading := false     # in the pond up to the knees: slow, with splashes
var seated := ""        # "bed" or "swing" while sitting; E stands up
var seat_y := 0.0
var _splash := 0.0
var _seat: Dictionary = {}
var action_anim := "" # set while the player works (interact-right)
var _buffalo: Node3D = null
var _marks := {} # house id -> a "giao báo" sign
const EYE := 1.45
var first := false # first-person: eyes at head height, own body hidden; V key or the Góc nhìn button
var pitch := 0.0
var _front := false # test view: ?front in the page address puts the camera low, in front of the player
var npcs: Array = []
var t := 0.0
var _drag := false
var _vc_mat: StandardMaterial3D = null
var _sun: DirectionalLight3D


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	colliders = data.COLLIDERS.duplicate() # the web build's list: props, wall posts, gate posts, trees and rocks
	for c in colliders: # in 12 m squares, so a step tests a few dozen, not all 1,400
		var k := Vector2i(floori(c.x / 12.0), floori(c.z / 12.0))
		if not _grid.has(k): _grid[k] = []
		_grid[k].append(c)
	follow = Follow.new(data)
	_world()
	veil = Veil.new(); add_child(veil); veil.setup(0.45 if _full else 0.8)
	if not _off("life"): _sky_life()
	_ground()
	for i in data.PROPS.size():
		var p: Dictionary = data.PROPS[i]; _id = i
		if not _off("props") and not _t("k-" + str(p.kind)) and not (_t("k-kit") and str(p.kind) in ["house", "dinh", "school", "gate", "stall", "well", "haystack", "bench", "chong", "stage", "kiln", "mieu", "swing", "bell", "fence"]): _prop(p)
	if not _off("nature"): _nature()
	_spots()
	if not _off("batch"): _batch()
	if not _off("plants"): _ground_plants()
	if not _off("smoke"): _smoke()
	if not _off("npcs"): _people()
	else: _people_player_only()
	if OS.has_feature("web"):
		var sc := int(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shrink') || '0'")))
		if sc > 0 and frame: frame.stretch_shrink = sc
	_warm_up = WarmUp.new(); _warm_up.position.z = -1.0; _warm_up.start(self, veil.to_warm()); cam.add_child(_warm_up) # after the merge, which takes in every loose mesh
	pos = Vector3(data.SPAWN.x, 0, data.SPAWN.z)
	# the village appears in a quick build-in over about two seconds: each new kind of surface makes the graphics
	# driver compile a shader, and doing them all in the first frame could stall a laptop's GPU long enough for
	# Windows to reset it (the whole screen flashes black). A few pieces a frame keeps every frame short.
	for c in get_children() + veil.get_children():
		if c != veil and (c is VisualInstance3D or (c is Node3D and c.get_child_count() > 0)) and not c is Camera3D and not c is Light3D and c != player and c.visible and not c is WorldEnvironment:
			c.visible = false; _reveal.append(c)
	var at := pos
	_reveal.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) > b.global_position.distance_squared_to(at))
	_reveal_step = maxi(2, ceili(_reveal.size() / 50.0)) # all in by about 50 frames
	if OS.has_feature("web") and "front" in str(JavaScriptBridge.eval("location.search")):
		_front = true; yaw = 0.0


# --- look ------------------------------------------------------------------------------------
const WATER := preload("res://assets/shaders/water.gdshader")
## Moving water (ripples, glints, depth colour) on a pond, river or canal: the web build's water is a flat colour.
func _water(m: MeshInstance3D, flow := Vector2.ZERO) -> void:
	var mat := ShaderMaterial.new(); mat.shader = WATER; mat.set_shader_parameter("flow", flow)
	if _full: mat.set_shader_parameter("shallow", Color("#2fa6cf")); mat.set_shader_parameter("deep", Color("#155fb5")) # the film curve lifts it: start deeper
	m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	live.append(m) # keep it out of the merged meshes: its own material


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
				st.set_normal(x.basis * Vector3(arr[Mesh.ARRAY_NORMAL][i]))
				st.add_vertex(x * Vector3(arr[Mesh.ARRAY_VERTEX][i]))
	var cm := StandardMaterial3D.new(); cm.albedo_color = Color("#ffffff"); cm.roughness = 1.0
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX; cm.disable_receive_shadows = true; cm.disable_fog = true
	var m := MeshInstance3D.new(); m.mesh = st.commit(); m.material_override = cm; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds = Node3D.new(); _clouds.add_child(m); add_child(_clouds)
	# swallows: a flat V with a wing beat in the vertex shader, moved along circles in _process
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
var _full := false


func _tick_sky_life(dt: float) -> void:
	if _clouds == null: return
	_clouds.rotation.y += dt * 0.004 # the whole sky turns slowly round the village
	_butterflies.position = pos + Vector3(0, 1.0, 0)
	for i in _bird_paths.size():
		var b: Dictionary = _bird_paths[i]; b.a += dt * b.w
		var at: Vector3 = b.c + Vector3(cos(b.a) * b.r, b.h + sin(b.a * 3.0) * 1.2, sin(b.a) * b.r)
		var tangent := Vector3(-sin(b.a), 0, cos(b.a)) * signf(b.w)
		_birds.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at(-tangent, Vector3.UP), at))


func _world() -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#5aa8f0"); sky.sky_horizon_color = Color("#fbe6c0")
	sky.ground_horizon_color = Color("#d8e8b0"); sky.ground_bottom_color = Color("#8fbf6a")
	env.background_mode = Environment.BG_SKY
	# a clean painted sky (no photo): clear blue overhead fading to a warm horizon, as in the art references
	sky.sky_top_color = Color("#6fb6f2"); sky.sky_horizon_color = Color("#fde9c8"); sky.sky_curve = 0.18
	sky.ground_horizon_color = Color("#fde9c8"); sky.ground_bottom_color = Color("#bfe0a0"); sky.sun_angle_max = 20.0
	env.sky = Sky.new(); env.sky.sky_material = sky
	# PCs filter the sky into reflections at full quality; the browser does it once, small, so it never stalls the GPU
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY if not OS.has_feature("web") else Sky.PROCESS_MODE_INCREMENTAL
	if OS.has_feature("web"): env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe3f2") # cool sky fill against a warm sun: the warm/cool split that makes a toy diorama glow
	env.ambient_light_energy = 0.7
	# The light web renderer lights in sRGB without HDR, so a filmic curve only bleaches it: keep it linear there.
	# full = the PC build on Forward+ (Vulkan/D3D12): the browser build runs the light OpenGL renderer instead
	var full := str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus" and RenderingServer.get_rendering_device() != null and not OS.has_feature("web")
	_full = full
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if full else Environment.TONE_MAPPER_LINEAR
	if not full: env.ambient_light_energy = 0.56 # soft, low-contrast diorama light: shadows stay coloured, never black
	else: env.ambient_light_energy = 0.38; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_exposure = 0.82 # linear HDR light: less fill, a film curve for depth
	# hơi sương: warm haze so the far bamboo and hills fade like a humid afternoon in the countryside
	env.fog_enabled = not _off("fog"); env.fog_light_color = Color("#efdcb8"); env.fog_density = 0.0028 if full else 0.0045; env.fog_sky_affect = 0.35
	env.glow_enabled = false # the web renderer washes everything out with glow
	if full: # the PC build: soft contact shadows, bounced light, a little bloom on sunlit walls and water, richer colour
		env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6; env.ssao_light_affect = 0.15
		env.ssil_enabled = true; env.ssil_radius = 4.0; env.ssil_intensity = 0.8
		env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
		env.adjustment_enabled = true; env.adjustment_saturation = 1.18; env.adjustment_contrast = 1.04
		env.sdfgi_enabled = false
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	if full: # far fields and hills go gently soft, like a photo of a diorama
		var ca := CameraAttributesPractical.new(); ca.dof_blur_far_enabled = true; ca.dof_blur_far_distance = 70.0; ca.dof_blur_far_transition = 50.0; ca.dof_blur_amount = 0.035
		we.camera_attributes = ca
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; get_viewport().use_taa = false
	var sun := DirectionalLight3D.new(); _sun = sun
	sun.light_color = Color("#ffcf92"); sun.light_energy = 0.95 if full else 0.3 # warm mid-afternoon: golden, without dark sides
	sun.rotation_degrees = Vector3(-36, 50, 0)
	sun.shadow_enabled = (prefs == null or prefs.shadows()) and not _off("shadow"); sun.directional_shadow_max_distance = 26 if OS.has_feature("web") else 32; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if _t("pssm") else DirectionalLight3D.SHADOW_ORTHOGONAL
	var no_shadow := func(): sun.shadow_enabled = false; _blob_mat.albedo_color.a = 0.32; sun.light_energy = 1.45 if not full else sun.light_energy # the web renderer lights a shadowless sun far more weakly: this keeps the sunlit grass as bright as with shadows (measured)
	if not sun.shadow_enabled: no_shadow.call()
	elif prefs: prefs.level_changed.connect(func(): if not prefs.shadows() and sun.shadow_enabled: no_shadow.call())
	add_child(sun)
	cam = Camera3D.new(); cam.fov = 55; cam.near = 0.15; cam.far = 260; add_child(cam) # near 0.15: no walls cut open close to the lens


var _mats := {}
# the web build's colours, as the clean flat tones this build draws them in (grass, dirt roads, roof tiles, thatch, lime walls, wood, brick)
const FLAT := {"#86d06a": "#a4c95a", "#8fbf6a": "#98bf58", "#7aae5c": "#86ae4e", "#dcb57a": "#d2a46c", "#f7e0a3": "#ecd39a", "#c4522f": "#d0623f",
	"#c9a04a": "#d6a548", "#e6c15a": "#dcae52", "#fff0c8": "#f1dfbb", "#e9dcc0": "#e6d4b2", "#8a5a2b": "#8f5e36", "#b7793f": "#b98352",
	"#8a5a33": "#8a5f3c", "#9b7a4a": "#a5815a", "#c9785a": "#c97a58", "#b8b0a0": "#bdb5a6", "#c8bca0": "#cfc3a8"}

func _mat(c: String) -> StandardMaterial3D:
	if not _mats.has(c): # one flat matte material per colour (clean low-poly look), so the merge joins everything of that colour in a square
		_mats[c] = _flat(Color(FLAT.get(c, c)))
	return _mats[c]


## Matte, no texture, no shine: smooth clean surfaces that read clearly from far away.
## The village's one surface: a painted-clay toy finish. Soft broad sheen on the rounded edges, and a warm rim of
## light round every silhouette so houses and people stand out from the ground like a diorama.
func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = 0.72; m.metallic_specular = 0.32
	m.rim_enabled = true; m.rim = 0.35; m.rim_tint = 0.55
	return m


## Lit windows and paper lanterns: they glow warm by day and stand out bright at dusk (bloom on PCs).
func _glow(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = energy
	m.roughness = 0.5
	return m


# the village kit's materials (by name) as flat colours: terracotta tiles, cream lime walls, golden thatch, warm wood
const KIT_FLAT := {"ngoi": "#d0623f", "vach-voi": "#efdcb6", "vach-dat": "#c99f72", "tranh": "#d6a548", "go": "#8f5e36", "van": "#b98352",
	"tre": "#c9a856", "gach": "#c97a58", "gach-the": "#b8644a", "dat": "#c49564",
	"la": "#3f9a3c", "sanh": "#a5532e", "qua-0": "#ffb02e", "qua-1": "#ef3b3b", "qua-2": "#ffe14d", "son-do": "#d23a24", "vang": "#f2b632"}
var _kit_mats := {}
func _flatten(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mesh: Mesh = mi.mesh
		if mesh == null: continue
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			if m == null: continue
			var key := str(m.resource_name); var col: Color
			if key == "den-cua" or key == "den-long":
				if not _kit_mats.has(key): _kit_mats[key] = _glow(Color("#ffc46b") if key == "den-cua" else Color("#ee4b2b"), 0.45 if _full else 0.8)
				mi.set_surface_override_material(i, _kit_mats[key]); continue
			if KIT_FLAT.has(key): col = Color(KIT_FLAT[key])
			elif m is BaseMaterial3D and m.albedo_texture == null: col = m.albedo_color; key = col.to_html() # plain colours: one shared material per colour, so they merge
			else: continue
			if not _kit_mats.has(key): _kit_mats[key] = _flat(col)
			mi.set_surface_override_material(i, _kit_mats[key])


func _box(size: Vector3, c: String, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; m.mesh = b
	m.material_override = _mat(c); m.position = at; parent.add_child(m)
	return m


func _cyl(r: float, h: float, c: String, at: Vector3, parent: Node3D = self, top := -1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var b := CylinderMesh.new()
	b.top_radius = r if top < 0 else top; b.bottom_radius = r; b.height = h; m.mesh = b
	b.radial_segments = 32 if r > 3.0 else 16; b.rings = 1
	m.material_override = _mat(c); m.position = at; parent.add_child(m)
	return m


func _ball(r: float, c: String, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var b := SphereMesh.new(); b.radius = r; b.height = r * 2; m.mesh = b
	b.radial_segments = 12; b.rings = 6 # the default 64 x 32 is 4,000 triangles for a fruit
	m.material_override = _mat(c); m.position = at; parent.add_child(m)
	return m


## A glTF model scaled to a height (or a width), standing on y = 0.
func _model(path: String, h := 0.0, w := 0.0, keep_y := false) -> Node3D:
	var res = load(path)
	if res == null:
		return Node3D.new()
	var n: Node3D = res.instantiate()
	var box := _bounds(n)
	var k: float = h / max(box.size.y, 0.001) if h > 0 else w / max(max(box.size.x, box.size.z), 0.001)
	var g := Node3D.new(); g.add_child(n)
	n.scale = Vector3.ONE * k
	if not keep_y:
		n.position.y = -box.position.y * k
	_vertex_colours(n)
	return g


func _bounds(n: Node) -> AABB:
	var box := AABB(); var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (m as MeshInstance3D).get_aabb()
		b = (m as MeshInstance3D).transform * b
		box = b if first else box.merge(b); first = false
	return box


func _vertex_colours(n: Node) -> void: # Polygon World and the villagers carry one colour per vertex
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0 and mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR:
			var mat := mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D and mat.albedo_texture == null:
				if _vc_mat == null:
					_vc_mat = StandardMaterial3D.new(); _vc_mat.vertex_color_use_as_albedo = true; _vc_mat.vertex_color_is_srgb = true; _vc_mat.roughness = 0.9
				mi.material_override = _vc_mat # one shared material, so the static batch can merge them


## Static batching: the web renderer draws each mesh on its own, so a village of separate boxes and
## models costs over a thousand draw calls a frame and stutters. Merge every mesh that never moves into
## one mesh per material. Things that change (plants, pebble heaps, the gate roof) stay apart.
const BATCH := 46.0 # metres per merged square: big enough to keep the count of things to draw low, small enough to skip what is behind
func _batch() -> void:
	var keep := {veil: true}
	for n in plot_nodes.values() + pile_nodes.values(): keep[n] = true
	for n in live: keep[n] = true
	var groups := {}
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null or mi.get_parent() is Skeleton3D or not mi.visible:
			continue
		var skip := false; var q: Node = mi; var tree := -1
		while q != self:
			if keep.has(q): skip = true; break
			if q.has_meta("tree"): tree = q.get_meta("tree")
			q = q.get_parent()
		if skip:
			continue
		var xf := global_transform.affine_inverse() * mi.global_transform if is_inside_tree() else _local_xf(mi)
		var mesh: Mesh = mi.mesh; var mats := range(mesh.get_surface_count()).map(func(i): return mi.material_override if mi.material_override else mi.get_active_material(i))
		if tree >= 0:
			veil.part(tree, mesh, mats, xf); mesh = _numbered(mesh, tree)
		for sfc in mesh.get_surface_count():
			var mat: Material = mats[sfc]; var arr: Array = mesh.surface_get_arrays(sfc)
			# merged per square, so what is behind the camera or far away is still skipped (one island-wide mesh was drawn whole every frame, three times with shadows)
			var cell := Vector2i(floori(xf.origin.x / BATCH), floori(xf.origin.z / BATCH))
			var key := [mat, cell, str([arr[Mesh.ARRAY_COLOR] != null, arr[Mesh.ARRAY_TEX_UV] != null, arr[Mesh.ARRAY_TANGENT] != null, arr[Mesh.ARRAY_TEX_UV2] != null])]
			if not groups.has(key):
				var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); groups[key] = st
			groups[key].append_from(mesh, sfc, Transform3D(Basis(), -Vector3((cell.x + 0.5) * BATCH, 0, (cell.y + 0.5) * BATCH)) * xf)
		if mi.get_child_count() > 0: mi.mesh = null # a roof, a swing seat or a bell hangs under it: keep the node
		else: mi.queue_free()
	for key in groups:
		var mid := Vector3((key[1].x + 0.5) * BATCH, 0, (key[1].y + 0.5) * BATCH)
		var out := MeshInstance3D.new(); out.mesh = groups[key].commit(); out.material_override = key[0]; out.position = mid
		if not _t("novr"): out.visibility_range_end = 110.0; out.visibility_range_end_margin = 10.0
		add_child(out)


## The same mesh with the number of its tree on every point.
func _numbered(mesh: Mesh, n: int) -> Mesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i); var uv := PackedVector2Array(); uv.resize(a[Mesh.ARRAY_VERTEX].size()); uv.fill(Vector2(n, 0)); a[Mesh.ARRAY_TEX_UV2] = uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## The place in the camera's list of trees of the one standing at p.
func _tree_no(kind: String, p: Dictionary) -> int:
	for i in data.CAMERA.TREES.size():
		var T: Dictionary = data.CAMERA.TREES[i]
		if T.kind == kind and absf(T.x - p.x) < 0.01 and absf(T.z - p.z) < 0.01: return i
	return -1


func _local_xf(n: Node3D) -> Transform3D:
	var xf := Transform3D(); var q: Node = n
	while q != self and q != null:
		xf = (q as Node3D).transform * xf; q = q.get_parent()
	return xf


func _ground() -> void:
	var R: float = data.RADIUS
	var g := _cyl(R + 4, 0.4, "#86d06a", Vector3(0, -0.2, 0))
	g.mesh.radial_segments = 96
	var sand := _cyl(R + 9, 0.6, "#f7e0a3", Vector3(0, -0.55, 0)); sand.mesh.radial_segments = 96
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); sea.mesh = pm
	var sm := _mat("#2fa8dc"); sm.metallic = 0.2; sm.roughness = 0.2; sea.material_override = sm; sea.position.y = -0.7; add_child(sea)
	for r in data.ROADS:
		var a := Vector3(r[0], 0, r[1]); var b := Vector3(r[2], 0, r[3]); var len := a.distance_to(b)
		var road := _box(Vector3(r[4], 0.06, len), "#dcb57a", (a + b) / 2 + Vector3(0, 0.03, 0))
		road.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var rv: Dictionary = data.RIVER
	var w := _box(Vector3(rv.x1 - rv.x0, 0.05, R * 2.2), "#4fb7e3", Vector3((rv.x0 + rv.x1) / 2, 0.04, 0)); _water(w, Vector2(0, 0.35))
	_box(Vector3(rv.x1 - rv.x0 + 3, 0.25, rv.bridge * 2), "#b7793f", Vector3((rv.x0 + rv.x1) / 2, 0.35, 0))
	# distant hills, so the view ends in country
	for i in 26:
		var ang := i / 26.0 * TAU; var rr := 122.0 + (i % 4) * 6
		var h := _ball(1, "#8fbf6a" if i % 2 else "#7aae5c", Vector3(cos(ang) * rr, -2, sin(ang) * rr))
		h.scale = Vector3(16 + (i % 5) * 5, 7 + (i % 3) * 4, 12)


# --- props, from the same list the web build collides with -------------------------------------
func _prop(p: Dictionary) -> void:
	var g := Node3D.new(); g.position = Vector3(p.x, 0, p.z); g.rotation.y = p.get("rot", 0.0); g.set_meta("kind", p.kind); add_child(g)
	match p.kind:
		"house":
			_walled(p, _kit("nha-tranh" if p.get("roof", "tile") == "thatch" else "nha-ngoi", g))
		"dinh":
			_walled(p, _kit("dinh", g))
		"school":
			_walled(p, _kit("truong", g))
		"gate":
			var k := _kit("cong-lang", g)
			var name_board := _label(g, 4.6, 64); name_board.text = "LÀNG TA"; name_board.position = Vector3(0, 4.6, 0.72)
			name_board.billboard = BaseMaterial3D.BILLBOARD_DISABLED; name_board.modulate = Color("#ffe9a8"); name_board.outline_size = 0; name_board.double_sided = false # no mirror writing from behind
			_building(p, k, null, [], name_board)
		"chua":
			var temple := _model("res://assets/models/pw/chua-mot-cot.glb", 9.3, 0, true); g.add_child(temple); veil.see_through(temple, _tree_no("chua", p))
			var pond := _cyl(4.6, 0.06, "#4fb7e3", Vector3(0, 0.04, 0), g); _water(pond)
			_cyl(5.5, 0.05, "#d9c08a", Vector3(0, 0.02, 0), g)
		"terrace":
			g.add_child(_model("res://assets/models/pw/ruong-bac-thang.glb", 0, 17)); veil.see_through(g, _tree_no("terrace", p))
		"pond":
			var w := _cyl(p.get("water", p.r), 0.06, "#4fb7e3", Vector3(0, 0.04, 0), g); _water(w)
			_cyl(p.get("water", p.r) + 0.8, 0.05, "#d9c08a", Vector3(0, 0.02, 0), g)
		"banyan":
			g.add_child(_model("res://assets/models/pw/tree-round.glb", 11)); veil.see_through(g, _tree_no("banyan", p))
		"fruit-tree":
			g.add_child(_model("res://assets/models/nature/CommonTree_1.glb", 5.5))
			for i in 7: # ripe fruit you can pick
				var a := i * 2.4; _ball(0.16, "#ff9f1a" if i % 2 else "#e8452c", Vector3(cos(a) * (1.1 + (i % 3) * 0.35), 3.0 + (i % 3) * 0.5, sin(a) * (1.1 + (i % 3) * 0.35)), g)
			veil.see_through(g, _tree_no("fruit-tree", p)) # the fruit goes with the tree
		"haystack":
			veil.see_through(_kit("cay-rom", g), _tree_no("haystack", p))
		"field":
			_field(g, p)
		"well":
			_kit("gieng", g)
		"bench", "chong":
			_kit("chong-tre", g)
		"stall", "calligraphy", "code-stall", "hat-rack", "painting-stall":
			_building(p, _kit("sap-cho-%d" % (_stalls % 4), g)); _stalls += 1
		"stage":
			_building(p, _kit("san-khau", g))
		"kiln":
			veil.see_through(_kit("lo-gom", g), _tree_no("kiln", p))
		"mieu":
			_building(p, _kit("mieu", g))
		"swing":
			var sw := _kit("xich-du", g); var seat: Node3D = sw.find_child("seat", true, false)
			live.append(seat); swings.append({"p": p, "seat": seat, "a": 0.0, "v": 0.0})
		"bell":
			var bt := _kit("gac-chuong", g); var bell: Node3D = bt.find_child("bell", true, false)
			live.append(bell); bells.append({"p": p, "node": bell, "a": 0.0, "v": 0.0}); _building(p, bt, null, [bell])
		"fence":
			_fence(g, p)
		"boat":
			_box(Vector3(1.4, 0.5, 4), "#8a5a2b", Vector3(0, 0.1, 0), g)


# --- the village kit (tools/village_kit.py: modelled in Blender, Poly Haven textures) ---------------
const KIT := "res://assets/models/vn/%s.gltf"
const FLOOR_Y := {"house": 0.35, "dinh": 0.73, "school": 0.5} # plinth tops: you step up onto them
var live: Array = []    # nodes that move or hide, kept out of the merged meshes
var walled: Array = []  # {p, id}: buildings you can walk into
var swings: Array = []
var bells: Array = []
var gates: Array = []
var _stalls := 0
var inside := {}        # the building the player is in, or {}
var _grid := {}
var _id := 0             # the place in data.PROPS of the prop being built


## Solid things within reach of (x, z): the 3 x 3 squares around it (nothing pushes further than 12 m).
func near_colliders(x: float, z: float) -> Array:
	var out: Array = []; var cx := floori(x / 12.0); var cz := floori(z / 12.0)
	for i in range(-1, 2):
		for j in range(-1, 2):
			out.append_array(_grid.get(Vector2i(cx + i, cz + j), []))
	return out


func _kit(name: String, parent: Node3D) -> Node3D:
	var n: Node3D = load(KIT % name).instantiate(); parent.add_child(n); _flatten(n)
	return n


func _walled(p: Dictionary, n: Node3D) -> void:
	walled.append({"p": p, "id": _id}); _building(p, n, n.find_child("roof", true, false))


## One mesh for the whole building; keep: parts of it that move on their own.
func _building(p: Dictionary, n: Node3D, roof: Node3D = null, keep: Array = [], board: Node3D = null) -> void:
	var W: Dictionary = data.WALLED.get(p.kind, {}); var cover = data.CAMERA.COVER.get(p.kind)
	veil.add(_id, n, roof, keep, cover[3] if cover else 0.02, Vector3(W.w / 2 - 0.3, W.d / 2 - 0.3, W.d / 2 - 0.3) if W else Vector3(99, 99, 99), board)


## The bamboo fence round the vegetable garden, with a little gate that swings open as you come near.
func _fence(g: Node3D, p: Dictionary) -> void:
	var hw: float = p.w / 2; var hd: float = p.d / 2
	for side in [[Vector3(0, 0, -hd), 0.0, p.w], [Vector3(-hw, 0, 0), PI / 2, p.d], [Vector3(hw, 0, 0), PI / 2, p.d],
			[Vector3(-(hw + 0.9) / 2, 0, hd), 0.0, hw - 0.9], [Vector3((hw + 0.9) / 2, 0, hd), 0.0, hw - 0.9]]:
		var f := _kit("hang-rao", g); f.position = side[0]; f.rotation.y = side[1]; f.scale.x = side[2] / 4.0
	var hinge := Node3D.new(); hinge.position = Vector3(-0.9, 0, hd); g.add_child(hinge)
	var leaf := _kit("hang-rao", hinge); leaf.scale.x = 1.8 / 4.0; leaf.position.x = 0.9
	live.append(hinge); gates.append({"x": p.x, "z": p.z + hd, "node": hinge, "a": 0.0})


## The walled building at (x, z), as the web build's insideOf().
func inside_of(x: float, z: float) -> Dictionary:
	for w in walled:
		var p: Dictionary = w.p; var W: Dictionary = data.WALLED[p.kind]
		var c := cos(p.get("rot", 0.0)); var s := sin(p.get("rot", 0.0)); var dx: float = x - p.x; var dz: float = z - p.z
		if absf(dx * c - dz * s) < W.w / 2 - 0.25 and absf(dx * s + dz * c) < W.d / 2 - 0.25: return w
	return {}


## Height of the floor under (x, z): house plinths and porches, the đình's terrace, the school's, the stage.
func ground_y(x: float, z: float) -> float:
	for w in walled:
		var p: Dictionary = w.p; var W: Dictionary = data.WALLED[p.kind]
		var c := cos(p.get("rot", 0.0)); var s := sin(p.get("rot", 0.0)); var dx: float = x - p.x; var dz: float = z - p.z
		if absf(dx * c - dz * s) < W.w / 2 + 0.5 and absf(dx * s + dz * c) < W.d / 2 + 1.2: return FLOOR_Y[p.kind]
	return 0.0


func _roof(g: Node3D, w: float, d: float, h: float, c: String, y: float) -> void:
	var m := MeshInstance3D.new(); var pr := PrismMesh.new(); pr.size = Vector3(w, h, d); m.mesh = pr
	m.material_override = _mat(c); m.position = Vector3(0, y + h / 2, 0); m.rotation.y = PI / 2; g.add_child(m)
	m.rotation.y = 0


func _field(g: Node3D, p: Dictionary) -> void:
	_box(Vector3(p.w, 0.06, p.d), "#8fd0bf", Vector3(0, 0.02, 0), g)
	var rows := int(round(p.d / 6.5)); var step: float = p.d / rows
	for i in rows + 1:
		_box(Vector3(p.w, 0.26, 0.5), "#9b7a4a", Vector3(0, 0.13, -p.d / 2 + i * step), g)
	var blade := _plant_mesh("Grass_Common_Tall") # rice clumps: 326 triangles each (the wispy grass had 622)
	var xf := []; var gap := 1.15 / sqrt(_dense())
	var x: float = -p.w / 2 + 0.6; var i := 0
	var rk: float = 0.8 / maxf(blade[1], 0.01)
	while x < p.w / 2 - 0.4:
		var z: float = -p.d / 2 + 0.5
		while z < p.d / 2:
			xf.append(Transform3D(Basis(Vector3.UP, i * 2.39).scaled(Vector3.ONE * rk * (0.85 + (i % 5) * 0.06)), Vector3(x, 0.03, z))); z += gap; i += 1
		x += gap
	_scatter(g, blade[0], _sway_mat(blade[2], "#d9c24a" if p.z < 0 else "#7cc04a", blade[1]), xf, 40.0)
	# two bù nhìn (scarecrows): villagers' clothes on a pole, arms out
	for k in 2:
		var sc := Look.person([{"shirt": 0x8a6a3a, "hat": "la"}, {"body": "nu", "shirt": 0x7a5a8a, "hat": "la"}][k]) # without a move playing it stands with its arms out
		sc.position = Vector3(-p.w * 0.2 + k * p.w * 0.4, 0.35, -p.d * 0.25 + k * p.d * 0.5); sc.rotation.y = PI * 0.15 * (1 - 2 * k)
		_cyl(0.05, 0.6, "#8a5a2b", Vector3(sc.position.x, 0.3, sc.position.z), g); g.add_child(sc)
	var canal := _box(Vector3(1.8, 0.05, p.d + 2), "#4fb7e3", Vector3(-p.w / 2 - 1.8, 0.04, 0), g); _water(canal, Vector2(0, 0.25))


# --- nature: palms, bushes, rocks, and the bamboo groves as one MultiMesh ------------------------
func _nature() -> void:
	var bamboo: Array = []
	for n in data.NATURE:
		if n.kind == "bamboo":
			bamboo.append(n); continue
		var path: String = {"palm": "res://assets/models/pw/palm.glb", "bush": "res://assets/models/nature/Bush_Common.glb", "rock": "res://assets/models/nature/Rock_Medium_1.glb"}[n.kind]
		var o := _model(path, 6.5 * n.scale) if n.kind == "palm" else _model(path, 0, 2.0 * n.scale)
		o.position = Vector3(n.x, 0, n.z); o.rotation.y = n.rot; add_child(o)
		veil.see_through(o, _tree_no(n.kind, n))
	# lũy tre: Kenney's bamboo (CC0), 6 stems a clump, every stem one instance of one MultiMesh, as in the web build
	var src: Node = load("res://assets/models/kenney/crops_bambooStageB.glb").instantiate()
	var parts := src.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty():
		return
	var mesh: Mesh = (parts[0] as MeshInstance3D).mesh
	var box := mesh.get_aabb(); var k0: float = 1.0 / max(box.size.y, 0.001)
	var xf := []; var no := []; var mat: Material = veil.leaf(_mat("#8cc63f"), "INSTANCE_CUSTOM.x") # the kit's own colour reads blue under this sky
	for n in bamboo:
		var tree := _tree_no("bamboo", n)
		for k in 6:
			var a: float = k * 1.05 + n.rot; var r := 0.3 + (k % 3) * 0.35; var h: float = (5.5 + (k * 3 % 5) * 0.7) * n.scale
			var b := Basis().rotated(Vector3.UP, a * 2.3).rotated(Vector3(0, 0, 1), sin(a) * 0.1) * Basis.from_scale(Vector3(0.4, 1, 0.4) * h * k0) # slim stems, as on the web
			xf.append(Transform3D(b, Vector3(n.x + cos(a) * r, -box.position.y * h * k0, n.z + sin(a) * r))); no.append(tree)
			veil.part(tree, mesh, [mat], xf[-1])
	_scatter(self, mesh, mat, xf, 70.0, no) # squares culled like the grass
	src.free()


# --- living ground: grass tufts, wild flowers and ferns, swaying, one draw call per kind ------------
func _plant_mesh(name: String) -> Array: # [mesh, height, texture] from a Quaternius plant model
	var n: Node = load("res://assets/models/nature/%s.glb" % name).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var mat = mi.get_active_material(0); var tex: Texture2D = mat.albedo_texture if mat is StandardMaterial3D else null
	var out := [mi.mesh, mi.mesh.get_aabb().size.y, tex]; n.free()
	return out


## Many copies of one small plant, split into 16 m squares that are culled outside the view and
## past `far` metres. One big MultiMesh of 9,000 tufts made every frame draw ~3 million triangles,
## which froze laptops with built-in graphics.
## Squares of 32 m: a few hundred MultiMeshes in all. (16 m squares made 700, and past about 1,500 things to draw
## the web build's culling lost track and drew an empty village on an Intel UHD.)
const CELL := 32.0
func _scatter(parent: Node3D, mesh: Mesh, mat: Material, xf: Array, far := 30.0, no := []) -> void: # no: which clump each copy belongs to
	var cells := {}
	for i in xf.size():
		var t: Transform3D = xf[i]; var key := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
		if not cells.has(key): cells[key] = []
		cells[key].append(i)
	for key in cells:
		var list: Array = cells[key]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = not no.is_empty(); mm.mesh = mesh; mm.instance_count = list.size()
		var mid := Vector3.ZERO if _t("nomid") else Vector3((key.x + 0.5) * CELL, 0, (key.y + 0.5) * CELL) # the range is measured from the node, so each square sits at its own middle
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(xf[list[i]].basis, xf[list[i]].origin - mid))
			if mm.use_custom_data: mm.set_instance_custom_data(i, Color(no[list[i]], 0, 0))
		var mi := MultiMeshInstance3D.new(); mi.position = mid; mi.multimesh = mm; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not _t("novr"): mi.visibility_range_end = far; mi.visibility_range_end_margin = 4.0; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mi)


## ?off=plants,smoke,shadow,fog in the page address turns parts off, to find what slows a machine down.
var _offs := ""
func _off(part: String) -> bool:
	if _offs == "" and OS.has_feature("web"): _offs = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('off') || '-'"))
	if _offs == "": _offs = ",".join(OS.get_cmdline_user_args()).replace("--off=", "") + ",-"
	return part in _offs.split(",")


var _tflags := "-"
func _t(flag: String) -> bool: # ?t=novr,nomid: switch single changes off, to find what breaks a graphics chip
	if _tflags == "-": _tflags = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('t') || ''")) if OS.has_feature("web") else ""
	return flag in _tflags.split(",")


func _dense() -> float: # plant density: less on the low graphics setting
	return 0.45 if prefs and prefs.data.get("quality") == "thap" else 1.0


func _sway_mat(tex: Texture2D, tint: String, h: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://scripts/village/sway.gdshader")
	m.set_shader_parameter("tex", tex); m.set_shader_parameter("tint", Color(tint)); m.set_shader_parameter("height", h)
	return m


func _free_spot(x: float, z: float) -> bool:
	if ground_y(x, z) > 0.0 or _in_water(x, z): return false # no grass on floors and plinths, none in the pond
	var R: float = data.RADIUS
	if Vector2(x, z).length() > R - 2.5: return false
	var rv: Dictionary = data.RIVER
	if x > rv.x0 - 1 and x < rv.x1 + 1: return false
	if x > -61 and x < -32 and z > -34 and z < 22: return false # the rice field and its canal
	for r in data.ROADS:
		var a := Vector2(r[0], r[1]); var b := Vector2(r[2], r[3]); var p := Vector2(x, z)
		var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.001), 0, 1)
		if p.distance_to(a.lerp(b, t)) < r[4] / 2.0 + 0.3: return false
	for c in colliders:
		if Vector2(x - c.x, z - c.z).length() < c.r + 0.4: return false
	return true


func _ground_plants() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 2175
	var R: float = data.RADIUS
	for kind in [["Grass_Common_Short", 900, "#8fcf55", 0.5], ["Grass_Common_Tall", 160, "#79bd48", 0.9],
			["Flower_3_Group", 320, "#ffffff", 0.5], ["Flower_4_Group", 140, "#ffffff", 0.5], ["Fern_1", 90, "#6fae44", 0.9], ["Clover_1", 120, "#8acb52", 0.25]]: # sparse and clean: a few tufts and lots of flowers, not a noisy carpet
		var pm := _plant_mesh(kind[0]); var spots: Array = []
		var tries := 0; var want := int(kind[1] * _dense())
		while spots.size() < want and tries < want * 4:
			tries += 1
			var a := rng.randf() * TAU; var d := sqrt(rng.randf()) * (R - 2.5); var x := cos(a) * d; var z := sin(a) * d
			if _free_spot(x, z): spots.append(Vector3(x, 0, z))
		var k: float = kind[3] / maxf(pm[1], 0.01); var xf := []
		for sp in spots: xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k * rng.randf_range(0.7, 1.3)), sp))
		_scatter(self, pm[0], _sway_mat(pm[2], kind[2], pm[1]), xf, 32.0 if kind[3] > 0.3 else 22.0)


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
		p.position = Vector3(h.x + 1.8, 5.6, h.z - 1.0); add_child(p)


# --- places to do things: garden plots, fishing spots, pebble piles, big stones -------------------
func _spots() -> void:
	var named := [] # one name for places of a kind that lie together (four garden plots)
	for sp in data.get("SPOTS", []):
		var g := Node3D.new(); g.position = Vector3(sp.x, 0, sp.z); add_child(g)
		match sp.kind:
			"plot":
				_box(Vector3(2.2, 0.16, 2.2), "#8a5a33", Vector3(0, 0.08, 0), g)
				var plant := Node3D.new(); plant.position.y = 0.16; g.add_child(plant); plot_nodes[sp.id] = plant
			"pile", "big":
				var heap := Node3D.new(); g.add_child(heap); pile_nodes[sp.id] = heap
				if sp.kind == "pile":
					for i in 4:
						var o := _model("res://assets/models/nature/Pebble_Round_%d.glb" % (i + 1), 0, 0.5)
						o.position = Vector3(cos(i * 1.7) * 0.35, 0, sin(i * 1.7) * 0.35); heap.add_child(o)
				else:
					heap.add_child(_model("res://assets/models/nature/Rock_Medium_1.glb", 0, 0.9))
				var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.75; tm.outer_radius = 0.85; ring.mesh = tm
				ring.material_override = _mat("#ffd54a"); ring.position.y = 0.03; ring.scale.y = 0.2; g.add_child(ring)
			"fish":
				_box(Vector3(1.4, 0.15, 2.2), "#b7793f", Vector3(0, 0.25, 0), g)
		if named.any(func(q): return q.kind == sp.kind and Vector2(q.x - sp.x, q.z - sp.z).length() < 6.0): continue
		named.append(sp)
		var group: Array = data.SPOTS.filter(func(q): return q.kind == sp.kind and Vector2(q.x - sp.x, q.z - sp.z).length() < 6.0); var mid := Vector3.ZERO
		for q in group: mid += Vector3(q.x - sp.x, 0, q.z - sp.z) / group.size()
		var sign := _label(g, 2.2, 64); sign.position += mid; sign.text = str(data.SPOT_NAME.get(sp.kind, sp.kind))
		sign.no_depth_test = false; sign.visibility_range_end = 22.0 # near enough to read; houses and trees hide it


## Ride the buffalo: you sit on its back and go a bit faster.
func set_riding(on: bool) -> void:
	riding = on
	if on and _buffalo == null:
		_buffalo = _buffalo_model(); player.add_child(_buffalo)
		player.get_child(0).position.y = 1.1
	elif not on and _buffalo:
		_buffalo.queue_free(); _buffalo = null; player.get_child(0).position.y = 0.0


## A water buffalo drawn from simple shapes in the village's cartoon style: grey hide, curved horns.
func _buffalo_model() -> Node3D:
	var g := Node3D.new(); var hide := "#6a6d7a"
	_box(Vector3(1.0, 0.9, 2.2), hide, Vector3(0, 0.95, 0), g)
	_box(Vector3(0.7, 0.6, 0.7), hide, Vector3(0, 1.15, 1.35), g)
	_box(Vector3(0.5, 0.3, 0.2), "#6b6d78", Vector3(0, 1.0, 1.72), g)
	for x in [-0.38, 0.38]:
		for z in [-0.8, 0.8]:
			_box(Vector3(0.25, 0.6, 0.25), hide, Vector3(x, 0.3, z), g)
		var horn := _cyl(0.07, 0.75, "#e8e0c8", Vector3(x * 1.5, 1.5, 1.35), g, 0.02)
		horn.rotation = Vector3(-0.5, 0, -1.2 * signf(x))
	_box(Vector3(0.08, 0.6, 0.08), hide, Vector3(0, 0.95, -1.15), g).rotation.x = 0.3
	return g


## Signs over the houses still waiting for a newspaper.
func mark_houses(ids: Array) -> void:
	for k in _marks: _marks[k].queue_free()
	_marks.clear()
	for h in data.HOUSES:
		if h.id in ids:
			var n := Node3D.new(); n.position = Vector3(h.x, 0, h.z); add_child(n)
			var l := _label(n, 6.5, 80); l.text = "Giao báo ở đây"; _marks[h.id] = n


## Draw what grows on a plot: k from 0 (just planted) to 1 (ripe).
func show_plot(id: String, seed: String, k: float) -> void:
	var p: Node3D = plot_nodes.get(id)
	if p == null:
		return
	var key := "%s:%d" % [seed, int(k * 5)] # five growth steps: rebuild only when the step changes
	if p.get_meta("shown", "") == key:
		return
	p.set_meta("shown", key)
	for c in p.get_children(): c.queue_free()
	if seed == "":
		return
	var ripe := k >= 1.0; var green := "#5fbf3a" if seed == "hat-rau" else "#4a9a2a"
	for i in 4:
		var at := Vector3(-0.5 + (i % 2) * 1.0, 0, -0.5 + (i / 2) * 1.0)
		if ripe and seed == "hat-bi":
			_ball(0.32, "#e8862a", at + Vector3(0, 0.25, 0), p)
		else:
			var h := 0.15 + 0.55 * clampf(k, 0, 1)
			_cyl(0.05, h, green, at + Vector3(0, h / 2, 0), p, 0.12 if ripe else 0.03)


# --- people ------------------------------------------------------------------------------------
const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")


## A soft round shade under each villager, seen only while real shadows are off, so nobody seems to float.
var _blob_mat := StandardMaterial3D.new()
func _blob(body: Node3D) -> void:
	if _blob_mat.albedo_texture == null:
		var g := GradientTexture2D.new(); g.width = 64; g.height = 64; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new(); g.gradient.offsets = [0.0, 0.45, 1.0]; g.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
		_blob_mat.albedo_texture = g; _blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.albedo_color = Color(0.13, 0.16, 0.05, _blob_mat.albedo_color.a if _blob_mat.albedo_color.a < 1.0 else 0.0)
	var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1.25, 1.25); m.mesh = q; m.material_override = _blob_mat
	m.position.y = 0.07; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.add_child(m)


func _people_player_only() -> void:
	player = Look.person(Avatar.load_saved()); add_child(player); _blob(player); anim = Look.player_of(player)


func _people() -> void:
	_people_player_only() # the look made in the creator (Nhân vật)
	for i in data.NPCS.size():
		var n: Dictionary = data.NPCS[i]
		var body := Look.person(n.look, 3.0 * n.look.get("scale", 1.0))
		add_child(body); _blob(body)
		var e := {"n": n, "body": body, "ap": Look.player_of(body), "last": Vector3.ZERO}
		if e.ap:
			e.ap.play("idle" if n.move.type == "still" else "walk"); e.ap.seek(randf() * 1.0, true)
		if n.get("dogChase", false): # Tũn's dog: Quaternius Shiba Inu (CC0) with real walk, gallop and idle cycles
			var d: Node3D = load("res://assets/models/animals/cho.glb").instantiate()
			d.scale = Vector3.ONE * 0.25; add_child(d) # the model is about 4 m nose to tail
			e.dog = d; e.dog_ap = d.find_children("*", "AnimationPlayer", true, false)[0]
			for a in ["Gallop", "Idle", "Walk"]: e.dog_ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			_flatten(d)
		npcs.append(e)


## Busy villagers finish their work first (the web build's activity()): busy for a while, then free.
func activity(n: Dictionary) -> Dictionary:
	var a = n.get("activity")
	if not a is Dictionary:
		return {"busy": false, "left": 0.0}
	var c := fmod(t + float(a.get("offset", 0)), float(a.busy + a.free))
	return {"busy": true, "left": a.busy - c} if c < a.busy else {"busy": false, "left": 0.0}


## Moving villagers only move while busy; on their break they stop where they are (as on the web).
func _work_time(n: Dictionary) -> float:
	var a = n.get("activity")
	if not a is Dictionary:
		return t
	var cyc: float = a.busy + a.free; var k := t + float(a.get("offset", 0)); var c := floorf(k / cyc)
	return c * a.busy + minf(k - c * cyc, a.busy)


func _npc_at(n: Dictionary) -> Vector3:
	var m: Dictionary = n.move; var w := _work_time(n)
	match m.type:
		"line":
			var len := Vector2(m.bx - m.ax, m.bz - m.az).length()
			var k := fmod(w * m.speed, len * 2.0); var u := k / len if k < len else 2.0 - k / len
			return Vector3(lerp(float(m.ax), float(m.bx), u), 0, lerp(float(m.az), float(m.bz), u))
		"loop":
			var a: float = w * m.speed / m.r
			return Vector3(m.cx + cos(a) * m.r, 0, m.cz + sin(a) * m.r)
	return Vector3(m.x, 0, m.z)


# --- talking: speech bubbles and "busy" tags as text in the 3D world ----------------------------
func _label(parent: Node3D, y: float, size := 46) -> Label3D:
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.font = preload("res://scripts/ui/style.gd").font(800); l.font_size = size; l.outline_size = 14; l.modulate = Color("#3b2412"); l.outline_modulate = Color("#fff8e1")
	l.width = 520; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.position.y = y; l.pixel_size = 0.0055
	parent.add_child(l)
	return l


## Show a line over a villager (by id) or over the player ("me") for some seconds.
func say(id: String, text: String, secs := 4.0) -> void:
	var who: Node3D = player if id == "me" else null
	for e in npcs:
		if e.n.id == id: who = e.body
	if who == null:
		return
	if not who.has_meta("bubble"):
		who.set_meta("bubble", _label(who, 2.75))
	var b: Label3D = who.get_meta("bubble"); b.text = text; b.visible = true
	b.set_meta("until", t + secs)


## The nearest villager or spot within reach of the player, or {}.
func near() -> Dictionary:
	var best := {}; var bd := 2.6
	for e in npcs:
		var d: float = Vector2(e.body.position.x - pos.x, e.body.position.z - pos.z).length()
		if d < bd:
			bd = d; best = {"npc": e}
	var sr: float = data.get("SPOT_RANGE", 1.8) + 0.6
	for sp in data.get("SPOTS", []):
		var d := Vector2(sp.x - pos.x, sp.z - pos.z).length()
		if d < minf(bd, sr):
			bd = d; best = {"spot": sp}
	return best


# --- walking -----------------------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		yaw -= e.relative.x * 0.006
		if first: pitch = clampf(pitch - e.relative.y * 0.005, -0.9, 0.9)
	elif e is InputEventScreenDrag and e.position.x > get_viewport().get_visible_rect().size.x * 0.4:
		yaw -= e.relative.x * 0.006
		if first: pitch = clampf(pitch - e.relative.y * 0.005, -0.9, 0.9)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V:
		toggle_view()


func toggle_view() -> void:
	first = not first; pitch = 0.0
	player.visible = not first
	if first: cam.position = pos + Vector3(0, EYE, 0)


var frame: SubViewportContainer # set by main: the village's picture; shrink 2 draws it at half size
var _fps_t := 0.0
var _reveal: Array = []
var _reveal_step := 4
## Time from frame to frame as the screen shows it. The clock is read a little early or late each frame, and walking by
## those raw numbers makes the whole view shiver at a perfect frame rate; this evens them out and never loses time.
var _even := 1.0 / 60.0; var _owed := 0.0
func _steady(dt: float) -> float:
	if dt > 0.05 or absf(dt - _even) > _even * 0.6: _even = clampf(dt, 0.004, 0.05); _owed = 0.0; return minf(dt, 0.1) # a real change of pace
	_even = lerpf(_even, dt, 0.08); var out := _even + _owed * 0.1; _owed += dt - out
	return out


func _process(raw_dt: float) -> void:
	var dt := _steady(raw_dt)
	t += dt
	for i in mini(_reveal_step, _reveal.size()): # the build-in: nearest pieces first
		var n = _reveal.pop_back(); if is_instance_valid(n): n.visible = true
	if _reveal.is_empty() and _warm_up and not _warm_up.step():
		_warm_up.queue_free(); _warm_up = null
		if OS.has_feature("web"): JavaScriptBridge.eval("window.langtaOpen = true") # all in and warm: tests measure play from here
	_fps_t += dt
	if _fps_t > 1.0 and OS.has_feature("web"):
		_fps_t = 0.0
		var P := Performance
		JavaScriptBridge.eval("window.langtaFps = %d; window.langtaPerf = %s" % [Engine.get_frames_per_second(), JSON.stringify({"process_ms": P.get_monitor(P.TIME_PROCESS) * 1000.0, "physics_ms": P.get_monitor(P.TIME_PHYSICS_PROCESS) * 1000.0,
			"draws": P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "prims": P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "objects": P.get_monitor(P.RENDER_TOTAL_OBJECTS_IN_FRAME), "nodes": P.get_monitor(P.OBJECT_NODE_COUNT),
			"pos": str(pos.snapped(Vector3.ONE * 0.1)), "cam": str(cam.global_position.snapped(Vector3.ONE * 0.1)), "props": walled.size(), "first": first})])
	var input: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
		if Input.is_physical_key_pressed(k[0]):
			input += k[1]
	if stick and stick.value.length() > 0.1:
		input = stick.value
	input = input.limit_length(1.0)
	# move relative to the camera
	var fwd := Vector3(sin(yaw), 0, cos(yaw)); var right := Vector3(-cos(yaw), 0, sin(yaw))
	var top := (SPRINT if Input.is_physical_key_pressed(KEY_SHIFT) else SPEED) * (0.55 if wading else 1.0) * (1.5 if riding else 1.0)
	var want_vel := (fwd * -input.y + right * input.x) * top
	if seated != "": want_vel = Vector3.ZERO; vel = Vector3.ZERO # sitting on a bed or a swing: E gets up
	vel = vel.lerp(want_vel, 1.0 - exp(-dt * (14.0 if want_vel.length() > 0.1 else 18.0))) # quick to start, quicker to stop, never a jolt
	if vel.length() < 0.05 and want_vel == Vector3.ZERO: vel = Vector3.ZERO
	var move := vel * dt
	var moving := vel.length() > 0.3
	if first:
		face = yaw
	elif want_vel.length() > 0.1:
		face = atan2(want_vel.x, want_vel.z)
	pos += move
	if moving and prefs:
		_step -= dt
		if _step <= 0.0:
			prefs.sfx("step", 0.25); _step = 0.36
	for c in near_colliders(pos.x, pos.z): # same push-out as the web build: wall posts only push the body, so doors stay open
		var d := Vector2(pos.x - c.x, pos.z - c.z); var min_d: float = c.r + (data.WALL_GAP if c.get("thin") else HAT)
		if d.length() < min_d:
			d = d.normalized() * min_d if d.length() > 0.001 else Vector2(min_d, 0)
			pos.x = c.x + d.x; pos.z = c.z + d.y
	var R: float = data.RADIUS
	if Vector2(pos.x, pos.z).length() > R:
		var v := Vector2(pos.x, pos.z).normalized() * R; pos.x = v.x; pos.z = v.y
	wading = _in_water(pos.x, pos.z)
	if wading and moving and prefs:
		_splash -= dt
		if _splash <= 0.0: prefs.sfx("splash", 0.35); _splash = 0.5
	var floor_y := ground_y(pos.x, pos.z) - (0.45 if wading else 0.0)
	pos.y = move_toward(pos.y, floor_y, dt * 3.0) if absf(pos.y - floor_y) < 0.6 else floor_y # a step up, not a jump
	player.position = pos + Vector3(0, seat_y, 0)
	player.rotation.y = lerp_angle(player.rotation.y, face, min(1.0, dt * 12))
	_use_things(dt)
	_tick_sky_life(dt)
	if anim:
		var want := "sit" if riding else (action_anim if action_anim != "" else ("run" if moving else "idle"))
		if anim.current_animation != want and anim.has_animation(want):
			anim.play(want, 0.15)
		anim.speed_scale = clampf(vel.length() / RUN_CLIP_SPEED, 0.8, 3.0) if want == "run" else 1.0 # legs keep pace with the ground
	for e in npcs:
		var q := _npc_at(e.n)
		var dq: Vector3 = q - e.body.position
		var walking := dq.length() > 0.001
		if walking:
			e.body.rotation.y = atan2(dq.x, dq.z)
		elif e.n.move.type == "still" and e.n.move.has("face"):
			e.body.rotation.y = e.n.move.face
		e.body.position = Vector3(q.x, ground_y(q.x, q.z), q.z)
		var act := activity(e.n)
		if e.has("dog"): # runs a step behind and to the side of Tũn, galloping while he runs
			var dp: Vector3 = e.body.position + e.body.basis * Vector3(-1.2, 0, -1.2)
			var dd: Vector3 = dp - e.dog.position
			if dd.length() > 0.01: e.dog.rotation.y = lerp_angle(e.dog.rotation.y, atan2(dd.x, dd.z), minf(1.0, dt * 8))
			e.dog.position = Vector3(dp.x, ground_y(dp.x, dp.z), dp.z)
			var dw := "Gallop" if walking else "Idle"
			if e.dog_ap.current_animation != dw: e.dog_ap.play(dw, 0.25)
		if e.ap:
			e.ap.active = Vector2(q.x - pos.x, q.z - pos.z).length() < 38.0 # far villagers hold their pose: the skeletons cost the most per frame
			var want := _npc_move(e.n, walking, act.busy)
			if e.ap.current_animation != want and e.ap.has_animation(want): e.ap.play(want, 0.25)
			var sp := float(e.n.move.get("speed", 1.0))
			e.ap.speed_scale = clampf(sp / {"run": RUN_CLIP_SPEED, "walk": 0.5, "carry": 0.56}[want], 0.7, 3.0) if walking and want in ["run", "walk", "carry"] else 1.0
		if e.n.get("activity") is Dictionary: # a small tag: busy for how long, or free to talk
			if not e.has("tag"): e.tag = _label(e.body, 2.35, 44)
			var far: bool = Vector2(q.x - pos.x, q.z - pos.z).length() > 16
			var bub = e.body.get_meta("bubble") if e.body.has_meta("bubble") else null
			e.tag.visible = not far and not (bub and bub.visible)
			var tag_text: String = ("Đang %s · %ds" % [e.n.activity.name, ceili(act.left)]) if act.busy else "%s rảnh, lại nói chuyện" % e.n.name
			if e.tag.visible and e.tag.text != tag_text: e.tag.text = tag_text # a new text rebuilds the label: only when it changes
	for who in [player] + npcs.map(func(x): return x.body):
		if who.has_meta("bubble"):
			var b: Label3D = who.get_meta("bubble")
			if b.visible and t > float(b.get_meta("until", 0.0)): b.visible = false
	if first: # eyes at head height, looking where you face; roofs stay on (you may be indoors)
		veil.show_veils({}); veil.show_trees({}, Vector3.ZERO)
		cam.position = pos + Vector3(0, EYE + (0.6 if riding else 0.0), 0) # fixed to the eyes: easing here makes the view swim
		cam.look_at(cam.position + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)), Vector3.UP)
		return
	var w := inside_of(pos.x, pos.z)
	if w.get("id", -1) != inside.get("id", -1):
		inside = w
		if prefs: prefs.sfx("door", 0.25)
	if _front: # the test view
		cam.position = pos - fwd * 4.0 + Vector3(0, 1.4, 0); cam.look_at(pos + Vector3(0, 1.6, 0), Vector3.UP)
		return
	follow.follow(Vector3(pos.x, maxf(0.0, pos.y), pos.z), yaw, dt, inside.get("id", -1))
	cam.position = follow.spot; cam.look_at(follow.look, Vector3.UP)
	veil.show_veils(follow.veils)
	veil.show_trees(follow.thin, follow.spot)


## What each villager's body does (same as the web build's npcMove): walk, carry a pole, fish, kneel at the wheel, chat…
func _npc_move(n: Dictionary, walking: bool, busy: bool) -> String:
	if n.get("bicycle"): return "sit"
	if walking: return "carry" if n.get("carryPole") else ("push" if n.get("buffalo") else ("run" if float(n.move.get("speed", 1.0)) > 2.0 else "walk"))
	if n.get("paper"): return "sit"
	if n.get("fishing") or n.get("kite"): return "fish"
	if n.get("craft"): return ("kneel-work" if n.craft == "pottery" else "interact-right") if busy else "idle"
	if n.get("cooking"): return "interact-right" if busy else "idle"
	if n.get("singing") or n.get("shop"): return "talk"
	return "fold-arms" if n.get("look", {}).get("old") else "idle"


# --- things to use: beds, the swing, the bell, the garden gate, the pond -------------------------------------
func _in_water(x: float, z: float) -> bool:
	for p in data.PROPS:
		if p.has("water") and Vector2(x - p.x, z - p.z).length() < p.water - 0.6: return true
	return false


## Sit down on a bamboo bed or the swing (the village UI calls this on E), or get up again.
func sit(kind: String, at: Dictionary) -> void:
	if kind == "":
		if seated == "swing": _seat.seat.rotation.x = 0.0
		seated = ""; seat_y = 0.0; action_anim = ""; _seat = {}
		return
	seated = kind; action_anim = "sit"
	var r: float = at.p.get("rot", 0.0)
	if kind == "swing":
		_seat = at; at.v = 1.4 # a push to start
		pos = Vector3(at.p.x, 0, at.p.z); face = r + PI
	else:
		pos = Vector3(at.x, 0, at.z) + Vector3(sin(r + PI / 2), 0, cos(r + PI / 2)) * 0.25; face = r + PI; seat_y = 0.08


func ring(b: Dictionary) -> void:
	b.v = 2.2
	if prefs: prefs.sfx("bell", 0.6)


func _use_things(dt: float) -> void:
	dt = minf(dt, 0.05) # the first frame after loading can be seconds long: a pendulum stepped that far blows up to NaN, and one NaN node hides the whole village
	for s in swings: # a pendulum: the seat swings and slowly comes to rest unless you keep pumping
		var on: bool = seated == "swing" and _seat == s
		s.v += -9.8 / 1.95 * sin(s.a) * dt
		if on and absf(s.a) < 0.05 and absf(s.v) < 1.2: s.v += signf(s.v if s.v != 0 else 1.0) * 0.8 * dt * 10 # pump at the bottom
		s.v *= 1.0 - dt * (0.15 if on else 0.6); s.a += s.v * dt
		s.seat.rotation.x = s.a
		if on: # ride the seat
			var r: float = s.p.get("rot", 0.0); var off := Vector3(sin(r), 0, cos(r)) * sin(s.a) * 1.95
			pos = Vector3(s.p.x, 0, s.p.z) + off; seat_y = 0.65 - cos(s.a) * 0.05 + (1.0 - cos(s.a)) * 1.95
	for b in bells:
		b.v += -9.8 * sin(b.a) * dt; b.v *= 1.0 - dt * 0.8; b.a += b.v * dt; b.node.rotation.x = b.a
	for gt in gates: # the garden gate swings open as you come near, and shuts behind you
		var near := Vector2(pos.x - gt.x, pos.z - gt.z).length() < 2.4
		gt.a = move_toward(gt.a, 1.6 if near else 0.0, dt * 3.0); gt.node.rotation.y = gt.a


## Climb a fruit tree: up the trunk with the climbing move, a moment in the branches, then down.
func climb(tree: Dictionary) -> void:
	var d := Vector2(pos.x - tree.x, pos.z - tree.z).normalized()
	pos = Vector3(tree.x + d.x * 0.55, 0, tree.z + d.y * 0.55); face = atan2(-d.x, -d.y)
	seated = "tree"; action_anim = "climb"
	var tw := create_tween(); tw.tween_property(self, "seat_y", 2.2, 1.2); tw.tween_interval(0.8)
	tw.tween_property(self, "seat_y", 0.0, 0.7); tw.tween_callback(func(): seated = ""; action_anim = "")


## Names of nodes whose place is not a finite number (any one of them can hide the rest from the culler).
func _bad_nodes() -> Array:
	var out: Array = []
	for n in find_children("*", "Node3D", true, false):
		var o: Vector3 = (n as Node3D).global_transform.origin; var b: Basis = (n as Node3D).global_transform.basis
		if not (o.is_finite() and b.x.is_finite() and b.y.is_finite() and b.z.is_finite()): out.append(str(n.get_path()).right(60))
		if out.size() >= 5: break
	return out
