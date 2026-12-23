extends RefCounted
## Soft toy look: cream panels with rounded pill buttons, a thin warm-brown edge and a soft drop shadow (not a hard
## black one), sun-yellow main buttons, and Nunito (OFL, full Vietnamese), a rounded friendly typeface.

const INK := Color("#3b2a1e")
const PAPER := Color("#fff8e1")
const SUN := Color("#ffd54a")


static func _box(bg: Color, r := 22, lift := 3.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = Color(INK, 0.55)
	s.set_border_width_all(2)
	s.set_corner_radius_all(r)
	s.corner_detail = 10
	s.anti_aliasing = true
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 9
	s.shadow_color = Color(INK, 0.22)
	s.shadow_size = 7
	s.shadow_offset = Vector2(0, lift)
	return s


static var _fonts := {}
static func font(weight := 700) -> FontVariation:
	if not _fonts.has(weight):
		var f := FontVariation.new(); f.base_font = load("res://assets/fonts/Nunito.ttf")
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = f
	return _fonts[weight]


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	t.default_font = font(700)
	t.set_stylebox("normal", "Button", _box(Color.WHITE))
	t.set_stylebox("hover", "Button", _box(Color("#fff3c4"), 22, 5.0)) # lifts a little under the pointer
	t.set_stylebox("pressed", "Button", _box(SUN, 22, 1.0)) # and presses down
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _box(Color(1, 1, 1, 0.5)))
	t.set_color("font_disabled_color", "Button", Color(INK, 0.55))
	t.set_stylebox("normal", "LineEdit", _box(Color.WHITE, 12))
	t.set_stylebox("panel", "PanelContainer", _box(PAPER, 26, 6.0))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", INK)
	t.set_color("font_color", "Label", INK)
	t.set_color("font_color", "LineEdit", INK)
	return t


static func background() -> Control:
	var bg := TextureRect.new(); bg.texture = preload("res://assets/ui/nen-lang.webp") # the village out of focus, as behind the web build's menus
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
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
