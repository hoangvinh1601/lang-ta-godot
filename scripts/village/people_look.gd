extends RefCounted
## Faces and hats for the Kenney villagers, the same pieces the web build hangs on the head bone
## (eyes with a light dot, brows, rosy cheeks, a smile; nón lá, nón cối, nón quai thao, khăn).
## Units: a head of radius 0.5 centred on the gear node, as in the web build's faceParts and headGear.

const HEAD_Y := 0.164
const HEAD_Z := -0.01
const HEAD_K := 0.42
const STRAW := "res://assets/textures/ph/thatch_roof_angled.jpg"
const MALE := ["male-a", "male-c", "male-d", "male-e", "male-f"]
const BEARD := ["male-b", "male-g"]
const FEMALE := ["female-a", "female-b", "female-c", "female-d", "female-e", "female-f"]
static var _lib: AnimationLibrary
static var _vc: StandardMaterial3D


## The shared clips (idle, walk, sit, interact-right, …) from anims.glb, looping where they should.
static func anim_lib() -> AnimationLibrary:
	if _lib == null:
		var n: Node = load("res://assets/models/people/anims.glb").instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		_lib = ap.get_animation_library("").duplicate(true)
		for k in ["idle", "walk", "sprint"]:
			if _lib.has_animation(k): _lib.get_animation(k).loop_mode = Animation.LOOP_LINEAR
		n.free()
	return _lib


## The Kenney model for a look, picked the way the web build picks it.
static func model_for(look: Dictionary) -> String:
	var female: bool = look.get("body") == "nu" if look.has("body") else (str(look.get("outfit", "")) in ["ao-dai", "tu-than"] or str(look.get("hairStyle", "")) in ["bim", "dai", "bui"])
	var list: Array = BEARD if look.get("beard") else FEMALE if female else MALE
	var k: int = int(look.get("variant", absi(str(look).hash())))
	return "res://assets/models/people/%s.glb" % list[k % list.size()]


static func vertex_colours(n: Node) -> void:
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh and mi.mesh.get_surface_count() > 0 and mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR:
			var mat := mi.mesh.surface_get_material(0)
			if mat is StandardMaterial3D and mat.albedo_texture == null:
				var v := StandardMaterial3D.new(); v.vertex_color_use_as_albedo = true; v.vertex_color_is_srgb = true; v.roughness = 0.9
				mi.material_override = v


## The two Tripo3D chibi, rigged by tools/rig_chibi.py (Blender, no sign-in): idle, walk, run, sprint, pull,
## holding-both, interact-right (hoeing), jump, sit, wave, climb. Their shirt colour comes from the look.
const CHIBI := {"nam": "res://assets/models/rig/chibi-nam.glb", "nu": "res://assets/models/rig/chibi-nu.glb"}
const SHIRT_HUE := {"nam": 0.55, "nu": 0.92} # the colour the shirt is painted in, which the shader swaps
const LOOPS := ["idle", "walk", "run", "sprint", "pull", "holding-both", "interact-right", "sit", "wave", "climb"]
static var _shirt_shader: Shader

static func _plain() -> bool: # ?off=shirt: the model's own colours (to test a graphics chip without the shirt shader)
	return OS.has_feature("web") and "shirt" in str(JavaScriptBridge.eval("location.search"))

static func is_female(look: Dictionary) -> bool:
	return look.get("body") == "nu" if look.has("body") else (str(look.get("outfit", "")) in ["ao-dai", "tu-than"] or str(look.get("hairStyle", "")) in ["bim", "dai", "bui"])


static func _shirt_mat(tex: Texture2D, from_hue: float, to: Color) -> ShaderMaterial:
	if _shirt_shader == null:
		_shirt_shader = Shader.new(); _shirt_shader.code = """shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float from_hue; uniform vec3 to_col : source_color; uniform float amount;
vec3 hsv(vec3 c) { vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0); vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r)); float d = q.x - min(q.w, q.y); return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 0.0001)), d / (q.x + 0.0001), q.x); }
void fragment() {
	vec3 c = texture(tex, UV).rgb; vec3 h = hsv(c);
	float dh = abs(fract(h.x - from_hue + 0.5) - 0.5);
	float m = amount * (1.0 - smoothstep(0.05, 0.09, dh)) * smoothstep(0.18, 0.32, h.y); // only the shirt's own colour
	vec3 shaded = to_col * clamp(h.z / 0.85, 0.35, 1.15);
	ALBEDO = mix(c, shaded, m); ROUGHNESS = 0.85; RIM = 0.45; RIM_TINT = 0.5; // a soft warm edge of light, like a lit toy
}"""
	var m := ShaderMaterial.new(); m.shader = _shirt_shader
	m.set_shader_parameter("tex", tex); m.set_shader_parameter("from_hue", from_hue); m.set_shader_parameter("to_col", to); m.set_shader_parameter("amount", 1.0)
	return m


## A rigged chibi in this look: shirt colour, height and build, and a nón lá on the girl when asked (the boy's is part of his model).
static func chibi(look: Dictionary, scale := 3.0) -> Node3D:
	var kind := "nu" if is_female(look) else "nam"
	var root: Node3D = load(CHIBI[kind]).instantiate()
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	for k in LOOPS:
		if ap.has_animation(k): ap.get_animation(k).loop_mode = Animation.LOOP_LINEAR
	var tall: float = {"thap": 0.9, "cao": 1.1}.get(look.get("height"), 1.0); var wide: float = {"gay": 0.88, "tron": 1.15}.get(look.get("build"), 1.0)
	root.scale = Vector3(wide, tall, wide) * 0.55 * scale # 1.65 m at the village's scale of 3, a head shorter than a door
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mat = mi.mesh.surface_get_material(0)
		if mat is BaseMaterial3D and mat.albedo_texture and look.has("shirt") and not _plain():
			mi.material_override = _shirt_mat(mat.albedo_texture, SHIRT_HUE[kind], _hex(look.get("shirt"), 0x2f80ed))
		mi.visibility_range_end = 60.0
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	if kind == "nu" and str(look.get("hat", "none")) in ["la", "quai-thao"]:
		var at := BoneAttachment3D.new(); at.bone_name = "head"; sk.add_child(at)
		var hat: Node3D = load("res://assets/models/tripo/langta-non-la.glb").instantiate(); at.add_child(hat)
		var neck: float = sk.get_bone_global_rest(sk.find_bone("head")).origin.y
		var box: AABB = (hat.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()
		var k: float = 0.7 / maxf(box.size.x, box.size.z) # the brim a little wider than her head
		hat.scale = Vector3.ONE * k
		hat.position = Vector3(0, 1.15 - neck - box.end.y * k, 0.02) # the brim rests on the hair (the strap hangs below it)
	var g := Node3D.new(); g.add_child(root); g.set_meta("chibi", kind)
	return g


## A dressed, animated villager: model, colours, face and hat; its AnimationPlayer is under it.
static func person(look: Dictionary, scale := 3.0, path := "") -> Node3D:
	if path == "": return chibi(look, scale)
	var root: Node3D = load(path if path != "" else model_for(look)).instantiate()
	if root.find_children("*", "AnimationPlayer", true, false).is_empty():
		root.get_child(0).name = "character-male-a" # the clips address bones through this node name
		var ap := AnimationPlayer.new(); ap.add_animation_library("", anim_lib()); root.add_child(ap)
	else:
		var own: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		own.remove_animation_library(""); own.add_animation_library("", anim_lib())
	# height and build from the creator: same factors as the web build
	var tall: float = {"thap": 0.9, "cao": 1.1}.get(look.get("height"), 1.0); var wide: float = {"gay": 0.88, "tron": 1.15}.get(look.get("build"), 1.0)
	root.scale = Vector3(wide, tall, wide) * scale
	vertex_colours(root); recolour(root, look)
	var g := Node3D.new(); g.add_child(root)
	var skel := root.find_children("*", "Skeleton3D", true, false)
	if skel.size() > 0:
		g.set_meta("hat", dress(skel[0], look))
		var head: int = skel[0].find_bone("head") # face shape: a narrower or squarer head
		var fs: Vector3 = {"trai-xoan": Vector3(0.92, 1.04, 0.96), "vuong": Vector3(1.08, 0.96, 1.04)}.get(look.get("face"), Vector3.ONE)
		if head >= 0 and fs != Vector3.ONE: skel[0].set_bone_pose_scale(head, fs)
	return g


static func player_of(g: Node3D) -> AnimationPlayer:
	var a := g.find_children("*", "AnimationPlayer", true, false)
	return a[0] if a.size() > 0 else null


static func _m(c: Color, tex := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.85
	if tex != "":
		m.albedo_texture = load(tex); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * 2.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _put(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3, scale := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = mat
	n.position = at; n.scale = scale; n.rotation = rot; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n


## Bake the plain-coloured pieces under parent into one mesh (colour per vertex): the web renderer
## pays per mesh, and a face is a dozen small pieces on each of twenty villagers.
static func _flatten(parent: Node3D) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var any := false
	for c in parent.get_children():
		if not c is MeshInstance3D or (c.material_override as StandardMaterial3D).albedo_texture != null:
			continue
		var arr: Array = c.mesh.surface_get_arrays(0); var cols := PackedColorArray()
		cols.resize(arr[Mesh.ARRAY_VERTEX].size()); cols.fill((c.material_override as StandardMaterial3D).albedo_color)
		arr[Mesh.ARRAY_COLOR] = cols
		var tmp := ArrayMesh.new(); tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		st.append_from(tmp, 0, c.transform); c.free(); any = true
	if not any:
		return
	if _vc == null:
		_vc = StandardMaterial3D.new(); _vc.vertex_color_use_as_albedo = true; _vc.roughness = 0.85; _vc.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _vc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; parent.add_child(mi)


static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 12; s.rings = 8
	return s


## Hang a face and a hat on the head bone of this skeleton. look uses the web build's keys.
static func dress(skel: Skeleton3D, look: Dictionary) -> Node3D:
	var att := BoneAttachment3D.new(); att.bone_name = "head"; skel.add_child(att)
	var g := Node3D.new(); g.position = Vector3(0, HEAD_Y, HEAD_Z); g.scale = Vector3.ONE * HEAD_K; att.add_child(g)
	var ink := _m(Color("#1d1d1d")); var white := _m(Color.WHITE); var pink := _m(Color("#ff8f8f"))
	var lips := _m(_hex(look.get("lips"), 0x8a2f2f))
	var eyes := str(look.get("eyes", "tron")); var brows := str(look.get("brows", "cong")); var mouth := str(look.get("mouth", "cuoi"))
	for x in [-0.18, 0.18]:
		match eyes: # the creator's eye shapes, drawn on the face like the web build
			"cuoi": # smiling: a little upside-down arc
				for i in 3: _put(g, _sph(0.028), ink, Vector3(x + (i - 1) * 0.045, -0.01 + (0.025 if i == 1 else 0.0), 0.46))
			"dai": _put(g, _sph(0.085), ink, Vector3(x, -0.02, 0.44), Vector3(1.25, 0.7, 0.5))
			_: _put(g, _sph(0.085), ink, Vector3(x, -0.02, 0.44), Vector3(0.8, 1.15, 0.5))
		if eyes != "cuoi": _put(g, _sph(0.03), white, Vector3(x + 0.03, 0.02, 0.49))
		if eyes == "mi": # curled lashes at the outer corner
			var lash := BoxMesh.new(); lash.size = Vector3(0.06, 0.018, 0.02)
			_put(g, lash, ink, Vector3(x + 0.08 * signf(x), 0.06, 0.45), Vector3.ONE, Vector3(0, 0, 0.6 * signf(x)))
		var brow := BoxMesh.new(); brow.size = Vector3(0.14, 0.045 if brows == "rau" else 0.025, 0.02)
		_put(g, brow, ink, Vector3(x, 0.13, 0.46), Vector3.ONE, Vector3(0, 0, 0.0 if brows == "thang" else -0.14 * signf(x)))
		if look.get("blush", true): _put(g, _sph(0.08), pink, Vector3(x * 1.5, -0.14, 0.4), Vector3(1, 0.55, 0.3))
	match mouth:
		"chum": _put(g, _sph(0.035), lips, Vector3(0, -0.16, 0.46))
		"ha": _put(g, _sph(0.055), _m(Color("#5a1f1f")), Vector3(0, -0.17, 0.45), Vector3(1.0, 0.8, 0.4))
		"mim":
			var line := BoxMesh.new(); line.size = Vector3(0.1, 0.02, 0.02); _put(g, line, lips, Vector3(0, -0.16, 0.47))
		_:
			for i in 5: # the smile: a little arc of dots
				var a := PI * (0.15 + 0.7 * i / 4.0)
				_put(g, _sph(0.02), lips, Vector3(cos(a) * 0.055, -0.15 - sin(a) * 0.04, 0.47))
	_flatten(g)
	var hat := Node3D.new(); g.add_child(hat)
	match str(look.get("hat", "la")):
		"la", "":
			var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 1.0; cone.height = 0.7; cone.radial_segments = 32
			_put(hat, cone, _m(Color("#f3d27a"), STRAW), Vector3(0, 0.55, 0))
			var rim := TorusMesh.new(); rim.inner_radius = 0.96; rim.outer_radius = 1.02
			_put(hat, rim, _m(Color("#d9a441")), Vector3(0, 0.21, 0))
		"coi":
			var dome := SphereMesh.new(); dome.radius = 0.6; dome.height = 0.6; dome.is_hemisphere = true
			_put(hat, dome, _m(Color("#6b8e3a")), Vector3(0, 0.12, 0))
			var brim := CylinderMesh.new(); brim.top_radius = 0.74; brim.bottom_radius = 0.74; brim.height = 0.05
			_put(hat, brim, _m(Color("#6b8e3a")), Vector3(0, 0.12, 0))
		"quai-thao":
			var dish := CylinderMesh.new(); dish.top_radius = 1.05; dish.bottom_radius = 0.5; dish.height = 0.18
			_put(hat, dish, _m(Color("#e9c87a"), STRAW), Vector3(0, 0.5, 0))
		"khan":
			var band := TorusMesh.new(); band.inner_radius = 0.4; band.outer_radius = 0.58
			_put(hat, band, _m(Color("#f2f2f2")), Vector3(0, 0.12, 0))
	_flatten(hat)
	return hat


static func _hex(v, fallback: int) -> Color:
	var h: int = int(v) if (v is int or v is float) else fallback
	return Color.hex((h << 8) | 0xff)


## The web build's colours by region: 0 keep, 1 shirt, 2 pants, 3 shoes, 4 skin, 5 hair.
static func colours(look: Dictionary) -> Array:
	var outfit: String = str(look.get("outfit", "ba-ba")); var shirt := _hex(look.get("shirt"), 0x2f80ed)
	var top := Color.hex(0xf7f7f7ff) if outfit in ["hoc-tro", "ba-lo"] else shirt
	var legs := _hex(look.get("pants"), 0x2b2b3a)
	match outfit:
		"ao-dai": legs = Color.WHITE
		"ba-lo": legs = shirt
		"hoc-tro": legs = Color.hex(0x1f4fa8ff)
		"tu-than": legs = Color.hex(0x2b2b2bff)
	var hair = look.get("beard") if look.get("beard") else look.get("hair")
	return [null, top, legs, Color.hex(0x5a3b22ff), _hex(look.get("skin"), 0xffd2a8), _hex(hair, 0x3b2a1e)]


## Copy each mesh with this villager's colours; the region of a vertex is kept in its colour's alpha.
static func recolour(root: Node, look: Dictionary) -> void:
	var set := colours(look)
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.skin == null and mi.get_parent() is not Skeleton3D:
			continue
		var out := ArrayMesh.new()
		for s in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(s)
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			if cols.is_empty():
				return
			for i in cols.size():
				var reg := int(round((cols[i].a * 255.0 - 15.0) / 40.0))
				var c = set[4] if (reg == 0 and mi.name == "head-mesh") else set[clampi(reg, 0, 5)]
				cols[i] = c if c != null else Color(cols[i].r, cols[i].g, cols[i].b, 1.0)
			arr[Mesh.ARRAY_COLOR] = cols
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mi.mesh = out
