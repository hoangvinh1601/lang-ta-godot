extends Control
## Classic paper board. With mini = true it is the arena minimap (shows the item ring and players).

signal cell_tapped(cell: int)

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


func _draw() -> void:
	if s.is_empty():
		return
	var n: int = s.n
	var lay := _layout()
	var o: Vector2 = lay[0]
	var cell: float = lay[1]
	if mini:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.8, 0.43, 0.85))
	draw_rect(Rect2(o, Vector2(n, n) * cell), Color("#fff8e1"))
	var grid := Color("#e3cf9f")
	for i in n + 1:
		draw_line(o + Vector2(i * cell, 0), o + Vector2(i * cell, n * cell), grid)
		draw_line(o + Vector2(0, i * cell), o + Vector2(n * cell, i * cell), grid)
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


func _gui_input(event: InputEvent) -> void:
	if mini or s.is_empty() or not (event is InputEventMouseButton and event.pressed):
		return
	var lay := _layout()
	var g: Vector2 = (event.position - lay[0]) / lay[1]
	var n: int = s.n
	if g.x >= 0 and g.y >= 0 and g.x < n and g.y < n:
		cell_tapped.emit(int(g.y) * n + int(g.x))
