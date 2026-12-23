extends Node3D
## The kit's buildings, each merged into one mesh in its own frame, and the light veil they turn to when they stand
## between the camera and the player. A veiled building is drawn by one of three spare sets: what stays solid (the
## floor, a far wall), then the depth of what fades, then its nearest surface as thin glass, so no wall shows double.
## The building itself is left to cast its shadow.

const CODE := "shader_type spatial;
MODE
uniform float floor_y = 0.0;
uniform vec3 walls = vec3(99.0);        // where the walls begin: half width, front, back
uniform vec4 sides = vec4(0.0);         // how far right, left, front and back are gone
uniform vec2 gone = vec2(0.0);          // the roof, what stands inside
uniform float glow = 0.8;
varying vec3 at;
varying vec4 paint;
void vertex() {
	at = VERTEX;
	paint = COLOR;
	if (!OUTPUT_IS_SRGB) paint.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}
float left_of() {
	if (at.y < floor_y) return 1.0;
	if (paint.a > 0.3 && paint.a < 0.7) return 1.0 - gone.x;
	vec4 s = sides * step(walls.xxyz, vec4(at.x, -at.x, at.z, -at.z));
	return 1.0 - max(gone.y, max(max(s.x, s.y), max(s.z, s.w)));
}
void fragment() {
	ALBEDO = paint.rgb; ROUGHNESS = 0.72; SPECULAR = 0.32; RIM = 0.35; RIM_TINT = 0.55;
	if (paint.a < 0.3) EMISSION = paint.rgb * glow;
	ALPHA_LINE
}
"
## Trees and bamboo. They are merged by the square, so every point carries the number of its tree. While a tree fades it
## is left out of the merged mesh (whole; its shadow stays) and drawn on its own as thin glass, in the same two steps.
const LEAF := "shader_type spatial;
MODE
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap;
uniform bool painted = false;           // one colour per vertex
uniform float cut = 0.0;
uniform float rough = 0.9;
uniform float rim = 0.0;
uniform float gone = 0.0;
uniform float thin[8];                  // the trees drawn on their own just now
uniform vec3 eye;
varying vec3 paint;
void vertex() {
	paint = painted ? COLOR.rgb : vec3(1.0);
	if (painted && !OUTPUT_IS_SRGB) paint = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	LEAVE_OUT
}
void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < cut) discard;
	ALBEDO = c.rgb * tint.rgb * paint; ROUGHNESS = rough; SPECULAR = 0.32; RIM = rim; RIM_TINT = 0.55;
	ALPHA_LINE
}
"
const LEAVE_OUT := "if (distance(INV_VIEW_MATRIX[3].xyz, eye) < 0.2) for (int i = 0; i < 8; i++) if (abs(thin[i] - NUMBER) < 0.3) VERTEX = vec3(0.0); // not while the sun draws its shadows"
class Building:
	var mesh: MeshInstance3D
	var floor_y := 0.0
	var walls := Vector3(99, 99, 99)
	var board: Node3D = null # the name on the gate: goes with it

var list := {}               # prop id -> Building
var solid: ShaderMaterial    # every building's one material
var open: ShaderMaterial     # the same without the roof: only for the shadow while you are indoors
var _leaves := {}            # a tree's own material -> the one that can leave trees out
var _leaf_code := {}
var _parts := {}             # tree -> [[mesh, its materials, place], ...]
var _lone := {}              # tree -> the node that draws it while it fades
var _glass := {}             # material + slot -> its two see-through steps
var _ghosts: Array = []      # sets of [solid part, fading part]


var _code := {} # one shader for each way of drawing, shared by the three spare sets: a second copy would be compiled again
func _mat(mode: String, line: String, glow: float, priority := 0) -> ShaderMaterial:
	if not _code.has(mode + line):
		var sh := Shader.new(); sh.code = CODE.replace("MODE", mode).replace("ALPHA_LINE", line); _code[mode + line] = sh
	var m := ShaderMaterial.new(); m.shader = _code[mode + line]; m.render_priority = priority; m.set_shader_parameter("glow", glow)
	return m


func setup(glow: float) -> void:
	solid = _mat("", "", glow)
	open = _mat("", "if (paint.a > 0.3 && paint.a < 0.7) discard;", glow)
	for i in 3:
		var depth := _mat("render_mode unshaded, depth_draw_always;", "float a = left_of(); if (a < 0.02 || a > 0.98) discard; ALPHA = 0.0;", glow, 1)
		depth.next_pass = _mat("render_mode depth_draw_never;", "float a = left_of(); if (a < 0.02 || a > 0.98) discard; ALPHA = a;", glow, 2)
		_ghosts.append([_mat("", "if (left_of() < 0.98) discard;", glow), depth].map(func(m):
			var g := MeshInstance3D.new(); g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visible = false; g.material_override = m; add_child(g); return g))


## Merge everything under kit into one vertex-coloured mesh: alpha 1 = body, 0.5 = roof, 0 = lit windows and lanterns.
func add(id: int, kit: Node3D, roof: Node3D, keep: Array, floor_y: float, walls: Vector3, board: Node3D = null) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_merge(st, kit, Transform3D.IDENTITY, false, roof, keep)
	var b := Building.new(); b.floor_y = floor_y; b.walls = walls; b.board = board
	b.mesh = MeshInstance3D.new(); b.mesh.mesh = st.commit(); b.mesh.material_override = solid; b.mesh.transform = kit.global_transform if kit.is_inside_tree() else (kit.get_parent() as Node3D).transform * kit.transform
	b.mesh.visibility_range_end = 110.0; b.mesh.visibility_range_end_margin = 10.0
	add_child(b.mesh); list[id] = b


func _merge(st: SurfaceTool, n: Node, xf: Transform3D, top: bool, roof: Node3D, keep: Array) -> void:
	if keep.has(n): return
	if n is MeshInstance3D and n.mesh:
		var nb := xf.basis.inverse().transposed()
		for s in n.mesh.get_surface_count():
			var mat: Material = n.get_active_material(s); var a: Array = n.mesh.surface_get_arrays(s); var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var c: Color = mat.albedo_color if mat is BaseMaterial3D else Color.WHITE
			c.a = 0.0 if mat is BaseMaterial3D and mat.emission_enabled else (0.5 if top else 1.0)
			st.set_color(c)
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(vs.size()))
			for i in ix: st.set_normal((nb * ns[i]).normalized()); st.add_vertex(xf * vs[i])
		n.mesh = null
	for c in n.get_children():
		if c is Node3D: _merge(st, c, xf * (c as Node3D).transform, top or c == roof, roof, keep)


## A tree, a palm or a bush: every surface gets the material that can leave it out. n: its place in CAMERA.TREES.
func see_through(tree: Node3D, n: int) -> void:
	tree.set_meta("tree", n)
	for mi: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override: mi.material_override = leaf(mi.material_override); continue
		for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, leaf(mi.get_active_material(i)))


func _leaf_shader(mode: String, number: String, alpha: String) -> Shader:
	var key := mode + number
	if not _leaf_code.has(key):
		var sh := Shader.new(); sh.code = LEAF.replace("MODE", "render_mode %s;" % mode).replace("LEAVE_OUT", LEAVE_OUT.replace("NUMBER", number) if number else "").replace("ALPHA_LINE", alpha); _leaf_code[key] = sh
	return _leaf_code[key]


## number: where a point finds the number of its tree: in the merged mesh, or with each copy of a bamboo stem.
func leaf(mat: Material, number := "UV2.x") -> Material:
	if not mat is BaseMaterial3D: return mat
	var key := [mat, number]
	if not _leaves.has(key):
		var m := ShaderMaterial.new(); m.shader = _leaf_shader("cull_back" if mat.cull_mode == BaseMaterial3D.CULL_BACK else "cull_disabled", number, "")
		m.set_shader_parameter("tint", mat.albedo_color); m.set_shader_parameter("painted", mat.vertex_color_use_as_albedo); m.set_shader_parameter("rough", mat.roughness)
		if mat.albedo_texture: m.set_shader_parameter("tex", mat.albedo_texture)
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: m.set_shader_parameter("cut", mat.alpha_scissor_threshold if mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.5)
		if mat.rim_enabled: m.set_shader_parameter("rim", mat.rim)
		m.set_shader_parameter("thin", NO_TREE); m.set_meta("cull", "cull_back" if mat.cull_mode == BaseMaterial3D.CULL_BACK else "cull_disabled")
		_leaves[key] = m
	return _leaves[key]
const NO_TREE := [-9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0]


## A piece of tree n as it stands: how it is drawn while it fades.
func part(n: int, mesh: Mesh, mats: Array, xf: Transform3D) -> void:
	if not _parts.has(n): _parts[n] = []
	_parts[n].append([mesh, mats, xf])


func _glass_of(mat: ShaderMaterial, slot: int) -> ShaderMaterial:
	var key := [mat, slot]
	if not _glass.has(key):
		var cull: String = mat.get_meta("cull"); var steps := []
		for s in [["unshaded, depth_draw_always, " + cull, "ALPHA = 0.0;"], ["depth_draw_never, " + cull, "ALPHA = 1.0 - gone;"]]:
			var m := ShaderMaterial.new(); m.shader = _leaf_shader(s[0], "", s[1]); m.render_priority = steps.size() + 1
			for k in ["tint", "painted", "rough", "tex", "cut", "rim"]: m.set_shader_parameter(k, mat.get_shader_parameter(k))
			steps.append(m)
		steps[0].next_pass = steps[1]; _glass[key] = steps[0]
	return _glass[key]


## thin: what follow_cam.gd keeps, tree -> how far the whole of it is gone. eye: the camera.
func show_trees(thin: Dictionary, eye: Vector3) -> void:
	for n in _lone.keys():
		if not thin.has(n): _lone[n].queue_free(); _lone.erase(n)
	for n in thin:
		if _lone.has(n) or not _parts.has(n) or _lone.size() >= 8: continue
		var slot := 0
		while _lone.values().any(func(q): return q.get_meta("slot") == slot): slot += 1
		var one := Node3D.new(); one.set_meta("slot", slot)
		for p in _parts[n]:
			var g := MeshInstance3D.new(); g.mesh = p[0]; g.transform = p[2]; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in p[1].size(): g.set_surface_override_material(i, _glass_of(p[1][i], slot))
			one.add_child(g)
		add_child(one); _lone[n] = one
	for n in _lone:
		for g: MeshInstance3D in _lone[n].get_children():
			g.visible = thin[n] < 1.0
			for i in g.get_surface_override_material_count(): g.get_surface_override_material(i).next_pass.set_shader_parameter("gone", thin[n])
	var out := NO_TREE.duplicate(); var j := 0
	for n in _lone: out[j] = float(n); j += 1
	if _lone.is_empty() and _none_out: return # nothing fades and the materials know it: leave them alone, 60 times a second
	_none_out = _lone.is_empty()
	for m: ShaderMaterial in _leaves.values(): m.set_shader_parameter("eye", eye); m.set_shader_parameter("thin", out)
var _none_out := false


## Everything a fade or an open roof draws with, one material for each shader: the village shows each to the graphics card
## once while it opens, so the first tree or roof that fades does not stop the game while its shaders are compiled.
func to_warm() -> Array:
	var out := [open, _ghosts[0][0].material_override, _ghosts[0][1].material_override]; var seen := {}
	for m in _leaves.values():
		if seen.has(m.get_meta("cull")): continue
		seen[m.get_meta("cull")] = true; out.append(_glass_of(m, 0))
	return out


## veils: what follow_cam.gd keeps, prop id -> how far each part is gone.
func show_veils(veils: Dictionary) -> void:
	var ids := veils.keys().filter(func(i): return list.has(i)); ids.sort_custom(func(a, b): return veils[a].roof > veils[b].roof); ids.resize(mini(ids.size(), _ghosts.size()))
	for id in list:
		var b: Building = list[id]; var on: bool = ids.has(id); var want := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if b.mesh.cast_shadow != want: b.mesh.cast_shadow = want
		var m := open if on and veils.get(id, {}).get("roof", 0.0) == 1.0 else solid
		if b.mesh.material_override != m: b.mesh.material_override = m
		if b.board: b.board.visible = veils.get(id, {}).get("body", 0.0) < 0.3
	for i in _ghosts.size():
		for g: MeshInstance3D in _ghosts[i]:
			g.visible = i < ids.size()
			if not g.visible: continue
			var b: Building = list[ids[i]]; var v: Dictionary = veils.get(ids[i], {})
			if g.mesh != b.mesh.mesh: g.mesh = b.mesh.mesh; g.transform = b.mesh.transform
			var m := g.material_override as ShaderMaterial
			while m:
				m.set_shader_parameter("floor_y", b.floor_y); m.set_shader_parameter("walls", b.walls)
				m.set_shader_parameter("sides", Vector4(v.get("right", 0.0), v.get("left", 0.0), v.get("front", 0.0), v.get("back", 0.0))); m.set_shader_parameter("gone", Vector2(v.get("roof", 0.0), v.get("body", 0.0)))
				m = m.next_pass
