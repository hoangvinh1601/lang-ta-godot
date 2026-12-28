extends Control
## Classic paper board. With mini = true it is the arena minimap (shows the item ring and players).

signal cell_tapped(cell: int) ## taken or not

const ItemDraw := preload("res://scripts/render/item_draw.gd")
const MARGIN := preload("res://scripts/game/arena_state.gd").MARGIN

var mini := false
var me := ""
var s := {}


func show_state(state: Dictionary, my_id: String) -> void:
	s = state
	me = my_id
	queue_redraw()


func _layout() -> Array: # [origin, cell size]
	var n: float = s.n
	var pad := MARGIN if mini else 0.0
	var side := minf(size.x, size.y)
	var cell := side / (n + 2.0 * pad)
	var origin := (size - Vector2(side, side)) / 2.0 + Vector2(pad, pad) * cell
	return [origin, cell]


## On a square where nothing can go the board shakes its head.
var _no := 0.0
func refuse() -> void: _no = 0.35
func _process(dt: float) -> void: _no = maxf(0.0, _no - dt)


func _draw() -> void:
	if s.is_empty():
		return
	var n: int = s.n
	var lay := _layout()
	var o: Vector2 = lay[0] + Vector2(sin(_no * 50.0) * _no * 24.0, 0)
	var cell: float = lay[1]
	if mini:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.8, 0.43, 0.85))
	draw_rect(Rect2(o, Vector2(n, n) * cell), Color("#fff8e1"))
	var grid := Color("#cfb47c")
	for i in n + 1:
		draw_line(o + Vector2(i * cell, 0), o + Vector2(i * cell, n * cell), grid)
		draw_line(o + Vector2(0, i * cell), o + Vector2(n * cell, i * cell), grid)
	if _on >= 0 and int(s.board[_on]) == 0:
		for r in [Rect2(o + Vector2(_on % n, 0) * cell, Vector2(1, n) * cell), Rect2(o + Vector2(0, _on / n) * cell, Vector2(n, 1) * cell)]: draw_rect(r, Color("#ffd54a", 0.4))
	var win: Array = s.line
	for i in n * n:
		var t := int(s.board[i])
		if t == 0:
			continue
		var at := o + Vector2(i % n + 0.5, i / n + 0.5) * cell
		if win.has(float(i)) or win.has(i):
			draw_rect(Rect2(at - Vector2(cell, cell) / 2, Vector2(cell, cell)), Color("#ffd54a"))
		ItemDraw.draw(self, s.kinds[i], at, cell * 0.36, t)
	if not mini:
		return
	for it in s.items:
		draw_circle(o + Vector2(it[3], it[4]) * cell, 2.2, ItemDraw.FILL[int(it[1])])
	for p in s.players:
		var mine: bool = p.id == me
		draw_circle(o + Vector2(p.x, p.z) * cell, 4.5 if mine else 3.2, Color("#ffd54a") if mine else ItemDraw.DARK[int(p.team)])


## The square under your finger or mouse button lights up with its row and column; it counts when you let go.
var _on := -1
func _gui_input(e: InputEvent) -> void:
	if mini or s.is_empty() or not (e is InputEventMouse) or s.over: return
	var down: bool = e is InputEventMouseButton and e.pressed or e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _on != -1
	var lay := _layout(); var c := Vector2i(((e.position - lay[0]) / lay[1]).floor()); var n: int = s.n; var at: int = c.y * n + c.x if Rect2i(0, 0, n, n).has_point(c) else -1
	if e is InputEventMouseButton and not e.pressed and _on >= 0 and at >= 0: cell_tapped.emit(at)
	_on = at if down else -1; queue_redraw()
