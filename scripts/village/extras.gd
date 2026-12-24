extends RefCounted
## What each villager works with: the jump rope, the newspaper, the rice pot and its fire, the kite, the fishing rod, the
## carrying pole, the bicycle, the buffalo. The things themselves come with world.bin; here they move, as in the web
## build's village3d.js (extras).
const World := preload("res://scripts/village/world.gd")
const Look := preload("res://scripts/village/people_look.gd")
const AHEAD := 3.7 # the buffalo's middle, this far before the hands on the plough
var n: Dictionary
var body: Node3D
var parts: Array = []
var holders: Array = []     # the two children who turn the rope
var buffalo: Node3D
var line: MeshInstance3D
var steam: Array[MeshInstance3D] = []
var seat := 0.0 # how high the bench is, for who sits on it


func _init(npc: Dictionary, on: Node3D, world: World, paint: Material) -> void:
	n = npc; body = on
	for p in world.head.things.get(n.id, []):
		var o := world.piece(int(p.m)); o.position = Vector3(p.at[0], p.at[1], p.at[2]); o.rotation = Vector3(p.rot[0], p.rot[1], p.rot[2]); o.scale = Vector3(p.k[0], p.k[1], p.k[2]); body.add_child(o); parts.append(o)
	if n.get("cooking"):
		var ball := SphereMesh.new(); ball.radius = 0.17; ball.height = 0.34; ball.radial_segments = 10; ball.rings = 6
		for k in 3: var o := MeshInstance3D.new(); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; o.mesh = ball; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.add_child(o); steam.append(o)
	if n.get("jump"):
		for x: float in [-1.7, 1.7]:
			var h := Look.person({"outfit": "ba-lo", "shirt": 0x2f80ed if x < 0 else 0xffb02e, "hat": "none"}, 2.55, paint); h.position.x = x; h.rotation.y = PI / 2 if x < 0 else -PI / 2; body.add_child(h); holders.append(h)
			Look.player_of(h).play("interact-right")
	if n.get("buffalo"): buffalo = make_buffalo(paint); buffalo.position.z = AHEAD; body.add_child(buffalo)
	if n.get("kite"):
		line = MeshInstance3D.new(); line.mesh = ImmediateMesh.new(); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color("#555555"); line.material_override = m; body.add_child(line)


## The water buffalo: the cow of Quaternius (CC0) in a grey hide, with curved horns on its head.
static func make_buffalo(paint: Material) -> Node3D:
	var g := Node3D.new(); var m: Node3D = load("res://assets/models/animals/trau.glb").instantiate(); g.add_child(m); m.scale = Vector3.ONE * 2.8 / _length(m)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count(): mi.set_surface_override_material(i, _hide(paint, {"White": "#4d4f5a", "Black": "#33343c", "Pink": "#8a7f88"}.get(str(mi.mesh.surface_get_material(i).resource_name), "#4d4f5a")))
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]; var head := sk.find_bone("Head")
	var at := BoneAttachment3D.new(); at.bone_name = "Head"; sk.add_child(at)
	var rest := _under(sk, g) * sk.get_bone_global_rest(head); var hold := Node3D.new(); hold.basis = rest.basis.inverse(); at.add_child(hold) # upright and in metres, whatever the bone's own turn and scale
	for s: float in [-1.0, 1.0]:
		var horn := MeshInstance3D.new(); horn.mesh = _horn(); horn.position = Vector3(s * 0.16, 0.25, 0.05); horn.rotation = Vector3(0, PI / 2, s * 0.6); horn.material_override = _hide(paint, "#e8e0d0"); hold.add_child(horn)
	var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ap.get_animation_list(): ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	ap.play("idle"); g.set_meta("ap", ap)
	return g


static var _hides := {} # for the paint in use: a new village brings its own, and the old one's go
static var _of := 0
static func _hide(paint: Material, c: String) -> Material:
	if not paint is ShaderMaterial: var s := StandardMaterial3D.new(); s.albedo_color = Color(c); return s
	if _of != paint.get_instance_id(): _of = paint.get_instance_id(); _hides = {}
	if not _hides.has(c): var m: ShaderMaterial = paint.duplicate(); m.set_shader_parameter("tint", Color(c)); _hides[c] = m
	return _hides[c]


static func _under(o: Node3D, top: Node) -> Transform3D:
	var x := Transform3D.IDENTITY; var q: Node = o
	while q != top: x = (q as Node3D).transform * x; q = q.get_parent()
	return x


static func _length(m: Node3D) -> float:
	var box := AABB(); var first := true
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var b := _under(mi, m.get_parent()) * mi.get_aabb() if mi.skin == null else mi.get_aabb(); box = b if first else box.merge(b); first = false
	return maxf(box.size.z, 0.01)


static func _horn() -> ArrayMesh: # half a ring
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var pt := func(i: int, k: int) -> Array:
		var a := PI * i / 12.0; var b := TAU * k / 6.0; var out := Vector3(cos(a) * cos(b), sin(a) * cos(b), sin(b)); return [Vector3(cos(a), sin(a), 0) * 0.3 + out * 0.06, out]
	for i in 12: for k in 6:
		for c in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]: var q: Array = pt.call(i + c[0], k + c[1]); st.set_normal(q[1]); st.set_color(Color.WHITE); st.add_vertex(q[0])
	return st.commit()


static func walk(b: Node3D, moving: bool) -> void:
	var ap: AnimationPlayer = b.get_meta("ap"); var want := "walk" if moving else "idle"
	if ap.current_animation != want: ap.play(want, 0.25)


func tick(t: float, busy: bool) -> void:
	var man: Node3D = body.get_child(0)
	if n.get("jump"):
		parts[0].rotation.x = t * 6.0 if busy else PI; parts[0].position.y = 0.9 if busy else 0.05; man.position.y = maxf(0.0, sin(t * 6.0)) * 0.55 if busy else 0.0
		for h in holders: Look.player_of(h).speed_scale = 1.0 if busy else 0.0
	elif n.get("paper"): man.position.y = seat; parts[0].position.y = 1.45 if busy else 1.0; parts[0].rotation.x = 0.0 if busy else -1.2
	elif n.get("cooking"):
		parts[1].visible = busy; parts[1].scale.y = 1.0 + sin(t * 15.0) * 0.2
		for k in 3: # thin steam, wider and fainter as it rises
			var u := fmod(t * 0.45 + k / 3.0, 1.0); var p := steam[k]; p.visible = busy; p.position = Vector3(sin(u * 5.0 + k) * 0.1, 0.98 + u * 1.5, 1.3); p.scale = Vector3.ONE * (0.45 + u * 1.3)
			p.material_override.albedo_color = Color(1, 1, 1, 0.42 * minf(1.0, u * 6.0) * (1.0 - u))
	elif n.get("kite"):
		var at := Vector3(3 + sin(t * 0.7) * 0.8, 10 + sin(t * 1.3) * 0.6, 4); parts[0].position = at; parts[0].rotation.z = sin(t * 1.1) * 0.3
		var im: ImmediateMesh = line.mesh; im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_LINES); im.surface_add_vertex(Vector3(0.45, 1.1, 0.2)); im.surface_add_vertex(at); im.surface_end()
	elif n.get("fishing"): parts[0].visible = busy; parts[0].rotation.x = sin(t * 2.0) * 0.01
	elif n.get("carryPole"):
		parts[0].visible = busy
		for k in 2: var y := 0.55 + sin(t * 8.0) * 0.04 if busy else 0.2; parts[1 + k * 2].position.y = y; parts[2 + k * 2].position.y = y + 0.23
	elif n.get("bicycle"): man.position.y = 0.6 if busy else 0.0; parts[0].position.x = 0.0 if busy else 0.8
	elif buffalo: walk(buffalo, busy)


## What you hold while you work (the web build's render/tools3d.js), on your body or in your hands: the nodes, to be freed after.
static func hold(what: String, me: Node3D, world: World) -> Array:
	var out := []; var at: Dictionary = world.head.holds[what]
	for k in at:
		var o := world.piece(int(at[k])); if k == "body": me.add_child(o); out.append(o); continue
		var hand := BoneAttachment3D.new(); hand.bone_name = "hand.R" if k == "handR" else "hand.L"; var sk: Skeleton3D = me.find_children("*", "Skeleton3D", true, false)[0]; sk.add_child(hand); hand.add_child(o); out.append(hand)
		var size := _under(sk, me).basis.get_scale().x * sk.get_bone_global_rest(sk.find_bone(hand.bone_name)).basis.get_scale().x # its own size, whatever the skeleton's
		o.scale = Vector3.ONE / size; o.position = Vector3(0, 0.06 / size, 0)
	return out
