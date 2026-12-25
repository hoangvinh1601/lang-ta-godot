extends RefCounted
## The villagers: assets/models/rig/chibi.glb (sculpted by tools/chibi_build.py) holds one skeleton, its moves, and
## closed pieces: head, faces, hair, clothes, hats. A look picks its pieces and colours, the same tables as the web
## build's src/game/dress.js; here they become one coloured mesh per look, with nothing painted from a picture.

const RIG := "res://assets/models/rig/chibi.glb"
const LOOPS := ["idle", "walk", "run", "sprint", "pull", "holding-both", "interact-right", "sit", "wave", "climb", "swim", "cheer", "clap", "scold", "drum"]
const PANTS := [0x6b4226, 0x33302f, 0x2f4a78, 0xf2ead8, 0x8a8f98, 0xb89464] # the creator's trousers ("variant")
const OUTFIT := { # clothes, trousers (men / women), and the skin that shows
	"ba-ba": ["ao-ba-ba", "quan-xan", "quan-dai", "tay"],
	"ao-dai": ["ao-dai", "quan-ao-dai", "quan-ao-dai", "tay"],
	"tu-than": ["ao-tu-than", "vay", "vay", "tay", "nguc"],
	"hoc-tro": ["ao-hoc-tro", "quan-dai", "quan-dai", "canh-tay"],
	"ba-lo": ["ao-ba-lo", "quan-dui", "quan-dui", "than"],
}
const HAT := {"la": "non-la", "quai-thao": "non-quai-thao", "khan": "khan", "coi": "non-coi"}
const FACE := {"trai-xoan": Vector3(0.93, 1.04, 0.97), "vuong": Vector3(1.05, 0.97, 1.02)} # a longer or a squarer face
const ON_HEAD := ["dau", "toc", "mat", "may", "mieng", "ma", "rau"]

static var _scene: PackedScene   # the skeleton with its moves and one empty mesh
static var _parts := {}          # piece -> colour slot -> surface arrays
static var _sewn := {}           # the same pieces sewn together, before any colour: [arrays, [slot, points] ...]
static var _dressed := {}        # look -> finished mesh, shared by everyone dressed alike
static var _matte: StandardMaterial3D


static func is_female(look: Dictionary) -> bool:
	return look.get("body") == "nu" if look.has("body") else (str(look.get("outfit", "")) in ["ao-dai", "tu-than"] or str(look.get("hairStyle", "")) in ["bim", "dai", "bui"])


## The shirt, before a swim: never one of the women's long ones, whoever wears it.
static func takes_off(look: Dictionary) -> bool: return not is_female(look) and not look.get("outfit") in ["ao-dai", "tu-than"]


## swim: in the river hat and sandals stay on the bank; men leave the shirt there too and swim in shorts, women swim dressed.
static func pieces(look: Dictionary) -> Array:
	var nu := is_female(look); var wet: bool = look.get("swim", false); var hair := str(look.get("hairStyle", "bui" if nu else "ngan")); var wears: Array = OUTFIT.get(look.get("outfit", "ba-ba"), OUTFIT["ba-ba"])
	var out := ["dau"] + (["than", "quan-dui"] if wet and takes_off(look) else wears.slice(3) + [wears[0], wears[2] if nu else wears[1]]) + ([] if wet else ["dep"]) + ["toc-" + ("dinh" if hair == "ngan" and look.get("hat") == "khan" and not wet else hair), # under a wound scarf a short cut lies flat: its tuft would stand out of the top
	
		"mat-" + str(look.get("eyes", "cuoi" if look.get("old") else "mi" if nu else "tron")), "may-" + str(look.get("brows", "cong")), "mieng-" + str(look.get("mouth", "cuoi"))]
	if look.get("blush", true): out.append("ma-hong")
	if look.get("beard"): out.append("rau")
	if HAT.has(look.get("hat")) and not wet: out.append(HAT[look.hat])
	return out


static func _hex(v) -> Color:
	return Color.hex((int(v) << 8) | 0xff)


static func colours(look: Dictionary) -> Dictionary:
	var outfit := str(look.get("outfit", "ba-ba")); var plain := outfit in ["ba-lo", "hoc-tro"] and not look.has("team") # in a match your shirt has the colour of your side, whatever you wear
	var own := _hex(look.get("shirt", 0x2f80ed))
	var skin := _hex(look.get("skin", 0xffcfa6)); var hair := _hex(look.get("hair", 0x3b2a1e)); var shirt := _hex(0xfaf7f0) if plain else own
	var pants := _hex(look.get("pants", PANTS[posmod(int(look.get("variant", 1 if is_female(look) else 0)), PANTS.size())]))
	match outfit:
		"ao-dai": pants = _hex(0xfaf5ea)
		"ba-lo": pants = own
		"hoc-tro": pants = _hex(0x27508f)
		"tu-than": pants = _hex(0x38303a)
	return {"skin": skin, "hair": hair, "shirt": shirt, "trim": shirt.lerp(_hex(0x3a1c10), 0.12 if plain else 0.24), "button": _hex(0xfff3d6), "pants": pants, "pantsTrim": pants.lerp(_hex(0x1a1008), 0.2),
		"shoe": _hex(0x8a5a34), "straw": _hex(0xf3d58a), "strawTrim": _hex(0xdcb05a), "strawIn": _hex(0xc99a4c), "coi": _hex(0x6b8e3a), "scarf": _hex(look.get("scarf", 0xf2efe6)), "red": _hex(0xdc3227),
		"yem": _hex(0xfbf0dc), "sash": _hex(0x4f9e52), "ink": _hex(0x2a1a14), "iris": _hex(0x6b4028), "white": Color.WHITE, "brow": hair.lerp(_hex(0x1d1410), 0.35),
		"beard": _hex(look.beard) if look.get("beard") else hair, "lips": _hex(look.get("lips", 0xb8453a)), "mouth": _hex(0x7a2424), "tongue": _hex(0xf0817a), "blush": skin.lerp(_hex(0xff6f6f), 0.45)}


## Read the pieces once, and keep the skeleton with a single empty skin on it.
static func _load() -> void:
	var root: Node = load(RIG).instantiate(); var first: MeshInstance3D
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var slots := {}
		for s in mi.mesh.get_surface_count(): slots[mi.mesh.surface_get_material(s).resource_name] = mi.mesh.surface_get_arrays(s)
		_parts[str(mi.name)] = slots
		if first == null: first = mi; mi.mesh = null
		else: mi.free()
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	for k in LOOPS: ap.get_animation(k).loop_mode = Animation.LOOP_LINEAR
	_scene = PackedScene.new(); _scene.pack(root); root.free()
	_matte = StandardMaterial3D.new(); _matte.vertex_color_use_as_albedo = true; _matte.vertex_color_is_srgb = true
	_matte.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT; _matte.specular_mode = BaseMaterial3D.SPECULAR_DISABLED; _matte.roughness = 0.85
	_matte.rim_enabled = true; _matte.rim = 0.4; _matte.rim_tint = 0.5 # a soft warm edge of light, like a lit clay toy


static func _dress(look: Dictionary) -> ArrayMesh:
	var names := pieces(look); var col := colours(look); var key := hash([names, col, look.get("face")])
	if _dressed.has(key): return _dressed[key]
	var cut := hash([names, look.get("face")]); if not _sewn.has(cut): _sewn[cut] = _sew(names, FACE.get(look.get("face"), Vector3.ONE))
	var arr: Array = _sewn[cut][0].duplicate(); var c := PackedColorArray()
	for part in _sewn[cut][1]: var paint := PackedColorArray(); paint.resize(part[1]); paint.fill(col[part[0]]); c.append_array(paint)
	arr[Mesh.ARRAY_COLOR] = c
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); mesh.surface_set_material(0, _matte)
	_dressed[key] = mesh
	return mesh


static func _sew(names: Array, stretch: Vector3) -> Array:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var parts := []; var ix := PackedInt32Array(); var b := PackedInt32Array(); var w := PackedFloat32Array()
	for piece: String in names:
		for slot: String in _parts[piece]:
			var a: Array = _parts[piece][slot]; var at := v.size(); var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if stretch != Vector3.ONE and piece.get_slice("-", 0) in ON_HEAD:
				pv = pv.duplicate()
				for i in pv.size():
					if pv[i].y > 0.6: pv[i] = Vector3(pv[i].x * stretch.x, 0.6 + (pv[i].y - 0.6) * stretch.y, pv[i].z * stretch.z)
			v.append_array(pv); n.append_array(a[Mesh.ARRAY_NORMAL]); b.append_array(a[Mesh.ARRAY_BONES]); w.append_array(a[Mesh.ARRAY_WEIGHTS])
			parts.append([slot, pv.size()])
			for i: int in a[Mesh.ARRAY_INDEX]: ix.append(i + at)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_BONES] = b; arr[Mesh.ARRAY_WEIGHTS] = w; arr[Mesh.ARRAY_INDEX] = ix
	return [arr, parts]


## A dressed, animated villager; its AnimationPlayer is under it.
static func person(look: Dictionary, scale := 3.0, paint: Material = null) -> Node3D: # paint: the village's own clay, in place of the plain matte
	if _scene == null: _load()
	var root: Node3D = _scene.instantiate()
	var tall: float = {"thap": 0.9, "cao": 1.1}.get(look.get("height"), 1.0); var wide: float = {"gay": 0.88, "tron": 1.15}.get(look.get("build"), 1.0)
	root.scale = Vector3(wide, tall, wide) * 0.573 * scale # 1.72 m at the village's scale of 3, a head shorter than a door (the hat goes on top)
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	mi.mesh = _dress(look); mi.material_override = paint; mi.visibility_range_end = 60.0
	var g := Node3D.new(); g.add_child(root)
	return g


static func player_of(g: Node3D) -> AnimationPlayer:
	var a := g.find_children("*", "AnimationPlayer", true, false)
	return a[0] if a.size() > 0 else null


## The same person in other clothes (swim, above). Both are made beforehand, so changing them costs nothing in play.
static func wear(g: Node3D, look: Dictionary) -> void: g.find_children("*", "MeshInstance3D", true, false)[0].mesh = _dress(look)


## What lies on the bank meanwhile: the hat on the folded shirt; null when there is nothing to take off.
static func clothes(look: Dictionary) -> ArrayMesh:
	if _scene == null: _load()
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var col := colours(look); var top := 0.0
	var add := func(pv: PackedVector3Array, pn: PackedVector3Array, tint: Color, pi: PackedInt32Array) -> void:
		var from := v.size(); v.append_array(pv); n.append_array(pn); for i in pv.size(): c.append(Color(tint, 0.0))
		for i in pi: ix.append(i + from)
	if takes_off(look):
		top = 0.16
		for q in [[Vector3(0.46, 0.09, 0.36), Vector3(0, 0.045, 0)], [Vector3(0.4, 0.07, 0.3), Vector3(0.02, 0.125, 0)]]:
			var b := BoxMesh.new(); b.size = q[0]; var a := b.get_mesh_arrays(); add.call(Transform3D(Basis(), q[1]) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), a[Mesh.ARRAY_NORMAL], col.shirt, a[Mesh.ARRAY_INDEX])
	if HAT.has(look.get("hat")):
		var low := INF; for slot in _parts[HAT[look.hat]]: for p: Vector3 in _parts[HAT[look.hat]][slot][Mesh.ARRAY_VERTEX]: low = minf(low, p.y)
		for slot in _parts[HAT[look.hat]]: var a: Array = _parts[HAT[look.hat]][slot]; add.call(Transform3D(Basis.from_scale(Vector3.ONE * 1.72), Vector3(0.12, top - low * 1.72, 0.1)) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), a[Mesh.ARRAY_NORMAL], col[slot], a[Mesh.ARRAY_INDEX])
	if v.is_empty(): return null
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m


## Has somebody do this from now on. A jump is off the ground at once and then the legs stay as they are.
static func play(ap: AnimationPlayer, want: String, blend := 0.2, speed := 1.0) -> void:
	ap.speed_scale = speed
	if want == "jump":
		if ap.assigned_animation != want: ap.play(want, 0.06); ap.seek(0.24)
	elif ap.current_animation != want and ap.has_animation(want): ap.play(want, blend)
