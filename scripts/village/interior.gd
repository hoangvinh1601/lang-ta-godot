extends Node3D
## Inside your house: the same room, furniture and clay as the web build (src/render/interior3d.js).
## build(decor) refills the slots; the camera turns slowly round the room.

const Clay := preload("res://scripts/render/clay.gd")
const WOOD := Color("#8a5a2b")
const DARK := Color("#5a3519")
const SLOT_AT := {"giua": [0.0, 0.0, 0.3, 0.0], "goc-trai": [-2.6, 0.0, 1.2, PI / 2], "goc-phai": [2.9, 0.0, 1.8, 0.0],
	"tuong-sau": [0.0, 0.0, -2.4, 0.0], "tuong-trai": [-3.45, 1.9, -0.6, PI / 2], "ban": [0.4, 0.91, 0.3, 0.0]}

var placed: Node3D
var cam: Camera3D
var _t := 0.0


func _box(p: Node3D, size: Vector3, m: Material, at: Vector3, ry := 0.0) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size; return _put(p, b, m, at, ry)


func _cyl(p: Node3D, top: float, bottom: float, h: float, m: Material, at: Vector3, seg := 12) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bottom; c.height = h; c.radial_segments = seg; return _put(p, c, m, at)


func _ball(p: Node3D, r: float, m: Material, at: Vector3) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; s.radial_segments = 12; s.rings = 8; return _put(p, s, m, at)


func _put(p: Node3D, mesh: Mesh, m: Material, at: Vector3, ry := 0.0) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.position = at; n.rotation.y = ry; p.add_child(n); return n


func _ready() -> void:
	var env: Environment = Clay.light(self, null).env; env.background_mode = Environment.BG_COLOR; env.background_color = Color("#f6ead2")
	_box(self, Vector3(7, 0.1, 5.4), Clay.mat(Color("#c4522f")), Vector3(0, -0.05, 0)) # gạch tàu floor
	var wall := Clay.mat(Color("#f6e2b8")); var low := Clay.mat(Color("#8a5a2b")) # lime-washed walls over a plank skirting
	_box(self, Vector3(7, 3, 0.15), wall, Vector3(0, 1.5, -2.75))
	_box(self, Vector3(0.15, 3, 5.4), wall, Vector3(-3.55, 1.5, 0))
	_box(self, Vector3(0.15, 3, 5.4), wall, Vector3(3.55, 1.5, 0))
	_box(self, Vector3(7, 0.8, 0.17), low, Vector3(0, 0.4, -2.74))
	_box(self, Vector3(0.17, 0.8, 5.4), low, Vector3(-3.54, 0.4, 0))
	_box(self, Vector3(0.17, 0.8, 5.4), low, Vector3(3.54, 0.4, 0))
	for x in [-3.4, 3.4]: _box(self, Vector3(0.2, 3.2, 0.2), Clay.mat(DARK), Vector3(x, 1.6, -2.6)) # wooden posts
	_box(self, Vector3(7.2, 0.18, 0.18), Clay.mat(DARK), Vector3(0, 3.0, -2.6))
	# the window: blue sky behind wooden bars, and the door on the right wall
	_box(self, Vector3(1.2, 0.9, 0.05), Clay.mat(Color("#9fd8ff")), Vector3(2, 1.9, -2.66))
	for i in 5: _box(self, Vector3(0.05, 0.9, 0.08), Clay.mat(WOOD), Vector3(1.5 + i * 0.25, 1.9, -2.62))
	_box(self, Vector3(1.1, 2.1, 0.06), Clay.mat(WOOD), Vector3(3.47, 1.05, 1.2), PI / 2)
	placed = Node3D.new(); add_child(placed)
	cam = Camera3D.new(); cam.fov = 50; add_child(cam)
	if _pending != null: build(_pending)


var _pending = null


func build(decor: Dictionary) -> void:
	if placed == null: _pending = decor; return
	for c in placed.get_children(): c.queue_free()
	for slot in decor:
		if not SLOT_AT.has(slot): continue
		var o := furniture(str(decor[slot]))
		if o == null: continue
		var a: Array = SLOT_AT[slot]
		o.position = Vector3(a[0], 0.0 if slot == "ban" and not decor.has("giua") else a[1], a[2]); o.rotation.y = a[3]; placed.add_child(o)


func furniture(item: String) -> Node3D:
	var g := Node3D.new(); var wood := Clay.mat(WOOD); var dark := Clay.mat(DARK)
	match item:
		"ban-ghe":
			_box(g, Vector3(1.8, 0.12, 1.1), Clay.mat(Color("#9a6a3a")), Vector3(0, 0.85, 0))
			for p in [[-0.8, -0.45], [0.8, -0.45], [-0.8, 0.45], [0.8, 0.45]]: _cyl(g, 0.05, 0.05, 0.8, wood, Vector3(p[0], 0.4, p[1]), 6)
			for x in [-1.3, 1.3]:
				_box(g, Vector3(0.55, 0.08, 0.55), wood, Vector3(x, 0.5, 0))
				for d in [[-0.22, -0.22], [0.22, -0.22], [-0.22, 0.22], [0.22, 0.22]]: _cyl(g, 0.04, 0.04, 0.5, dark, Vector3(x + d[0], 0.25, d[1]), 6)
				_box(g, Vector3(0.08, 0.6, 0.55), wood, Vector3(x + (-0.25 if x < 0 else 0.25), 0.8, 0))
		"chong-tre":
			var bam := Clay.mat(Color("#b0934a"))
			for i in 9: _cyl(g, 0.07, 0.07, 2.2, bam, Vector3(0, 0.5, -0.6 + i * 0.15), 8).rotation.z = PI / 2
			for p in [[-1, -0.6], [1, -0.6], [-1, 0.6], [1, 0.6]]: _cyl(g, 0.06, 0.06, 0.5, Clay.mat(Color("#a8923f")), Vector3(p[0], 0.25, p[1]), 6)
		"ban-tho":
			_box(g, Vector3(1.8, 1.1, 0.7), Clay.mat(Color("#7a2f1f")), Vector3(0, 0.55, 0))
			_box(g, Vector3(1.9, 0.08, 0.8), Clay.mat(Color("#c0392b")), Vector3(0, 1.14, 0))
			var gold := Clay.mat(Color("#d4af37"))
			_cyl(g, 0.14, 0.18, 0.25, gold, Vector3(0, 1.3, 0))
			for x in [-0.6, 0.6]: _cyl(g, 0.05, 0.05, 0.5, gold, Vector3(x, 1.4, 0), 8)
			for x in [-0.3, 0.3]: _ball(g, 0.12, Clay.mat(Color("#ff8c1a")), Vector3(x, 1.3, 0.15))
		"tranh-dong-ho": # a framed folk picture: a pig and a lotus, drawn into a small image
			_box(g, Vector3(1.5, 1.15, 0.06), Clay.mat(Color("#7a1d16")), Vector3.ZERO)
			var pic := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(1.35, 1.0); pic.mesh = q; pic.position.z = 0.04
			var pm := StandardMaterial3D.new(); pm.albedo_texture = ImageTexture.create_from_image(_dong_ho()); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pic.material_override = pm; g.add_child(pic)
		"binh-hoa":
			_cyl(g, 0.18, 0.25, 0.6, Clay.mat(Color("#2f80ed")), Vector3(0, 0.3, 0), 14)
			for i in 3:
				_cyl(g, 0.02, 0.02, 0.6, Clay.mat(Color("#3fae4f")), Vector3((i - 1) * 0.12, 0.85, 0), 5)
				_ball(g, 0.13, Clay.mat(Color("#ff8fb1")), Vector3((i - 1) * 0.12, 1.18, 0))
		"den-dau":
			_cyl(g, 0.12, 0.16, 0.12, Clay.mat(Color("#d4af37")), Vector3(0, 0.06, 0))
			var glass := StandardMaterial3D.new(); glass.albedo_color = Color("#ffe0a0"); glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED # it glows
			_ball(g, 0.14, glass, Vector3(0, 0.25, 0))
			_cyl(g, 0.05, 0.08, 0.25, Clay.mat(Color.WHITE), Vector3(0, 0.45, 0), 10)
		_:
			return null
	return g


static func _dong_ho() -> Image:
	var im := Image.create(128, 96, false, Image.FORMAT_RGB8); im.fill(Color("#f4e3c1"))
	for y in 96:
		for x in 128:
			if pow((x - 55) / 35.0, 2) + pow((y - 60) / 21.0, 2) < 1.0: im.set_pixel(x, y, Color("#2b2b2b"))
			for s in [[45, 52], [65, 65], [55, 60]]:
				if Vector2(x - s[0], y - s[1]).length() < 5: im.set_pixel(x, y, Color("#f4e3c1"))
			if Vector2(x - 100, y - 30).length() < 13: im.set_pixel(x, y, Color("#c0392b"))
			if x >= 98 and x <= 102 and y > 42 and y < 72: im.set_pixel(x, y, Color("#3fae4f"))
	return im


func _process(dt: float) -> void:
	_t += dt * 0.15
	cam.position = Vector3(sin(_t) * 2.2, 4.4, 6.0 + cos(_t) * 0.4); cam.look_at(Vector3(0, 0.8, -0.4))
