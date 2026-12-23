extends Control
## Character creator, the same choices as the web build: a turning 3D preview on the left,
## tabs of options and colours on the right. "Xong" saves and emits done(avatar).

const Avatar := preload("res://scripts/game/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Clay := preload("res://scripts/render/clay.gd")
const Scroll := preload("res://scripts/ui/scroll.gd")
const Fit := preload("res://scripts/ui/fit.gd")
const Style := preload("res://scripts/render/style.gd")

signal done(avatar: Dictionary)
signal closed ## back without keeping anything

var av := {}
var tab := 0
var _stage: Node3D
var _who: Node3D
var _tabs: HFlowContainer
var _body: VBoxContainer
var _name: LineEdit


func _init() -> void: var backdrop := Style.background(); add_child(backdrop); backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	av = Avatar.load_saved()
	var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 10); add_child(all); all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 10); bar.add_child(Style.button("‹ Về làng", closed.emit)); bar.add_child(Style.chip("Tạo nhân vật", 24)); all.add_child(bar)
	var row := BoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_theme_constant_override("separation", 12); all.add_child(row)
	# the preview: its own little world with a soft sun
	var svc := SubViewportContainer.new(); svc.stretch = true; row.add_child(svc)
	var sv := SubViewport.new(); sv.own_world_3d = true; svc.add_child(sv)
	_stage = Node3D.new(); sv.add_child(_stage)
	var env: Environment = Clay.light(_stage, null).env; env.background_mode = Environment.BG_COLOR; env.background_color = Color("#d9f1fb")
	var cam := Camera3D.new(); cam.fov = 30; cam.position = Vector3(0, 1.7, 5.6); _stage.add_child(cam); cam.look_at(Vector3(0, 1.05, 0))
	var panel := PanelContainer.new(); panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL; panel.size_flags_vertical = Control.SIZE_EXPAND_FILL; row.add_child(panel)
	var side := VBoxContainer.new(); side.add_theme_constant_override("separation", 8); panel.add_child(side)
	var scroll := Scroll.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(scroll)
	_name = Style.field(av.name, "Tên của bạn"); _name.max_length = 16; _name.text_changed.connect(func(v): av.name = v); scroll.box.add_child(_name)
	_tabs = HFlowContainer.new(); scroll.box.add_child(_tabs)
	_body = VBoxContainer.new(); _body.add_theme_constant_override("separation", 8); scroll.box.add_child(_body)
	side.add_child(Style.button("Xong, vào làng", _finish, true))
	resized.connect(func(): var narrow := Fit.narrow(self); row.vertical = narrow; svc.custom_minimum_size = Vector2(0, size.y * 0.3) if narrow else Vector2(minf(420.0, size.x * 0.32), 0))
	_render(); _show()


func _finish() -> void: av = Avatar.normalize(av); Avatar.save(av); done.emit(av)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not e.echo and e.keycode == KEY_ENTER: _finish()


func _show() -> void:
	if _who: _who.queue_free()
	_who = Look.person(av, 3.0, Clay.mat()); _stage.add_child(_who)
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
