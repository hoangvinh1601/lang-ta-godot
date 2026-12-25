extends RefCounted
## The boards of Ô ăn quan and Cờ gánh drawn flat, for the paper board and for the lessons, as the web build's folk2d.js.
## at: the square the board is drawn in. ui: {sel: chosen place, step: one step of a sowing, fx: the last move and the pieces it turned}

const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
const ItemDraw := preload("res://scripts/render/item_draw.gd")
const Style := preload("res://scripts/render/style.gd")
const INK := Style.INK
const WOOD := Color("#f0dcae")
const SUN := Style.SUN
const HOT := Color("#ffb300")


static func _round(ci: CanvasItem, r: Rect2, bg: Color, edge := INK, corner := 24, width := 3) -> void:
	var s := StyleBoxFlat.new(); s.bg_color = bg; s.border_color = edge; s.set_border_width_all(width); s.set_corner_radius_all(corner); ci.draw_style_box(s, r)


static func _text(ci: CanvasItem, mid: Vector2, text: String, size: float, color := INK) -> void:
	var f := Style.font(800); var px := maxi(14, roundi(size)); var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	ci.draw_string(f, mid + Vector2(-w / 2, px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## A tag with a few words, kept inside `within`.
static func _tag(ci: CanvasItem, mid: Vector2, text: String, size: float, within: Rect2, color := INK) -> void:
	var px := maxi(15, roundi(size)); var w := Style.font(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + px * 1.4
	mid.x = clampf(mid.x, within.position.x + w / 2, maxf(within.position.x + w / 2, within.end.x - w / 2))
	_round(ci, Rect2(mid - Vector2(w / 2, px * 0.9), Vector2(w, px * 1.8)), Color("#fffdf5"), color, int(px * 0.7)); _text(ci, mid, text, px, color)


# ---------- Ô ăn quan ----------
## at: the strip the squares fill, as tall as there is room for; a lesson has a square to draw in, strip() is the middle of it.
static func strip(square: Rect2) -> Rect2: var h := square.size.x * 0.314; return Rect2(square.position.x, square.get_center().y - h / 2, square.size.x, h)


## Square i: 0 and 6 are the ends, 1 to 5 the row at the bottom, 7 to 11 the one at the top.
static func pit(at: Rect2, i: int) -> Rect2:
	var w := at.size.x / 7.0; var h := at.size.y / 2; var y := at.position.y
	if i % 6 == 0: return Rect2(at.position.x + w * i, y, w, h * 2)
	return Rect2(at.position.x + w * i, y + h, w, h) if i < 6 else Rect2(at.position.x + w * (12 - i), y, w, h)


static func oaq(ci: CanvasItem, s: Dictionary, at: Rect2, mine: bool, ui := {}) -> void:
	var step: Dictionary = ui.get("step", {}); var g: Dictionary = step.get("s", s); var sel: int = ui.get("sel", -1); var w := at.size.x / 7.0
	var tall := minf(1.4, at.size.y / 2 / w / 1.1); _round(ci, at.grow(6), WOOD)
	for i in 12:
		var c := pit(at, i); var end := i % 6 == 0; var bg := Color("#ffe680") if i == sel and step.is_empty() else (Color("#fff3c4") if mine and i in Oaq.PITS[1] and g.c[i] > 0 and step.is_empty() else Color("#f7e8c4"))
		var edge := INK
		if step.get("i", -1) == i: edge = {"eat": Color("#eb4b3d"), "end": Color("#8a6a40")}.get(step.k, HOT) # where the hand is now
		_round(ci, c.grow(-3), bg, edge, int(c.size.x * 0.45) if end else 6, 3 if edge == INK else 6)
		if g.big.get(i, 0): ci.draw_circle(c.position + Vector2(c.size.x / 2, c.size.y * 0.32), w * 0.16, Color("#6b5a4a"))
		for k in int(g.c[i]):
			var a := k * 2.4; var d := w * (0.08 + (k % 6) * 0.045 * minf(tall, 1.2))
			ci.draw_circle(c.position + Vector2(c.size.x / 2, c.size.y * (0.6 if end else 0.42)) + Vector2(cos(a), sin(a)) * d, w * 0.055 * tall, [Color("#8d8d96"), Color("#a39a8a"), Color("#7a7a84")][k % 3])
		_text(ci, c.end - Vector2(c.size.x / 2, 6.0 + maxf(14.0, w * 0.18) * 0.55 + (w * 0.09 if end else 0.0)), str(g.c[i] + (10 if g.big.get(i, 0) else 0)), w * 0.18)
	if not step.is_empty():
		var words: String = {"pick": "Bốc %d viên" % step.hand, "drop": "Còn %d viên" % step.hand if step.hand else "Hết sỏi trên tay", "eat": "Ăn %d điểm!" % step.get("v", 0), "end": "Gặp ô quan, dừng" if step.get("why") == "quan" else "Hai ô trống, mất lượt"}[step.k]
		_tag(ci, Vector2(pit(at, step.i).get_center().x, at.get_center().y), words, w * 0.15, at, Color("#eb4b3d") if step.k == "eat" else INK)
	for t in [2, 1]: _text(ci, Vector2(at.get_center().x, at.get_center().y + (at.size.y / 2 + maxf(22.0, w * 0.35)) * (1 if t == 1 else -1)), "Đội %s: %d điểm" % [["Xanh", "Đỏ"][t - 1], g.score[t]], w * 0.2, ItemDraw.FILL[t])


# ---------- Cờ gánh ----------
static func point(at: Rect2, i: int) -> Vector2:
	return at.position + Vector2(i % 5 + 0.5, i / 5 + 0.5) * at.size.x / 5.0


static func ganh(ci: CanvasItem, s: Dictionary, at: Rect2, ui := {}) -> void:
	var sel: int = ui.get("sel", -1); var fx: Dictionary = ui.get("fx", {}); var step := at.size.x / 5.0
	_round(ci, at, WOOD)
	for i in 25:
		for n in Ganh.neighbours(i): if n.to > i: ci.draw_line(point(at, i), point(at, n.to), Color("#8a6a40"), 2.0, true)
	if sel >= 0:
		ci.draw_circle(point(at, sel), step * 0.42, Color(SUN, 0.5))
		for n in Ganh.neighbours(sel): if s.b[n.to] == 0: ci.draw_circle(point(at, n.to), step * 0.18, SUN)
	for i in 25: if s.b[i]: ItemDraw.draw(ci, "non-la" if s.b[i] == 1 else "gao-dua", point(at, i), step * 0.3, s.b[i])
	if fx.is_empty(): return
	var a := point(at, fx.from); var b := point(at, fx.to); ci.draw_dashed_line(a, b, HOT, step * 0.08, step * 0.14)
	for i in fx.turned: ci.draw_arc(point(at, i), step * 0.4, 0, TAU, 32, Color("#eb4b3d"), step * 0.06, true)
	if fx.turned.size(): _tag(ci, b - Vector2(0, step * 0.55), "Gánh! Đổi màu 2 quân" if fx.turned.size() == 2 else "Ăn %d quân!" % fx.turned.size(), step * 0.16, at, Color("#eb4b3d"))


## Places whose piece changed sides between two boards.
static func turned(before: Dictionary, after: Dictionary) -> Array:
	return range(25).filter(func(i): return before.b[i] and after.b[i] and before.b[i] != after.b[i])
