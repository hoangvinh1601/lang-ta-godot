extends RefCounted
## Faces and hats for the Kenney villagers, the same pieces the web build hangs on the head bone
## (eyes with a light dot, brows, rosy cheeks, a smile; nón lá, nón cối, nón quai thao, khăn).
## Units: a head of radius 0.5 centred on the gear node, as in the web build's faceParts and headGear.

const HEAD_Y := 0.164
const HEAD_Z := -0.01
const HEAD_K := 0.42
const STRAW := "res://assets/textures/ph/thatch_roof_angled.jpg"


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


static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 12; s.rings = 8
	return s


## Hang a face and a hat on the head bone of this skeleton. look uses the web build's keys.
static func dress(skel: Skeleton3D, look: Dictionary) -> Node3D:
	var att := BoneAttachment3D.new(); att.bone_name = "head"; skel.add_child(att)
	var g := Node3D.new(); g.position = Vector3(0, HEAD_Y, HEAD_Z); g.scale = Vector3.ONE * HEAD_K; att.add_child(g)
	var ink := _m(Color("#1d1d1d")); var white := _m(Color.WHITE); var pink := _m(Color("#ff8f8f"))
	var lips := _m(_hex(look.get("lips"), 0x8a2f2f))
	for x in [-0.18, 0.18]:
		_put(g, _sph(0.085), ink, Vector3(x, -0.02, 0.44), Vector3(0.8, 1.15, 0.5))
		_put(g, _sph(0.03), white, Vector3(x + 0.03, 0.02, 0.49))
		var brow := BoxMesh.new(); brow.size = Vector3(0.14, 0.025, 0.02)
		_put(g, brow, ink, Vector3(x, 0.13, 0.46), Vector3.ONE, Vector3(0, 0, -0.14 * signf(x)))
		_put(g, _sph(0.08), pink, Vector3(x * 1.5, -0.14, 0.4), Vector3(1, 0.55, 0.3))
	for i in 5: # the smile: a little arc of dots
		var a := PI * (0.15 + 0.7 * i / 4.0)
		_put(g, _sph(0.02), lips, Vector3(cos(a) * 0.055, -0.15 - sin(a) * 0.04, 0.47))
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
