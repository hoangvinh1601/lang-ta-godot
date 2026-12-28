extends "res://scripts/render/yard.gd"
## Cờ gánh and Ô ăn quan on a low wooden bed in a yard, played with your hand, as the web build's board3d.js.
## Cờ gánh: take a piece and put it on a yellow spot, by two presses or by carrying it there: it is right under the pointer, and near a
## yellow spot that spot lights up and the piece lies over it (_lit). Captured pieces turn over to the other side's colour. Ô ăn quan: press a square, then one of the two arrows; the hand sows by itself, yours and theirs alike.
## Whatever you press, something happens on the board or a line beside it says why not (tell). The villager across the table plays
## the same way. The same use as flat_board.gd: show_state(g, team, dt), busy(), shown(), moved(move); saying(): the line at the top.

const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
const Turn := preload("res://scripts/game/turn_game.gd")
const Folk := preload("res://scripts/render/folk2d.gd")
const Hand := preload("res://scripts/render/hand.gd")
const TOP := 1.0        # height of the board
const TIPS := 0.62     # from the middle of the hand to its fingertips: they are at the place, the hand is beside it
const STEP := 1.5       # between two points of Cờ gánh
const YELLOW := Color("#ffd54a"); const RED := Color("#eb4b3d"); const WHITE := Color.WHITE

signal moved(move: Dictionary)

var mine: Hand
var theirs: Hand
var point := Vector3.ZERO # where your finger or mouse is on the board, reckoned at the height where what stands there looks to be (_eye_level): on the bare board behind it is already the next row
var pointing := false
var _across: Node3D; var _bones: Skeleton3D
var _shown := {}          # the board as it lies there now; it runs behind the rules while hands are moving
var _seen := 0
var _by_hand := 0         # moves of yours your hand has already made on the board
var _shake := 0.0
var _t := 0.0
var _corners: Array = []
var _marks := {} # shape -> [mesh, how many lie there now, the nodes]
var _tag: Label3D
var oaq := false


## The table, the villager across it and both pairs of hands: made a frame before the game stands (main.gd).
func players() -> void:
	oaq = game == "o-an-quan"
	_across = Look.person({"outfit": "ba-ba", "shirt": 0xeb4b3d, "hat": "la"}, 3.4, Clay.mat()); _across.position = Vector3(0, 0, -_deep() / 2 - 0.75); add_child(_across); Clay.blob(_across); anim(_across, "idle")
	_bones = _across.find_children("*", "Skeleton3D", true, false)[0]
	mine = Hand.new(Color("#ffdcc0"), Color("#5b86c9")); theirs = Hand.new(Color("#e8b894"), RED); theirs.rotation.y = PI
	mine.rest = Vector3(3.5, TOP + 1.0, 3.4) if oaq else Vector3(4.6, TOP + 1.0, 3.0); theirs.rest = Vector3(-1.6, TOP + 0.55, -2.4) if oaq else Vector3(-1.4, TOP + 0.55, -3.2)
	_own = Look.person(Avatar.load_saved(), 3.0, Clay.mat()); Clay.blob(_own); ringed(_own); _own.visible = false; add_child(_own) # you, when you get up for a while
	for h in [mine, theirs]: add_child(h); h.floor_y = TOP; h.position = h.rest
	_table()


func _deep() -> float: return 5.4 if oaq else 7.9


func _ready() -> void:
	scene(); if oaq: _sums = Control.new(); _sums.mouse_filter = Control.MOUSE_FILTER_IGNORE; _sums.draw.connect(_draw_sums); hud.add_child(_sums)


func _table() -> void:
	var wide := 12.0 if oaq else 7.9; var deep := _deep()
	for i in 5: # the planks of the bed
		var p := BoxMesh.new(); p.size = Vector3(wide, 0.36, deep / 5 - 0.03); mesh(p, Clay.mat(Color("#a8743f") if i % 2 else Color("#b17c45")), Vector3(0, TOP - 0.18, (i - 2) * deep / 5))
	for x in [-1, 1]:
		var leg := BoxMesh.new(); leg.size = Vector3(0.4, TOP - 0.3, deep - 0.6); mesh(leg, Clay.mat(Color("#7a4b1f")), Vector3(x * (wide / 2 - 0.6), (TOP - 0.3) / 2, 0))
	_corners = [Vector3(-wide / 2, TOP, -deep / 2), Vector3(wide / 2, TOP, -deep / 2), Vector3(-wide / 2, TOP, deep / 2), Vector3(wide / 2, TOP, deep / 2)]
	if not oaq: _corners += [Vector3(-3.7, TOP + 0.55, 4.2), Vector3(3.7, TOP + 0.55, 4.2)] # a piece of your front row held up in your hand
	for k in [["ring", _ring(28)], ["square", _ring(4)]]: _marks[k[0]] = [k[1], 0, []]
	_tag = _label()
	if oaq: _oaq_board()
	else: _ganh_board()


## A flat ring one unit wide, round or square; inner 0: a dot.
func _ring(sides: int, inner := 0.8) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var turn := PI / 4 if sides == 4 else 0.0
	for i in sides:
		var a := TAU * i / sides + turn; var b := TAU * (i + 1) / sides + turn; var o := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
		for q in [o[0], o[1], o[0] * inner, o[1], o[1] * inner, o[0] * inner]: v.append(q); n.append(Vector3.UP)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m


## Rings on the board, laid down afresh each frame from the same few.
func _mark(at: Vector3, color: Color, size: float, shape := "", lift := 0.1) -> void:
	var M: Array = _marks[shape if shape != "" else "square" if oaq else "ring"]; if M[1] == M[2].size(): M[2].append(mesh(M[0], Clay.mat(color), Vector3.ZERO))
	var m: MeshInstance3D = M[2][M[1]]; M[1] += 1; m.visible = true; m.position = Vector3(at.x, TOP + lift, at.z); m.scale = Vector3(size, 1, size); m.material_override = Clay.mat(color)


func _label() -> Label3D:
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; 
	l.font = Style.font(800); l.font_size = 56; l.outline_size = 26; l.modulate = Style.INK; l.outline_modulate = Color("#fffdf5"); l.visible = false; add_child(l)
	return l


## What to do or what the hands are doing, on the line at the top of the screen.
func saying() -> String: return _oaq_words() if oaq else "" if not _my_turn() else "Bấm hoặc kéo tới một chấm vàng" if _held else _last + "Chọn một quân có vòng sáng"
var _last := "" # what the other side has just done


## Words for a place on the board, why nothing happened there or what has: beside the board, never on it.
func tell(text: String, at: Vector3) -> void: hud.tell(text, cam.unproject_position(to_global(Vector3(at.x, TOP + 0.5, at.z))), table_on_screen)


## The part of the window the board takes, with your score that lies before it.
func table_on_screen() -> Rect2:
	var places: Array = _corners.slice(0, 4).map(func(p): return cam.unproject_position(to_global(p))); var r := Rect2(places[0], Vector2.ZERO)
	for p: Vector2 in places: r = r.expand(p)
	return r.expand(cam.unproject_position(to_global(_heaps[1].tag.position + Vector3(0, 0, 0.35)))) if oaq else r


# --- your finger or mouse ---------------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if on_foot(e): return
	if e is InputEventKey and oaq and _pit_on >= 0 and e.pressed and e.keycode in [KEY_LEFT, KEY_RIGHT]:
		for d in [-1, 1]: if _way_at(d).turn == (0.0 if e.keycode == KEY_RIGHT else PI): _by_key = true; _sow(d); return
	if not (e is InputEventMouse): return # a finger comes as the mouse too
	var from := to_local(cam.project_ray_origin(e.position)); var way := cam.project_ray_normal(e.position)
	if way.y < -0.01: point = from + way * ((TOP + _eye_level() - from.y) / way.y); pointing = true
	if not (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or g.is_empty() or g.over: return
	if e.pressed:
		hud.tell("")
		if busy(): _skip()
		elif oaq: _oaq_press()
		else: _down = true; _ganh_press()
	else:
		if _down: _down = false; _ganh_release()
		if e.device == InputEvent.DEVICE_ID_EMULATION: pointing = false # a finger has left the glass
var _down := false # the press that is on now began on the board
var _by_key := false # the arrow key that chose the way is still down


func keys_taken() -> bool:
	_by_key = _by_key and (Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_RIGHT)); return _by_key or _pit_on >= 0


func _my_turn() -> bool: return not about and not g.is_empty() and not g.over and g.turn == 1 and not busy()


func show_state(state: Dictionary, _team: int, dt: float) -> void:
	g = state; round_it(dt); _t += dt; _tag.visible = false
	for k in _marks: _marks[k][1] = 0
	if _shown.is_empty(): _shown = Turn.RULES[game].clone(g.s); _seen = g.move_no; _lay()
	if oaq: _oaq_step(dt)
	else: _ganh_step(dt)
	for M in _marks.values(): for i in range(M[1], M[2].size()): M[2][i].visible = false
	_shake = maxf(0.0, _shake - dt * 2.0)
	aim(Vector3(0, TOP + (4.2 if oaq else 4.9), 5.6 if oaq else 6.2), Vector3(0, TOP, 0.2 if oaq else 0.4), _corners + [Vector3(0, TOP + 1.6, _across.position.z)], true)
	mine.visible = not about; if not about: cam.h_offset += sin(_t * 70.0) * _shake * 0.2
	var size := get_viewport().get_visible_rect().size
	mine.reach(cam.project_position(size * Vector2(0.62, 1.3), cam.position.distance_to(mine.position) * 0.5), 0.7); _their_arm() # your shoulder is yours, under the window; only a little sleeve shows, or it would lie over the board
	for l in [_tag] + _heaps.values().map(func(h): return h.tag): l.pixel_size = 0.52 / size.y # as large as the words on the screen, whatever its shape


## The other hand hangs on the villager's own shoulder: the arm on that side is folded away, or there would be three.
func _their_arm() -> void:
	var left := theirs.position.x > _across.position.x; var use := "upperarm.L" if left else "upperarm.R"; var keep := "upperarm.R" if left else "upperarm.L"
	_bones.set_bone_pose_scale(_bones.find_bone(keep), Vector3.ONE); _bones.set_bone_pose_scale(_bones.find_bone(use), Vector3.ONE * 0.02)
	theirs.reach(_bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone(use)).origin)


func _eye_level() -> float: return 0.12 if oaq else 0.16


## The point so high over the board on the line from your eye to where you point: on the screen it lies under the pointer.
func _sight(up: float) -> Vector3:
	var eye := to_local(cam.get_camera_transform().origin); return point.lerp(eye, (TOP + up - point.y) / maxf(0.1, eye.y - point.y))


## Your fingertips are where you point; the hand waits beside the board while there is nothing for it to do, out of the way of what you look at.
func _my_hand(ready: bool, up: float, dt: float) -> void:
	if ready and pointing: mine.steer(_sight(up) + Vector3(0, 0, TIPS), 0.0, dt, 20.0)
	else: mine.steer(mine.rest, 0.0, dt)


func shown() -> Dictionary: return _shown
func busy() -> bool: return not (_steps if oaq else _go).is_empty() or not g.is_empty() and g.move_no > _seen # or there is a move still to show


func _skip() -> void: _fast = 3.0
var _fast := 1.0 # how quickly the move is shown


func _lay() -> void:
	if oaq: _oaq_lay()
	else: _ganh_lay()


# ---------- Cờ gánh ----------
var _pieces := {}   # point -> what stands on it
var _held := {}     # the piece in your hand: {from, node, fresh: the press that took it is still on, away: it has left its place, over: the point it leans to, k: by how much}
var _nudge := 0.0   # the spots jump: you let go of it elsewhere
const MID := 0.08   # from a piece's foot to what looks like its middle, seen from above
var _go := {}       # a move being shown: {t, from, to, node, turned, after, foe}


func _at(i: int) -> Vector3: return Vector3((i % 5 - 2) * STEP, TOP + 0.08, (i / 5 - 2) * STEP)


func _ganh_board() -> void:
	var b := BoxMesh.new(); b.size = Vector3(5 * STEP, 0.08, 5 * STEP); mesh(b, Clay.mat(Color("#e9cf98")), Vector3(0, TOP + 0.03, 0))
	var lines := [] # whole lines, not one for every pair of points
	for k in 5: lines.append([k * 5, k * 5 + 4]); lines.append([k, 20 + k])
	for e in [[0, 24], [4, 20], [2, 10], [2, 14], [10, 22], [14, 22]]: lines.append(e)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var bar := BoxMesh.new(); bar.size = Vector3(0.09, 0.02, 1.0); mm.mesh = bar; mm.instance_count = lines.size()
	for k in lines.size():
		var a := _at(lines[k][0]); var z := _at(lines[k][1]); mm.set_instance_transform(k, Transform3D(Basis.looking_at(z - a) * Basis.from_scale(Vector3(1, 1, a.distance_to(z))), Vector3((a.x + z.x) / 2, TOP + 0.075, (a.z + z.z) / 2)))
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = Clay.mat(Color("#6b4a22")); add_child(m)
	var line := BoxMesh.new(); line.size = Vector3(0.12, 0.05, 1.0); _marks["dot"] = [_ring(20, 0.0), 0, []]; _marks["link"] = [line, 0, []]


func _link(a: Vector3, b: Vector3) -> void: _mark((a + b) / 2.0, RED, 1.0, "link", 0.13); var M: Array = _marks.link; M[2][M[1] - 1].basis = Basis.looking_at(b - a) * Basis.from_scale(Vector3(1, 1, a.distance_to(b)))


## Nón lá for your side, gáo dừa for theirs; turned over they become the other.
var _molds := {} # one of each side, never on the board: the others are copies that share its shapes
func _piece(team: int) -> Node3D:
	if not _molds.has(team): _molds[team] = _mold(team); tree_exiting.connect(_molds[team].queue_free)
	var o: Node3D = _molds[team].duplicate(); add_child(o); return o


func _mold(team: int) -> Node3D:
	var o := Node3D.new(); var c := Clay.mat(Color.hex((SHIRT[team] << 8) | 0xff))
	if team == 1:
		var hat := CylinderMesh.new(); hat.top_radius = 0.02; hat.bottom_radius = 0.56; hat.height = 0.44; hat.radial_segments = 20; mesh(hat, c, Vector3(0, 0.22, 0), o)
		var band := TorusMesh.new(); band.inner_radius = 0.36; band.outer_radius = 0.42; band.rings = 20; band.ring_segments = 6; mesh(band, Clay.mat(WHITE), Vector3(0, 0.12, 0), o)
	else:
		var bowl := SphereMesh.new(); bowl.radius = 0.42; bowl.height = 0.42; bowl.is_hemisphere = true; bowl.radial_segments = 18; bowl.rings = 6; mesh(bowl, c, Vector3(0, 0.4, 0), o).rotation.x = PI
		var inside := CylinderMesh.new(); inside.top_radius = 0.34; inside.bottom_radius = 0.34; inside.height = 0.02; inside.radial_segments = 18; mesh(inside, Clay.mat(Color("#fff0dc")), Vector3(0, 0.4, 0), o)
		var stem := CylinderMesh.new(); stem.top_radius = 0.05; stem.bottom_radius = 0.05; stem.height = 0.66; stem.radial_segments = 6; mesh(stem, Clay.mat(Color("#a0703c")), Vector3(0.52, 0.52, 0), o).rotation.z = -1.0
	return o


func _ganh_lay() -> void:
	for i in _pieces: _pieces[i].queue_free()
	_pieces = {}
	for i in 25: if _shown.b[i]: _pieces[i] = _piece(_shown.b[i]); _pieces[i].position = _at(i)


## The point nearest to a place, half a step from it or a little more; -1: none is.
func _nearest(p: Vector3, among: Array = range(25)) -> int:
	var best := -1; var least := STEP * 0.75
	for i: int in among: var d := Vector2(p.x - _at(i).x, p.z - _at(i).z).length(); if d < least: least = d; best = i
	return best


func _ways(i: int) -> Array: return Ganh.neighbours(i).map(func(n): return n.to).filter(func(to): return _shown.b[to] == 0)


## The yellow spot that is lit: it is drawn so, and letting go puts the piece there. Nearer to a piece than to the spot, it is not the spot you mean.
func _lit() -> int:
	if _held.is_empty() or not pointing: return -1
	var i := _nearest(point); return -1 if i >= 0 and _shown.b[i] else _nearest(point, _ways(_held.from))


func _ganh_press() -> void:
	var i := _nearest(point)
	if not _my_turn(): tell("Chờ máy đi xong", point); return
	if _held or i < 0: return
	if _shown.b[i] == 1: _take(i)
	else: tell("Đó là quân của máy" if _shown.b[i] else "Bấm một quân của bạn trước", _at(i))


func _take(i: int) -> void:
	if _ways(i).is_empty(): tell("Quân này hết đường, chọn quân khác", _at(i))
	else: _held = {"from": i, "node": _pieces[i], "fresh": _down, "away": false, "over": _at(i), "k": 1.0}


func _put_back() -> void: _held.node.position = _at(_held.from); _held = {}


## Down on the spot that is lit; with none lit it stays in your hand and nothing is played.
func _ganh_release() -> void:
	if _held.is_empty(): return
	var from: int = _held.from; var i := _nearest(point); var to := _lit(); var fresh: bool = _held.fresh; _held.fresh = false
	if to >= 0: _held.node.position = _at(to); _pieces.erase(from); _pieces[to] = _held.node; _shown.b[to] = 1; _shown.b[from] = 0; _held = {}; _by_hand += 1; moved.emit({"from": from, "to": to}) # it is down; the rules then turn the captured ones
	elif i == from:
		if not fresh or _held.away: _put_back() # the first press only takes it; press it again, or bring it back, to put it down there
	elif i >= 0 and _shown.b[i] == 1 and not fresh: _put_back(); _take(i)
	else: _nudge = 1.0; tell("Thả vào một chấm vàng nha" if i < 0 else "Điểm này có quân rồi" if _shown.b[i] else "Chỉ đi một bước theo đường kẻ, tới chấm vàng", point)


func _ganh_step(dt: float) -> void:
	if _go.is_empty() and g.move_no > _seen:
		_seen = g.move_no; _fast = 1.0; var m: Dictionary = g.last.move; var after := Ganh.clone(g.last.before); Ganh.apply(after, g.last.team, m); var done: bool = g.last.team == 1 and _by_hand > 0
		if done: _by_hand -= 1
		else: _shown = Ganh.clone(g.last.before); _ganh_lay()
		var turned := Folk.turned(g.last.before, after); var how := "Gánh" if turned.any(func(i): return turned.has(2 * m.to - i) and Ganh.neighbours(m.to).any(func(n): return n.to == i)) else "Vây"
		_go = {"t": 0.9 if done else 0.0, "from": _at(m.from), "to": _at(m.to), "node": _pieces[m.to if done else m.from], "turned": turned, "after": after, "foe": not done, "words": "%s! Lật %d quân" % [how, turned.size()] if turned else ""}
		_last = "" if g.last.team == 1 or not turned else "Máy %s mất %d quân. " % [how.to_lower(), turned.size()]
	var at := _nearest(point) if pointing else -1; var to := _lit(); _nudge = maxf(0.0, _nudge - dt * 1.6)
	if _held: # carried: under the pointer, or leaning over to the spot that is lit; a finger has left the glass: it waits over its own place
		_held.away = _held.away or pointing and at != _held.from
		if to >= 0 or not pointing: _held.over = _at(to if to >= 0 else _held.from)
		_held.k = lerpf(_held.k, float(to >= 0 or not pointing), minf(1.0, dt * 18.0)); var p := _sight(0.7).lerp(_held.over + Vector3(0, 0.14, 0), _held.k); p.y -= MID; _held.node.position = p
		mine.steer(p + Vector3(0.45, 0.5, 0.1 + TIPS), 1.0, dt, 40.0)
		for i in _ways(_held.from): var k := 1.35 if i == to else 1.0 + _nudge * 0.35 * absf(sin(_nudge * 9.0)); _mark(_at(i), Color("#ffb300"), 0.6 * k); _mark(_at(i), Color("#fff176") if i == to else YELLOW, 0.34 * k, "dot", 0.11)
	else:
		_my_hand(_my_turn(), 0.7, dt)
		if _my_turn(): for i in 25: if _shown.b[i] == 1 and _ways(i): _mark(_at(i), WHITE, 0.84 if i == at else 0.72 + sin(_t * 4.0) * 0.03)
	if _go.is_empty(): theirs.steer(theirs.rest, 0.0, dt); return
	_go.t += dt * _fast
	if _go.foe: # reach (half a second), carry, let go
		var k := clampf((_go.t - 0.5) / 0.8, 0.0, 1.0); var p: Vector3 = _go.from.lerp(_go.to, smoothstep(0.0, 1.0, k)); var up := 1.2 if _go.t < 0.5 else 0.75 + sin(k * PI) * 0.6
		theirs.steer(Vector3(p.x, TOP + up + 0.4, p.z - TIPS), 1.0 if _go.t > 0.4 and _go.t < 1.3 else 0.0, dt)
		if _go.t >= 1.3: _go.node.position = _go.to
		elif _go.t >= 0.5: _go.node.position = Vector3(theirs.position.x, maxf(TOP + 0.08, theirs.position.y - 0.7), theirs.position.z + TIPS)
	if _go.t > 1.3 and _go.words != "": tell(_go.words, _go.to); _go.words = ""
	var flip := clampf((_go.t - 1.3) / 0.5, 0.0, 1.0)
	for i in _go.turned: # a red line from the piece that turned them
		_mark(_at(i), RED, 0.8); _pieces[i].rotation.z = flip * PI; _pieces[i].position.y = TOP + 0.08 + sin(flip * PI) * 0.9
		if _go.t > 1.2: _link(_go.to, _at(i))
	if _go.t > (2.9 if _go.turned else 2.0): _shown = _go.after; _ganh_lay(); _go = {}


# ---------- Ô ăn quan ----------
# Two presses: one of your squares, then one of the two arrows that come up before it. Dots in the colour of each arrow show where
# its first handful goes, a ring where the last stone lands. Then the hand sows by itself, and a line of words says what it does and why it stops.
var _steps: Array = []  # of the sowing being shown, each with its seconds
var _step_t := 0.0
var _gain := 0          # what it has taken so far
var _turns := 0
var _pit_on := -1       # the square you have chosen
const WAYS := {1: Color("#ff8f1f"), -1: Color("#12a5a0")}
var _arrows := {}       # way -> {node, dots}
var _sums: Control      # how many stones lie in each square
var _stones: MultiMesh
var _bigs: Array[MeshInstance3D] = []
var _heaps := {}        # side -> {stones, tag}


## Middle of a square: 1 to 5 your row, 7 to 11 theirs, 0 on the left and 6 on the right.
func _pit(i: int) -> Vector3:
	if i % 6 == 0: return Vector3(-5.0 if i == 0 else 5.0, TOP, 0)
	return Vector3(-4.6 + i * 1.53, TOP, 0.85) if i < 6 else Vector3(4.6 - (i - 6) * 1.53, TOP, -0.85)


func _oaq_board() -> void:
	for i in 12:
		var dark := Clay.mat(Color("#5a3519")); var light := Clay.mat(Color("#e2bd86"))
		for k in 2: # an edge, and the square a little smaller on it
			var m: Mesh
			if i % 6 == 0: var c := CylinderMesh.new(); c.top_radius = 1.0 - 0.05 * k; c.bottom_radius = c.top_radius; c.height = 0.04 + 0.02 * k; c.radial_segments = 28; m = c
			else: var b := BoxMesh.new(); b.size = Vector3(1.47 - 0.1 * k, 0.04 + 0.02 * k, 1.64 - 0.1 * k); m = b
			var n := mesh(m, light if k else dark, _pit(i) + Vector3(0, 0.02, 0)); if i % 6 == 0: n.scale = Vector3(0.86, 1, 1.6)
	for d in WAYS: # the arrows lie on the table before your squares, not on them: a press on a square always means that square
		var a := Node3D.new(); add_child(a); var stem := BoxMesh.new(); stem.size = Vector3(0.7, 0.08, 0.34); mesh(stem, Clay.mat(WAYS[d]), Vector3(-0.27, 0.04, 0), a); var tip := PrismMesh.new(); tip.size = Vector3(0.84, 0.58, 0.08); mesh(tip, Clay.mat(WAYS[d]), Vector3(0.37, 0.04, 0), a).basis = Basis.from_euler(Vector3(-PI / 2, 0, 0)) * Basis(Vector3.BACK, -PI / 2)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = _ring(14, 0.0); mm.instance_count = 11; var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = Clay.mat(WAYS[d]); add_child(n); _arrows[d] = {"node": a, "dots": mm}
	_marks["ring"] = [_ring(26, 0.78), 0, []]
	_stones = _pebbles(80, Color("#9a9aa3"), Vector3.ZERO)
	for q in [0, 6]: var s := SphereMesh.new(); s.radius = 0.36; s.height = 0.6; s.radial_segments = 7; s.rings = 4; _bigs.append(mesh(s, Clay.mat(Color("#5f5f68")), _pit(q) + Vector3(0, 0.32, -0.75)))
	for t in [1, 2]:
		var at := Vector3(-4.9, TOP, 2.35) if t == 1 else Vector3(4.9, TOP, -2.75); var tag := _label(); tag.position = at + (Vector3(0.6, 0, 0.85) if t == 1 else Vector3(-1.5, 0.25, 0)); tag.visible = true; tag.modulate = Color("#1f5fb8") if t == 1 else Color("#b8322a")
		_heaps[t] = {"stones": _pebbles(70, Color("#8d8d96"), at), "tag": tag}


func _pebbles(most: int, color: Color, at: Vector3) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var s := SphereMesh.new(); s.radius = 0.12; s.height = 0.18; s.radial_segments = 8; s.rings = 4; mm.mesh = s; mm.instance_count = most; mm.visible_instance_count = 0
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = Clay.mat(color); n.position = at; add_child(n)
	return mm


func _oaq_lay() -> void:
	var k := 0
	for i in 12:
		for n in int(_shown.c[i]):
			var a := n * 2.4 + i; var r := 0.12 + (n % 7) * 0.07
			_stones.set_instance_transform(k, Transform3D(Basis(), _pit(i) + Vector3(cos(a) * r, 0.13 + n / 7 * 0.12, sin(a) * r + (0.3 if i % 6 == 0 else 0.0)))); k += 1
	_stones.visible_instance_count = k
	for j in 2: _bigs[j].visible = _shown.big.get(j * 6, 0) > 0
	for t in [1, 2]:
		var heap: MultiMesh = _heaps[t].stones; heap.visible_instance_count = mini(70, _shown.score[t]); _heaps[t].tag.text = "%s: %d" % ["Bạn" if t == 1 else "Máy", _shown.score[t]]
		for i in heap.visible_instance_count: var a := i * 2.4; var r := 0.1 + (i % 9) * 0.06; heap.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * r, 0.1 + i / 9 * 0.1, sin(a) * r)))


func _square(p: Vector3) -> int:
	for i in 12:
		var d := p - _pit(i)
		if absf(d.x) < (0.86 if i % 6 == 0 else 0.765) and absf(d.z) < (1.6 if i % 6 == 0 else 0.85): return i
	return -1


## One picture for all the numbers, over the board and under the buttons.
func _draw_sums() -> void:
	if about or _shown.is_empty(): return
	var font := Style.font(800); var r := clampf(cam.unproject_position(to_global(_pit(2))).distance_to(cam.unproject_position(to_global(_pit(3)))) * 0.2, 10.0, 17.0)
	for i in 12:
		var n: int = _shown.c[i] + (10 if _shown.big.get(i, 0) else 0); if n == 0: continue
		var at := cam.unproject_position(to_global(_pit(i) + (Vector3(-0.5 if i == 0 else 0.5, 0.2, 0.9) if i % 6 == 0 else Vector3(0.46, 0.2, 0.56 if i < 6 else -0.56)))); var size := int(r * 1.3); var wide := font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_sums.draw_circle(at, r, Style.INK); _sums.draw_circle(at, r - 1.5, Color("#fffdf5")); _sums.draw_string(font, at + Vector2(-wide / 2.0, size * 0.36), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, size, Style.INK)


## Where the arrow for a way lies, and how it is turned: 0 to the right.
func _way_at(d: int) -> Dictionary:
	var p := _pit(_pit_on); var right := 1.0 if _pit(_pit_on + d).x > p.x else -1.0
	return {"at": Vector3(clampf(p.x, -4.4, 4.4) + right * 0.85, TOP + 0.02, 2.22), "turn": 0.0 if right > 0 else PI}


func _full(i: int) -> bool: return i in Oaq.PITS[1] and _shown.c[i] > 0
func _sow(d: int) -> void: var m := {"pit": _pit_on, "dir": d}; _pit_on = -1; moved.emit(m)


func _oaq_press() -> void:
	var i := _square(point)
	if not _my_turn(): tell("Chờ máy rải xong", point); return
	if _pit_on >= 0 and i < 0:
		for d in WAYS: var w: Vector3 = _way_at(d).at; if Vector2(w.x - point.x, (w.z - point.z) * 1.2).length() < 0.8: _sow(d); return
	if _full(i): _pit_on = -1 if i == _pit_on else i; return
	tell(("Bấm một ô sỏi ở hàng của bạn" if _pit_on < 0 else "Bấm một trong hai mũi tên") if i < 0 else "Ô này hết sỏi, chọn ô khác" if i in Oaq.PITS[1] else "Ô quan không bốc được" if i % 6 == 0 else "Hàng này của máy", point)


func _oaq_words() -> String:
	if _steps.is_empty(): return "" if not _my_turn() else _last + "Chọn một ô sỏi ở hàng của bạn" if _pit_on < 0 else "Chọn một mũi tên. Vòng tròn: nơi viên cuối rơi vào"
	var e: Dictionary = _steps[0]; var says := ""
	match e.k:
		"drop": says = "rải, còn %d viên" % e.hand if e.hand else "rải viên cuối"
		"pick": says = "bốc %d viên" % e.hand if e.first else "ô kế còn sỏi: bốc %d viên rải tiếp" % e.hand
		"eat": says = "gặp ô trống, ăn ô sau: được %d" % e.v
		"end": says = "tới ô quan thì dừng" if e.why == "quan" else "gặp hai ô trống thì dừng"
	return "%s: %s" % ["Bạn" if g.last.team == 1 else "Máy", says]


func _oaq_step(dt: float) -> void:
	if _steps.is_empty():
		if g.move_no > _seen:
			_seen = g.move_no; _turns += 1; _pit_on = -1; _fast = 1.0; _gain = 0; _step_t = 0.0; _shown = Oaq.clone(g.last.before); _lay(); Oaq.sow(Oaq.clone(_shown), g.last.team, g.last.move, _steps)
			var secs := Oaq.pace(_steps, _turns < 5); for i in _steps.size(): _steps[i].merge({"secs": secs[i], "first": i == 0})
		elif str(_shown) != str(g.s): _shown = Oaq.clone(g.s); _lay() # no move: an empty row sown again, the last stones counted
	var yours: bool = not _steps.is_empty() and g.last.team == 1; var hand: Hand = null if _steps.is_empty() else mine if yours else theirs
	if hand:
		var e: Dictionary = _steps[0]; var p := _pit(e.i); _step_t += dt * _fast; var k := minf(1.0, _step_t / e.secs)
		var up := 0.9 - sin(k * PI) * 0.4
		if e.k == "pick": up = 1.2 - sin(k * PI) * 0.9
		elif e.k == "eat": up = k / 0.55 * 1.6 if k < 0.55 else maxf(0.0, 1.6 - (k - 0.55) / 0.15 * 1.6)
		hand.steer(Vector3(p.x, TOP + 0.5 + up, p.z + (TIPS if yours else -TIPS)), 1.0 if e.hand and (e.k != "pick" or k > 0.5) else 0.0, dt)
		_mark(p, RED if e.k == "eat" else WHITE if e.k == "end" else YELLOW, 0.95)
		if e.k != "end": _tag.visible = true; _tag.position = hand.position + Vector3(0.7, 0.35, 0); _tag.text = "+%d" % e.v if e.k == "eat" else str(e.hand)
		if e.k == "eat" and k > 0.7 and not e.has("slam"): e.slam = true; _shake = 0.8; _gain += e.v
		if k >= 1.0:
			_shown = Oaq.clone(e.s); _lay(); _step_t -= e.secs; _steps.pop_front(); if prefs and e.k != "end": prefs.sfx("drop", 0.5)
			if _steps.is_empty():
				if _gain: tell("%s ăn được %d!" % ["Bạn" if yours else "Máy", _gain], p)
				_last = "" if yours else "Máy ăn %d. " % _gain if _gain else "Máy chưa ăn được. "
	if hand != theirs: theirs.steer(theirs.rest, 0.0, dt)
	if hand != mine: _my_hand(_my_turn() and _pit_on < 0, 0.5, dt)
	if _pit_on >= 0 and (not _my_turn() or not _full(_pit_on)): _pit_on = -1
	if _my_turn(): for i in Oaq.PITS[1]: if _full(i): _mark(_pit(i), YELLOW if i == _pit_on else WHITE, 0.95)
	for d in WAYS:
		var w: Dictionary = _arrows[d]; w.node.visible = _pit_on >= 0; w.dots.visible_instance_count = 0; if _pit_on < 0: continue
		var l := _way_at(d); w.node.position = l.at + Vector3(cos(l.turn) * sin(_t * 4.0) * 0.06, 0, 0); w.node.rotation.y = l.turn; var n: int = mini(11, _shown.c[_pit_on]); w.dots.visible_instance_count = n
		for k in n: w.dots.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(0.13, 1, 0.13)), _pit(posmod(_pit_on + d * (k + 1), 12)) + Vector3(d * 0.14, 0.4, 0)))
		if n == _shown.c[_pit_on]: _mark(_pit(posmod(_pit_on + d * n, 12)), WAYS[d], 0.68 if d > 0 else 0.6, "ring", 0.38)
	_sums.queue_redraw()
