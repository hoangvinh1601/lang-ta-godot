extends RefCounted
## Bright cartoon look: cream panels, dark-brown outlines, sun-yellow main buttons.

const INK := Color("#3b2a1e")
const PAPER := Color("#fff8e1")
const SUN := Color("#ffd54a")


static func _box(bg: Color, r := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = INK
	s.set_border_width_all(3)
	s.set_corner_radius_all(r)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = INK
	s.shadow_offset = Vector2(0, 4)
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.set_stylebox("normal", "Button", _box(Color.WHITE))
	t.set_stylebox("hover", "Button", _box(Color("#fff3c4")))
	t.set_stylebox("pressed", "Button", _box(SUN))
	t.set_stylebox("disabled", "Button", _box(Color(1, 1, 1, 0.5)))
	t.set_color("font_disabled_color", "Button", Color(INK, 0.55))
	t.set_stylebox("normal", "LineEdit", _box(Color.WHITE, 12))
	t.set_stylebox("panel", "PanelContainer", _box(PAPER))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "LineEdit", INK)
	return t


static func background() -> Control:
	var bg := ColorRect.new()
	bg.color = Color("#8fd8ff")
	var grass := ColorRect.new()
	grass.color = Color("#7fd26a")
	grass.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	grass.offset_top = -200
	bg.add_child(grass)
	return bg


static func button(text: String, on_press: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	if main:
		b.add_theme_stylebox_override("normal", _box(SUN))
	b.pressed.connect(on_press)
	return b


static func field(text: String, hint: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = text
	f.placeholder_text = hint
	return f


static func chip() -> Label:
	var l := Label.new()
	l.add_theme_stylebox_override("normal", _box(Color.WHITE, 99))
	return l
