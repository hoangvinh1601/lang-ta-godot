extends "res://scripts/render/yard.gd"
## The Kéo co yard: a sagging straw rope that tightens as both sides heave, villagers leaning back, and a bar with a dot that runs
## into the green in time with the "Dô ta" beat, when you press; praise, and what a mini game won you, right over that bar, where your eyes are.
## Only what this match is made of is there to see: breath and Ghì (dig in) come later (games/tug.gd).

const Tug := preload("res://scripts/games/tug.gd")
const MiniPanel := preload("res://scripts/render/minis_panel.gd")
const SEGS := 28
const SLIP := 0.6 # how much further back who slips falls

var me := {}
var segs: Array = []
var ribbon: MeshInstance3D
var meter: Control
var lane: Control
var breath: Control
var pop: Label
var pull_btn: Button
var brace_btn: Button
var panel: PanelContainer
var _shake := 0.0
var _pop_t := 0.0
var _mark := NAN     # where in the beat your last pull fell, and whether that was in the green
var _good := false
var _offs := 0       # pulls that went wrong, one after the other
var _guide := ""; var _guide_t := 0.0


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
	meter = Control.new(); hud.resized.connect(_shape); _shape(); meter.draw.connect(_draw_meter); meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER; hud.top.add_child(meter)
	buttons(); lane = Control.new(); lane.custom_minimum_size = Vector2(300, 36); lane.draw.connect(_draw_lane); lane.mouse_filter = Control.MOUSE_FILTER_IGNORE; low.add_child(lane)
	breath = Control.new(); breath.custom_minimum_size = Vector2(190, 30); breath.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; breath.draw.connect(_draw_breath); low.add_child(breath)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 10); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; low.add_child(row)
	brace_btn = Style.button("Ghì", func(): pass); brace_btn.custom_minimum_size = Vector2(88, 76); row.add_child(brace_btn)
	brace_btn.button_down.connect(func(): Action.act(g, me, {"brace": true}))
	brace_btn.button_up.connect(func(): Action.act(g, me, {"brace": false}))
	pull_btn = Style.button(HowTo.BUTTON[game], func(): pass, true); pull_btn.button_down.connect(_pull); pull_btn.custom_minimum_size = Vector2(190, 76); pull_btn.add_theme_font_size_override("font_size", 26); row.add_child(pull_btn) # as the finger comes down: on the beat, not when it lets go
	breath.visible = Tug.has_breath(g); brace_btn.visible = Tug.has_breath(g)
	pop = Style.chip("", 26); lane.add_child(pop); pop.resized.connect(func(): pop.position = Vector2((lane.size.x - pop.size.x) / 2.0, -pop.size.y - 8.0))
	panel = MiniPanel.new(); panel.visible = false; hud.add_child(panel)
	show_card()


func _shape() -> void: meter.custom_minimum_size = Vector2(clampf(hud.size.x - 90.0, 0.0, 360.0), 30)


func _draw_breath() -> void:
	var r := Rect2(Vector2.ZERO, breath.size); breath.draw_style_box(Style._bar(Color.WHITE, 2), r); var on := maxf(0.0, me.stam)
	breath.draw_style_box(Style._bar(Color("#7ccf6b") if on > 0.25 else Color("#ff8f80")), Rect2(3, 3, maxf(10.0, (r.size.x - 6) * on), r.size.y - 6))
	breath.draw_string(Style.font(800), Vector2(12, 21), "Hơi sức", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.INK)


const NAME_W := 74.0 # the mark runs between the names, never over them
func _draw_meter() -> void:
	var w := meter.size.x; var h := meter.size.y; var run := w - 2.0 * NAME_W - 12.0; var x: float = w / 2.0 + g.s.rope / Tug.WIN * run / 2.0
	meter.draw_rect(Rect2(0, 0, w / 2, h), Color("#9cc6fb")); meter.draw_rect(Rect2(w / 2, 0, w / 2, h), Color("#f9aea6")); meter.draw_rect(Rect2(0, 0, NAME_W, h), Color("#2f80ed")); meter.draw_rect(Rect2(w - NAME_W, 0, NAME_W, h), Color("#eb4b3d"))
	meter.draw_rect(Rect2(0, 0, w, h), Style.INK, false, 3.0); meter.draw_rect(Rect2(x - 6, -4, 12, h + 8), Style.INK); meter.draw_rect(Rect2(x - 4, -2, 8, h + 4), Color.WHITE)
	for e in [["Đội bạn", 0.0], ["Đội kia", w - NAME_W]]: meter.draw_string(Style.font(800), Vector2(e[1], h - 9), e[0], HORIZONTAL_ALIGNMENT_CENTER, NAME_W, 15, Color.WHITE)


func _green() -> bool: var ph := fposmod(g.s.beat, 1.0); return minf(ph, 1.0 - ph) < Tug.beat_of(g).good and not Tug.paused(g)


func _draw_lane() -> void:
	var w := lane.size.x; var h := lane.size.y; var B := Tug.beat_of(g); if _strong(): lane.draw_style_box(Style._bar(Color("#ffc21a")), Rect2(-7, -7, w + 14, h + 14))
	lane.draw_style_box(Style._bar(Color("#fffdf5"), 3), Rect2(0, 0, w, h))
	for z in [[B.good, Color("#9be07f")], [B.best, Color("#3fae4f")]]: lane.draw_rect(Rect2(w * (0.5 - z[0]), 3, w * z[0] * 2.0, h - 6), z[1])
	if not is_nan(_mark): lane.draw_rect(Rect2(clampf(0.5 + _mark, 0.01, 0.99) * w - 3, 3, 6, h - 6), Color("#14521f") if _good else Color("#eb4b3d"))
	var at := Vector2(clampf(fposmod(g.s.beat + 0.5, 1.0) * w, 14, w - 14), h / 2.0); lane.draw_circle(at, 13, Style.INK); lane.draw_circle(at, 10, Color.WHITE if _green() else Color("#ff8f1f"))


## A line over the bar for a while: words only when it keeps going wrong, or the bar itself says enough.
func _lead(text: String, seconds := 2.2) -> void: _guide = text; _guide_t = seconds


func _pull() -> void:
	if g.over or not started: return
	var was: int = g.s.ready; var how := Action.act(g, me, {"tap": true}); if how == "": return
	if how == "slip": _say("Trượt chân!", Color("#eb4b3d")); _lead("Hết hơi rồi: giữ Ghì để lấy hơi", 3.0); return
	_mark = me.at; _good = how in ["perfect", "good"]; _offs = 0 if _good else _offs + 1
	if _good: _say("Chuẩn!" if how == "perfect" else "Được!", Color("#2f9a40") if how == "perfect" else Color("#2f80ed")); _shake = 0.25 if how == "perfect" else 0.0; _sfx("drop", 0.6); _guide_t = 0.0
	elif how == "twice":
		if _offs > 2: _lead("Mỗi nhịp chỉ bấm một lần, chờ chấm quay lại")
	elif _offs > 1: _lead("Hơi sớm: chờ chấm vào ô xanh" if me.at < 0.0 else "Hơi trễ: bấm sớm hơn một chút")
	if was > 0 and g.s.ready <= 0: _go()


func _strong() -> bool: return me.buff > 0.0 and not Tug.paused(g) and not g.over ## what the mini game won you: golden for as long as it lasts


func _go() -> void: _say("Dô ta! Kéo!", Color("#eb4b3d"))


func _sfx(k: String, v: float) -> void:
	if prefs: prefs.sfx(k, v)


func _say(t: String, c: Color, seconds := 0.8) -> void:
	pop.text = t; pop.reset_size(); pop.add_theme_color_override("font_color", c); _pop_t = seconds


func _unhandled_key_input(e: InputEvent) -> void:
	if not e is InputEventKey or e.echo or on_foot(e): return
	if e.physical_keycode == KEY_SPACE and e.pressed:
		if start_by_key(): pass
		elif panel.visible: panel.tie()
		else: _pull()
	elif e.physical_keycode == KEY_SHIFT:
		Action.act(g, me, {"brace": e.pressed})


func _open_mini(kind: String) -> void:
	var old := panel; panel = MiniPanel.new(); old.get_parent().add_child(panel); old.queue_free()
	panel.sound = _sfx; panel.start(kind, 1 if first else level); panel.finished.connect(_mini_done); panel.touched.connect(func(): Action.act(g, me, {"go": true})); _sfx("page", 0.6)
	for i in 2: await get_tree().process_frame # until its lines have found their width the card is no size to go by
	if panel.visible: _busy_hands(true)


## While you are at a mini game its card has the room of what you pull with.
func _busy_hands(on: bool) -> void: panel.visible = on; low.visible = not on


func at_hand() -> Control: return low if low.visible else panel


func _mini_done(ok: bool) -> void:
	_busy_hands(false)
	Action.act(g, me, {"mini": ok})


func furthest(c: Node3D) -> Transform3D: return Transform3D(Basis.from_euler(Vector3(-0.12 - g.s.tension * 0.4 - SLIP, c.rotation.y, 0)), c.position)


var _fell := 0.0; var _soon := 0
func _process(dt: float) -> void:
	round_it(dt); var was: int = g.s.ready
	for e in (Action.step(g, dt) if started else []):
		var bits: PackedStringArray = e.split(":")
		if bits[0] == "mini" and bits[1] == "me": _open_mini(bits[2])
		elif e == "freeze":
			hud.say("Nghỉ kéo: ai cũng làm mini game, xong thì được thêm sức", INF)
		elif e == "resume":
			if panel.visible: _busy_hands(false) # time is up for the cards still open
			hud.say("Kéo tiếp!", 1.5)
		elif bits[0] == "boost" and bits[1] == "me":
			_say("Thêm sức! " + Tug.BOOST[me.role], Color("#3fae4f")); _sfx("coin", 0.6)
		elif bits[0] == "boost" and bits[1] != "me":
			var p: Dictionary = g.players.filter(func(o): return o.id == bits[1])[0]
			hud.say(("Bạn cùng đội" if p.team == 1 else "Đội kia") + " thắng mini game: " + Tug.BOOST[p.role], 2.5)
		elif e == "beat" and me.mini == "": _sfx("drum", 0.35)
	if was > 0 and g.s.ready <= 0: _go()
	var soon := Tug.soon(g.s) if started and not g.over else 0
	if soon != _soon: _soon = soon; if soon: hud.say("Mini game sau %d giây: làm xong thì đội bạn thêm sức" % soon, INF); _sfx("drum", 0.6)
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
	_pop_t -= dt; if _strong() and _pop_t <= 0.0: _say("Đang được thêm sức: %d giây" % ceili(me.buff), Color("#8a5a00"), 0.3)
	pop.modulate.a = clampf(_pop_t / 0.3, 0.0, 1.0)
	var hold := Tug.paused(g)
	pull_btn.disabled = hold or me.slip > 0; brace_btn.disabled = hold
	pull_btn.text = "Đang giữ dây" if hold else "Trượt chân…" if me.slip > 0 else "Đang ghì" if me.brace else HowTo.BUTTON[game]; pull_btn.modulate = Color("#b6ff8f") if _green() and not me.brace else Style.SUN if _strong() else Color.WHITE
	for c in [meter, lane, breath]: c.queue_redraw()
	if not g.over:
		_guide_t -= dt; hud.hint.visible = not hold and started
		var plain: String = ("Bấm Kéo khi chấm vào ô xanh. Trúng %d lần nữa là vào trận" if g.first else "Chuẩn bị… %d") % s.ready if s.ready > 0 else "Sắp hết hơi: giữ Ghì cho lại sức" if Tug.has_breath(g) and me.stam < 0.25 else "Bấm Kéo khi chấm vào ô xanh"
		hud.hint.text = _guide if _guide_t > 0.0 else plain
		hud.status.text = ("Mini game còn %ds" % maxi(0, ceili(s.pause)) if me.go else "Mini game") if hold else "Sắp vào trận" if s.ready > 0 else "Còn %ds" % ceili(Tug.left(g))
	elif just_ended():
		panel.visible = false; meter.visible = false; hud.say("Đội bạn thắng!" if g.winner == 1 else "Đội kia thắng" if g.winner == 2 else "Hòa")
