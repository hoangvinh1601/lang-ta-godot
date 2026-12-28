extends "res://scripts/render/yard.gd"
## The yard for Ném còn and Nhảy dây: the còn pole or the long rope, and a big button (or Space) to throw or jump.

var power_bar: Control
var button: Button
var zone := through()
var ball: MeshInstance3D
var target: MeshInstance3D
var arc: Node3D
var shade: Node3D # on the ground under the rope or the ball: where it is, seen from above
var _t := 0.0
var _power := 0.0


func _ready() -> void:
	scene()
	match game:
		"nem-con":
			var pole := CylinderMesh.new(); pole.top_radius = 0.12; pole.bottom_radius = 0.16; pole.height = Action.H + 1.5
			mesh(pole, Clay.mat(Color("#9bc25a")), Vector3(0, (Action.H + 1.5) / 2, -Action.D))
			var ring := TorusMesh.new(); ring.inner_radius = 0.5; ring.outer_radius = 0.6
			var rgm := mesh(ring, Clay.mat(Color("#eb4b3d")), Vector3(0, Action.H, -Action.D + 0.15)); rgm.rotation.x = PI / 2
			var paper := CylinderMesh.new(); paper.top_radius = 0.48; paper.bottom_radius = 0.48; paper.height = 0.02
			target = mesh(paper, Clay.mat(Color("#fff3d0")), Vector3(0, Action.H, -Action.D + 0.12)); target.rotation.x = PI / 2
			var b := SphereMesh.new(); b.radius = 0.3; b.height = 0.6; ball = mesh(b, Clay.mat(Color("#ffe14a")), Vector3.ZERO) # yellow, with a long tail: against the red roof behind it and against the sky
			for i in 5: var a := i * TAU / 5; var tail := BoxMesh.new(); tail.size = Vector3(0.1, 1.1, 0.03); mesh(tail, Clay.mat([Color.WHITE, Color("#3fae4f"), Color("#2f80ed"), Color("#ff8fb1"), Color.WHITE][i]), Vector3(cos(a) * 0.12, -0.75, sin(a) * 0.12), ball).rotation = Vector3(sin(a) * -0.15, 0, cos(a) * 0.15)
			shade = Clay.under(ball, self, SAND); ball.visible = false
		"nhay-day":
			for side in [-1.0, 1.0]:
				var h := Look.person({"outfit": "ba-ba", "shirt": 0x8e5aa8, "hat": "la"}, 3.0, Clay.mat()); Clay.blob(h); h.position.x = side * _reach(); h.rotation.y = -side * PI / 2; add_child(h); people["day%d" % side] = h
				var ap := Look.player_of(h); if ap: ap.play("interact-right")
			# the rope: a half circle from hand to hand, swung round the line between the two holders
			arc = Node3D.new(); arc.position = Vector3(0, 1.4, 0); arc.scale.x = (_reach() - 0.3) / 5.2; add_child(arc)
			var seg := CylinderMesh.new(); seg.top_radius = 0.06; seg.bottom_radius = 0.06; seg.height = 1.0; seg.radial_segments = 6; var rm := Clay.mat(Color("#ff6b3d"))
			for i in 24:
				var at := func(k: int): return Vector3(-cos(PI * k / 24.0) * 5.2, sin(PI * k / 24.0) * 1.3, 0)
				var a: Vector3 = at.call(i); var b: Vector3 = at.call(i + 1); var piece := mesh(seg, rm, (a + b) / 2.0, arc)
				piece.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())) * Basis.from_scale(Vector3(1, a.distance_to(b) + 0.04, 1))
			shade = Clay.under(arc, self, SAND)
	_hud()


## From the middle to who turns the rope: it is as long as the row of players needs.
func _reach() -> float: return 2.2 + 0.45 * g.players.size()


## The powers whose throw goes through the ring, asked of the rules.
static func through() -> Array:
	var hits := range(201).map(func(i): return i / 200.0).filter(func(p): return absf(Action.throw_height(p) - Action.H) < Action.HIT)
	return [hits[0], hits[-1]]


func _hud() -> void:
	buttons()
	if game == "nem-con": # the strength bar, with the part that goes through the ring
		power_bar = Control.new(); power_bar.custom_minimum_size = Vector2(320, 34); power_bar.draw.connect(func(): Style.swing(power_bar, _power, zone)); low.add_child(power_bar)
	button = Style.button(HowTo.BUTTON[game], _press, true); button.custom_minimum_size = Vector2(200, 76); button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; button.add_theme_font_size_override("font_size", 26); low.add_child(button)
	hud.hint.text = HowTo.HINT[game]; show_card()


func _unhandled_key_input(e: InputEvent) -> void:
	if not on_foot(e) and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE and not start_by_key(): _press()


func _press() -> void:
	if g.over or not started: return
	var me: Dictionary = g.players[0]
	if game == "nem-con" and Action.current(g).id != "me": return # not your throw yet
	Action.act(g, me, {"power": _power} if game == "nem-con" else {"tap": true})
	if prefs and game != "nem-con": prefs.sfx("step", 0.3)


func _process(dt: float) -> void:
	_t += dt; round_it(dt)
	var ev := Action.step(g, dt) if started else []
	for e in ev:
		var bits: PackedStringArray = e.split(":"); if bits[1] != "me": continue
		if bits[0] == "out": hud.say("Vấp dây: nhảy sớm quá, chân chạm đất trước khi dây tới" if bits[2] == "early" else "Vấp dây: chưa kịp nhảy, bấm lúc nút sáng")
		elif bits[0] == "trip": hud.say("Vấp dây, còn %s mạng: %s, bấm lúc nút sáng nha" % [bits[3], "bạn nhảy sớm quá" if bits[2] == "early" else "bạn nhảy trễ quá"])
		elif bits[0] == "throw": hud.say({"hit": "Trúng rồi!", "high": "Mạnh tay quá, còn bay qua vòng", "low": "Nhẹ tay quá, còn chưa tới vòng"}[bits[2]])
	_power = pingpong(_t / 1.8, 1.0) # slow enough to aim
	if power_bar: power_bar.queue_redraw()
	var s: Dictionary = g.s
	match game:
		"nem-con":
			var cur := Action.current(g) if not g.over else {}; var k1 := 0; var k2 := 0
			for p in g.players:
				var c := person(p); var turn: bool = not cur.is_empty() and p.id == cur.id
				var x := -1.5 - k1 * 1.4 if p.team == 1 else 1.5 + k2 * 1.4
				if p.team == 1: k1 += 1
				else: k2 += 1
				put(c, Vector3(0 if turn else x, 0, 0 if turn else 1.5), PI, "interact-right" if turn and not s.ball.is_empty() else "idle")
			ball.visible = not s.ball.is_empty()
			if ball.visible:
				var b: Dictionary = s.ball; var v: float = 6 + b.power * 10; var f := minf(1.0, b.t / Action.FLIGHT); var dz: float = Action.D * f * (1.0 if b.hit else 1.08); var tt := dz / (v * cos(1.0))
				ball.position = Vector3(0, maxf(0.2, 1.5 + v * sin(1.0) * tt - 4.9 * tt * tt), -dz); ball.rotation.x = atan2(v * sin(1.0) - 9.8 * tt, v * cos(1.0)) - PI / 2
			target.material_override = Clay.mat(Color("#3fae4f") if ball.visible and s.ball.hit and s.ball.t >= Action.FLIGHT else Color("#fff3d0"))
			if not g.over:
				var hits := func(t): return s.throws.filter(func(x): return x.team == t and x.hit).size()
				var mine: bool = cur.get("id") == "me" and s.ball.is_empty()
				hud.status.text = "%s · lần %d/3 · trúng: Xanh %d, Đỏ %d" % ["Lượt của BẠN" if mine else "Bạn vừa ném" if cur.id == "me" else "Đội kia đang ném" if cur.team == 2 else "Bạn cùng đội đang ném", s.turn / g.players.size() + 1, hits.call(1), hits.call(2)]
				hud.status.add_theme_color_override("font_color", Color("#2f80ed") if mine else Style.INK)
				if not about: hud.hint.visible = mine or loose
				power_bar.modulate.a = 1.0 if mine else 0.35; button.disabled = not mine
		"nhay-day":
			arc.rotation.x = fposmod(s.phase, 1.0) * TAU + PI
			var live: Array = g.players.filter(func(p): return not s.out.get(p.id, false)); var k := 0
			for p in g.players:
				var c := person(p)
				if s.out.get(p.id, false):
					put(c, Vector3((k - (g.players.size() - live.size() - 1) / 2.0) * 1.2, 0, -3), 0.0, "clap"); k += 1; continue # watching from behind the rope
				var i := live.find(p); var air: float = s.air.get(p.id, 0.0)
				put(c, Vector3((i - (live.size() - 1) / 2.0) * 1.2, sin(air / Action.JUMP * PI) * 0.9 if air > 0 else 0.0, 0), 0.0, "jump" if air > 0 else "idle")
			if not g.over: hud.status.text = "Còn %ds · vòng %d%s" % [maxi(0, ceili(Action.SECONDS - g.time)), s.jumps, " · bạn bị loại rồi" if s.out.has("me") else " · bạn còn %d mạng" % (Action.LIVES - s.trips.get("me", 0)) if level == 1 else ""]
	if shade: shade.transform = (arc if arc else ball).transform; shade.visible = arc != null or ball.visible
	if game == "nhay-day": button.visible = not s.out.has("me"); button.modulate = Color("#b6ff8f") if Action.jump_now(g) else Color.WHITE # lit: a press now clears the rope
	if arc: aim(Vector3(0, 5, 11), Vector3(0, 1, -2))
	else: aim(Vector3(0, 5.5, 10), Vector3(0, 2.5, -3), [Vector3(0, Action.H + 0.8, -Action.D)])
	just_ended()
