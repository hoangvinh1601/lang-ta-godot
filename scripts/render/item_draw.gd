extends RefCounted
## Village items drawn with plain shapes (2D), shared by the classic board and the minimap.

const DARK := {1: Color("#173f78"), 2: Color("#7a1d16")}
const FILL := {1: Color("#2f80ed"), 2: Color("#eb4b3d")}


static func draw(ci: CanvasItem, kind: String, at: Vector2, r: float, team: int) -> void:
	var fill: Color = FILL[team]
	var line: Color = DARK[team]
	var w := maxf(1.5, r * 0.14)
	match kind:
		"non-la":
			_poly(ci, [at + Vector2(-r, r * 0.45), at + Vector2(0, -r * 0.8), at + Vector2(r, r * 0.45)], fill, line, w)
		"gao-dua":
			ci.draw_circle(at + Vector2(-r * 0.15, 0), r * 0.7, fill)
			ci.draw_line(at + Vector2(r * 0.55, 0), at + Vector2(r, -r * 0.7), line, w)
		"trai-buoi":
			ci.draw_circle(at + Vector2(0, r * 0.1), r * 0.75, fill)
			ci.draw_arc(at + Vector2(0, r * 0.1), r * 0.75, 0, TAU, 24, line, w)
			ci.draw_line(at + Vector2(0, -r * 0.62), at + Vector2(r * 0.55, -r * 0.7), Color("#3fae4f"), w * 1.5)
		"con-dieu":
			_poly(ci, [at + Vector2(0, -r), at + Vector2(r * 0.7, -r * 0.1), at + Vector2(0, r * 0.7), at + Vector2(-r * 0.7, -r * 0.1)], fill, line, w)
		"am-tra":
			ci.draw_circle(at + Vector2(0, r * 0.15), r * 0.6, fill)
			ci.draw_arc(at + Vector2(0, r * 0.15), r * 0.6, 0, TAU, 24, line, w)
			ci.draw_line(at + Vector2(r * 0.55, 0), at + Vector2(r, -r * 0.35), line, w)
		_:
			for dx in [-r * 0.5, r * 0.5]:
				ci.draw_rect(Rect2(at + Vector2(dx - r * 0.3, -r * 0.6), Vector2(r * 0.6, r * 1.2)), fill)
				ci.draw_rect(Rect2(at + Vector2(dx - r * 0.3, -r * 0.6), Vector2(r * 0.6, r * 1.2)), line, false, w)
	ci.draw_circle(at + Vector2(-r * 0.25, -r * 0.15), r * 0.14, Color(1, 1, 1, 0.45))


static func _poly(ci: CanvasItem, pts: Array, fill: Color, line: Color, w: float) -> void:
	var p := PackedVector2Array(pts)
	ci.draw_colored_polygon(p, fill)
	p.append(pts[0])
	ci.draw_polyline(p, line, w)
