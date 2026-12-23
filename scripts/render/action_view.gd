extends "res://scripts/render/yard.gd"
## The yard for Ném còn and Nhảy dây: the còn pole or the long rope, and a big button (or Space) to throw or jump.

var power_bar: ProgressBar
var ball: MeshInstance3D
var target: MeshInstance3D
var arc: Node3D
var shade: Node3D # on the ground under the rope or the ball: where it is, seen from above
var _t := 0.0
var _power := 0.0


func _ready() -> void:
	g = Action.create(game, per_side, level)
	scene()
	match game:
		"nem-con":
			var pole := CylinderMesh.new(); pole.top_radius = 0.12; pole.bottom_radius = 0.16; pole.height = Action.H + 1.5
			mesh(pole, Clay.mat(Color("#9bc25a")), Vector3(0, (Action.H + 1.5) / 2, -Action.D))
			var ring := TorusMesh.new(); ring.inner_radius = 0.5; ring.outer_radius = 0.6
			var rgm := mesh(ring, Clay.mat(Color("#eb4b3d")), Vector3(0, Action.H, -Action.D + 0.15)); rgm.rotation.x = PI / 2
			var paper := CylinderMesh.new(); paper.top_radius = 0.48; paper.bottom_radius = 0.48; paper.height = 0.02
			target = mesh(paper, Clay.mat(Color("#ffd54a")), Vector3(0, Action.H, -Action.D + 0.12)); target.rotation.x = PI / 2
			var b := SphereMesh.new(); b.radius = 0.2; b.height = 0.4; ball = mesh(b, Clay.mat(Color("#eb4b3d")), Vector3.ZERO); shade = Clay.under(ball, self, GRASS); ball.visible = false
		"nhay-day":
			for x in [-5.5, 5.5]:
				var h := Look.person({"outfit": "ba-ba", "shirt": 0x8e5aa8, "hat": "la"}, 3.0, Clay.mat()); Clay.blob(h); h.position = Vector3(x, 0, 0); h.rotation.y = PI / 2 if x < 0 else -PI / 2; add_child(h)
				var ap := Look.player_of(h); if ap: ap.play("interact-right")
			# the rope: a half circle from hand to hand, swung round the line between the two holders
			arc = Node3D.new(); arc.position = Vector3(0, 1.4, 0); add_child(arc)
			var seg := CylinderMesh.new(); seg.top_radius = 0.06; seg.bottom_radius = 0.06; seg.height = 1.0; seg.radial_segments = 6; var rm := Clay.mat(Color("#ff6b3d"))
			for i in 24:
				var at := func(k: int): return Vector3(-cos(PI * k / 24.0) * 5.2, sin(PI * k / 24.0) * 1.3, 0)
				var a: Vector3 = at.call(i); var b: Vector3 = at.call(i + 1); var piece := mesh(seg, rm, (a + b) / 2.0, arc)
				piece.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())) * Basis.from_scale(Vector3(1, a.distance_to(b) + 0.04, 1))
			shade = Clay.under(arc, self, GRASS)
	_hud()


func _hud() -> void:
	add_hud()
	var how := Style.chip(); how.text = HowTo.HINT[game]; how.set_anchors_preset(Control.PRESET_CENTER_TOP); how.position = Vector2(-330, 64); hud.add_child(how)
	var b := Style.button(HowTo.BUTTON[game], _press, true); b.custom_minimum_size = Vector2(200, 90)
	b.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); b.position = Vector2(-100, -130); hud.add_child(b)
	if game == "nem-con":
		power_bar = ProgressBar.new(); power_bar.max_value = 1.0; power_bar.show_percentage = false; power_bar.custom_minimum_size = Vector2(300, 22)
		power_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); power_bar.position = Vector2(-150, -170); hud.add_child(power_bar)
		var mark := ColorRect.new(); mark.color = Color("#ffd54a"); mark.size = Vector2(0.155 * 300, 22); mark.position = Vector2(0.465 * 300, 0); mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.modulate.a = 0.6; power_bar.add_child(mark)
	show_card()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE and not start_by_key(): _press()


func _press() -> void:
	if g.over or not started: return
	var me: Dictionary = g.players[0]
	if game == "nem-con" and Action.current(g).id != "me": return # not your throw yet
	Action.act(g, me, {"power": _power} if game == "nem-con" else {"tap": true})
	if prefs and game != "nem-con": prefs.sfx("step", 0.3)


func _process(dt: float) -> void:
	_t += dt
	var ev := Action.step(g, dt) if started else []
	for e in ev:
		if e == "out:me": status.text = "Bạn bị dây vướng chân rồi!"
	_power = pingpong(_t / 1.8, 1.0) # slow enough to aim
	if power_bar: power_bar.value = _power
	var s: Dictionary = g.s
	match game:
		"nem-con":
			var cur := Action.current(g) if not g.over else {}; var k1 := 0; var k2 := 0
			for p in g.players:
				var c := person(p); var up: bool = not cur.is_empty() and p.id == cur.id
				var x := -1.5 - k1 * 1.4 if p.team == 1 else 1.5 + k2 * 1.4
				if p.team == 1: k1 += 1
				else: k2 += 1
				c.position = Vector3(0 if up else x, 0, 0 if up else 1.5); c.rotation.y = PI
				anim(c, "interact-right" if up and not s.ball.is_empty() else "idle")
			ball.visible = not s.ball.is_empty()
			if ball.visible:
				var b: Dictionary = s.ball; var v: float = 6 + b.power * 10; var f := minf(1.0, b.t / 1.1); var dz: float = Action.D * f * (1.0 if b.hit else 1.08); var tt := dz / (v * cos(1.0))
				ball.position = Vector3(0, maxf(0.2, 1.5 + v * sin(1.0) * tt - 4.9 * tt * tt), -dz)
				target.material_override = Clay.mat(Color("#3fae4f") if b.hit and f >= 1.0 else Color("#ffd54a"))
			if not g.over:
				var hits := func(t): return s.throws.filter(func(x): return x.team == t and x.hit).size()
				var mine: bool = cur.get("id") == "me"
				status.text = "%s · lần %d/3 · trúng: đội bạn %d, đội kia %d" % ["Lượt của BẠN" if mine else ("Đội kia đang ném" if cur.get("team") == 2 else "Bạn cùng đội đang ném"), s.turn / g.players.size() + 1, hits.call(1), hits.call(2)]
				status.add_theme_color_override("font_color", Color("#eb4b3d") if mine else Color("#3b2a1e"))
				power_bar.modulate.a = 1.0 if mine else 0.35
		"nhay-day":
			arc.rotation.x = fmod(s.phase, 1.0) * TAU + PI
			var live: Array = g.players.filter(func(p): return not s.out.get(p.id, false)); var k := 0
			for p in g.players:
				var c := person(p)
				if s.out.get(p.id, false):
					c.position = Vector3((k - (g.players.size() - live.size() - 1) / 2.0) * 1.2, 0, -3); c.rotation.y = 0; anim(c, "idle"); k += 1; continue # watching from behind the rope
				var i := live.find(p); var air: float = s.air.get(p.id, 0.0)
				c.position = Vector3((i - (live.size() - 1) / 2.0) * 1.2, sin(air / Action.JUMP * PI) * 0.9 if air > 0 else 0.0, 0); c.rotation.y = 0
				anim(c, "jump" if air > 0 else "idle")
			if not g.over and not s.out.get("me", false): status.text = "Còn %ds · đã nhảy %d lượt" % [maxi(0, ceili(Action.SECONDS - g.time)), s.jumps]
	if shade: shade.transform = (arc if arc else ball).transform; shade.visible = arc != null or ball.visible
	if arc: aim(Vector3(0, 5, 11), Vector3(0, 1, -2))
	else: aim(Vector3(0, 5.5, 10), Vector3(0, 2.5, -3), [Vector3(0, Action.H + 0.8, -Action.D)])
	just_ended()
