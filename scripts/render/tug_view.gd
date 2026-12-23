extends Node3D
## Kéo co v2 yard: a sagging straw rope that tightens as both sides heave, villagers leaning back,
## a "Dô ta" beat ring, breath bar, Ghì (dig in) and mini games that pop up at random to add pull power.

const Action := preload("res://scripts/games/action.gd")
const Tug := preload("res://scripts/games/tug.gd")
const Minis := preload("res://scripts/games/minis.gd")
const MiniPanel := preload("res://scripts/render/minis_panel.gd")
const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Style := preload("res://scripts/ui/style.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
var started := false # the clock waits for Bắt đầu on the how-to card
var _card: PanelContainer
const SHIRT := {1: 0x2f80ed, 2: 0xeb4b3d}
const SEGS := 28

signal done(winner: int, text: String)

var game := "keo-co"
var per_side := 1
var level := 1
var prefs: Node
var g := {}
var me := {}
var people := {}
var segs: Array = []
var ribbon: MeshInstance3D
var cam: Camera3D
var status: Label
var meter: Control
var ring: Control
var breath: ProgressBar
var role: Label
var pop: Label
var feed: Label
var pull_btn: Button
var brace_btn: Button
var panel: PanelContainer
var _shake := 0.0
var _pop_t := 0.0


func _mat(c: Color, tex := "", tile := 4.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if tex != "":
		m.albedo_texture = load("res://assets/textures/ph/%s.jpg" % tex); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE / tile
	return m


func _mesh(mesh: Mesh, m: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = mesh; n.material_override = m; n.position = at; parent.add_child(n)
	return n


func _ready() -> void:
	g = Action.create("keo-co", per_side, level); me = g.players[0]
	var env := Environment.new(); var sky := ProceduralSkyMaterial.new() # warm late-afternoon sky, soft peach at the horizon
	sky.sky_top_color = Color("#7fb8e8"); sky.sky_horizon_color = Color("#ffe1b8"); sky.ground_horizon_color = Color("#e8d0a0"); sky.ground_bottom_color = Color("#a8b878")
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#a9b8c8"); env.ambient_light_energy = 0.5
	env.fog_enabled = true; env.fog_light_color = Color("#efdcb8"); env.fog_density = 0.008; env.fog_sky_affect = 0.3
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#ffcf8a"); sun.light_energy = 0.95; sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.shadow_enabled = prefs == null or prefs.shadows(); add_child(sun)
	var ground := CylinderMesh.new(); ground.top_radius = 80; ground.bottom_radius = 80; ground.height = 0.2
	_mesh(ground, _mat(Color("#8fbf5a"), "leafy_grass"), Vector3(0, -0.1, 0))
	var yard := BoxMesh.new(); yard.size = Vector3(22, 0.02, 4); _mesh(yard, _mat(Color("#c9a56b"), "brown_mud_dry"), Vector3(0, 0.01, 0))
	for x in [-Tug.WIN, 0.0, Tug.WIN]:
		var l := BoxMesh.new(); l.size = Vector3(0.14, 0.03, 3.4); _mesh(l, _mat(Color("#ffd54a") if x == 0.0 else Color.WHITE), Vector3(x, 0.03, 0))
	# a few trees and bushes round the yard, like a đình yard at the edge of the village
	var plants: Node = load("res://assets/models/cay/cay.glb").instantiate(); var trees := ["cay-tron", "bui-1", "xoai", "bui-2"].map(func(n): return plants.get_node(n))
	var leaf := StandardMaterial3D.new(); leaf.vertex_color_use_as_albedo = true; leaf.roughness = 0.9
	for i in 14:
		var a := TAU * i / 14.0 + 0.2; var r := 15.0 + (i % 3) * 3.0
		if absf(sin(a)) < 0.35 and cos(a) > 0: continue # keep the camera side open
		var t: MeshInstance3D = trees[i % trees.size()].duplicate(); t.material_override = leaf
		t.position = Vector3(cos(a) * r, 0, -absf(sin(a)) * r - 4); t.rotation.y = a * 3.0; add_child(t)
	plants.free()
	var seg := CylinderMesh.new(); seg.top_radius = 0.06; seg.bottom_radius = 0.06; seg.height = 1.0; seg.radial_segments = 6
	var rm := _mat(Color("#e0b862"), "thatch_roof_angled", 0.5)
	for i in SEGS: segs.append(_mesh(seg, rm, Vector3.ZERO))
	var rb := BoxMesh.new(); rb.size = Vector3(0.18, 0.55, 0.18); ribbon = _mesh(rb, _mat(Color("#eb4b3d")), Vector3.ZERO)
	cam = Camera3D.new(); cam.fov = 48; cam.position = Vector3(0, 4.2, 10.5); add_child(cam); cam.look_at(Vector3(0, 1.0, 0))
	_hud()


func _hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	var hud := Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.theme = Style.theme(); layer.add_child(hud)
	status = Style.chip(); status.position = Vector2(110, 14); hud.add_child(status)
	meter = Control.new(); meter.custom_minimum_size = Vector2(360, 26); meter.set_anchors_preset(Control.PRESET_CENTER_TOP); meter.position = Vector2(-180, 18)
	meter.draw.connect(_draw_meter); hud.add_child(meter)
	var how := Style.chip(); how.add_theme_font_size_override("font_size", 15)
	how.text = "Bấm Kéo (phím cách) đúng lúc vòng tròn khép lại: \"Dô!\". Mệt thì giữ Ghì (Shift) để lấy hơi."
	how.set_anchors_preset(Control.PRESET_CENTER_TOP); how.position = Vector2(-330, 56); hud.add_child(how)
	ring = Control.new(); ring.custom_minimum_size = Vector2(120, 120); ring.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); ring.position = Vector2(190, -155)
	ring.draw.connect(_draw_ring); ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(ring)
	pull_btn = Style.button("Kéo!", _pull, true); pull_btn.custom_minimum_size = Vector2(190, 90)
	pull_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); pull_btn.position = Vector2(-20, -140); hud.add_child(pull_btn)
	brace_btn = Style.button("Ghì", func(): pass); brace_btn.custom_minimum_size = Vector2(130, 90)
	brace_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); brace_btn.position = Vector2(-170, -140); hud.add_child(brace_btn)
	brace_btn.button_down.connect(func(): Action.act(g, me, {"brace": true}))
	brace_btn.button_up.connect(func(): Action.act(g, me, {"brace": false}))
	var left := VBoxContainer.new(); left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); left.position = Vector2(20, -120); hud.add_child(left)
	role = Style.chip(); role.add_theme_font_size_override("font_size", 15); left.add_child(role)
	var bl := Label.new(); bl.text = "Hơi sức"; left.add_child(bl)
	breath = ProgressBar.new(); breath.max_value = 1.0; breath.show_percentage = false; breath.custom_minimum_size = Vector2(220, 18); left.add_child(breath)
	var fill := Style._box(Color("#3fae4f"), 8); fill.set_border_width_all(0); fill.shadow_offset = Vector2.ZERO; fill.shadow_size = 0; breath.add_theme_stylebox_override("fill", fill)
	var bg := Style._box(Color.WHITE, 8); bg.shadow_offset = Vector2.ZERO; bg.shadow_size = 0; bg.set_border_width_all(2); breath.add_theme_stylebox_override("background", bg)
	pop = Label.new(); pop.add_theme_font_size_override("font_size", 40); pop.set_anchors_preset(Control.PRESET_CENTER); pop.position = Vector2(-120, -160)
	pop.add_theme_color_override("font_outline_color", Color.WHITE); pop.add_theme_constant_override("outline_size", 10); hud.add_child(pop)
	feed = Style.chip(); feed.add_theme_font_size_override("font_size", 15); feed.visible = false
	feed.set_anchors_preset(Control.PRESET_CENTER_TOP); feed.position = Vector2(-200, 100); hud.add_child(feed)
	panel = MiniPanel.new(); panel.visible = false; panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT); panel.position = Vector2(-370, -230); hud.add_child(panel)
	role.text = "%s · thắng mini game: %s" % [Tug.ROLE_NAME[me.role], Tug.BOOST[me.role]]
	_card = HowTo.card(hud, "keo-co", func(): started = true)


func _draw_meter() -> void:
	var w := meter.size.x; var h := meter.size.y; var x: float = w / 2.0 + g.s.rope / Tug.WIN * w / 2.0
	meter.draw_rect(Rect2(0, 0, w / 2, h), Color("#2f80ed")); meter.draw_rect(Rect2(w / 2, 0, w / 2, h), Color("#eb4b3d"))
	meter.draw_rect(Rect2(x - 5, -4, 10, h + 8), Color.WHITE); meter.draw_rect(Rect2(0, 0, w, h), Style.INK, false, 3.0)
	meter.draw_string(ThemeDB.fallback_font, Vector2(6, h - 6), "Đội bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	meter.draw_string(ThemeDB.fallback_font, Vector2(w - 70, h - 6), "Đội kia", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _draw_ring() -> void:
	var c := ring.size / 2.0; var ph: float = fmod(g.s.beat, 1.0); var wide: bool = Tug.quality(g, 1) > 0 and Tug._team_buff(g, 1, "ho")
	ring.draw_circle(c, 26, Color("#3fae4f") if ph < 0.1 or ph > 0.9 else Color(1, 1, 1, 0.8))
	ring.draw_arc(c, 26 + (1.0 - ph) * 30.0, 0, TAU, 40, Color("#ffd54a") if not wide else Color("#3fae4f"), 5.0)
	ring.draw_arc(c, 26, 0, TAU, 40, Style.INK, 3.0)
	ring.draw_string(ThemeDB.fallback_font, c + Vector2(-17, 7), "Dô!", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Style.INK)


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
	if not e is InputEventKey or e.echo: return
	if e.physical_keycode == KEY_SPACE and e.pressed:
		if not started: _card.queue_free(); started = true
		elif panel.visible: panel.key_tap()
		else: _pull()
	elif e.physical_keycode == KEY_SHIFT:
		Action.act(g, me, {"brace": e.pressed})


func _open_mini(kind: String) -> void:
	var old := panel; panel = MiniPanel.new(); old.get_parent().add_child(panel); old.queue_free()
	panel.start(kind)
	var vs := get_viewport().get_visible_rect().size; panel.position = Vector2(vs.x - 380, maxf(90.0, vs.y / 2 - 250)); panel.finished.connect(_mini_done)
	_say(Minis.NAME[kind] + "!", Color("#8e5aa8")); _sfx("page", 0.6)


func _mini_done(ok: bool) -> void:
	panel.visible = false
	Action.act(g, me, {"mini": ok})
	_say("Xong! Chờ mọi người làm xong" if ok else "Chưa được, chờ lượt sau", Color("#3fae4f") if ok else Color("#9b7b5a"))


func _person(p: Dictionary) -> Node3D:
	if not people.has(p.id):
		var look := Avatar.load_saved() if p.id == "me" else {"outfit": "ba-ba", "shirt": SHIRT[p.team], "hat": "none", "variant": p.id.hash()}
		var c := Look.person(look); add_child(c); people[p.id] = c
		var ap := Look.player_of(c); if ap and ap.has_animation("holding-both"): ap.play("holding-both")
		if p.id == "me":
			var r := TorusMesh.new(); r.inner_radius = 0.62; r.outer_radius = 0.8; var rm := _mesh(r, _mat(Color("#ffd54a")), Vector3(0, 0.04, 0), c); rm.scale.y = 0.1
	return people[p.id]


func _process(dt: float) -> void:
	for e in (Action.step(g, dt) if started else []):
		var bits: PackedStringArray = e.split(":")
		if bits[0] == "mini" and bits[1] == "me": _open_mini(bits[2])
		elif e == "freeze":
			feed.text = "Cả hai đội dừng kéo, giữ chặt dây: ai cũng làm mini game!"; feed.visible = true
		elif e == "resume":
			if panel.visible: panel.visible = false # time is up for the cards still open
			feed.text = "Kéo tiếp!"; get_tree().create_timer(1.5).timeout.connect(func(): feed.visible = false)
		elif bits[0] == "boost" and bits[1] == "me":
			_say("Thêm sức! " + Tug.BOOST[me.role], Color("#3fae4f")); _sfx("coin", 0.6)
		elif bits[0] == "boost" and bits[1] != "me":
			var p: Dictionary = g.players.filter(func(o): return o.id == bits[1])[0]
			feed.text = ("Bạn cùng đội" if p.team == 1 else "Đội kia") + " thắng mini game: " + Tug.BOOST[p.role]; feed.visible = true
			get_tree().create_timer(2.5).timeout.connect(func(): feed.visible = false)
		elif e == "beat" and me.mini == "": _sfx("step", 0.15)
	var s: Dictionary = g.s; var ten: float = s.tension
	# people: leaning back harder as the rope tightens; digging in crouches, a slip sits you down
	var side := {1: 0, 2: 0}; var hands := {}
	for p in g.players:
		var k: int = side[p.team]; side[p.team] += 1; var dir := -1.0 if p.team == 1 else 1.0; var c := _person(p)
		var lean := 0.12 + ten * 0.4 + (0.25 if p.brace else 0.0) + (0.6 if p.slip > 0 else 0.0)
		c.position = Vector3(s.rope + dir * (1.7 + k * 1.25), -0.25 if p.slip > 0 else (-0.08 if p.brace else 0.0), 0.0)
		c.rotation = Vector3(-lean, -PI / 2 * dir, 0) # face the other team, lean away from it
		if k == 0: hands[p.team] = c.position.x - dir * 0.35
	# the rope: tight between the two front pullers, sagging when nobody heaves
	var a: float = hands.get(1, s.rope - 1.4); var b: float = hands.get(2, s.rope + 1.4)
	var sag := lerpf(0.45, 0.04, ten); var pts := []
	for i in SEGS + 1:
		var u := float(i) / SEGS; var x := lerpf(a - 6.0, b + 6.0, u); var y := 0.76 # hand height
		if x > a and x < b:
			var v := (x - a) / (b - a); y -= sag * 4.0 * v * (1.0 - v)
		pts.append(Vector3(x, y, 0))
	for i in SEGS:
		var p0: Vector3 = pts[i]; var p1: Vector3 = pts[i + 1]; var n: MeshInstance3D = segs[i]
		n.position = (p0 + p1) / 2.0; n.scale = Vector3(1, p0.distance_to(p1), 1)
		n.look_at_from_position(n.position, p1, Vector3.FORWARD if absf((p1 - p0).normalized().y) > 0.99 else Vector3.UP); n.rotate_object_local(Vector3.RIGHT, PI / 2)
	var mid: float = s.rope; var mv := clampf((mid - a) / maxf(0.01, b - a), 0.0, 1.0)
	ribbon.position = Vector3(mid, 0.76 - sag * 4.0 * mv * (1.0 - mv) - 0.25, 0)
	_shake = maxf(0.0, _shake - dt); cam.h_offset = randf_range(-0.04, 0.04) * _shake * 4.0
	_pop_t -= dt; pop.modulate.a = clampf(_pop_t / 0.3, 0.0, 1.0)
	breath.value = me.stam; breath.modulate = Color("#eb4b3d") if me.stam < 0.25 else Color.WHITE
	var hold := Tug.paused(g)
	pull_btn.disabled = hold or me.slip > 0; brace_btn.disabled = hold
	pull_btn.text = "Đang giữ dây" if hold else ("Trượt chân…" if me.slip > 0 else ("Kéo!" if not me.brace else "Đang ghì"))
	meter.queue_redraw(); ring.queue_redraw()
	if not g.over:
		var buff := " · đang được tăng sức" if Tug._team_buff(g, 1, "keo") or Tug._team_buff(g, 1, "tru") or Tug._team_buff(g, 1, "ho") else ""
		status.text = ("Mini game · còn %ds" % maxi(0, ceili(g.s.pause))) if Tug.paused(g) else "Còn %ds · dây căng %d%%%s" % [ceili(Tug.left(g)), roundi(ten * 100), buff]
	elif not has_meta("ended"):
		set_meta("ended", true); panel.visible = false
		var text := "Đội bạn thắng!" if g.winner == 1 else ("Đội kia thắng" if g.winner == 2 else "Hoà")
		status.text = text; _say(text, Color("#3fae4f") if g.winner == 1 else Color("#eb4b3d")); _pop_t = 99.0
		done.emit(g.winner, text)
