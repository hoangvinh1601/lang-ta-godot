extends Node3D
## What comes and goes by itself: two sampans on the river, a duck with her young, a wedge of egrets, kites over the paddies, wheels
## of coloured paper turning in the wind. Where they are is the web
## build's src/game/drift.js, their models come with world.bin.
const World := preload("res://scripts/village/world.gd")
const Look := preload("res://scripts/village/people_look.gd")
var _boats: Array = []; var _d: Dictionary
var _ducks: MultiMeshInstance3D; var _birds: MultiMeshInstance3D; var _wheels: MultiMeshInstance3D; var _kites: Array = []


func _init(world: World, paint: ShaderMaterial) -> void:
	_d = world.head.drift
	for b in _d.boats:
		var g := Node3D.new(); g.add_child(world.piece(int(b.m))); var who := Look.person(b.look, 3.0, paint); who.position = Vector3(0, 0.3, -1.75); g.add_child(who)
		var oar := world.piece(int(_d.oar)); oar.position = Vector3(0.42, 1.25, -1.35); g.add_child(oar); add_child(g); _boats.append({"b": b, "g": g, "who": who, "oar": oar, "d": float(b.from)}); Look.play(Look.player_of(who), "fish")
	_ducks = _many(world, _d.ducks, world.clay)
	var fly := ShaderMaterial.new(); fly.shader = load("res://assets/shaders/wings.gdshader"); for k in [["pace", 7.0], ["wide", 0.5], ["glide", 1.0], ["full", world.full]]: fly.set_shader_parameter(k[0], k[1])
	_birds = _many(world, _d.egrets, fly); _d.wheels.n = _d.wheels.at.size(); _wheels = _many(world, _d.wheels, world.clay); var line := _line()
	for K in _d.kites: var o := world.piece(int(K.m)); var l := MeshInstance3D.new(); l.mesh = line; l.material_override = world.clay; for e in [o, l]: e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; e.custom_aabb = AABB(Vector3(-3, -9, -3), Vector3(6, 14, 6)); add_child(e)
	for i in _d.kites.size(): _kites.append({"K": _d.kites[i], "o": get_child(get_child_count() - 2 * (_d.kites.size() - i)), "l": get_child(get_child_count() - 2 * (_d.kites.size() - i) + 1)})


## The line of a kite, one long and hanging 1.6 m through: each frame it is only drawn out from the hand to the kite.
static func _line() -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var at := func(k: float, side: float) -> Vector3: return Vector3(k, sin(k * PI) * 1.6, side)
	for i in 8:
		var a := i / 8.0; var b := (i + 1) / 8.0
		for q in [[a, -1.0], [b, -1.0], [b, 1.0], [a, -1.0], [b, 1.0], [a, 1.0], [a, -1.0], [b, 1.0], [b, -1.0], [a, -1.0], [a, 1.0], [b, 1.0]]: v.append(at.call(q[0], q[1])); n.append(Vector3.DOWN); c.append(Color(Color("#9a8a6a"), 0.0))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m


func _many(world: World, of: Dictionary, mat: Material) -> MultiMeshInstance3D:
	var one := world.piece(int(of.m)); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = one.mesh; mm.instance_count = int(of.n); one.free()
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = mat; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 60, 400)); add_child(o); return o


## d metres along a course: up one side, round the end, down the other side, round again. x, z, and which way it faces.
static func lap(c: Dictionary, d: float) -> Vector3:
	var turn: float = PI * c.r; d = fposmod(d, 2.0 * (c.len + turn)); var back: bool = d >= c.len + turn; var s := -1.0 if back else 1.0; var way := PI if back else 0.0
	if back: d -= c.len + turn
	if d < c.len: return Vector3(c.x + s * c.r, c.z + s * (d - c.len / 2.0), way)
	var a: float = (d - c.len) / c.r; return Vector3(c.x + s * cos(a) * c.r, c.z + s * (c.len / 2.0 + sin(a) * c.r), way - a)


## you: where you are; wet: in the water; reach: how far people are drawn.
func tick(t: float, dt: float, you: Vector3, reach: float, wet: bool) -> void:
	var at := Vector2(you.x, you.z)
	for e in _boats:
		var q := lap(e.b, e.d); var far := Vector2(q.x, q.y).distance_to(at); if not (wet and far < 4.0): e.d += e.b.speed * dt # it waits for who swims in its way
		e.g.visible = far < reach * 1.4; if not e.g.visible: continue
		e.who.visible = far < reach; e.oar.visible = e.who.visible # as everybody: further off a boat is a boat
		var pull := sin(e.d * 2.4); e.g.position = Vector3(q.x, 0.1 + sin(t * 1.3 + e.d) * 0.025, q.y); e.g.rotation = Vector3(sin(t * 1.1) * 0.012, q.z, sin(t * 0.9) * 0.025)
		e.who.rotation.x = 0.1 + pull * 0.09; e.oar.rotation = Vector3(0.35 + pull * 0.4, 0, 0.22)
	var D: Dictionary = _d.ducks; _ducks.visible = Vector2(D.x, D.z).distance_to(at) < 40.0
	if _ducks.visible: for i in int(D.n): var q := lap(D, t * D.speed - i * D.gap - (0.25 if i else 0.0)); _ducks.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q.z).scaled(Vector3.ONE * (0.62 if i else 1.05)), Vector3(q.x, 0.06 + sin(t * 2.0 + i) * 0.015, q.y)))
	var E: Dictionary = _d.egrets
	for i in int(E.n): # in a wedge: i counts from the one in front
		var side := 1.0 if i % 2 else -1.0; var row := ceilf(i / 2.0); var a: float = (t * E.speed - row * 1.5) / E.r; var r: float = E.r + side * row * 1.1
		_birds.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a).scaled(Vector3.ONE * 1.7), Vector3(E.x + cos(a) * r, E.h + sin(a * 3.0) * 1.4 - row * 0.12, E.z + sin(a) * r)))
	for e in _kites:
		var K: Dictionary = e.K; var a: float = t * 0.5 + K.color * 2.1; var q := Vector3(K.x + K.dx + sin(a) * 1.8, K.y + sin(a * 1.7) * 0.9, K.z + K.dz + cos(a * 0.8) * 1.4); var hand := Vector3(K.x, 1.1, K.z); var way := q - hand
		e.l.visible = Vector2(K.x, K.z).distance_to(at) < 45.0 # further off it is thinner than a point of the screen
		e.o.transform = Transform3D(Basis.from_euler(Vector3(-0.5, atan2(-way.x, -way.z), sin(a * 1.3) * 0.3)), q); e.l.transform = Transform3D(Basis(way, Vector3.DOWN, Vector3(way.z, 0, -way.x).normalized() * 0.015), hand)
	var W: Array = _d.wheels.at; var per: int = _d.wheels.per; _wheels.visible = W.any(func(w): return Vector2(w[0], w[2]).distance_to(at) < 45.0)
	if _wheels.visible: for i in W.size(): var w: Array = W[i]; var j := i % per; _wheels.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(0, w[3], -t * (2.2 + ((i / per * 5 + j) % 4) * 0.5) - sin(t * 0.4 + j) * 1.5)), Vector3(w[0], w[1], w[2])))
