extends Node3D
## The Caro yard on its island: the board, and round it the village's own trees and đình (YARD in village.json, the same list as the web build).
## Players are the same Kenney villagers as the village, in team colours; four pieces are Tripo3D models.

const MARGIN := preload("res://scripts/game/arena_state.gd").MARGIN
const Clay := preload("res://scripts/render/clay.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Crowd := preload("res://scripts/render/crowd.gd")
const Playground := preload("res://scripts/game/playground.gd")
const TEAM := {1: Color("#2f80ed"), 2: Color("#eb4b3d")}

var yaw := PI
var first_person := false
var under := 0.0 ## how much of the window's height the lines at the top take: what was at the upper edge is seen just below them
var n := 15
var _pieces := {}
var _items := {}
var _people := {}
var _cursor: MeshInstance3D
var _cam: Camera3D
var _t := 0.0
var _crowd: Crowd; var _saw := {}; var _village: Node3D


## village: whose models stand round the board
func build(board_size: int, village: Node3D) -> void:
	n = board_size; _village = village; _crowd = Crowd.new(village, village.data.PLAYGROUND.FANS.caro, Playground.round_field(village.data, n), Vector2.ONE * n / 2.0); add_child(_crowd)
	Clay.light(self, null)
	_cam = Camera3D.new()
	_cam.fov = 55
	add_child(_cam)
	_world()
	var round_it := MeshInstance3D.new(); round_it.mesh = village.yard; round_it.material_override = Clay.mat(); add_child(round_it) # its own clay: the village's shadows lie on the village
	_cursor = _mesh(_box(Vector3(1, 0.06, 1)), Color.WHITE)
	var glass := StandardMaterial3D.new(); glass.albedo_color = Color(1, 0.84, 0.29, 0.6); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _cursor.material_override = glass
	add_child(_cursor)


func draw(s: Dictionary, me: String, dt: float) -> void:
	_t += dt; _crowd.tick(dt, [3, 5, 7, 9][_village._level()], _cam); for e in Playground.watch(_saw, s): _crowd.cheer(e[0], e[1])
	for i in n * n:
		var t := int(s.board[i])
		if t == 0 or _pieces.has(i):
			continue
		var m := item_mesh(s.kinds[i], t)
		m.position = Vector3(i % n + 0.5, 0.25, i / n + 0.5)
		m.scale = Vector3.ONE * 1.3
		add_child(m)
		_pieces[i] = m
	var seen := {}
	for it in s.items:
		var id := int(it[0])
		seen[id] = true
		if not _items.has(id):
			_items[id] = item_mesh(it[2], int(it[1]))
			add_child(_items[id])
		var m: Node3D = _items[id]
		m.position = Vector3(it[3], 0.35 + sin(_t * 3.3 + id) * 0.1, it[4])
		m.rotation.y += dt * 1.5
	for id in _items.keys():
		if not seen.has(id):
			_items[id].queue_free()
			_items.erase(id)
	var mine: Node3D = null
	var my_p := {}
	for p in s.players:
		if not _people.has(p.id):
			var c := chibi(int(p.team), p.id == me)
			c.position = Vector3(p.x, 0, p.z)
			add_child(c)
			_people[p.id] = c
		var c: Node3D = _people[p.id]
		var target := Vector3(p.x, 0, p.z)
		var moving := c.position.distance_to(target) > 0.01
		c.position = c.position.lerp(target, minf(1.0, dt * 12.0))
		var ap := Look.player_of(c)
		if ap:
			var want := "walk" if moving else "idle"
			if ap.current_animation != want and ap.has_animation(want): ap.play(want, 0.2)
		c.rotation.y = p.face
		_set_carry(c, p.carry, int(p.team))
		c.visible = not (first_person and p.id == me)
		if p.id == me:
			mine = c
			my_p = p
	for i in s.line:
		var piece: Node3D = _pieces.get(int(i))
		if piece:
			piece.position.y = 0.45 + absf(sin(_t * 5.0)) * 0.3
	if mine:
		var cx := floori(my_p.x) # the square the piece goes to, not the one your picture has got to
		var cz := floori(my_p.z)
		_cursor.visible = my_p.carry != "" and int(s.turn) == int(my_p.team) and cx >= 0 and cz >= 0 and cx < n and cz < n and int(s.board[cz * n + cx]) == 0
		_cursor.position = Vector3(cx + 0.5, 0.12, cz + 0.5)
		_place_camera(mine.position)


func _place_camera(at: Vector3) -> void:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var size := get_viewport().get_visible_rect().size
	if first_person:
		_cam.position = Vector3(at.x, 1.5, at.z)
		_cam.look_at(Vector3(at.x, 0.8, at.z) + f * 5.0)
	else:
		var back := clampf(0.75 * size.y / size.x, 1.0, 1.35) # a phone held upright is narrow: from further back you see more than your own column
		_cam.position = Vector3(at.x, 5.2 * back, at.z) - f * 6.5 * back
		_cam.look_at(Vector3(at.x, 0.6, at.z) + f * 3.0)
	_cam.rotate_object_local(Vector3.RIGHT, atan(tan(deg_to_rad(_cam.fov / 2.0)) * under * 2.0))


## The island holds the whole square field, corners too, and what stands round it.
static func shore(size: int) -> float:
	return ceilf((size / 2.0 + MARGIN) * sqrt(2.0)) + 13.0


func _world() -> void:
	var c := n / 2.0
	var r := shore(n)
	var water := _mesh(_cyl(120, 120, 0.1), Color("#4cc3e8"))
	water.position = Vector3(c, -0.6, c)
	var island := _mesh(_cyl(r, r + 1.5, 0.8), Color("#9dcf5e"))
	island.position = Vector3(c, -0.4, c)
	var sand := _mesh(_cyl(r + 1.5, r + 2.5, 0.5), Color("#f5dd9b"))
	sand.position = Vector3(c, -0.55, c)
	for node in [water, island, sand]:
		add_child(node)
	# checker tiles through one MultiMesh so a 19x19 board stays cheap
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box(Vector3(0.94, 0.1, 0.94))
	mm.instance_count = n * n
	for i in n * n:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(i % n + 0.5, 0.08, i / n + 0.5)))
		mm.set_instance_color(i, Color("#fff3d1") if (i % n + i / n) % 2 else Color("#f6dfa8"))
	var tiles := MultiMeshInstance3D.new()
	tiles.multimesh = mm
	tiles.material_override = Clay.mat()
	add_child(tiles)


## Tripo3D models (CC BY 4.0, see assets/models/tripo/ASSETS.md) for three of the pieces.
## Read with the game itself: from the disk in the middle of a match each would hold up a frame.
const TRIPO := {"non-la": preload("res://assets/models/tripo/langta-non-la.glb"), "am-tra": preload("res://assets/models/tripo/langta-am-tra.glb"), "gao-dua": preload("res://assets/models/tripo/langta-gao-dua.glb")}


## Village items in team colour. Same set for both teams; colour tells them apart.
func item_mesh(kind: String, team: int) -> Node3D:
	var col: Color = TEAM[team]
	var g := Node3D.new()
	if TRIPO.has(kind):
		var n: Node3D = TRIPO[kind].instantiate()
		var box := AABB(); var first := true
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.transform * mi.get_aabb(); box = b if first else box.merge(b); first = false
			mi.material_override = Clay.mat(col) # one clean colour, that of its side
		var k := 0.5 / maxf(box.size.x, maxf(box.size.y, box.size.z))
		n.scale = Vector3.ONE * k; n.position.y = -box.position.y * k; g.add_child(n)
		_add(g, _cyl(0.32, 0.32, 0.02, 20), col, 0.01) # a ring in team colour under it
		return g
	match kind:
		"trai-buoi":
			_add(g, _sphere(0.25), col, 0.05)
			_add(g, _sphere(0.09), Color("#3fae4f"), 0.3, Vector3(1.4, 0.4, 0.8))
		"con-dieu":
			_add(g, _box(Vector3(0.4, 0.4, 0.06)), col, 0.15).rotation.z = PI / 4
		_: # a pair of wooden clogs side by side: a sole with round ends on two blocks, and a strap over the toes
			var strap := TorusMesh.new(); strap.inner_radius = 0.09; strap.outer_radius = 0.125; strap.rings = 20; strap.ring_segments = 8
			for x in [-0.15, 0.15]:
				var sole := _add(g, _cyl(0.12, 0.12, 0.07, 20), col, 0.14, Vector3(1, 1, 2.0)); sole.position.x = x
				for z in [-0.11, 0.13]: var block := _add(g, _box(Vector3(0.17, 0.11, 0.09)), Color("#a0703c"), 0.055); block.position.x = x; block.position.z = z
				var band := _add(g, strap, Color("#fff3d0"), 0.16, Vector3(1, 2.4, 1)); band.position.x = x; band.position.z = -0.08; band.rotation.x = PI / 2
	return g


## A villager in áo bà ba of the team colour; you wear a nón lá and a yellow ring.
func chibi(team: int, is_me: bool) -> Node3D:
	var look := {"outfit": "ba-ba", "shirt": 0x2f80ed if team == 1 else 0xeb4b3d, "hat": "la" if is_me else "none", "variant": randi() % 6}
	var g := Look.person(look, 2.4, Clay.mat()); Clay.blob(g)
	_add(g, _cyl(0.6, 0.6, 0.02, 24), Color("#ffd54a") if is_me else TEAM[team], 0.03)
	return g


func _set_carry(c: Node3D, kind: String, team: int) -> void:
	if c.get_meta("carry", "") == kind:
		return
	if c.has_meta("carry_node"):
		var old: Node = c.get_meta("carry_node")
		old.queue_free()
		c.remove_meta("carry_node")
	c.set_meta("carry", kind)
	if kind == "":
		return
	var m := item_mesh(kind, team)
	m.position.y = 2.25
	m.scale = Vector3.ONE * 1.2
	c.add_child(m)
	c.set_meta("carry_node", m)


# --- tiny mesh helpers ---
func _add(parent: Node3D, mesh: Mesh, color: Color, y: float, scl := Vector3.ONE) -> MeshInstance3D:
	var m := _mesh(mesh, color)
	m.position.y = y
	m.scale = scl
	parent.add_child(m)
	return m


func _mesh(mesh: Mesh, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Clay.mat(color)
	return m


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 16
	s.rings = 8
	return s


func _cyl(top: float, bottom: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c
