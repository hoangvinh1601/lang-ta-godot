extends Node3D
## Everything in the village that stands still: ground, roads, houses with their yards, plants, fields, boards.
## The models, colours and places come from assets/data/world.bin, written by lang-ta-web/tools/export-world.mjs from the
## web build itself, so both builds show the same village. Here they are joined into a few big meshes, square by square;
## what is tall or bushy three times: full where you are, light further off, rough far away.

const FILE := "res://assets/data/world.bin"
## How far (metres) the full plants, the light ones and grass reach, for each level of the page's guard; a PC sees further.
const FULL := [0.0, 3.0, 16.0, 24.0, 45.0]
const LIGHT := [8.0, 12.0, 26.0, 40.0, 70.0]
const SMALL := [18.0, 24.0, 40.0, 52.0, 80.0]

class Square:
	var node: MeshInstance3D; var mid: Vector2; var r: float
	func gap(x: float, z: float) -> float: return Vector2(mid.x - x, mid.y - z).length() - r

var head := {}
var clay: ShaderMaterial
var land: ShaderMaterial
var signs: StandardMaterial3D
var casts: Array[MeshInstance3D] = []       # what throws a shadow
var slim: Array[MeshInstance3D] = []        # the light plants among them
var full := false                           # the PC build: lit by the engine
var _p: PackedVector3Array; var _n: PackedVector3Array; var _c: PackedColorArray; var _i: PackedInt32Array; var _at: PackedFloat32Array
var _todo: Array = []
var _models := {}                           # number -> [points, normals, colours, triangles]
var _small: Array[Square] = []
var _rough := {}                            # square -> {far: Square, near: [[full, light], …]}
var _pairs := {}
var _rooms := {}                            # kind of building -> its room, made when first needed
var _seen := Vector3(INF, 0, 0)             # where and at which level the squares were last sorted out


func _init(pc: bool) -> void:
	full = pc
	var raw := FileAccess.get_file_as_bytes(FILE); var body := raw.slice(4).decompress(raw.decode_u32(0), FileAccess.COMPRESSION_BROTLI)
	var n := body.decode_u32(0); head = JSON.parse_string(body.slice(4, 4 + n).get_string_from_utf8())
	var part := func(k: String): var w: Array = head.where[k]; return bytes_to_var(body.slice(4 + n + int(w[0]), 4 + n + int(w[0]) + int(w[1])))
	_p = part.call("p"); _n = part.call("n"); _c = part.call("c"); _i = part.call("i"); _at = part.call("at")
	clay = ShaderMaterial.new(); clay.shader = load("res://assets/shaders/clay_full.gdshader" if full else "res://assets/shaders/clay.gdshader")
	land = clay.duplicate(); land.set_shader_parameter("rim", 0.0)
	signs = StandardMaterial3D.new(); signs.albedo_texture = load("res://assets/data/chu.png"); signs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	signs.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	add_child(_words(part.call("signsP"), part.call("signsUV"))); head.boards = {}; for k in ["plot", "free", "yours"]: head.boards[k] = [part.call(k + "P"), part.call(k + "UV")]
	for k in ["land", "hills"]:
		for m in head.names[k]: add_child(_mesh([[int(m), Transform3D.IDENTITY]], land, false))
	for k in head.rooms: for m in head.rooms[k]: _model(int(m)) # kept: the raw numbers go once the village stands
	for k in head.holds: for m in head.holds[k].values(): _model(int(m))
	for m in head.furniture.values() + head.names.values().filter(func(v): return not v is Array): _model(int(m)) # what is asked for by name: what you hold, the Caro yard
	_todo = head.cells


func _words(p: PackedVector3Array, uv: PackedVector2Array) -> MeshInstance3D:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	for i in range(0, p.size(), 3): var q := p[i + 1]; p[i + 1] = p[i + 2]; p[i + 2] = q; var u := uv[i + 1]; uv[i + 1] = uv[i + 2]; uv[i + 2] = u # this engine's front is the other way round
	for i in uv.size(): uv[i].y = 1.0 - uv[i].y
	a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_TEX_UV] = uv
	var m := MeshInstance3D.new(); m.mesh = ArrayMesh.new(); m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.material_override = signs; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


func _model(k: int) -> Array:
	if not _models.has(k):
		var m: Array = head.models[k]; var a := int(m[0]); var b := a + int(m[1]); var ix := _i.slice(int(m[2]), int(m[2]) + int(m[3]))
		ix.reverse() # this engine's front is the other way round
		_models[k] = [_p.slice(a, b), _n.slice(a, b), _c.slice(a, b), ix]
	return _models[k]


## Many copies as one mesh: [[model, place], …]
func _mesh(list: Array, mat: Material, shadow: bool, keep := true) -> MeshInstance3D:
	var p := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var w := 0; var total := 0
	for e in list: total += _model(e[0])[3].size()
	ix.resize(total)
	for e in list:
		var m := _model(e[0]); var from := p.size(); var xf: Transform3D = e[1]
		p.append_array(xf * (m[0] as PackedVector3Array)); n.append_array(_turn(xf) * (m[1] as PackedVector3Array)); c.append_array(m[2])
		for i: int in (m[3] as PackedInt32Array): ix[w] = i + from; w += 1
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
	var out := MeshInstance3D.new(); out.mesh = ArrayMesh.new(); out.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow and full else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shadow and keep: casts.append(out)
	return out


## A simple shape in one colour, to be used like the models of world.bin: its number.
func shape(m: PrimitiveMesh, colour: String, at := Transform3D.IDENTITY) -> int:
	var a := m.get_mesh_arrays(); var c := PackedColorArray(); c.resize(a[Mesh.ARRAY_VERTEX].size()); c.fill(Color(Color(colour), 0.0)); var k := -1 - _models.size()
	_models[k] = [at * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array), _turn(at) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array), c, a[Mesh.ARRAY_INDEX]]
	return k


## A few models joined: [[model, place], …]
func group(list: Array) -> MeshInstance3D: return _mesh(list, clay, full, false)


## Models of the village standing somewhere else, by name: [[name, x, z, turn, size], …] as in village.json.
func by_name(list: Array) -> Mesh:
	var o := group(list.map(func(e): return [int(head.names[e[0]]), Transform3D(Basis(Vector3.UP, e[3]).scaled(Vector3.ONE * e[4]), Vector3(e[1], 0, e[2]))])); var m := o.mesh; o.free(); return m


## A thing that moves by itself (a swing's seat, a gate): one model, its place given by m (12 numbers).
func piece(k: int, m: Array = []) -> MeshInstance3D:
	var o := _mesh([[k, Transform3D.IDENTITY]], clay, full, false)
	if not m.is_empty(): o.transform = place(m)
	return o


static func _turn(xf: Transform3D) -> Transform3D: return Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) # for normals


static func place(m) -> Transform3D:
	return Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8]), Vector3(m[9], m[10], m[11]))


## Joins more squares, the nearest to (x, z) first, until ms have passed; false when all stand. Meant for the loading screen.
func build(x: float, z: float, ms: float) -> bool:
	var size := {"big": 36.0, "small": 24.0, "near": 16.0, "light": 16.0, "rough": 48.0}; var t0 := Time.get_ticks_usec()
	if not _todo.is_empty() and not head.has("sorted"):
		head.sorted = true; _todo.sort_custom(func(a, b): return Vector2((a[1] + 0.5) * size[a[0]] - x, (a[2] + 0.5) * size[a[0]] - z).length() > Vector2((b[1] + 0.5) * size[b[0]] - x, (b[2] + 0.5) * size[b[0]] - z).length())
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < ms * 1000.0:
		var s: Array = _todo.pop_back(); var list := []; var layer: String = s[0]
		for i in range(int(s[3]), int(s[3]) + int(s[4])): list.append([int(_at[i * 13]), place(_at.slice(i * 13 + 1, i * 13 + 13))])
		var o := _mesh(list, clay, layer in ["big", "light"] or full and layer != "small"); o.name = "%s_%d_%d" % [layer, s[1], s[2]]; add_child(o)
		var b := o.mesh.get_aabb(); var q := Square.new(); q.node = o; q.mid = Vector2(b.get_center().x, b.get_center().z); q.r = Vector2(b.size.x, b.size.z).length() / 2
		var key := Vector2i(int(s[1]), int(s[2]))
		match layer:
			"small": _small.append(q)
			"rough": _far(key).far = q
			"near", "light":
				if layer == "light": slim.append(o)
				if not _pairs.has(key): _pairs[key] = {}
				_pairs[key][layer] = q
				if _pairs[key].size() == 2: _far(Vector2i(floori(key.x / 3.0), floori(key.y / 3.0))).near.append([_pairs[key].near, _pairs[key].light])
		_seen.x = INF
	if not _todo.is_empty(): return true
	_p.clear(); _n.clear(); _c.clear(); _i.clear(); _at.clear()
	return false


func _far(k: Vector2i) -> Dictionary:
	if not _rough.has(k): _rough[k] = {"far": null, "near": []}
	return _rough[k]


## Which squares are drawn in full, light or not at all, seen from (x, z).
func show_near(x: float, z: float, level: int) -> void:
	if full: level = 4
	if Vector2(_seen.x - x, _seen.y - z).length() < 0.4 and level == int(_seen.z): return
	_seen = Vector3(x, z, level)
	for k in _rough:
		var R: Dictionary = _rough[k]; var f: Square = R.far; var away: bool = f != null and f.gap(x, z) > LIGHT[level] - (2.0 if f.node.visible else 0.0)
		if f: f.node.visible = away
		for e in R.near:
			var a: Square = e[0]; var b: Square = e[1]; a.node.visible = not away and a.gap(x, z) < FULL[level] - (0.0 if a.node.visible else 2.0); b.node.visible = not away and not a.node.visible
	for s in _small: s.node.visible = s.gap(x, z) < SMALL[level]


## Words that change or go away: on the bare plot, and what the board of the house to let says before and after you take it.
func board(k: String) -> MeshInstance3D: return _words(head.boards[k][0], head.boards[k][1])


## The room of a building, as a place of its own (door.gd): floor and furniture, then the right, left, front and back wall, and the mat where you go out,
## each by itself, so the ones between you and the camera can be left out. Kept once made: one for each kind of building, one of its own for a
## house with things of its own (PROPS[].has). decor: what is in your own house, instead of all that; made anew each time.
func room(P: Dictionary, floor_y := 0.0, decor = null) -> Node3D:
	var k := "housetile" if P.kind == "home" else str(P.kind) + str(P.get("roof", "")); var id := "%s %s %s" % [k, P.x, P.z] if P.has("has") else k; var o: Node3D = _rooms.get(id) if decor == null else null
	if o == null:
		o = Node3D.new(); for m in (head.rooms[k] if decor == null else head.rooms[k].slice(0, 5) + head.rooms[k].slice(6)): o.add_child(piece(int(m)))
		var own: Array = P.get("has", []) if decor == null else decor
		if own: o.add_child(group(own.map(func(d): return [int(head.furniture[d.item]), Transform3D(Basis(Vector3.UP, d.turn), Vector3(d.x, floor_y + d.y, d.z))])))
		if decor == null: _rooms[id] = o
	o.position = Vector3(P.x, 0, P.z); o.rotation.y = P.get("rot", 0.0); return o


## A room is in the picture only while you are in it: the others go with the village.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: for k in _rooms: if is_instance_valid(_rooms[k]) and not _rooms[k].get_parent(): _rooms[k].free()


var others: Array[ShaderMaterial] = [] # materials that must know where the shade picture lies


func _tell(what: String, v) -> void:
	for m in [clay, land] + others: m.set_shader_parameter(what, v)

