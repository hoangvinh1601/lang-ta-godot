extends Node3D
## Cartoon 3D arena built from primitive meshes: bright, rounded, light on low-end phones.
## Later, Meshy/Tripo3D .glb models can replace item_mesh() and chibi() one by one.

const MARGIN := 5.0
const TEAM := {1: Color("#2f80ed"), 2: Color("#eb4b3d")}

var yaw := PI
var first_person := false
var n := 15
var _pieces := {}
var _items := {}
var _people := {}
var _cursor: MeshInstance3D
var _cam: Camera3D
var _t := 0.0


func build(board_size: int) -> void:
	n = board_size
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8fd8ff")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 1.2
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 60
	add_child(_cam)
	_world()
	_cursor = _mesh(_box(Vector3(1, 0.06, 1)), Color(1, 0.84, 0.29, 0.6))
	add_child(_cursor)


func draw(s: Dictionary, me: String, dt: float) -> void:
	_t += dt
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
		c.position.y = absf(sin(_t * 11.0)) * 0.12 if moving else 0.0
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
		var cx := floori(mine.position.x)
		var cz := floori(mine.position.z)
		_cursor.visible = my_p.carry != "" and int(s.turn) == int(my_p.team) and cx >= 0 and cz >= 0 and cx < n and cz < n and int(s.board[cz * n + cx]) == 0
		_cursor.position = Vector3(cx + 0.5, 0.12, cz + 0.5)
		_place_camera(mine.position)


func _place_camera(at: Vector3) -> void:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	if first_person:
		_cam.position = Vector3(at.x, 1.5, at.z)
		_cam.look_at(Vector3(at.x, 0.8, at.z) + f * 5.0)
	else:
		_cam.position = Vector3(at.x, 6.5, at.z) - f * 6.0
		_cam.look_at(Vector3(at.x, 0.5, at.z) + f * 2.0)


func _world() -> void:
	var c := n / 2.0
	var r := n / 2.0 + MARGIN + 3.0
	var water := _mesh(_cyl(120, 120, 0.1), Color("#4cc3e8"))
	water.position = Vector3(c, -0.6, c)
	var island := _mesh(_cyl(r, r + 1.5, 0.8), Color("#7fd26a"))
	island.position = Vector3(c, -0.4, c)
	var sand := _mesh(_cyl(r + 1.5, r + 2.5, 0.5), Color("#f5dd9b"))
	sand.position = Vector3(c, -0.55, c)
	var deck := _mesh(_box(Vector3(n + 0.8, 0.2, n + 0.8)), Color("#b7793f"))
	deck.position = Vector3(c, -0.02, c)
	for node in [water, island, sand, deck]:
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
	var tile_mat := _mat(Color.WHITE)
	tile_mat.vertex_color_use_as_albedo = true
	tiles.material_override = tile_mat
	add_child(tiles)
	for k in 14:
		var ang := k / 14.0 * TAU
		var tree := _palm() if k % 3 else _bamboo()
		tree.position = Vector3(c + cos(ang) * (r - 1), 0, c + sin(ang) * (r - 1))
		add_child(tree)
	var dinh := Node3D.new()
	var hall := _mesh(_box(Vector3(3.2, 1.8, 2.4)), Color("#fff0c8"))
	hall.position.y = 0.9
	var roof := _mesh(_cyl(0.01, 3.0, 1.6, 4), Color("#d9534f"))
	roof.position.y = 2.6
	roof.rotation.y = PI / 4
	dinh.add_child(hall)
	dinh.add_child(roof)
	dinh.position = Vector3(c, 0, -MARGIN - 1.5)
	add_child(dinh)


func _palm() -> Node3D:
	var g := Node3D.new()
	var trunk := _mesh(_cyl(0.15, 0.25, 3), Color("#a0703c"))
	trunk.position.y = 1.5
	g.add_child(trunk)
	for i in 5:
		var leaf := _mesh(_sphere(0.9), Color("#3fae4f"))
		leaf.scale = Vector3(1, 0.25, 0.45)
		leaf.position = Vector3(cos(i * 1.26) * 0.7, 3, sin(i * 1.26) * 0.7)
		leaf.rotation.y = -i * 1.26
		g.add_child(leaf)
	return g


func _bamboo() -> Node3D:
	var g := Node3D.new()
	for i in 4:
		var h := 3.0 + i * 0.4
		var s := _mesh(_cyl(0.09, 0.09, h), Color("#8cc63f"))
		s.position = Vector3(cos(i * 1.6) * 0.3, h / 2, sin(i * 1.6) * 0.3)
		g.add_child(s)
	return g


## Village items in team colour. Same set for both teams; colour tells them apart.
func item_mesh(kind: String, team: int) -> Node3D:
	var col: Color = TEAM[team]
	var g := Node3D.new()
	match kind:
		"non-la":
			_add(g, _cyl(0.01, 0.38, 0.3, 16), col, 0.05)
		"gao-dua":
			_add(g, _sphere(0.25), col, 0.1, Vector3(1, 0.6, 1))
			_add(g, _cyl(0.03, 0.03, 0.45), Color("#a0703c"), 0.25).rotation.z = 1
		"trai-buoi":
			_add(g, _sphere(0.25), col, 0.05)
			_add(g, _sphere(0.09), Color("#3fae4f"), 0.3, Vector3(1.4, 0.4, 0.8))
		"con-dieu":
			_add(g, _box(Vector3(0.4, 0.4, 0.06)), col, 0.15).rotation.z = PI / 4
		"am-tra":
			_add(g, _sphere(0.22), col, 0.02, Vector3(1, 0.85, 1))
			_add(g, _cyl(0.03, 0.05, 0.25), col, 0.05).rotation.z = -0.9
			_add(g, _sphere(0.06), Color.WHITE, 0.22)
		_:
			for x in [0.0, 0.2]:
				var shoe := _add(g, _box(Vector3(0.14, 0.08, 0.36)), col, 0.0)
				shoe.position.x = x
	return g


## Original chibi villager: big head, áo bà ba in team colour, nón lá.
func chibi(team: int, is_me: bool) -> Node3D:
	var g := Node3D.new()
	_add(g, _capsule(0.28, 0.9), TEAM[team], 0.6)
	_add(g, _sphere(0.42), Color("#ffd9b0"), 1.35)
	_add(g, _sphere(0.44), Color("#3b2a1e"), 1.42, Vector3(1, 0.7, 1))
	_add(g, _cyl(0.01, 0.7, 0.4, 20), Color("#f3d27a"), 1.85)
	for x in [-0.14, 0.14]:
		_add(g, _sphere(0.06), Color("#222222"), 1.38).position = Vector3(x, 1.38, 0.38)
		_add(g, _capsule(0.09, 0.33), Color("#2b2b3a"), 0.15).position.x = x
	var ring := _add(g, _cyl(0.6, 0.6, 0.02, 24), Color("#ffd54a") if is_me else TEAM[team], 0.12)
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
	m.material_override = _mat(color)
	return m


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.rim_enabled = true
	mat.rim = 0.3
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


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


func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	return c
