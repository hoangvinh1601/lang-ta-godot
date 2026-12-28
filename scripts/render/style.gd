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


static var _theme: Theme # one for every screen: making it again for each cost a weak machine part of the frame that opens a game
static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new(); _theme = t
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
	for k in ["LineEdit", "TextEdit"]:
		t.set_color("font_color", k, INK); t.set_color("font_placeholder_color", k, Color(INK, 0.6)); t.set_color("caret_color", k, INK)
		for b in ["normal", "focus", "read_only"]: t.set_stylebox(b, k, _box(Color.WHITE, 12))
	t.set_stylebox("panel", "PopupMenu", _box(Color.WHITE, 12)); t.set_constant("v_separation", "PopupMenu", 18) # each line a fingertip high
	for k in ["font_color", "font_hover_color"]: t.set_color(k, "PopupMenu", INK)
	t.set_stylebox("hover", "PopupMenu", _bar(Color("#fff3c4")))
	t.set_stylebox("background", "ProgressBar", _bar(Color("#f7e8c4"), 2)); t.set_stylebox("fill", "ProgressBar", _bar(SUN))
	t.set_stylebox("slider", "HSlider", _bar(Color("#e8d6b0"), 2)); t.set_stylebox("grabber_area", "HSlider", _bar(SUN, 2)); t.set_stylebox("grabber_area_highlight", "HSlider", _bar(SUN, 2))
	for k in ["grabber", "grabber_highlight"]: t.set_icon(k, "HSlider", _knob())
	return t


## The round knob of a slider, a fingertip's worth.
static func _knob() -> ImageTexture:
	var im := Image.create_empty(30, 30, false, Image.FORMAT_RGBA8)
	for y in 30: for x in 30: var r := Vector2(x - 14.5, y - 14.5).length(); im.set_pixel(x, y, Color(INK.lerp(Color.WHITE, clampf(13.0 - r, 0.0, 1.0)), clampf(15.0 - r, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)


## A flat strip with round ends: bars, sliders, chosen lines.
static func _bar(bg: Color, edge := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.set_corner_radius_all(9); s.border_color = INK; s.set_border_width_all(edge); s.content_margin_top = 8; s.content_margin_bottom = 8
	return s


## A strip with a green part to hit and a needle at k (0 to 1): how hard you throw, when to grab the fish, when to tie.
static func swing(on: Control, k: float, zone: Array) -> void:
	var r := Rect2(Vector2.ZERO, on.size); on.draw_style_box(_bar(Color("#f7e8c4"), 2), r)
	on.draw_rect(Rect2(zone[0] * r.size.x, 2, (zone[1] - zone[0]) * r.size.x, r.size.y - 4), Color("#6cc24a"))
	on.draw_style_box(_bar(Color.WHITE, 2), Rect2(2 + k * (r.size.x - 14), 0, 10, r.size.y))


## Puts c at an edge, a corner or the middle of parent, a little in, and lets it grow away from there. The one way to do it:
## an offset set by hand means one place before the control joins the screen and another after (the stick was off the screen so).
## preset: a Control.LayoutPreset, or a function that says which one for the window as it is just now: a phone may be turned. So may margin be.
static func pin(c: Control, parent: Node, preset: Variant, margin: Variant = 12) -> Control:
	var place := func():
		c.set_anchors_and_offsets_preset(preset.call() if preset is Callable else preset, Control.PRESET_MODE_MINSIZE, margin.call() if margin is Callable else margin)
		c.grow_horizontal = _away(c.anchor_left, c.anchor_right); c.grow_vertical = _away(c.anchor_top, c.anchor_bottom)
	if c.get_parent() == null: parent.add_child(c)
	place.call(); c.minimum_size_changed.connect(place, CONNECT_DEFERRED) # it may get smaller too
	if preset is Callable: parent.resized.connect(place); c.tree_exiting.connect(func(): parent.resized.disconnect(place), CONNECT_ONE_SHOT)
	return c


static func _away(from: float, to: float) -> Control.GrowDirection:
	return Control.GROW_DIRECTION_BOTH if from == 0.5 and to == 0.5 else (Control.GROW_DIRECTION_BEGIN if from == 1.0 else Control.GROW_DIRECTION_END)


static func label(text: String, size := 20, wrap := true) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func background() -> Control:
	var bg := TextureRect.new(); bg.texture = preload("res://assets/ui/nen-lang.webp") # the village out of focus, as behind the web build's menus
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return bg


static func button(text: String, on_press: Callable, main := false) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size.x = 48 # a fingertip, also with one letter on it
	if main:
		b.add_theme_stylebox_override("normal", _box(SUN))
	b.pressed.connect(on_press)
	return b


static func field(text: String, hint: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = text
	f.placeholder_text = hint
	return f


## A line of text on a white pill. With a width it breaks into more lines rather than sticking out.
static func chip(text := "", size := 20) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size)
	l.add_theme_stylebox_override("normal", _box(Color.WHITE)); l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
