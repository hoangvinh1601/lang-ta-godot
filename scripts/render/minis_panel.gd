extends PanelContainer
## The pop-up card for one kéo co mini game (ghép ba, xếp gạch, thắt nút). Emits finished(ok) once.

const Minis := preload("res://scripts/games/minis.gd")
const Style := preload("res://scripts/ui/style.gd")
const ITEMS := [["Nón", "#f2c94c"], ["Bánh", "#6fcf97"], ["Cam", "#f2994a"], ["Sen", "#f78fb3"], ["Cá", "#56ccf2"]]

signal finished(ok: bool)

var m := {}
var _body: Control
var _time: ProgressBar
var _info: Label
var _sel := Vector2i(-1, -1)
var _piece := -1
var _bar: Control


func start(kind: String) -> void:
	m = Minis.create(kind)
	var box := VBoxContainer.new(); box.add_theme_constant_override("separation", 6); add_child(box)
	var t := Label.new(); t.text = "%s · thêm sức kéo" % Minis.NAME[kind]; t.add_theme_font_size_override("font_size", 22); box.add_child(t)
	var how := Label.new(); how.text = Minis.HOW[kind]; how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; how.custom_minimum_size.x = 300
	how.add_theme_font_size_override("font_size", 15); box.add_child(how)
	_time = ProgressBar.new(); _time.max_value = Minis.TIME[kind]; _time.show_percentage = false; _time.custom_minimum_size.y = 10; box.add_child(_time)
	_info = Label.new(); box.add_child(_info)
	_body = VBoxContainer.new(); box.add_child(_body)
	_redraw()


func _cell(text: String, bg: Color, on: Callable, size := 52) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(size, size); b.add_theme_font_size_override("font_size", 14)
	var sb := Style._box(bg, 10); sb.set_border_width_all(2); sb.shadow_offset = Vector2(0, 2)
	for k in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(k, sb)
	b.pressed.connect(on); return b


func _redraw() -> void:
	for c in _body.get_children(): c.queue_free()
	match m.kind:
		"ghep":
			_info.text = "Đã ghép %d/%d" % [m.score, m.goal]
			var grid := GridContainer.new(); grid.columns = Minis.N3; _body.add_child(grid)
			for y in Minis.N3:
				for x in Minis.N3:
					var k: int = m.grid[y][x]; var c := Vector2i(x, y)
					var col := Color(ITEMS[k][1]); if c == _sel: col = col.lightened(0.5)
					grid.add_child(_cell(ITEMS[k][0], col, func(): _tap3(c)))
		"xep":
			_info.text = "Chọn mảnh, rồi chọn ô" if _piece < 0 else "Chọn ô để đặt mảnh"
			var grid := GridContainer.new(); grid.columns = Minis.B; _body.add_child(grid)
			for y in Minis.B:
				for x in Minis.B:
					var c := Vector2i(x, y)
					grid.add_child(_cell("", Color("#b5651d") if m.mat[y][x] else Color("#fff8e1"), func(): _put(c), 40))
			var row := HBoxContainer.new(); _body.add_child(row)
			for i in m.pieces.size():
				var shape: Array = m.pieces[i]; var w := 1; var h := 1
				for p in shape: w = maxi(w, p.x + 1); h = maxi(h, p.y + 1)
				var txt := ""
				for yy in h:
					for xx in w: txt += "■" if Vector2i(xx, yy) in shape else "□"
					txt += "\n" if yy < h - 1 else ""
				var pick: int = i
				row.add_child(_cell(txt, Color("#ffd54a") if i == _piece else Color.WHITE, func(): _piece = pick; _redraw(), 64))
		"nut":
			_info.text = "Trúng %d/3 · trượt %d/3" % [m.score, m.miss]
			_bar = Control.new(); _bar.custom_minimum_size = Vector2(300, 44); _bar.draw.connect(_draw_bar); _body.add_child(_bar)
			_body.add_child(Style.button("Thắt! (phím cách)", func(): Minis.tap(m); _redraw(), true))


func _draw_bar() -> void:
	var w := _bar.size.x; var h := _bar.size.y
	_bar.draw_rect(Rect2(0, 8, w, h - 16), Color("#e8d6b0"))
	_bar.draw_rect(Rect2(m.zone * w, 8, m.w * w, h - 16), Color("#3fae4f"))
	_bar.draw_rect(Rect2(m.x * w - 3, 0, 6, h), Color.WHITE)
	_bar.draw_rect(Rect2(0, 8, w, h - 16), Style.INK, false, 2.0)


func _tap3(c: Vector2i) -> void:
	if _sel.x < 0: _sel = c
	elif _sel == c: _sel = Vector2i(-1, -1)
	elif absi(_sel.x - c.x) + absi(_sel.y - c.y) == 1:
		Minis.swap(m, _sel, c); _sel = Vector2i(-1, -1)
	else: _sel = c
	_redraw()


func _put(c: Vector2i) -> void:
	if _piece < 0: return
	if Minis.place(m, _piece, c) >= 0: _piece = -1
	_redraw()


func key_tap() -> void:
	if m.get("kind") == "nut": Minis.tap(m); _redraw()


func _process(dt: float) -> void:
	if m.is_empty() or has_meta("sent"): return
	Minis.step(m, dt); _time.value = m.left
	if _bar: _bar.queue_redraw()
	if m.done:
		set_meta("sent", true); _info.text = "Thành công! Thêm sức kéo" if m.ok else "Hết giờ rồi"
		get_tree().create_timer(0.7).timeout.connect(func(): finished.emit(m.ok))
