extends Control
## The map in the corner, drawn from the same data as the web build's minimap. Tap it for the big map.

const COL := {"house": "#b5651d", "dinh": "#c0392b", "school": "#e0a030", "chua": "#d35400", "mieu": "#d35400",
	"terrace": "#c9b800", "stage": "#9b59b6", "kiln": "#8e5a3a"}
const LABELS := [["Đình làng", 0, -33], ["Làng Ta", 0, 30], ["Chùa Một Cột", 22, -47], ["Ruộng bậc thang", -78, 4]]

const NUDGE := [Vector2(0, 0), Vector2(26, 0), Vector2(-26, 0), Vector2(0, -18), Vector2(26, -18), Vector2(-26, -18), Vector2(0, 18), Vector2(26, 18), Vector2(-26, 18), Vector2(0, -36), Vector2(26, -36), Vector2(-26, -36), Vector2(0, 36), Vector2(0, -54), Vector2(0, 54)]
const Modes := preload("res://scripts/core/modes.gd")

var view: Node3D # the village view: data, pos, face, npc bodies
var big := false
var land := Control.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	land.show_behind_parent = true; land.mouse_filter = Control.MOUSE_FILTER_IGNORE; land.set_anchors_preset(Control.PRESET_FULL_RECT); land.draw.connect(_land); add_child(land)



func _enter_tree() -> void: get_viewport().size_changed.connect(_place); _place()
func _exit_tree() -> void: get_viewport().size_changed.disconnect(_place)


## Small, in its row under the buttons; big, over everything in the middle of the window.
func _place() -> void:
	var view_size := get_viewport_rect().size; var low := minf(view_size.x, view_size.y); var n := low * 0.86 if big else 110.0 if low < 600 else 150.0
	top_level = big; z_index = 5 if big else 0
	if big: custom_minimum_size = Vector2.ZERO; size = Vector2(n, n); global_position = (view_size - size) / 2
	else: custom_minimum_size = Vector2(n, n)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN; land.queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed or e is InputEventScreenTouch and e.pressed:
		big = not big; _place(); accept_event()


var _wait := 0.0

func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0: # ten times a second is plenty for a map
		_wait = 0.1; queue_redraw()


## The land, drawn once: redrawing it ten times a second made about 40 new graphics buffers each time.
func _land() -> void:
	if view == null or view.data.is_empty():
		return
	var d: Dictionary = view.data; var R: float = d.RADIUS; var n := size.x; var k := n / (R * 2 + 8)
	var X := func(v: float) -> float: return n / 2 + v * k
	land.draw_circle(Vector2(n / 2, n / 2), n / 2, Color("#2fa8dc"))
	land.draw_circle(Vector2(n / 2, n / 2), R * k, Color("#86d86a"))
	for p in d.PATCHES: # all the water you can fall into
		if not d.SOIL[p.kind].get("water", false): continue
		if p.has("r"): land.draw_circle(Vector2(X.call(p.x), X.call(p.z)), maxf(2, p.r * k), Color("#3fb8e6"))
		else: var half := sqrt(maxf(0.0, R * R - pow(absf(p.x) + p.hw, 2))); var from: float = maxf(-half, p.z - p.hd); land.draw_rect(Rect2(X.call(p.x - p.hw), X.call(from), maxf(1.5, p.hw * 2 * k), (minf(half, p.z + p.hd) - from) * k), Color("#3fb8e6"))
	for r in d.ROADS:
		land.draw_line(Vector2(X.call(r[0]), X.call(r[1])), Vector2(X.call(r[2]), X.call(r[3])), Color("#e8c98e"), maxf(2, r[4] * k))
	for p in d.PROPS:
		if p.kind == "field":
			land.draw_rect(Rect2(X.call(p.x - p.w / 2), X.call(p.z - p.d / 2), p.w * k, p.d * k), Color("#5aa848")); continue
		if COL.has(p.kind) and p.get("r", 0) > 0:
			var rr: float = maxf(2, p.r * k); land.draw_rect(Rect2(X.call(p.x) - rr, X.call(p.z) - rr, rr * 2, rr * 2), Color(COL[p.kind]))


func _draw() -> void:
	if view == null or view.data.is_empty():
		return
	var d: Dictionary = view.data; var R: float = d.RADIUS; var n := size.x; var k := n / (R * 2 + 8)
	var X := func(v: float) -> float: return n / 2 + v * k
	for e in view.folk.npcs:
		var q: Vector3 = e.body.position; var game: bool = e.n.has("game")
		draw_circle(Vector2(X.call(q.x), X.call(q.z)), (5.0 if big else 3.5) if game else 2.0, Color("#ffd54a") if game else Color.WHITE)
	if big:
		var f := get_theme_default_font()
		var em := clampi(int(n / 32), 12, 17); var names := LABELS.duplicate(); var taken: Array[Rect2] = []
		for p in d.PROPS: if p.kind == "sign": names.append([p.text.left(1) + p.text.substr(1).to_lower(), p.x, p.z + 5])
		for e in view.folk.npcs: if e.n.has("game"): names.append(["%s: %s" % [e.n.name, Modes.GAMES[e.n.game].name], e.body.position.x, e.body.position.z - 4])
		for l in names: # up, down or aside until it covers no other, and in from the round edge until all of it is on the map
			var w := f.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, em).x + 8
			for by in NUDGE:
				var y: float = X.call(l[2]) + by.y; var far := absf(y - 4 - n / 2) + em * 0.62; var room := sqrt(maxf(0.0, pow(n / 2 - 4, 2) - far * far)) - w / 2
				if room < 0: continue
				var box := Rect2(clampf(X.call(l[1]) + by.x, n / 2 - room, n / 2 + room) - w / 2, y - em + 1, w, em + 3)
				if taken.any(func(o: Rect2): return o.intersects(box)): continue
				taken.append(box); draw_rect(box, Color(1, 1, 1, 0.85)); draw_string(f, Vector2(box.position.x + 4, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, em, Color("#3b2412")); break
	for m in view.places.sent: # where you are sent: the same gem as over the place
		var q: Vector2 = view.places.spot(m, view.t); var at := Vector2(X.call(q.x), X.call(q.y)); var r := 9.0 if big else 7.0
		var gem := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.75, 0), at + Vector2(0, r), at + Vector2(-r * 0.75, 0)])
		draw_colored_polygon(gem, Color("#ffb300")); draw_polyline(gem + PackedVector2Array([gem[0]]), Color("#3b2412"), 1.5)
	var a: float = view.face; var c := Vector2(X.call(view.pos.x), X.call(view.pos.z)); var s := 9.0 if big else 6.0
	var tri := PackedVector2Array([c + Vector2(sin(a), cos(a)) * s, c + Vector2(sin(a + 2.5), cos(a + 2.5)) * s * 0.8, c + Vector2(sin(a - 2.5), cos(a - 2.5)) * s * 0.8])
	draw_colored_polygon(tri, Color("#eb4b3d")); draw_polyline(tri + PackedVector2Array([tri[0]]), Color.WHITE, 2)
