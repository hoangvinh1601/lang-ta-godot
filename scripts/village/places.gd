extends Node3D
## Places with something to do and what moves there: the swing, the bell, the garden gate, garden plots, pebble piles, the
## marks over jobs, your building plot. What you do there is in village_ui.gd and jobs.gd.
const Walk := preload("res://scripts/game/walk.gd")
const World := preload("res://scripts/village/world.gd")
const Extras := preload("res://scripts/village/extras.gd")
const Door := preload("res://scripts/village/door.gd")
const Look := preload("res://scripts/village/people_look.gd")
var world: World; var door: Door; var data: Dictionary; var _paint: ShaderMaterial
var swings: Array = []
var bells: Array = []
var gates: Array = []
var plot_nodes := {} # garden plot id -> the plant growing on it
var pile_nodes := {} # pebble pile id -> its pebbles, hidden while it grows back
var tied: Node3D     # the buffalo by its signpost
var sent := []       # where you are sent: [{"x", "z", "y"} or {"who": a villager, "y"}], y being how high the gem hangs
var _gems: Array[Node3D] = []


func _init(village: World, doors: Door, d: Dictionary, paint: ShaderMaterial) -> void: world = village; door = doors; data = d; _paint = paint; _things(); _spots()


func tick(t: float, you: Vector3, lens: Vector3) -> void:
	for i in _gems.size():
		if i >= sent.size(): _gems[i].visible = false; continue
		var q := spot(sent[i], t); _gems[i].position = Vector3(q.x, sent[i].y, q.y); _gems[i].visible = Vector2(q.x - you.x, q.y - you.z).length() > data.TALK_RANGE + 1.5 and lens.distance_to(_gems[i].position) > 4.0 # there, or right before the lens: it would only be in the way
	for e in _marks_over: e[0].rotation.y = t * 2.0; e[0].position.y = e[1] + sin(t * 3.0) * 0.12; e[0].visible = _pointing and lens.distance_to(e[0].global_position) > 2.5


## The marks are for somebody walking about: not while a game is played here.
func point_out(on: bool) -> void: _pointing = on
var _pointing := true


## The swing, the bell, the garden gate, your building plot, two scarecrows in the rice.
var _home := {}; var _rent := {}
func _things() -> void:
	var M: Dictionary = world.head.moving
	for w in M.swings: var o := _hung(w); swings.append({"p": data.PROPS[int(w.p)], "seat": o, "a": 0.0, "v": 0.0})
	for w in M.bells: var o := _hung(w); bells.append({"p": data.PROPS[int(w.p)], "node": o, "a": 0.0, "v": 0.0})
	for w in M.gates: var o := world.piece(int(w.m)); var h := Node3D.new(); h.transform = World.place(w.at); h.add_child(o); add_child(h); gates.append({"x": w.x, "z": w.z, "node": h, "a": 0.0})
	for k in M.home: var o := world.piece(int(M.home[k].m), M.home[k].at); o.visible = k == "none"; add_child(o); _home[k] = o
	_home.none.add_child(world.board("plot"))
	for k in ["free", "yours"]: _rent[k] = world.board(k); add_child(_rent[k])
	set_rented(false)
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


## The board in front of the house to let: still to let, or yours.
func set_rented(yours: bool) -> void:
	for k in _rent: _rent[k].visible = (k == "yours") == yours


# --- places to do things: garden plots, fishing spots, pebble piles, jobs -------------------------
const JOBS := ["plough", "transplant", "ride", "paper", "dance", "catch"]
var _marks_over: Array = [] # small yellow diamonds that turn over a job or a pile
func _mark(parent: Node3D, y: float, r: float, c := "#ffd54a") -> void:
	var m := SphereMesh.new(); m.radius = r; m.height = r * 2; m.radial_segments = 4; m.rings = 1
	var o := world.group([[world.shape(m, c), Transform3D.IDENTITY]]); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.position.y = y; parent.add_child(o); _marks_over.append([o, y])


func _spots() -> void:
	var N: Dictionary = world.head.names; var up := func(k: float, at: Vector3, turn := 0.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * k), at)
	var block := func(size: Vector3, c: String) -> int: var b := BoxMesh.new(); b.size = size; return world.shape(b, c)
	var soil: int = block.call(Vector3(2, 0.22, 2), "#8a5f42"); var ridge: int = block.call(Vector3(1.8, 0.1, 0.34), "#9c7152"); var plank: int = block.call(Vector3(1.2, 0.15, 1.6), "#b98352")
	var ball := SphereMesh.new(); ball.radius = 0.2; ball.height = 0.42; ball.radial_segments = 8; ball.rings = 5; var slice := world.shape(ball, "#f28a2e")
	var stalk := CylinderMesh.new(); stalk.top_radius = 0.03; stalk.bottom_radius = 0.045; stalk.height = 0.16; stalk.radial_segments = 5; stalk.rings = 0; var stem := world.shape(stalk, "#5f8a3a")
	var pebbles := ["#b8b0a2", "#9f988b", "#cbc4b6"].map(func(c): var p := SphereMesh.new(); p.radius = 0.14; p.height = 0.28; p.radial_segments = 8; p.rings = 4; return world.shape(p, c, Transform3D(Basis.from_scale(Vector3(1.1, 0.72, 1)), Vector3(0, 0.08, 0)))) # a whole heap is less than one of the big stones
	for sp in data.get("SPOTS", []):
		var g := Node3D.new(); g.position = Vector3(sp.x, 0, sp.z); add_child(g)
		if sp.kind in JOBS:
			g.position.y = door.ground(sp.x, sp.z)
			_mark(g, 2.2, 0.2)
			if sp.kind == "ride": tied = Extras.make_buffalo(_paint); tied.position.x = -1.6; g.add_child(tied)
		elif sp.kind in ["pile", "big"]:
			var heap := Node3D.new(); g.add_child(heap); pile_nodes[sp.id] = heap; var list := []
			if sp.kind == "big": list.append([int(N["da-2"]), up.call(0.85, Vector3.ZERO)])
			else:
				for k in 11: var top := k >= 7; var r := 0.12 if top else 0.18 + k * 0.05; list.append([pebbles[k % 3], up.call(1.0, Vector3(cos(k * 2.4) * r, 0.12 if top else 0.0, sin(k * 2.4) * r), k)])
			heap.add_child(world.group(list)); _mark(heap, 1.4, 0.18)
		elif sp.kind == "fish": g.add_child(world.group([[plank, Transform3D(Basis(), Vector3(0, 0.1, 0.6))]])); g.rotation.y = sp.rot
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



## A gem over every place you are sent to; the map shows the same (minimap.gd).
func send(list: Array) -> void:
	sent = list
	while _gems.size() < list.size(): var n := Node3D.new(); n.visible = false; add_child(n); _mark(n, 0.0, 0.6, "#ffb300"); _gems.append(n)
	for i in list.size(): _gems[i].scale = Vector3.ONE * list[i].get("size", 1.0)


static func spot(m: Dictionary, t: float) -> Vector2: return Walk.npc_pos(m.who, t) if m.has("who") else Vector2(m.x, m.z)


## Draw what grows on a plot: k from 0 (just planted) to 1 (ripe).
func show_plot(id: String, seed: String, k: float) -> void:
	var p: Dictionary = plot_nodes.get(id, {})
	for w in p: p[w].visible = seed != "" and (w == seed if k >= 1.0 else w == "sprout")
	if p: p.sprout.scale = Vector3.ONE * (0.4 + 0.6 * clampf(k, 0.0, 1.0))
