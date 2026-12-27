extends Label
## What somebody says: a white pill over their head, on the window and not in the village, so it is as easy to read from far off
## as from near by. Whoever makes one puts it on a sheet of its own (sheet) and calls over() each frame.
const Style := preload("res://scripts/render/style.gd")
const WIDE := 200.0 # of the words, at most, unless there is more room across than down


## Lies over the picture and under the buttons, and goes away with whoever it belongs to.
static func sheet(of: Node3D) -> CanvasLayer:
	var l := CanvasLayer.new(); l.layer = -1; of.add_child(l); of.visibility_changed.connect(func(): l.visible = of.is_visible_in_tree()); return l


func _init() -> void:
	var like := Style.chip("", 16); theme = Style.theme(); add_theme_font_size_override("font_size", 16); add_theme_stylebox_override("normal", like.get_theme_stylebox("normal")); like.free()
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false


var words := ""; var _wide := 0.0
func tell(what: String, wide := WIDE) -> void:
	if words == what and _wide == wide: return
	words = what; _wide = wide; var font := get_theme_font("font"); var lines := [""] # broken by hand: a label that wraps by itself knows its height only a frame later
	for w in what.split(" "):
		var longer: String = w if lines[-1] == "" else lines[-1] + " " + w
		if font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= wide: lines[-1] = longer
		else: lines.append(w)
	text = "\n".join(lines); reset_size()


## Over a place in the village, whole: it slides back in at the sides of the window and below what lies at its top (covered).
## call: from out of the picture: it stays at the edge on that side.
func over(cam: Camera3D, at: Vector3, window: Vector2, covered: Array, call := false) -> void:
	var p := cam.unproject_position(at); var seen := not cam.is_position_behind(at) and p.x > -window.x * 0.05 and p.x < window.x * 1.05 and p.y < window.y
	visible = seen or call
	if not visible: return
	if not seen: p = Vector2(0.0 if cam.to_local(at).x < 0.0 else window.x, window.y * 0.33)
	var to := Vector2(clampf(p.x - size.x / 2.0, 8.0, maxf(8.0, window.x - size.x - 8.0)), maxf(8.0, p.y - size.y))
	for c: Rect2 in covered: if c.position.y < window.y * 0.3 and to.x + size.x > c.position.x and to.x < c.end.x: to.y = maxf(to.y, c.end.y + 6.0)
	position = to
