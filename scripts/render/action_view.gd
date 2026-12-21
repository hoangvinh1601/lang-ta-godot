extends Node3D
## The yard for Kéo co, Ném còn and Nhảy dây: villagers in team colours (you in red-yellow ring),
## the rope or the còn pole, and a big button (or Space) to pull, throw or jump.

const Action := preload("res://scripts/games/action.gd")
const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Style := preload("res://scripts/ui/style.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
var started := false # the clock waits for Bắt đầu on the how-to card
var _card: PanelContainer
const SHIRT := {1: 0x2f80ed, 2: 0xeb4b3d}
const HOW := {"keo-co": "Bấm Kéo (hoặc phím cách) thật nhanh. Kéo dải đỏ qua vạch 3 m là thắng.",
	"nem-con": "Bấm Ném khi thanh sức ở vạch vàng để còn bay lọt vòng. Mỗi người ném 3 lần.",
	"nhay-day": "Bấm Nhảy (hoặc phím cách) đúng lúc dây quét qua chân. Trượt là bị loại."}

signal done(winner: int, text: String)

var game := "keo-co"
var per_side := 1
var level := 1
var prefs: Node
var g := {}
var people := {}
var hud: Control
var status: Label
var power_bar: ProgressBar
var cam: Camera3D
var rope: Node3D
var ribbon: MeshInstance3D
var ball: MeshInstance3D
var target: MeshInstance3D
var arc: Node3D
var _t := 0.0
var _power := 0.0


func _mat(c: Color, tex := "", tile := 4.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if tex != "":
		m.albedo_texture = load("res://assets/textures/ph/%s.jpg" % tex); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE / tile
	return m


func _mesh(mesh: Mesh, m: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.position = at; parent.add_child(n)
	return n


func _ready() -> void:
	g = Action.create(game, per_side, level)
	var env := Environment.new(); var pano := PanoramaSkyMaterial.new(); pano.panorama = load("res://assets/textures/ph/sky.jpg")
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = pano
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#b8c8a0"); env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#ffe2b8"); sun.light_energy = 0.8; sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = prefs == null or prefs.shadows(); add_child(sun)
	var ground := CylinderMesh.new(); ground.top_radius = 200; ground.bottom_radius = 200; ground.height = 0.2
	_mesh(ground, _mat(Color("#a8e070"), "leafy_grass"), Vector3(0, -0.1, 0))
	cam = Camera3D.new(); cam.fov = 50; add_child(cam)
	match game:
		"keo-co":
			var r := CylinderMesh.new(); r.top_radius = 0.07; r.bottom_radius = 0.07; r.height = 22
			rope = Node3D.new(); add_child(rope)
			var rm := _mesh(r, _mat(Color("#e8c264"), "thatch_roof_angled", 1.0), Vector3(0, 1.0, 0), rope); rm.rotation.z = PI / 2
			var rb := BoxMesh.new(); rb.size = Vector3(0.15, 0.6, 0.15); ribbon = _mesh(rb, _mat(Color("#eb4b3d")), Vector3(0, 0.75, 0), rope)
			for x in [-3.0, 0.0, 3.0]:
				var l := BoxMesh.new(); l.size = Vector3(0.12, 0.02, 3); _mesh(l, _mat(Color("#ffd54a") if x == 0.0 else Color.WHITE), Vector3(x, 0.02, 0))
			cam.position = Vector3(0, 7, 12); cam.look_at(Vector3(0, 0.8, 0))
		"nem-con":
			var pole := CylinderMesh.new(); pole.top_radius = 0.12; pole.bottom_radius = 0.16; pole.height = Action.H + 1.5
			_mesh(pole, _mat(Color("#9bc25a")), Vector3(0, (Action.H + 1.5) / 2, -Action.D))
			var ring := TorusMesh.new(); ring.inner_radius = 0.5; ring.outer_radius = 0.6
			var rgm := _mesh(ring, _mat(Color("#eb4b3d")), Vector3(0, Action.H, -Action.D + 0.15)); rgm.rotation.x = PI / 2
			var paper := CylinderMesh.new(); paper.top_radius = 0.48; paper.bottom_radius = 0.48; paper.height = 0.02
			target = _mesh(paper, _mat(Color("#ffd54a")), Vector3(0, Action.H, -Action.D + 0.12)); target.rotation.x = PI / 2
			var b := SphereMesh.new(); b.radius = 0.2; b.height = 0.4; ball = _mesh(b, _mat(Color("#eb4b3d")), Vector3.ZERO); ball.visible = false
			cam.position = Vector3(0, 6.5, 10); cam.look_at(Vector3(0, 3.5, -3))
		"nhay-day":
			for x in [-5.5, 5.5]:
				var h := Look.person({"outfit": "ba-ba", "shirt": 0x8e5aa8, "hat": "la"}); h.position = Vector3(x, 0, 0); h.rotation.y = PI / 2 if x < 0 else -PI / 2; add_child(h)
				var ap := Look.player_of(h); if ap: ap.play("interact-right")
			# the rope: a half circle from hand to hand, swung round the line between the two holders
			arc = Node3D.new(); arc.position = Vector3(0, 1.4, 0); add_child(arc)
			var seg := CylinderMesh.new(); seg.top_radius = 0.06; seg.bottom_radius = 0.06; seg.height = 1.1; var rm := _mat(Color("#ff6b3d"))
			for i in 16:
				var a := PI * (i + 0.5) / 16.0
				var piece := _mesh(seg, rm, Vector3(-cos(a) * 5.2, sin(a) * 1.3, 0), arc); piece.rotation.z = a - PI / 2.0 + 0.0
				piece.look_at_from_position(piece.position, Vector3(-cos(a + 0.2) * 5.2, sin(a + 0.2) * 1.3, 0), Vector3.FORWARD); piece.rotate_object_local(Vector3.RIGHT, PI / 2)
			cam.position = Vector3(0, 5, 11); cam.look_at(Vector3(0, 1, -2))
	_hud()


func _hud() -> void:
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer := CanvasLayer.new(); add_child(layer); layer.add_child(hud); hud.theme = Style.theme()
	status = Style.chip(); status.position = Vector2(110, 14); hud.add_child(status)
	var how := Style.chip(); how.text = HOW[game]; how.set_anchors_preset(Control.PRESET_CENTER_TOP); how.position = Vector2(-330, 64); hud.add_child(how)
	var label: String = {"keo-co": "Kéo!", "nem-con": "Ném!", "nhay-day": "Nhảy!"}[game]
	var b := Style.button(label, _press, true); b.custom_minimum_size = Vector2(200, 90)
	b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); b.position = Vector2(-100, -130); hud.add_child(b)
	if game == "nem-con":
		power_bar = ProgressBar.new(); power_bar.max_value = 1.0; power_bar.show_percentage = false; power_bar.custom_minimum_size = Vector2(300, 22)
		power_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); power_bar.position = Vector2(-150, -170); hud.add_child(power_bar)
		var mark := ColorRect.new(); mark.color = Color("#ffd54a"); mark.size = Vector2(0.155 * 300, 22); mark.position = Vector2(0.465 * 300, 0); mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.modulate.a = 0.6; power_bar.add_child(mark)
	turn_label = Label.new(); turn_label.add_theme_font_size_override("font_size", 34); turn_label.set_anchors_preset(Control.PRESET_CENTER_TOP); turn_label.position = Vector2(-220, 110)
	turn_label.add_theme_color_override("font_outline_color", Color.WHITE); turn_label.add_theme_constant_override("outline_size", 10); hud.add_child(turn_label)
	_card = HowTo.card(hud, game, func(): started = true)


var turn_label: Label


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		if not started: _card.queue_free(); started = true
		else: _press()


func _press() -> void:
	if g.over or not started: return
	var me: Dictionary = g.players[0]
	if game == "nem-con" and Action.current(g).id != "me": return # not your throw yet
	Action.act(g, me, {"power": _power} if game == "nem-con" else {"tap": true})
	if prefs and game != "nem-con": prefs.sfx("step", 0.3)


func _person(p: Dictionary) -> Node3D:
	if not people.has(p.id):
		var look := Avatar.load_saved() if p.id == "me" else {"outfit": "ba-lo", "shirt": SHIRT[p.team], "hat": "none", "variant": p.id.hash()}
		var c := Look.person(look); add_child(c); people[p.id] = c
		if p.id == "me":
			var r := TorusMesh.new(); r.inner_radius = 0.62; r.outer_radius = 0.8; var rm := _mesh(r, _mat(Color("#ffd54a")), Vector3(0, 0.04, 0), c); rm.scale.y = 0.1
	return people[p.id]


func _anim(c: Node3D, want: String) -> void:
	var ap := Look.player_of(c)
	if ap and ap.current_animation != want and ap.has_animation(want): ap.play(want, 0.2)


func _process(dt: float) -> void:
	_t += dt
	var ev := Action.step(g, dt) if started else []
	for e in ev:
		if e == "out:me": status.text = "Bạn bị dây vướng chân rồi!"
	_power = pingpong(_t / 1.8, 1.0) # slow enough to aim
	if power_bar: power_bar.value = _power
	var s: Dictionary = g.s
	match game:
		"keo-co":
			rope.position.x = s.rope
			var side := {1: 0, 2: 0}
			for p in g.players:
				var k: int = side[p.team]; side[p.team] += 1; var dir := -1.0 if p.team == 1 else 1.0; var c := _person(p)
				c.position = Vector3(s.rope + dir * (1.6 + k * 1.3), 0, 0); c.rotation = Vector3(0, PI / 2 if dir > 0 else -PI / 2, 0)
				c.rotation.z = dir * 0.2; _anim(c, "holding-both")
			status.text = "Còn %ds · dải đỏ nghiêng %.1f m về phía %s" % [maxi(0, ceili(Action.SECONDS[game] - g.time)), absf(s.rope), "đội bạn" if s.rope < 0 else "đội kia"] if not g.over else status.text
		"nem-con":
			var cur := Action.current(g) if not g.over else {}; var k1 := 0; var k2 := 0
			for p in g.players:
				var c := _person(p); var up: bool = not cur.is_empty() and p.id == cur.id
				var x := -1.5 - k1 * 1.4 if p.team == 1 else 1.5 + k2 * 1.4
				if p.team == 1: k1 += 1
				else: k2 += 1
				c.position = Vector3(0 if up else x, 0, 0 if up else 1.5); c.rotation.y = PI
				_anim(c, "interact-right" if up and not s.ball.is_empty() else "idle")
			ball.visible = not s.ball.is_empty()
			if ball.visible:
				var b: Dictionary = s.ball; var v: float = 6 + b.power * 10; var f := minf(1.0, b.t / 1.1); var dz: float = Action.D * f * (1.0 if b.hit else 1.08); var tt := dz / (v * cos(1.0))
				ball.position = Vector3(0, maxf(0.2, 1.5 + v * sin(1.0) * tt - 4.9 * tt * tt), -dz)
				target.material_override.albedo_color = Color("#3fae4f") if b.hit and f >= 1.0 else Color("#ffd54a")
			if not g.over:
				var hits := func(t): return s.throws.filter(func(x): return x.team == t and x.hit).size()
				status.text = "Lần %d/3 · trúng: đội bạn %d, đội kia %d" % [s.turn / g.players.size() + 1, hits.call(1), hits.call(2)]
				var mine: bool = cur.get("id") == "me"
				turn_label.text = "Lượt của BẠN: ném!" if mine else ("Đội kia đang ném" if cur.get("team") == 2 else "Bạn cùng đội đang ném")
				turn_label.add_theme_color_override("font_color", Color("#eb4b3d") if mine else Color("#3b2a1e"))
				if power_bar: power_bar.modulate.a = 1.0 if mine else 0.35
			elif turn_label: turn_label.text = ""
		"nhay-day":
			arc.rotation.x = fmod(s.phase, 1.0) * TAU + PI
			var live: Array = g.players.filter(func(p): return not s.out.get(p.id, false)); var k := 0
			for p in g.players:
				var c := _person(p)
				if s.out.get(p.id, false):
					c.position = Vector3(-7 + (p.team - 1) * 14, 0, 3 + k * 0.3); _anim(c, "idle"); k += 1; continue
				var i := live.find(p); var air: float = s.air.get(p.id, 0.0)
				c.position = Vector3((i - (live.size() - 1) / 2.0) * 1.2, sin((0.45 - air) / 0.45 * PI) * 0.9 if air > 0 else 0.0, 0); c.rotation.y = 0
				_anim(c, "jump" if air > 0 else "idle")
			if not g.over and not s.out.get("me", false): status.text = "Còn %ds · đã nhảy %d lượt" % [maxi(0, ceili(Action.SECONDS[game] - g.time)), s.jumps]
	if g.over and not has_meta("ended"):
		set_meta("ended", true)
		var text := "Đội bạn thắng!" if g.winner == 1 else ("Đội kia thắng" if g.winner == 2 else "Hoà")
		status.text = text; done.emit(g.winner, text)
