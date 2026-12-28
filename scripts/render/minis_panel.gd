extends PanelContainer
## The card of one kéo co mini game (ghép ba, xếp gạch, thắt nút). A hand plays the right move over and over until you begin, and
## again when you stand still; the clock waits for your first touch (touched). What does nothing says why. Things are pressed one after the other or drawn
## to where they go. It comes up where the beat was: that is where you are looking. Emits finished(ok) once.

const Minis := preload("res://scripts/games/minis.gd")
const Style := preload("res://scripts/render/style.gd")
const Keys := preload("res://scripts/render/keys.gd")
const ITEMS := [["non", "#fff0b8"], ["banh", "#d6f2c4"], ["cam", "#ffe0c2"], ["sen", "#ffdbe8"], ["ca", "#cdebfb"]] # hat, square cake, orange, lotus, fish
const LIT := Color("#ff8f1f"); const WOOD := Color("#b5651d")

signal touched
signal finished(ok: bool)

var m := {}
var sound := Callable() # (kind, how loud)
var _cell := 44.0
var _gap := 4.0
var _table: Control      # all that is played on
var _over: Control       # the hand that shows how, over everything
var _time: ProgressBar
var _info: Label
var _tie: Button
var _note := ""
var _sel := Vector2i(-1, -1)
var _down := Vector2i(-1, -1)
var _ghost := Vector2i(-1, -1)
var _piece := -1
var _carry := -1         # the piece a finger has gone down on, and carries up to the wall
var _seen := 0.0         # for how long the card has been up
var _idle := 9.0         # seconds since you last did something
var _hand := 0.0
var _show: Array = []    # what the hand presses, one after the other: rectangles on the table
var _plan: Array = []    # the same as worked out for the table as it lies
var _left := 1.2         # it stays a moment when it is done
var _icons := []; var _tay: Texture2D
var _boxes := {}


func start(kind: String, level := 3) -> void:
	m = Minis.create(kind, level); _icons = ITEMS.map(func(i): return load("res://assets/icons/mini/%s.svg" % i[0])); _tay = load("res://assets/icons/mini/tay.svg")
	_lay(); get_parent().resized.connect(_lay); Style.pin(self, get_parent(), func(): return PRESET_BOTTOM_RIGHT if get_parent().size.y < 520 else PRESET_CENTER_BOTTOM)


## The card for the window as it is, made anew when a phone is turned: the game on it goes on.
func _lay() -> void:
	var view: Vector2 = get_parent().size; var low := view.x >= 560; var kind: String = m.kind # wider than a phone held upright: the words beside the table, not above it
	for c in get_children(): remove_child(c); c.queue_free()
	_cell = clampf((view.y - (60.0 if view.y < 520 else 270.0)) / (5.2 if kind == "ghep" else 8.0), 36.0, 54.0 if kind == "ghep" else 46.0)
	var box := BoxContainer.new(); box.vertical = not low; box.add_theme_constant_override("separation", 10); add_child(box)
	var words := VBoxContainer.new(); words.custom_minimum_size.x = 210 if low else 300; words.add_theme_constant_override("separation", 6); box.add_child(words)
	var head := HBoxContainer.new(); words.add_child(head); head.add_child(Style.label(Minis.NAME[kind], 20, false)); var goal := Control.new(); goal.custom_minimum_size = Vector2(m.goal * 20.0, 20); goal.size_flags_vertical = SIZE_SHRINK_CENTER; head.add_child(goal)
	goal.draw.connect(_paint_goal.bind(goal)); _table = Control.new(); _table.draw.connect(goal.queue_redraw)
	words.add_child(Style.label(Minis.HOW[kind], 16)); _time = ProgressBar.new(); _time.max_value = Minis.TIME[kind]; _time.show_percentage = false; _time.custom_minimum_size.y = 12; words.add_child(_time)
	_info = Style.label("", 17); _info.custom_minimum_size.y = 48; words.add_child(_info)
	var table := VBoxContainer.new(); table.add_theme_constant_override("separation", 10); box.add_child(table); table.add_child(_table); _table.size_flags_horizontal = SIZE_SHRINK_CENTER; _table.draw.connect(_paint); _table.gui_input.connect(_finger); _table.focus_mode = Control.FOCUS_NONE
	match kind:
		"ghep": _table.custom_minimum_size = Vector2.ONE * (Minis.N3 * (_cell + _gap) - _gap)
		"xep": _table.custom_minimum_size = Vector2(1, 1) * (Minis.B * (_cell + _gap) - _gap) + Vector2(0, 74)
		"nut": _table.custom_minimum_size = Vector2(290, 44); _tie = Keys.tell(Style.button("", tie, true), "Thắt! (phím cách)") as Button; _tie.custom_minimum_size.y = 64; table.add_child(_tie)
	_over = Control.new(); _over.mouse_filter = MOUSE_FILTER_IGNORE; _over.draw.connect(_paint_hand); add_child(_over)
	_say()


# --- what you do -----------------------------------------------------------------------------------------
func _begin() -> void: _idle = 0.0; _note = ""; if not m.go: m.go = true; touched.emit() ## your first real move starts the clock


func _wrong(text: String) -> void:
	_note = text; _say(); pivot_offset = size / 2.0; var t := create_tween(); for k in [0.02, -0.02, 0.0]: t.tween_property(self, "rotation", k, 0.07)


func _noise(kind: String) -> void: if sound.is_valid(): sound.call(kind, 0.5)


func _early() -> bool: return _seen < 0.6 ## a press still meant for the rope, which was where the card came up


func _finger(e: InputEvent) -> void:
	if m.done or _early() or not (e is InputEventMouse): return
	var c := _cell_at(e.position); _ghost = Vector2i(-1, -1); if _carry >= 0 and c.x >= 0 and _piece != _carry: _begin(); _piece = _carry; _say()
	if m.kind == "xep" and _piece >= 0 and c.x >= 0: var to = Minis.over(m, _piece, c); _ghost = to if to != null else _ghost
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT): return
	if e.pressed:
		_down = c; if m.kind == "xep": for i in m.pieces.size(): if _tray(i).has_point(e.position): _carry = i
		return
	if m.kind == "ghep" and c.x >= 0 and _down.x >= 0: var way := c - _down; _pair(_down, _down + (Vector2i(signi(way.x), 0) if absi(way.x) >= absi(way.y) else Vector2i(0, signi(way.y)))) if way != Vector2i.ZERO else _pick(c) # drawn towards its neighbour, however far the finger runs on, or pressed
	elif m.kind == "xep":
		if c.x >= 0: _put(c)
		else: for i in m.pieces.size(): if _tray(i).has_point(e.position): _begin(); _piece = -1 if _piece == i else i; _say()
	_down = Vector2i(-1, -1); _carry = -1


func _cell_at(p: Vector2) -> Vector2i:
	var n := Minis.N3 if m.kind == "ghep" else Minis.B; var c := Vector2i((p / (_cell + _gap)).floor())
	return c if m.kind != "nut" and p.x >= 0 and p.y >= 0 and c.x < n and c.y < n else Vector2i(-1, -1)


func _pick(c: Vector2i) -> void:
	if _sel.x < 0: _begin(); _sel = c; _say()
	elif _sel == c: _begin(); _sel = Vector2i(-1, -1); _say()
	else: _pair(_sel, c)


func _pair(a: Vector2i, b: Vector2i) -> void:
	_begin(); _sel = Vector2i(-1, -1)
	if absi(a.x - b.x) + absi(a.y - b.y) != 1: _sel = b; _note = "Hai món phải nằm cạnh nhau"; _say()
	elif Minis.swap(m, a, b) == 0: _wrong("Đổi vậy chưa đủ ba món giống nhau")
	else: _noise("clink"); _say()


func _put(c: Vector2i) -> void:
	if _piece < 0: _wrong("Bấm một mảnh ở dưới trước"); return
	var at = Minis.over(m, _piece, c)
	if at == null: _wrong("Mảnh này không vừa chỗ đó"); return
	_begin(); Minis.place(m, _piece, at); _piece = -1; _noise("knock"); if not m.done: _note = "Chưa kín hàng viền vàng, xếp tiếp nào"
	_say()


## Also the space bar (tug_view.gd).
func tie() -> void:
	if m.get("kind") != "nut" or m.done or _early(): return
	_begin(); if Minis.tap(m): _noise("knock"); _say()
	else: _wrong("Trượt rồi: chờ vạch trắng vào dải xanh")


func _say() -> void:
	if not m.done and m.kind != "nut": _plan = _lesson()
	_info.text = ("Xong! Đội bạn được thêm sức" if m.ok else "Hết giờ, không sao: kéo tiếp thôi") if m.done else _note if _note != "" else "Còn %d lần nữa" % (m.goal - m.score) if m.go else "Cứ xem kỹ đã, đồng hồ chờ bạn bấm"
	_info.add_theme_color_override("font_color", Color("#c22f22") if _note != "" and not m.done else Style.INK)


# --- how it looks ----------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	if m.is_empty() or _left <= 0.0: return
	var was: bool = m.done; Minis.step(m, dt); _time.value = m.left; _idle += dt; _hand += dt; _seen += dt
	if m.done and not was: _say()
	_show = [] if m.done or m.go and _idle < 3.0 else _lesson() if m.kind == "nut" else _plan; _table.queue_redraw(); _over.queue_redraw()
	if m.done: _left -= dt; if _left <= 0.0: finished.emit(m.ok)


## The next right move, as places on the table.
func _lesson() -> Array:
	match m.kind:
		"ghep": return Minis.good_swap(m.grid).map(_square)
		"xep":
			var c := Minis.closes(m); if c.is_empty() or _piece >= 0 and _piece != c[0]: return []
			var on: Rect2 = _square(c[1]); for e in m.pieces[c[0]]: on = on.merge(_square(c[1] + e))
			return [on] if _piece >= 0 else [_tray(c[0]), on]
	return [Rect2(_tie.global_position - _table.global_position, _tie.size)]


func _square(c: Vector2i) -> Rect2: return Rect2(Vector2(c) * (_cell + _gap), Vector2.ONE * _cell)
func _tray(i: int) -> Rect2: return Rect2(Vector2(i * 82, Minis.B * (_cell + _gap) + 6), Vector2(74, 64))


func _box(bg: Color, edge := 2, line := Color(Style.INK, 0.6), curve := 9) -> StyleBoxFlat:
	var key := [bg, edge, line, curve]
	if not _boxes.has(key): var b := StyleBoxFlat.new(); b.bg_color = bg; b.set_corner_radius_all(curve); b.set_border_width_all(edge); b.border_color = line; _boxes[key] = b
	return _boxes[key]


func _paint_goal(on: Control) -> void:
	for i in int(m.goal): on.draw_circle(Vector2(10 + i * 20, 10), 8, Style.INK); on.draw_circle(Vector2(10 + i * 20, 10), 6, Color("#3fae4f") if i < m.score else Color.WHITE)


func _paint() -> void:
	match m.kind:
		"ghep":
			for y in Minis.N3: for x in Minis.N3:
				var c := Vector2i(x, y); var k: int = m.grid[y][x]; var r := _square(c); var on := c == _sel or c == _down
				_table.draw_style_box(_box(Color(ITEMS[k][1]), 5 if on else 2, LIT if on else Color(Style.INK, 0.6)), r); _table.draw_texture_rect(_icons[k], r.grow(-_cell * 0.1), false)
		"xep":
			var lie: Array = [] if _ghost.x < 0 or _piece < 0 else m.pieces[_piece].map(func(e): return e + _ghost)
			for y in Minis.B: for x in Minis.B:
				var full: bool = m.mat[y][x]; var want: bool = y == m.row and not full
				_table.draw_style_box(_box(WOOD if full else Color("#ffb765") if Vector2i(x, y) in lie else Color("#fff8e1"), 4 if want else 2, Color("#f0a400") if want else Color(Style.INK, 0.4)), _square(Vector2i(x, y)))
			for i in m.pieces.size():
				var r := _tray(i); _table.draw_style_box(_box(Style.SUN if i == _piece else Color.WHITE), r); var far := Vector2.ZERO
				for e in m.pieces[i]: far = far.max(Vector2(e))
				for e in m.pieces[i]: _table.draw_style_box(_box(WOOD, 2, Color(Style.INK, 0.6), 5), Rect2(r.get_center() + (Vector2(e) - far / 2.0) * 22.0 - Vector2.ONE * 10.0, Vector2.ONE * 20.0))
		"nut": Style.swing(_table, m.x, [m.zone, m.zone + m.w])
	var beat := 0.5 + 0.5 * sin(_hand * 6.0)
	for r: Rect2 in _show: _table.draw_style_box(_box(Color.TRANSPARENT, 4, LIT), r.grow(1.0 + beat * 4.0))


## From one lit thing to the next, pressing each; the knot is tied while the mark is in the green.
func _paint_hand() -> void:
	if _show.is_empty(): _hand = 0.0; return
	var k := fposmod(_hand / 1.1, _show.size()); var i := int(k); var f := k - i; var a: Vector2 = _show[i].get_center(); var b: Vector2 = _show[(i + 1) % _show.size()].get_center()
	var press: bool = m.x > m.zone and m.x < m.zone + m.w if m.kind == "nut" else f > 0.12 and f < 0.36
	var at := _over.get_global_transform().affine_inverse() * (_table.get_global_transform() * a.lerp(b, maxf(0.0, (f - 0.5) * 2.0))); var big := 40.0 if press else 50.0
	_over.draw_texture_rect(_tay, Rect2(at - Vector2(big * 0.3, big * 0.08), Vector2.ONE * big), false)
