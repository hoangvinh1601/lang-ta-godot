extends Node3D
## What comes and goes by itself: two sampans on the river, a duck with her young, a wedge of egrets. Where they are is the web
## build's src/game/drift.js, their models come with world.bin.
const World := preload("res://scripts/village/world.gd")
const Look := preload("res://scripts/village/people_look.gd")
var _boats: Array = []; var _d: Dictionary
var _ducks: MultiMeshInstance3D; var _birds: MultiMeshInstance3D


func _init(world: World, paint: ShaderMaterial) -> void:
	_d = world.head.drift
	for b in _d.boats:
		var g := Node3D.new(); g.add_child(world.piece(int(b.m))); var who := Look.person(b.look, 3.0, paint); who.position = Vector3(0, 0.3, -1.75); g.add_child(who)
		var oar := world.piece(int(_d.oar)); oar.position = Vector3(0.42, 1.25, -1.35); g.add_child(oar); add_child(g); _boats.append({"b": b, "g": g, "who": who, "oar": oar, "d": float(b.from)}); Look.play(Look.player_of(who), "fish")
	_ducks = _many(world, _d.ducks, world.clay)
	var fly := ShaderMaterial.new(); fly.shader = load("res://assets/shaders/wings.gdshader"); for k in [["pace", 7.0], ["wide", 0.5], ["glide", 1.0], ["full", world.full]]: fly.set_shader_parameter(k[0], k[1])
	_birds = _many(world, _d.egrets, fly)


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
		var pull := sin(e.d * 2.4); e.g.position = Vector3(q.x, 0.1 + sin(t * 1.3 + e.d) * 0.025, q.y); e.g.rotation = Vector3(sin(t * 1.1) * 0.012, q.z, sin(t * 0.9) * 0.025)
		e.who.rotation.x = 0.1 + pull * 0.09; e.oar.rotation = Vector3(0.35 + pull * 0.4, 0, 0.22)
	var D: Dictionary = _d.ducks; _ducks.visible = Vector2(D.x, D.z).distance_to(at) < 40.0
	if _ducks.visible: for i in int(D.n): var q := lap(D, t * D.speed - i * D.gap - (0.25 if i else 0.0)); _ducks.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q.z).scaled(Vector3.ONE * (0.62 if i else 1.05)), Vector3(q.x, 0.06 + sin(t * 2.0 + i) * 0.015, q.y)))
	var E: Dictionary = _d.egrets
	for i in int(E.n): # in a wedge: i counts from the one in front
		var side := 1.0 if i % 2 else -1.0; var row := ceilf(i / 2.0); var a: float = (t * E.speed - row * 1.5) / E.r; var r: float = E.r + side * row * 1.1
		_birds.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a).scaled(Vector3.ONE * 1.7), Vector3(E.x + cos(a) * r, E.h + sin(a * 3.0) * 1.4 - row * 0.12, E.z + sin(a) * r)))
