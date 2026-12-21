extends Control
## Ô ăn quan and Cờ gánh on a wooden board, one player against the computer.
## Ô ăn quan: tap one of your squares, pick left or right, watch the stones spread one by one.
## Cờ gánh: tap one of your pieces, then a lit point next to it.

const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
const WOOD := Color("#c8925a")
const INK := Color("#3b2a1e")
const BLUE := Color("#2f80ed")
const RED := Color("#eb4b3d")
const STEP := 0.28 # seconds per sowing step
const BOT_DELAY := 0.8

signal done(winner: int, text: String)
signal status(text: String)

var game := "o-an-quan"
var level := 1
var s := {}
var turn := 1
var over := false
var selected := -1
var _replay: Array = [] # sowing steps still to show
var _shown := {}        # the board shown while a move replays
var _hand := 0
var _spot := -1
var _wait := 0.0
var _arrows: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s = Oaq.initial() if game == "o-an-quan" else Ganh.initial()
	if game == "o-an-quan":
		for d in [-1, 1]:
			var b := Button.new(); b.text = "◀ Rải sang trái" if d < 0 else "Rải sang phải ▶"; b.visible = false
			b.pressed.connect(func(): _human({"pit": selected, "dir": d}))
			add_child(b); _arrows.append(b)
	_say()


func _say() -> void:
	if over:
		return
	var who := "Lượt của bạn" if turn == 1 else "Máy đang nghĩ…"
	if game == "o-an-quan":
		status.emit("%s · Bạn %d điểm, máy %d điểm" % [who, s.score[1], s.score[2]])
	else:
		status.emit("%s · Bạn %d quân, máy %d quân" % [who, Ganh.count(s, 1), Ganh.count(s, 2)])


func _process(dt: float) -> void:
	queue_redraw()
	if not _replay.is_empty():
		_wait -= dt
		if _wait <= 0.0:
			var st: Dictionary = _replay.pop_front(); _shown = st.s; _hand = st.hand; _spot = st.i; _wait = STEP
			if _replay.is_empty():
				_wait = 0.4
		return
	if not _shown.is_empty():
		_wait -= dt
		if _wait > 0.0:
			return
		_shown = {}; _spot = -1; _after_move()
		return
	if over or turn != 2:
		return
	_wait += dt
	if _wait < BOT_DELAY:
		return
	_wait = 0.0
	var m: Dictionary = Oaq.ai_move(s, 2, level) if game == "o-an-quan" else Ganh.ai_move(s, 2, level)
	if m.is_empty():
		_end(); return
	_play(m)


func _human(m: Dictionary) -> void:
	if over or turn != 1 or not _replay.is_empty() or not _shown.is_empty():
		return
	var ok := false
	for l in (Oaq.legal(s, 1) if game == "o-an-quan" else Ganh.legal(s, 1)):
		if l == m:
			ok = true
	if not ok:
		return
	selected = -1
	for b in _arrows:
		b.visible = false
	_play(m)


func _play(m: Dictionary) -> void:
	if game == "o-an-quan":
		var log := []
		Oaq.sow(s, turn, m, log)
		_replay = log; _wait = 0.0
	else:
		_shown = Ganh.clone(s); Ganh.apply(s, turn, m); _spot = m.to; _wait = 0.25
		_replay = []; _shown = {}; _after_move()


func _after_move() -> void:
	turn = 3 - turn; _wait = 0.0
	if game == "o-an-quan":
		if Oaq.is_over(s) or not Oaq.refill(s, turn):
			_end(); return
	elif Ganh.is_over(s):
		_end(); return
	_say()


func _end() -> void:
	over = true
	var w: int = Oaq.finish(s) if game == "o-an-quan" else Ganh.result(s)
	var text := "Bạn thắng!" if w == 1 else ("Máy thắng" if w == 2 else "Hoà")
	if game == "o-an-quan":
		text += " · %d – %d điểm" % [s.score[1], s.score[2]]
	status.emit(text); done.emit(w, text)


# --- layout --------------------------------------------------------------------------------------
func _board_rect() -> Rect2:
	var w := minf(size.x - 40, 860.0); var h := w * (0.42 if game == "o-an-quan" else 1.0)
	if h > size.y - 200:
		h = size.y - 200; w = h / (0.42 if game == "o-an-quan" else 1.0)
	return Rect2((size.x - w) / 2, (size.y - h) / 2 + 20, w, h)


## Centre of a square of Ô ăn quan: 0 and 6 are the half-moons, 1-5 the bottom row, 7-11 the top row.
func _cell(i: int) -> Rect2:
	var r := _board_rect(); var cw := r.size.x / 7.0; var ch := r.size.y / 2.0
	if i == 0:
		return Rect2(r.position, Vector2(cw, r.size.y))
	if i == 6:
		return Rect2(r.position + Vector2(cw * 6, 0), Vector2(cw, r.size.y))
	if i < 6:
		return Rect2(r.position + Vector2(cw * i, ch), Vector2(cw, ch))
	return Rect2(r.position + Vector2(cw * (12 - i), 0), Vector2(cw, ch))


func _point(i: int) -> Vector2:
	var r := _board_rect(); var step := r.size.x / 6.0
	return r.position + Vector2(step * (1 + i % 5), step * (1 + i / 5))


func _gui_input(e: InputEvent) -> void:
	var tap: bool = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)
	if not tap or over or turn != 1:
		return
	if game == "o-an-quan":
		for i in Oaq.PITS[1]:
			if _cell(i).has_point(e.position) and s.c[i] > 0:
				selected = i
				var c := _cell(i)
				_arrows[0].position = c.position + Vector2(-150, c.size.y + 8); _arrows[1].position = c.position + Vector2(c.size.x - 10, c.size.y + 8)
				for b in _arrows:
					b.visible = true
	else:
		for i in 25:
			if _point(i).distance_to(e.position) < _board_rect().size.x / 14.0:
				if s.b[i] == 1:
					selected = i
				elif selected >= 0:
					_human({"from": selected, "to": i})
				return


# --- drawing -------------------------------------------------------------------------------------
func _draw() -> void:
	var r := _board_rect()
	draw_rect(r.grow(18), WOOD.darkened(0.25)); draw_rect(r.grow(12), WOOD)
	if game == "o-an-quan":
		_draw_oaq(r)
	else:
		_draw_ganh(r)


func _draw_oaq(r: Rect2) -> void:
	var g: Dictionary = _shown if not _shown.is_empty() else s
	var f := get_theme_default_font()
	for i in 12:
		var c := _cell(i); var hot := i == _spot or i == selected
		if i % 6 == 0:
			draw_circle(c.get_center(), c.size.x * 0.48, WOOD.lightened(0.25 if hot else 0.12))
		else:
			draw_rect(c.grow(-4), WOOD.lightened(0.3 if hot else 0.15))
		draw_rect(c.grow(-4), INK, false, 2.0)
		var n: int = g.c[i]
		var rng := RandomNumberGenerator.new(); rng.seed = i * 977 + 13
		for k in mini(n, 40):
			var p := c.get_center() + Vector2(rng.randf_range(-0.32, 0.32) * c.size.x, rng.randf_range(-0.3, 0.3) * c.size.y * (0.5 if i % 6 == 0 else 1.0))
			draw_circle(p, 5.0, Color("#8d8d96")); draw_circle(p + Vector2(-1.5, -1.5), 2.0, Color("#c9c9d2"))
		if g.big.get(i, 0):
			draw_circle(c.get_center() + Vector2(0, -c.size.y * 0.25), 15.0, Color("#6b6b74")); draw_circle(c.get_center() + Vector2(-4, -c.size.y * 0.25 - 4), 5.0, Color("#b8b8c0"))
		var label := str(n) + (" +quan" if g.big.get(i, 0) else "")
		draw_string(f, c.position + Vector2(8, c.size.y - 8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, INK)
	if _hand > 0 and _spot >= 0:
		draw_string(f, _cell(_spot).position + Vector2(0, -8), "Trên tay: %d" % _hand, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
	draw_string(f, r.position + Vector2(0, r.size.y + 44), "Hàng dưới là của bạn", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, BLUE)
	draw_string(f, r.position + Vector2(0, -24), "Hàng trên là của máy", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, RED)


func _draw_ganh(r: Rect2) -> void:
	for i in 25:
		for n in Ganh.neighbours(i):
			if n.to > i:
				draw_line(_point(i), _point(n.to), INK, 3.0)
	var lit := {}
	if selected >= 0:
		for n in Ganh.neighbours(selected):
			if s.b[n.to] == 0:
				lit[n.to] = true
	var rad := r.size.x / 16.0
	for i in 25:
		var p := _point(i)
		if lit.has(i):
			draw_circle(p, rad * 0.5, Color("#ffd54a"))
		if s.b[i]:
			draw_circle(p + Vector2(0, 3), rad, INK)
			draw_circle(p, rad, BLUE if s.b[i] == 1 else RED)
			if i == selected or i == _spot:
				draw_arc(p, rad + 4, 0, TAU, 32, Color("#ffd54a"), 4.0)
