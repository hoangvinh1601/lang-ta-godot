extends Node3D
## Dạo làng: the same village as the web build. Where things are, who lives here and what they do comes from
## assets/data/village.json, what stands still from world.bin (world.gd); here are the player, the villagers, the light
## and what can be used. Walk with WASD / arrows or the on-screen stick; drag to turn the camera.

const DATA := "res://assets/data/village.json"
const HAT := 1.0      # nón lá brim: keep it clear of trunks and walls (same as the web build)
const SPEED := 4.2 # a chibi's jog: the run clip at 2.1x keeps the feet planted (tests/_stride.gd)
const SPRINT := 5.8 # Shift
const RUN_CLIP_SPEED := 2.0 # metres a second the run clip covers at 1x
var vel := Vector3.ZERO

var data := {}
var colliders: Array = []
const Follow := preload("res://scripts/village/follow_cam.gd")
const World := preload("res://scripts/village/world.gd")
const Door := preload("res://scripts/village/door.gd")
const Shade := preload("res://scripts/village/shade.gd")
const Extras := preload("res://scripts/village/extras.gd")
var follow: Follow   # where the camera stands
var world: World     # ground, houses, plants
var shade: Shade     # their shadows, in the browser build
var door: Door       # which room you are in, if any
var open := false    # everything stands and is ready to play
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
const EYE := 1.6
var first := false # first-person: eyes at head height, own body hidden; V key or the Góc nhìn button
var pitch := 0.0
var _front := false # test view: ?front in the page address puts the camera low, in front of the player
var npcs: Array = []
var t := 0.0
var _drag := false
var _held := 9.0     # seconds since you last turned the view by hand
var _going := false
var _keep := NAN     # through a door the picture turns, your steps do not: the old direction, until you press another way
var _pressed := Vector2.ZERO
var swimming := false
var _sun: DirectionalLight3D


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	colliders = data.COLLIDERS.duplicate() # the web build's list: props, wall posts, gate posts, trees and rocks
	for c in colliders: # in 12 m squares, so a step tests a few dozen, not all of them
		var k := Vector2i(floori(c.x / 12.0), floori(c.z / 12.0))
		if not _grid.has(k): _grid[k] = []
		_grid[k].append(c)
	follow = Follow.new(data); door = Door.new(data)
	_light()
	world = World.new(_full); add_child(world)
	_paint = world.clay.duplicate(); _paint.set_shader_parameter("alive", true)
	if not _full: shade = Shade.new(world); add_child(shade); world.others.append(_paint); _paint.set_shader_parameter("shade", shade.get_texture())
	_waters(); _things(); _spots()
	if not _off("life"): _sky_life()
	if not _off("smoke"): _smoke()
	if not _off("npcs"): _people()
	else: _people_player_only()
	if OS.has_feature("web"):
		var sc := int(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('shrink') || '0'")))
		if sc > 0 and frame: frame.stretch_shrink = sc
		_front = "front" in str(JavaScriptBridge.eval("location.search"))
		if _front: yaw = 0.0
	pos = Vector3(data.SPAWN.x, 0, data.SPAWN.z)
	for n in [world.clay, world.land, _paint]: n.set_shader_parameter("shadows", 0.0) # until the shade picture is there


# --- look ------------------------------------------------------------------------------------
var _paint: ShaderMaterial # clay for people and animals
func _light() -> void:
	# full = the PC build on Forward+ (Vulkan/D3D12): the browser build runs the light OpenGL renderer instead, where the
	# clay shader does its own light and nothing else needs a lamp
	_full = str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus" and RenderingServer.get_rendering_device() != null and not OS.has_feature("web")
	var env := Environment.new(); _env = env; env.background_color = Color("#2b1d13"); var sky := ShaderMaterial.new(); sky.shader = load("res://assets/shaders/sky.gdshader"); sky.set_shader_parameter("full", _full)
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = sky; env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY if _full else Sky.PROCESS_MODE_INCREMENTAL
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.15; cam.far = 260; add_child(cam)
	var over := CanvasLayer.new(); over.layer = -1; _blink = ColorRect.new(); _blink.color = Color("#2b1d13", 0.0); _blink.set_anchors_preset(Control.PRESET_FULL_RECT); _blink.mouse_filter = Control.MOUSE_FILTER_IGNORE; over.add_child(_blink); add_child(over)
	if not _full: return
	# the PC build: real sun shadows, soft contact shadows, bounced light, a little bloom on sunlit walls and water
	env.ambient_light_color = Color("#eef0f4"); env.ambient_light_energy = 0.62
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_light_color = Color("#f1ead0"); env.fog_depth_begin = 60.0; env.fog_depth_end = 190.0; env.fog_sky_affect = 0.0
	env.ssao_enabled = true; env.ssao_radius = 1.2; env.ssao_intensity = 1.6; env.ssao_light_affect = 0.15
	env.ssil_enabled = true; env.ssil_radius = 4.0; env.ssil_intensity = 0.6
	env.glow_enabled = true; env.glow_intensity = 0.3; env.glow_bloom = 0.03; env.glow_hdr_threshold = 1.1; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; get_viewport().use_taa = false
	_sun = DirectionalLight3D.new(); _sun.light_color = Color("#ffe8c4"); _sun.light_energy = 1.15; add_child(_sun); _sun.look_at_from_position(Vector3(18, 30, 12), Vector3.ZERO)
	_sun.shadow_enabled = prefs == null or prefs.shadows(); _sun.directional_shadow_max_distance = 60; _sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; _sun.shadow_blur = 1.4
	if prefs: prefs.level_changed.connect(func(): _sun.shadow_enabled = _sun.shadow_enabled and prefs.shadows())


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


# --- what can be used ----------------------------------------------------------------------------
var swings: Array = []
var bells: Array = []
var gates: Array = []
var _grid := {}


## Solid things within reach of (x, z): the 3 x 3 squares around it (nothing pushes further than 12 m).
func near_colliders(x: float, z: float) -> Array:
	var out: Array = []; var cx := floori(x / 12.0); var cz := floori(z / 12.0)
	for i in range(-1, 2):
		for j in range(-1, 2):
			out.append_array(_grid.get(Vector2i(cx + i, cz + j), []))
	return out


## In the dark blink on a threshold the whole village is put away and the room stands there alone, or the other way round.
var _room: Node3D; var _outside: Array = []; var _blink: ColorRect; var _env: Environment
func _go_through(left: int) -> void:
	if prefs: prefs.sfx("door", 0.25)
	if not first: _keep = yaw; yaw = door.facing(door.room if door.room >= 0 else left)
	if _room:
		remove_child(_room); _room = null; _env.background_mode = Environment.BG_SKY
		for o in _outside: o.visible = true
	if door.room >= 0:
		_room = world.room(data.PROPS[door.room]); add_child(_room); _env.background_mode = Environment.BG_COLOR
		_outside = get_children().filter(func(o): return o is Node3D and o.visible and not o in [player, cam, _room, _sun])
		for o in _outside: o.visible = false
	for m in [world.clay, _paint]: m.set_shader_parameter("shadows", 0.0 if _room else maxf(_shaded, 0.0)) # in a room the roofs outside throw no shade


## Height of the floor under (x, z): house plinths and porches, the đình's terrace, the school's.
func ground_y(x: float, z: float) -> float: return door.ground(x, z)


## The swing, the bell, the garden gate, your building plot, two scarecrows in the rice.
var _home := {}
func _things() -> void:
	var M: Dictionary = world.head.moving
	for w in M.swings: var o := _hung(w); swings.append({"p": data.PROPS[int(w.p)], "seat": o, "a": 0.0, "v": 0.0})
	for w in M.bells: var o := _hung(w); bells.append({"p": data.PROPS[int(w.p)], "node": o, "a": 0.0, "v": 0.0})
	for w in M.gates: var o := world.piece(int(w.m)); var h := Node3D.new(); h.transform = World.place(w.at); h.add_child(o); add_child(h); gates.append({"x": w.x, "z": w.z, "node": h, "a": 0.0})
	for k in M.home: var o := world.piece(int(M.home[k].m), M.home[k].at); o.visible = k == "none"; add_child(o); _home[k] = o
	_home.none.add_child(world.head.board)
	for p in data.PROPS:
		if p.kind != "field": continue
		for k in 2: # bù nhìn: villagers' clothes on a pole, arms out (without a move playing the body stands like that)
			var sc := Look.person([{"shirt": 0x8a6a3a, "hat": "la"}, {"body": "nu", "shirt": 0x7a5a8a, "hat": "la"}][k], 3.0, _paint); add_child(sc)
			sc.position = Vector3(p.x - p.w * 0.2 + k * p.w * 0.4, 0.35, p.z - p.d * 0.25 + k * p.d * 0.5); sc.rotation.y = PI * 0.15 * (1 - 2 * k)
			var pole := CylinderMesh.new(); pole.top_radius = 0.05; pole.bottom_radius = 0.05; pole.height = 0.6; pole.radial_segments = 7; pole.rings = 0
			var o := world.group([[world.shape(pole, "#8a5a2b"), Transform3D(Basis(), Vector3(sc.position.x, 0.3, sc.position.z))]]); add_child(o)


func _hung(w: Dictionary) -> MeshInstance3D:
	var hold := Node3D.new(); hold.transform = World.place(w.at); add_child(hold); var o := world.piece(int(w.m)); hold.add_child(o); return o


## What stands on your building plot: "none" (the board), "building" (scaffolding), "built" (your house).
func set_home(state: String) -> void:
	for k in _home: _home[k].visible = k == state


# --- places to do things: garden plots, fishing spots, pebble piles, jobs -------------------------
const JOBS := ["plough", "transplant", "ride", "paper", "dance", "catch"]
var _marks_over: Array = [] # small yellow diamonds that turn over a job or a pile
func _mark(parent: Node3D, y: float, r: float) -> void:
	var m := SphereMesh.new(); m.radius = r; m.height = r * 2; m.radial_segments = 4; m.rings = 1
	var o := world.group([[world.shape(m, "#ffd54a"), Transform3D.IDENTITY]]); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.position.y = y; parent.add_child(o); _marks_over.append([o, y])


func _spots() -> void:
	var N: Dictionary = world.head.names; var up := func(k: float, at: Vector3, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at)
	var block := func(size: Vector3, c: String) -> int: var b := BoxMesh.new(); b.size = size; return world.shape(b, c)
	var soil: int = block.call(Vector3(2, 0.22, 2), "#8a5f42"); var ridge: int = block.call(Vector3(1.8, 0.1, 0.34), "#9c7152"); var plank: int = block.call(Vector3(1.6, 0.15, 1.2), "#b98352")
	var ball := SphereMesh.new(); ball.radius = 0.2; ball.height = 0.42; ball.radial_segments = 8; ball.rings = 5; var slice := world.shape(ball, "#f28a2e")
	var stalk := CylinderMesh.new(); stalk.top_radius = 0.03; stalk.bottom_radius = 0.045; stalk.height = 0.16; stalk.radial_segments = 5; stalk.rings = 0; var stem := world.shape(stalk, "#5f8a3a")
	for sp in data.get("SPOTS", []):
		var g := Node3D.new(); g.position = Vector3(sp.x, 0, sp.z); add_child(g)
		if sp.kind in JOBS:
			_mark(g, 2.2, 0.2)
			if sp.kind == "ride": _tied = Extras.make_buffalo(_paint); _tied.position.x = -1.6; g.add_child(_tied)
		elif sp.kind in ["pile", "big"]:
			var heap := Node3D.new(); g.add_child(heap); pile_nodes[sp.id] = heap; var list := []
			if sp.kind == "big": list.append([int(N["da-2"]), up.call(0.85, Vector3.ZERO)])
			else:
				for k in 11: var top := k >= 7; var r := 0.12 if top else 0.18 + k * 0.05; list.append([int(N["da-%d" % (1 + k % 3)]), up.call(0.17, Vector3(cos(k * 2.4) * r, 0.12 if top else 0.0, sin(k * 2.4) * r), k)])
			heap.add_child(world.group(list)); _mark(heap, 1.4, 0.18)
		elif sp.kind == "fish": g.add_child(world.group([[plank, Transform3D(Basis(), Vector3(0.6, 0.1, 0))]]))
		elif sp.kind == "plot":
			g.add_child(world.group([[soil, Transform3D(Basis(), Vector3(0, 0.1, 0))]] + [-1, 0, 1].map(func(k): return [ridge, Transform3D(Basis(), Vector3(0, 0.24, k * 0.6))])))
			var rows := func(n: String, k: float, xs: Array) -> Array:
				var out := []
				for r in [-1, 0, 1]: for x in xs: out.append([int(N[n]), up.call(k, Vector3(x, 0.27, r * 0.6))])
				return out
			var gourds := []
			for at in [Vector2(-0.45, -0.4), Vector2(0.45, 0.35)]:
				for k in 6: gourds.append([slice, Transform3D(Basis(), Vector3(at.x + cos(k * 1.047) * 0.14, 0.45, at.y + sin(k * 1.047) * 0.14))])
				gourds.append([stem, Transform3D(Basis(), Vector3(at.x, 0.72, at.y))])
			var grown := {"sprout": world.group(rows.call("co-2", 1.0, [-0.6, -0.2, 0.2, 0.6])), "hat-rau": world.group(rows.call("rau-1", 1.15, [-0.6, 0.0, 0.6])), "hat-bi": world.group(gourds + rows.call("co-1", 0.8, [-0.7, 0.05, 0.75]))}
			for k in grown: grown[k].visible = false; g.add_child(grown[k])
			plot_nodes[sp.id] = grown


## Ride the buffalo: you sit on its back and go a bit faster; the one by the signpost is yours for the while.
var _tied: Node3D
func set_riding(on: bool) -> void:
	riding = on
	if _tied: _tied.visible = not on
	if on and _buffalo == null: _buffalo = Extras.make_buffalo(_paint); player.add_child(_buffalo); player.get_child(0).position.y = 0.95
	elif not on and _buffalo: _buffalo.queue_free(); _buffalo = null; player.get_child(0).position.y = 0.0


## Yellow marks over the houses still waiting for a newspaper.
func mark_houses(ids: Array) -> void:
	for k in _marks: _marks_over = _marks_over.filter(func(e): return e[0] != _marks[k].get_child(0)); _marks[k].queue_free()
	_marks.clear()
	for h in data.HOUSES:
		if h.id in ids: var n := Node3D.new(); n.position = Vector3(h.x, 0, h.z); add_child(n); _mark(n, 7.0, 0.6); _marks[h.id] = n


## Draw what grows on a plot: k from 0 (just planted) to 1 (ripe).
func show_plot(id: String, seed: String, k: float) -> void:
	var p: Dictionary = plot_nodes.get(id, {})
	for w in p: p[w].visible = seed != "" and (w == seed if k >= 1.0 else w == "sprout")
	if p: p.sprout.scale = Vector3.ONE * (0.4 + 0.6 * clampf(k, 0.0, 1.0))


## ?off=plants,smoke,shadow,fog in the page address turns parts off, to find what slows a machine down.
var _offs := ""
func _off(part: String) -> bool:
	if _offs == "" and OS.has_feature("web"): _offs = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('off') || '-'"))
	if _offs == "": _offs = ",".join(OS.get_cmdline_user_args()).replace("--off=", "") + ",-"
	return part in _offs.split(",")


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


# --- people ------------------------------------------------------------------------------------
const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")


## A soft round shade under everybody, so nobody seems to float (the PC build's sun does it there).
var _blob_mat := StandardMaterial3D.new()
func _blob(body: Node3D) -> void:
	if _full: return
	if _blob_mat.albedo_texture == null:
		var g := GradientTexture2D.new(); g.width = 64; g.height = 64; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new(); g.gradient.offsets = [0.0, 0.45, 1.0]; g.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
		_blob_mat.albedo_texture = g; _blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.albedo_color = Color(0.13, 0.16, 0.05, 0.42)
	var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1.25, 1.25); m.mesh = q; m.material_override = _blob_mat
	m.position.y = 0.07; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.add_child(m)


func _people_player_only() -> void:
	player = Look.person(Avatar.load_saved(), 3.0, _paint); add_child(player); _blob(player); anim = Look.player_of(player)
	var ring := TorusMesh.new(); ring.inner_radius = 0.66; ring.outer_radius = 0.74; ring.rings = 32; ring.ring_segments = 6 # which one is you
	var o := world.group([[world.shape(ring, "#ffd54a"), Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), Vector3(0, 0.05, 0))]]); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.name = "ring"; player.add_child(o)


func _people() -> void:
	_people_player_only() # the look made in the creator (Nhân vật)
	for i in data.NPCS.size():
		var n: Dictionary = data.NPCS[i]
		var body := Look.person(n.look, 3.0 * n.look.get("scale", 1.0), _paint)
		add_child(body); _blob(body)
		var e := {"n": n, "body": body, "ap": Look.player_of(body), "last": Vector3.ZERO, "extras": Extras.new(n, body, world, _paint)}
		if e.ap:
			e.ap.play("idle" if n.move.type == "still" else "walk"); e.ap.seek(randf() * 1.0, true)
		if n.get("dogChase", false): # Tũn's dog: Quaternius Shiba Inu (CC0) with real walk, gallop and idle cycles
			var d: Node3D = load("res://assets/models/animals/cho.glb").instantiate()
			d.scale = Vector3.ONE * 0.25; add_child(d) # the model is about 4 m nose to tail
			e.dog = d; e.dog_ap = d.find_children("*", "AnimationPlayer", true, false)[0]
			for a in ["Gallop", "Idle", "Walk"]: e.dog_ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
				for k in mi.mesh.get_surface_count(): mi.set_surface_override_material(k, Extras._hide(_paint, "#" + (mi.mesh.surface_get_material(k) as BaseMaterial3D).albedo_color.to_html(false)))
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
		_turn_view(-e.relative.x * 0.006)
		if first: pitch = clampf(pitch - e.relative.y * 0.005, -0.9, 0.9)
	elif e is InputEventScreenDrag and e.position.x > get_viewport().get_visible_rect().size.x * 0.4:
		_turn_view(-e.relative.x * 0.006)
		if first: pitch = clampf(pitch - e.relative.y * 0.005, -0.9, 0.9)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V:
		toggle_view()


## Your hand on the view: the angle the camera found by itself becomes yours first, so nothing jumps.
func _turn_view(by: float) -> void:
	if by != 0.0 and not first: yaw += follow.settle(); _held = 0.0
	yaw += by


func toggle_view() -> void:
	first = not first; pitch = 0.0
	player.visible = not first
	if first: cam.position = pos + Vector3(0, EYE, 0)


var frame: SubViewportContainer # set by main: the village's picture; shrink 2 draws it at half size
var _fps_t := 0.0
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
	if not open: _open_up()
	_fps_t += dt
	if _fps_t > 1.0 and OS.has_feature("web"):
		_fps_t = 0.0
		var P := Performance
		JavaScriptBridge.eval("window.langtaFps = %d; window.langtaPerf = %s" % [Engine.get_frames_per_second(), JSON.stringify({"process_ms": P.get_monitor(P.TIME_PROCESS) * 1000.0, "physics_ms": P.get_monitor(P.TIME_PHYSICS_PROCESS) * 1000.0,
			"draws": P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "prims": P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "objects": P.get_monitor(P.RENDER_TOTAL_OBJECTS_IN_FRAME), "nodes": P.get_monitor(P.OBJECT_NODE_COUNT),
			"pos": str(pos.snapped(Vector3.ONE * 0.1)), "cam": str(cam.global_position.snapped(Vector3.ONE * 0.1)), "first": first})])
	var input: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
		if Input.is_physical_key_pressed(k[0]):
			input += k[1]
	if stick and stick.value.length() > 0.1:
		input = stick.value
	input = input.limit_length(1.0)
	_held += dt; var going := input.length() > 0.05
	if not is_nan(_keep) and input.distance_to(_pressed) > 0.3: _keep = NAN
	_pressed = input; var way := yaw if is_nan(_keep) else _keep
	if going and not _going and not first and is_nan(_keep): yaw += follow.settle(); way = yaw # set off the way the picture shows; from then on your direction holds, whatever the camera does
	_going = going
	# move relative to the camera
	var fwd := Vector3(sin(way), 0, cos(way)); var right := Vector3(-cos(way), 0, sin(way))
	var top := (SPRINT if Input.is_physical_key_pressed(KEY_SHIFT) else SPEED) * (0.55 if wading or swimming else 1.0) * (1.5 if riding else 1.0)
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
	var from := pos; pos += move
	if moving and prefs and not swimming and not riding:
		_step -= dt
		if _step <= 0.0:
			prefs.sfx("step", 0.25); _step = 0.36
	for c in near_colliders(pos.x, pos.z): # same push-out as the web build: wall posts only push the body, so doors stay open
		var d := Vector2(pos.x - c.x, pos.z - c.z); var min_d: float = c.r + (data.WALL_GAP if c.get("thin") else HAT)
		if d.length() < min_d:
			d = d.normalized() * min_d if d.length() > 0.001 else Vector2(min_d, 0)
			pos.x = c.x + d.x; pos.z = c.z + d.y
	for e in npcs: # and people: you walk round them, and stay out of the turning rope
		var d := Vector2(pos.x - e.body.position.x, pos.z - e.body.position.z); var min_d := 2.6 if e.n.get("jump") and activity(e.n).busy else 1.4
		if d.length() < min_d and d.length() > 0.001: d = d.normalized() * min_d; pos.x = e.body.position.x + d.x; pos.z = e.body.position.z + d.y
	var R: float = data.RADIUS
	if Vector2(pos.x, pos.z).length() > R:
		var v := Vector2(pos.x, pos.z).normalized() * R; pos.x = v.x; pos.z = v.y
	pos = door.hold(pos); var left := door.room
	if open and door.step(pos, vel if seated == "" else Vector3.ZERO, dt): _go_through(left)
	_blink.color.a = door.dark; _blink.visible = door.dark > 0.0
	wading = _in_water(pos.x, pos.z); swimming = pos.x > data.RIVER.x0 and pos.x < data.RIVER.x1 and absf(pos.z) > data.RIVER.bridge
	if swimming and riding: pos.x = from.x; pos.z = from.z; swimming = false # a buffalo will not go in
	if (wading or swimming) and moving and prefs:
		_splash -= dt
		if _splash <= 0.0: prefs.sfx("splash", 0.35); _splash = 0.5
	var floor_y := ground_y(pos.x, pos.z) - (0.95 + sin(t * 4.0) * 0.06 if swimming else 0.45 if wading else 0.0)
	pos.y = move_toward(pos.y, floor_y, dt * 3.0) # a step up, not a jump
	player.position = pos + Vector3(0, seat_y, 0)
	player.rotation.y = lerp_angle(player.rotation.y, face, min(1.0, dt * 12))
	_use_things(dt)
	_tick_sky_life(dt)
	for e in _marks_over: e[0].rotation.y = t * 2.0; e[0].position.y = e[1] + sin(t * 3.0) * 0.12
	if _buffalo: Extras.walk(_buffalo, moving)
	var level: int = 3 if prefs == null else mini(prefs.level, 1) if prefs.data.quality == "thap" else prefs.level; var reach: float = [26.0, 32.0, 40.0, 46.0][level] if not _full else 60.0
	if anim:
		var want := "sit" if riding else (action_anim if action_anim != "" else ("run" if moving else "idle"))
		if anim.current_animation != want and anim.has_animation(want):
			anim.play(want, 0.15)
		anim.speed_scale = clampf(vel.length() / RUN_CLIP_SPEED, 0.8, 3.0) if want == "run" else 1.0 # legs keep pace with the ground
	for e in npcs:
		if _room: break # the village is not there
		var q := _npc_at(e.n)
		var dq: Vector3 = q - e.body.position
		var walking := dq.length() > 0.001
		if walking:
			e.body.rotation.y = atan2(dq.x, dq.z)
		elif e.n.move.type == "still" and e.n.move.has("face"):
			e.body.rotation.y = e.n.move.face
		e.body.position = Vector3(q.x, ground_y(q.x, q.z), q.z)
		var act := activity(e.n); e.body.visible = Vector2(q.x - pos.x, q.z - pos.z).length() < reach # the map is large
		if e.has("dog"): e.dog.visible = e.body.visible
		if not e.body.visible: continue
		e.extras.tick(t, act.busy)
		if e.has("dog"): # runs a step behind and to the side of Tũn, galloping while he runs
			var dp: Vector3 = e.body.position + e.body.basis * Vector3(-1.2, 0, -1.2)
			var dd: Vector3 = dp - e.dog.position
			if dd.length() > 0.01: e.dog.rotation.y = lerp_angle(e.dog.rotation.y, atan2(dd.x, dd.z), minf(1.0, dt * 8))
			e.dog.position = Vector3(dp.x, ground_y(dp.x, dp.z), dp.z)
			var dw := "Gallop" if walking else "Idle"
			if e.dog_ap.current_animation != dw: e.dog_ap.play(dw, 0.25)
		if e.ap:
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
		_show_world(level)
		cam.position = pos + Vector3(0, EYE + (0.6 if riding else 0.0), 0) # fixed to the eyes: easing here makes the view swim
		cam.look_at(cam.position + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)), Vector3.UP)
		return
	if _front: # the test view
		cam.position = pos - fwd * 4.0 + Vector3(0, 1.4, 0); cam.look_at(pos + Vector3(0, 1.6, 0), Vector3.UP)
		return
	follow.follow(Vector3(pos.x, maxf(0.0, player.position.y + (0.95 if riding else 0.0)), pos.z), yaw, dt, vel if seated == "" else Vector3.ZERO, _held, door.room)
	cam.position = follow.spot; cam.look_at(follow.look, Vector3.UP)
	_show_world(level)


## What is drawn, for the place you are at, and its shadows a little ahead of you: where you look, not behind the camera.
func _show_world(level: int) -> void:
	if _room:
		var gone: Array = [false, false, false, false] if first else follow.open_walls()
		for i in 4: _room.get_child(i + 1).visible = not gone[i]
		return
	world.show_near(pos.x, pos.z, level)
	if shade and open:
		var on := 1.0 if level > 0 else 0.0
		if on != _shaded: _shaded = on; for m in [world.clay, world.land, _paint]: m.set_shader_parameter("shadows", on)
		if on > 0.0: shade.follow(pos.x + sin(yaw) * 8.0, pos.z + cos(yaw) * 8.0)
var _shaded := -1.0


## The village stands up in short steps, the nearest first: joining it and building all its shaders in one frame could
## stall a laptop's graphics card long enough for Windows to reset it (the whole screen flashes black).
func _open_up() -> void:
	if world.build(pos.x, pos.z, 10.0): return
	if _warm_up == null:
		if shade: shade.fill(); shade.follow(pos.x, pos.z)
		_warm_up = WarmUp.new(); _warm_up.position.z = -1.0; _warm_up.start(self); cam.add_child(_warm_up); return
	if _warm_up.step(): return
	_warm_up.queue_free(); _warm_up = null; open = true
	if OS.has_feature("web"): JavaScriptBridge.eval("window.langtaOpen = true") # all in and warm: tests measure play from here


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


