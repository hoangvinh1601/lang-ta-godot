extends Control
## "Cách chơi" of the board games, step by step: short moving pictures played by the real rules on the real board.

const Folk := preload("res://scripts/render/folk2d.gd")
const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
const Style := preload("res://scripts/render/style.gd")
const TIME := {"pick": 0.9, "drop": 0.5, "eat": 1.4, "end": 1.2}

signal closed

## Each step: [words, board, move or chosen place]. Boards: null is the start of a game; Cờ gánh lists [row, column, side],
## Ô ăn quan the stones of the twelve squares and which big stones are left.
const STEPS := {
	"co-ganh": [
		["Bàn cờ có 5 × 5 điểm. Mỗi bên 8 quân: bạn là nón lá xanh ở dưới, đối thủ là gáo dừa đỏ ở trên.", null, null],
		["Mỗi lượt bạn đi một quân sang điểm trống ngay bên cạnh, theo đường kẻ (có cả đường chéo). Chạm vào quân, rồi chạm điểm vàng.", null, 22],
		["Gánh: đi vào đúng giữa hai quân đối thủ nằm thẳng hàng, hai quân đó đổi thành quân của bạn.", [[2, 1, 2], [2, 3, 2], [3, 2, 1], [4, 2, 1], [0, 2, 2]], {"from": 17, "to": 12}],
		["Vây (chẹt): quân đối thủ bị bao kín, không còn đường đi, cũng đổi thành quân của bạn.", [[0, 0, 2], [0, 1, 1], [1, 0, 1], [2, 2, 1], [4, 4, 2]], {"from": 12, "to": 6}],
		["Đối thủ hết quân là bạn thắng. Sau 200 nước mà chưa ai hết quân thì bên nhiều quân hơn thắng.", [[1, 1, 1], [2, 2, 1], [3, 3, 1], [0, 4, 1]], null],
	],
	"o-an-quan": [
		["Bàn có 10 ô dân, mỗi ô 5 viên sỏi, và 2 ô quan ở hai đầu, mỗi ô một hòn đá quan (đáng 10 điểm). Hàng dưới là của bạn.", null, null],
		["Đến lượt, bạn chạm một ô của mình rồi chọn rải sang trái hay phải. Bốc hết sỏi trong ô, rải mỗi ô một viên.", null, {"pit": 2, "dir": 1}],
		["Rải hết mà ô kế tiếp còn sỏi thì bốc ô đó rải tiếp. Gặp ô quan thì dừng.", [[0, 2, 0, 0, 1, 0, 0, 5, 5, 5, 5, 5], 1], {"pit": 1, "dir": 1}],
		["Rải hết mà ô kế tiếp trống, ô sau nó có sỏi thì bạn ăn cả ô đó. Ăn được ô quan là thêm 10 điểm.", [[0, 2, 0, 0, 0, 3, 0, 5, 5, 5, 5, 5], 1], {"pit": 1, "dir": 1}],
		["Hàng của bạn hết sỏi thì lấy 5 điểm ra rải lại. Khi cả hai ô quan bị ăn hết, ván kết thúc, ai nhiều điểm hơn thắng.", [[0, 1, 0, 2, 0, 0, 0, 0, 3, 0, 1, 0], 0], null],
	],
}

var game := ""
var k := 0
var _t := 0.0
var _show: Array = []       # [seconds, board, how it is drawn]: one after the other, round and round
var _picture := Control.new()
var _text := Style.label("", 20)
var _count := Style.label("", 18, false)
var _back: Button; var _next: Button


func _init(which: String) -> void: game = which


func _ready() -> void:
	var paper := ColorRect.new(); paper.color = Color("#fdf6e3"); add_child(paper); paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var all := VBoxContainer.new(); all.add_theme_constant_override("separation", 8); add_child(all); all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	_picture.size_flags_vertical = Control.SIZE_EXPAND_FILL; _picture.draw.connect(_paint); all.add_child(_picture)
	var panel := PanelContainer.new(); panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; all.add_child(panel); resized.connect(func(): panel.custom_minimum_size.x = minf(720.0, size.x - 24))
	var box := VBoxContainer.new(); panel.add_child(box); box.add_child(_text); var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); box.add_child(row)
	row.add_child(Style.button("Đóng", closed.emit)); _count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; row.add_child(_count)
	_back = Style.button("‹ Trước", func(): _go(k - 1)); _next = Style.button("Tiếp ›", func(): closed.emit() if k == STEPS[game].size() - 1 else _go(k + 1), true); row.add_child(_back); row.add_child(_next)
	_go(0)


func _go(to: int) -> void:
	k = to; _t = 0.0; var s: Array = STEPS[game][k]; _text.text = s[0]; _count.text = "%d/%d" % [k + 1, STEPS[game].size()]; _back.disabled = k == 0; _next.text = "Xong" if k == STEPS[game].size() - 1 else "Tiếp ›"
	var g := _board(s[1])
	if not s[2] is Dictionary: _show = [[9.0, g, {"sel": s[2] if s[2] != null else -1}]]
	elif game == "co-ganh": # the piece that will go, then the board after it
		var after := Ganh.clone(g); Ganh.apply(after, 1, s[2]); _show = [[1.6, g, {"sel": s[2].from}], [2.9, after, {"fx": {"from": s[2].from, "to": s[2].to, "turned": Folk.turned(g, after)}}]]
	else:
		var log := []; Oaq.sow(Oaq.clone(g), 1, s[2], log); _show = [[1.8, g, {"sel": s[2].pit}]]
		for e in log: _show.append([TIME[e.k], g, {"step": e}])
		_show.append([1.5, log[-1].s, {}])


func _board(b) -> Dictionary:
	var g: Dictionary = (Oaq if game == "o-an-quan" else Ganh).initial()
	if b == null: return g
	if game == "o-an-quan": g.c = b[0].duplicate(); g.big = {0: b[1], 6: b[1]}; return g
	g.b.fill(0)
	for p in b: g.b[p[0] * 5 + p[1]] = p[2]
	return g


func _process(dt: float) -> void: _t += dt; _picture.queue_redraw()


func _paint() -> void:
	var t := fmod(_t, _show.reduce(func(sum, s): return sum + s[0], 0.0)); var now: Array = _show[-1]; var on := _picture.size
	for s in _show:
		if t < s[0]: now = s; break
		t -= s[0]
	var w := minf(on.x, on.y / 0.46) if game == "o-an-quan" else minf(on.x, on.y); var at := Rect2((on - Vector2(w, w)) / 2, Vector2(w, w))
	if game == "o-an-quan": Folk.oaq(_picture, now[1], Folk.strip(at), true, now[2])
	else: Folk.ganh(_picture, now[1], at, now[2])
