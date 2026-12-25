extends "res://scripts/render/yard.gd"
## The Kéo co yard: a sagging straw rope that tightens as both sides heave, villagers leaning back,
## a "Dô ta" beat ring, breath bar, Ghì (dig in) and mini games that pop up at random to add pull power.

const Tug := preload("res://scripts/games/tug.gd")
const Minis := preload("res://scripts/games/minis.gd")
const MiniPanel := preload("res://scripts/render/minis_panel.gd")
const SEGS := 28
const SLIP := 0.6 # how much further back who slips falls

var me := {}
var segs: Array = []
var ribbon: MeshInstance3D
var meter: Control
var ring: Control
var breath: Control
var role: Label
var pop: Label
var pull_btn: Button
var brace_btn: Button
var panel: PanelContainer
var _shake := 0.0
var _pop_t := 0.0


func _ready() -> void:
	me = g.players[0]
	scene()
	var yard := BoxMesh.new(); yard.size = Vector3(22, 0.02, 4); mesh(yard, Clay.mat(Color("#dcb27c")), Vector3(0, 0.01, 0))
	for x in [-Tug.WIN, 0.0, Tug.WIN]:
		var l := BoxMesh.new(); l.size = Vector3(0.14, 0.03, 3.4); mesh(l, Clay.mat(Color("#ffd54a") if x == 0.0 else Color.WHITE), Vector3(x, 0.03, 0))
	var seg := CylinderMesh.new(); seg.top_radius = 0.06; seg.bottom_radius = 0.06; seg.height = 1.0; seg.radial_segments = 6
	var rm := Clay.mat(Color("#e0b862"))
	for i in SEGS: segs.append(mesh(seg, rm, Vector3.ZERO))
	var rb := BoxMesh.new(); rb.size = Vector3(0.18, 0.55, 0.18); ribbon = mesh(rb, Clay.mat(Color("#eb4b3d")), Vector3.ZERO)
	_hud()


func _hud() -> void:
	meter = Control.new(); meter.custom_minimum_size = Vector2(300, 32); meter.draw.connect(_draw_meter); meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hud.top.add_child(meter)
	hud.hint.text = HowTo.HINT[game]
	buttons(); var line := HFlowContainer.new(); line.alignment = FlowContainer.ALIGNMENT_CENTER; line.mouse_filter = Control.MOUSE_FILTER_IGNORE; low.add_child(line)
	role = Style.chip("%s · thắng mini game: %s" % [Tug.ROLE_NAME[me.role], Tug.BOOST[me.role]], 16); line.add_child(role)
	breath = Control.new(); breath.custom_minimum_size = Vector2(190, 34); breath.draw.connect(_draw_breath); line.add_child(breath)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 10); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; low.add_child(row)
	brace_btn = Style.button("Ghì", func(): pass); brace_btn.custom_minimum_size = Vector2(88, 76); brace_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(brace_btn)
	brace_btn.button_down.connect(func(): Action.act(g, me, {"brace": true}))
	brace_btn.button_up.connect(func(): Action.act(g, me, {"brace": false}))
	pull_btn = Style.button(HowTo.BUTTON[game], _pull, true); pull_btn.custom_minimum_size = Vector2(156, 76); pull_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(pull_btn)
	ring = Control.new(); ring.custom_minimum_size = Vector2(102, 102); ring.draw.connect(_draw_ring); ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.add_child(ring)
	pop = Label.new(); pop.add_theme_font_size_override("font_size", 34); pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.add_theme_color_override("font_outline_color", Color.WHITE); pop.add_theme_constant_override("outline_size", 10); Style.pin(pop, hud, Control.PRESET_CENTER)
	panel = MiniPanel.new(); panel.visible = false; hud.add_child(panel)
	show_card()


func _draw_breath() -> void:
	var r := Rect2(Vector2.ZERO, breath.size); breath.draw_style_box(Style._bar(Color.WHITE, 2), r); var on := maxf(0.0, me.stam)
	breath.draw_style_box(Style._bar(Color("#7ccf6b") if on > 0.25 else Color("#ff8f80")), Rect2(3, 3, maxf(10.0, (r.size.x - 6) * on), r.size.y - 6))
	breath.draw_string(Style.font(800), Vector2(12, 23), "Hơi sức", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.INK)


func _draw_meter() -> void:
	var w := meter.size.x; var h := meter.size.y; var x: float = w / 2.0 + g.s.rope / Tug.WIN * w / 2.0
	meter.draw_rect(Rect2(0, 0, w / 2, h), Color("#2f80ed")); meter.draw_rect(Rect2(w / 2, 0, w / 2, h), Color("#eb4b3d"))
	meter.draw_rect(Rect2(x - 5, -4, 10, h + 8), Color.WHITE); meter.draw_rect(Rect2(0, 0, w, h), Style.INK, false, 3.0)
	meter.draw_string(Style.font(800), Vector2(8, h - 10), "Đội bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
	meter.draw_string(Style.font(800), Vector2(w - 66, h - 10), "Đội kia", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)


func _draw_ring() -> void:
	var c := ring.size / 2.0; var ph: float = fmod(g.s.beat, 1.0); var wide: bool = Tug.quality(g, 1) > 0 and Tug._team_buff(g, 1, "ho")
	ring.draw_circle(c, 22, Color("#3fae4f") if ph < 0.1 or ph > 0.9 else Color(1, 1, 1, 0.8))
	ring.draw_arc(c, 22 + (1.0 - ph) * 26.0, 0, TAU, 40, Color("#ffd54a") if not wide else Color("#3fae4f"), 5.0)
	ring.draw_arc(c, 22, 0, TAU, 40, Style.INK, 3.0)
	ring.draw_string(Style.font(800), c + Vector2(-13, 6), "Dô!", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.INK)


func _pull() -> void:
	if g.over or not started: return
	var e := Action.act(g, me, {"tap": true})
	if e.begins_with("perfect"):
		_say("Chuẩn!", Color("#3fae4f")); _shake = 0.25; _sfx("drop", 0.6)
	elif e.begins_with("good"):
		_say("Được", Color("#2f80ed")); _sfx("step", 0.4)
	elif e.begins_with("off"): _say("Lệch nhịp", Color("#9b7b5a"))
	elif e.begins_with("slip"): _say("Hết hơi, trượt chân!", Color("#eb4b3d"))
	elif me.mini != "": _say("Đang làm mini game", Color("#9b7b5a"))


func _sfx(k: String, v: float) -> void:
	if prefs: prefs.sfx(k, v)


func _say(t: String, c: Color) -> void:
	pop.text = t; pop.add_theme_color_override("font_color", c); _pop_t = 0.8


func _unhandled_key_input(e: InputEvent) -> void:
	if not e is InputEventKey or e.echo or on_foot(e): return
	if e.physical_keycode == KEY_SPACE and e.pressed:
		if start_by_key(): pass
		elif panel.visible: panel.key_tap()
		else: _pull()
	elif e.physical_keycode == KEY_SHIFT:
		Action.act(g, me, {"brace": e.pressed})


func _open_mini(kind: String) -> void:
	var old := panel; panel = MiniPanel.new(); old.get_parent().add_child(panel); old.queue_free()
	panel.start(kind); panel.finished.connect(_mini_done)
	_say(Minis.NAME[kind] + "!", Color("#8e5aa8")); _sfx("page", 0.6)
	for i in 2: await get_tree().process_frame # until its lines have found their width the card is no size to go by
	if panel.visible: _busy_hands(true)


## While you are at a mini game its card has the room of what you pull with.
func _busy_hands(on: bool) -> void: panel.visible = on; low.visible = not on; hud.hint.visible = not on


func at_hand() -> Control: return low if low.visible else panel


func _mini_done(ok: bool) -> void:
	_busy_hands(false)
	Action.act(g, me, {"mini": ok})
	_say("Xong! Chờ mọi người làm xong" if ok else "Chưa được, chờ lượt sau", Color("#3fae4f") if ok else Color("#9b7b5a"))


func furthest(c: Node3D) -> Transform3D: return Transform3D(Basis.from_euler(Vector3(-0.12 - g.s.tension * 0.4 - SLIP, c.rotation.y, 0)), c.position)


var _fell := 0.0
func _process(dt: float) -> void:
	round_it(dt)
	for e in (Action.step(g, dt) if started else []):
		var bits: PackedStringArray = e.split(":")
		if bits[0] == "mini" and bits[1] == "me": _open_mini(bits[2])
		elif e == "freeze":
			hud.say("Cả hai đội dừng kéo, giữ chặt dây: ai cũng làm mini game!")
		elif e == "resume":
			if panel.visible: _busy_hands(false) # time is up for the cards still open
			hud.say("Kéo tiếp!", 1.5)
		elif bits[0] == "boost" and bits[1] == "me":
			_say("Thêm sức! " + Tug.BOOST[me.role], Color("#3fae4f")); _sfx("coin", 0.6)
		elif bits[0] == "boost" and bits[1] != "me":
			var p: Dictionary = g.players.filter(func(o): return o.id == bits[1])[0]
			hud.say(("Bạn cùng đội" if p.team == 1 else "Đội kia") + " thắng mini game: " + Tug.BOOST[p.role], 2.5)
		elif e == "beat" and me.mini == "": _sfx("step", 0.15)
	var s: Dictionary = g.s; var ten: float = s.tension
	# people: leaning back harder as the rope tightens; digging in crouches, a slip sits you down
	var side := {1: 0, 2: 0}; var hands := {}; if g.over: _fell = minf(1.0, _fell + dt * 1.6)
	var fall := _fell * _fell # it is over: they let go, and the rope drops
	for p in g.players:
		var k: int = side[p.team]; side[p.team] += 1; var dir := -1.0 if p.team == 1 else 1.0; var c := person(p)
		var lean := 0.12 + ten * 0.4 + (0.25 if p.brace else 0.0) + (SLIP if p.slip > 0 else 0.0)
		if fall > 0.0: put(c, Vector3(s.rope + dir * (1.7 + k * 1.25), 0.0, 0.45), -PI / 2 * dir)
		else: put(c, Vector3(s.rope + dir * (1.7 + k * 1.25), -0.25 if p.slip > 0 else (-0.08 if p.brace else 0.0), 0.0), -PI / 2 * dir, "holding-both", lean) # face the other team, lean away from it
		if k == 0: hands[p.team] = s.rope + dir * 1.35
	# the rope: tight between the two front pullers, sagging when nobody heaves
	var a: float = hands.get(1, s.rope - 1.4); var b: float = hands.get(2, s.rope + 1.4)
	var sag := lerpf(0.45, 0.04, ten); var pts := []
	for i in SEGS + 1:
		var u := float(i) / SEGS; var x := lerpf(a - 6.0, b + 6.0, u); var y := 0.76 # hand height
		if x > a and x < b:
			var v := (x - a) / (b - a); y -= sag * 4.0 * v * (1.0 - v)
		pts.append(Vector3(x, lerpf(y, 0.07, fall), sin(i * 0.9) * 0.12 * fall))
	for i in SEGS:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[i + 1]; var n: MeshInstance3D = segs[i]
		n.transform = Transform3D(Basis(Quaternion(Vector3.UP, (p1 - p0).normalized())) * Basis.from_scale(Vector3(1, p0.distance_to(p1), 1)), (p0 + p1) / 2.0)
	var mid: float = s.rope; var mv := clampf((mid - a) / maxf(0.01, b - a), 0.0, 1.0)
	ribbon.position = Vector3(mid, lerpf(0.76 - sag * 4.0 * mv * (1.0 - mv) - 0.25, 0.1, fall), 0); ribbon.rotation.z = fall * 1.5
	aim(Vector3(0, 4.2, 10.5), Vector3(0, 1, 0)); _shake = maxf(0.0, _shake - dt); if not about: cam.h_offset += randf_range(-0.04, 0.04) * _shake * 4.0
	_pop_t -= dt; pop.modulate.a = clampf(_pop_t / 0.3, 0.0, 1.0)
	var hold := Tug.paused(g)
	pull_btn.disabled = hold or me.slip > 0; brace_btn.disabled = hold
	pull_btn.text = "Đang giữ dây" if hold else ("Trượt chân…" if me.slip > 0 else (HowTo.BUTTON[game] if not me.brace else "Đang ghì"))
	meter.queue_redraw(); ring.queue_redraw(); breath.queue_redraw()
	if not g.over:
		var buff := " · đang được tăng sức" if Tug._team_buff(g, 1, "keo") or Tug._team_buff(g, 1, "tru") or Tug._team_buff(g, 1, "ho") else ""
		hud.status.text = ("Mini game · còn %ds" % maxi(0, ceili(g.s.pause))) if Tug.paused(g) else "Còn %ds · dây căng %d%%%s" % [ceili(Tug.left(g)), roundi(ten * 100), buff]
	elif just_ended():
		panel.visible = false; meter.visible = false
		_say("Đội bạn thắng!" if g.winner == 1 else "Đội kia thắng" if g.winner == 2 else "Hòa", Color("#3fae4f") if g.winner == 1 else Color("#eb4b3d"))
