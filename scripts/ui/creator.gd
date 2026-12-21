extends Control
## Character creator, the same choices as the web build: a turning 3D preview on the left,
## tabs of options and colours on the right. "Xong" saves to user://avatar.json and emits done(avatar).

const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Style := preload("res://scripts/ui/style.gd")

signal done(avatar: Dictionary)

var av := {}
var tab := 0
var _stage: Node3D
var _who: Node3D
var _tabs: HBoxContainer
var _body: VBoxContainer
var _name: LineEdit


func _ready() -> void:
	av = Avatar.load_saved()
	theme = Style.theme()
	var bg := Style.background(); bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(bg)
	var row := HBoxContainer.new(); row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); row.add_theme_constant_override("separation", 16)
	row.offset_left = 16; row.offset_top = 64; row.offset_right = -16; row.offset_bottom = -16; add_child(row)
	# the preview: its own little world with a soft sun
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.custom_minimum_size = Vector2(340, 460); svc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; row.add_child(svc)
	var sv := SubViewport.new(); sv.own_world_3d = true; sv.transparent_bg = true; svc.add_child(sv)
	_stage = Node3D.new(); sv.add_child(_stage)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); sun.light_color = Color("#ffe6c0"); _stage.add_child(sun)
	var env := Environment.new(); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#c8d4e0"); env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new(); we.environment = env; _stage.add_child(we)
	var cam := Camera3D.new(); cam.fov = 30; cam.position = Vector3(0, 2.2, 10.0); _stage.add_child(cam); cam.look_at(Vector3(0, 1.5, 0))
	var side := VBoxContainer.new(); side.size_flags_horizontal = Control.SIZE_EXPAND_FILL; side.add_theme_constant_override("separation", 10); row.add_child(side)
	var t := Label.new(); t.text = "Tạo nhân vật"; t.add_theme_font_size_override("font_size", 30); side.add_child(t)
	_name = Style.field(av.name, "Tên của bạn"); _name.text_changed.connect(func(v): av.name = v); side.add_child(_name)
	_tabs = HBoxContainer.new(); side.add_child(_tabs)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(scroll)
	_body = VBoxContainer.new(); _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _body.add_theme_constant_override("separation", 8); scroll.add_child(_body)
	side.add_child(Style.button("Xong", func(): av = Avatar.normalize(av); Avatar.save(av); done.emit(av), true))
	_render(); _show()


func _show() -> void:
	if _who: _who.queue_free()
	_who = Look.person(av); _stage.add_child(_who)
	var ap := Look.player_of(_who); if ap: ap.play("idle")


func _pick(k: String, v) -> void:
	av[k] = v; av = Avatar.normalize(av); _render(); _show()


func _render() -> void:
	for c in _tabs.get_children(): c.queue_free()
	for c in _body.get_children(): c.queue_free()
	for i in Avatar.TABS.size():
		var b := Style.button(Avatar.TABS[i][0], func(): tab = i; _render()); b.toggle_mode = true; b.button_pressed = i == tab; _tabs.add_child(b)
	for k in Avatar.TABS[tab][1]:
		var flow := HFlowContainer.new(); _body.add_child(flow)
		for o in Avatar.OPTIONS[k]:
			var v = o[1]; var val = o[0]
			var b := Style.button(v, func(): _pick(k, val)); b.toggle_mode = true; b.button_pressed = str(av[k]) == str(val); flow.add_child(b)
	for k in Avatar.TABS[tab][2]:
		var flow := HFlowContainer.new(); _body.add_child(flow)
		var l := Label.new(); l.text = Avatar.COLOR_LABEL[k]; l.custom_minimum_size.x = 90; flow.add_child(l)
		for c in Avatar.COLORS[k]:
			var b := Button.new(); b.custom_minimum_size = Vector2(44, 44); var col: int = c
			var sb := Style._box(Color.hex((c << 8) | 0xff), 22); sb.set_border_width_all(5 if av[k] == c else 2); sb.shadow_offset = Vector2.ZERO
			for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sb)
			b.pressed.connect(func(): _pick(k, col)); flow.add_child(b)


func _process(dt: float) -> void:
	if _who: _who.rotation.y += dt * 0.6
