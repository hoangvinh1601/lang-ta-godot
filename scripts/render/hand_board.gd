extends "res://scripts/render/yard.gd"
## Cờ gánh and Ô ăn quan on a low wooden bed in a yard, played with your hand, as the web build's board3d.js.
## Cờ gánh: pick a piece up, carry it, put it down; captured pieces turn over to the other side's colour.
## Ô ăn quan: scoop the stones of a square, move the hand to the side you sow to, drop them one by one, slap down to take.
## The villager across the table plays the same way. The same use as flat_board.gd: show_state(g, team, dt), busy(), moved(move).

const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
const Turn := preload("res://scripts/game/turn_game.gd")
const Folk := preload("res://scripts/render/folk2d.gd")
const Hand := preload("res://scripts/render/hand.gd")
const TOP := 1.0        # height of the board
const TIPS := 0.62     # from the middle of the hand to its fingertips: they are at the place, the hand is beside it
const STEP := 1.5       # between two points of Cờ gánh
const TIME := {"pick": 0.9, "drop": 0.42, "eat": 1.1, "end": 0.8} # the other side's hand, for each step of a sowing
const YELLOW := Color("#ffd54a"); const RED := Color("#eb4b3d"); const WHITE := Color.WHITE

signal moved(move: Dictionary)

var mine: Hand
var theirs: Hand
var point := Vector3.ZERO # where your finger or mouse is on the board
var pointing := false
var _across: Node3D; var _bones: Skeleton3D
var _shown := {}          # the board as it lies there now; it runs behind the rules while hands are moving
var _seen := 0
var _by_hand := 0         # moves of yours your hand has already made on the board
var _shake := 0.0
var _t := 0.0
var _corners: Array = []
var _marks: Array[MeshInstance3D] = []; var _mark_mesh: ArrayMesh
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


func _ready() -> void: scene()


func _table() -> void:
	var wide := 12.0 if oaq else 7.9; var deep := _deep()
	for i in 5: # the planks of the bed
		var p := BoxMesh.new(); p.size = Vector3(wide, 0.36, deep / 5 - 0.03); mesh(p, Clay.mat(Color("#a8743f") if i % 2 else Color("#b17c45")), Vector3(0, TOP - 0.18, (i - 2) * deep / 5))
	for x in [-1, 1]:
		var leg := BoxMesh.new(); leg.size = Vector3(0.4, TOP - 0.3, deep - 0.6); mesh(leg, Clay.mat(Color("#7a4b1f")), Vector3(x * (wide / 2 - 0.6), (TOP - 0.3) / 2, 0))
	_corners = [Vector3(-wide / 2, TOP, -deep / 2), Vector3(wide / 2, TOP, -deep / 2), Vector3(-wide / 2, TOP, deep / 2), Vector3(wide / 2, TOP, deep / 2)]
	_mark_mesh = _ring(4 if oaq else 28); _tag = _label()
	if oaq: _oaq_board()
	else: _ganh_board()


## A flat ring one unit wide: round, or square for the squares of Ô ăn quan.
func _ring(sides: int) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var turn := PI / 4 if sides == 4 else 0.0
	for i in sides:
		var a := TAU * i / sides + turn; var b := TAU * (i + 1) / sides + turn; var o := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
		for q in [o[0], o[1], o[0] * 0.8, o[1], o[1] * 0.8, o[0] * 0.8]: v.append(q); n.append(Vector3.UP)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m


## Rings on the board, laid down afresh each frame from the same few.
var _used := 0
func _mark(at: Vector3, color: Color, size: float) -> void:
	if _used == _marks.size(): _marks.append(mesh(_mark_mesh, Clay.mat(color), Vector3.ZERO))
	var m := _marks[_used]; _used += 1; m.visible = true; m.position = Vector3(at.x, TOP + 0.1, at.z); m.scale = Vector3.ONE * size; m.material_override = Clay.mat(color)


func _label() -> Label3D:
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; 
	l.font = Style.font(800); l.font_size = 40; l.outline_size = 16; l.modulate = Style.INK; l.outline_modulate = Color("#fffdf5"); l.visible = false; add_child(l)
	return l


## How many stones, over the hand; what to do with them (tip) stands on the line at the top of the screen.
var tip := ""
func _say(at: Vector3, text: String) -> void:
	_tag.visible = true; _tag.position = at + Vector3(0, 1.1, 0)
	if _tag.text != text: _tag.text = text


# --- your finger or mouse ---------------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if on_foot(e) or not (e is InputEventMouse): return # a finger comes as the mouse too
	var from := to_local(cam.project_ray_origin(e.position)); var way := cam.project_ray_normal(e.position)
	if way.y < -0.01: point = from + way * ((TOP - from.y) / way.y); pointing = true
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed: _release()
		elif busy(): _skip()
		else: _press()


func _my_turn() -> bool: return not about and not g.is_empty() and not g.over and g.turn == 1 and g.move_no == _seen and not busy()


func show_state(state: Dictionary, _team: int, dt: float) -> void:
	g = state; round_it(dt); _t += dt; _tag.visible = false; tip = ""; _used = 0
	if _shown.is_empty(): _shown = Turn.RULES[game].clone(g.s); _seen = g.move_no; _lay()
	if oaq: _oaq_step(dt)
	else: _ganh_step(dt)
	for i in range(_used, _marks.size()): _marks[i].visible = false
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


## Your fingertips are where you point, or your hand waits beside the board.
func _my_hand(up: float, grip: float, dt: float) -> void:
	if pointing: mine.steer(Vector3(point.x, TOP + up, point.z + TIPS), grip, dt, 20.0)
	else: mine.steer(mine.rest, grip, dt)


func shown() -> Dictionary: return _shown
func busy() -> bool: return not _steps.is_empty() if oaq else not _go.is_empty()


func _skip() -> void:
	if oaq: _shown = _steps[-1].s; _steps.clear(); _lay()
	else: _go.t = 99.0


func _press() -> void:
	if oaq: _oaq_press()
	else: _ganh_press()


func _release() -> void:
	if not oaq: _ganh_release()


func _lay() -> void:
	if oaq: _oaq_lay()
	else: _ganh_lay()


## The rules have the move already; the board shows it once your hand has made it.
func _made(move: Dictionary) -> void: _by_hand += 1; moved.emit(move)


# ---------- Cờ gánh ----------
var _pieces := {}   # point -> what stands on it
var _held := {}     # {from, node}: the piece in your hand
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


func _nearest(p: Vector3) -> int:
	for i in 25: if Vector2(p.x - _at(i).x, p.z - _at(i).z).length() < STEP * 0.5: return i
	return -1


func _ganh_press() -> void:
	var i := _nearest(point)
	if _my_turn() and _held.is_empty() and i >= 0 and _shown.b[i] == 1: _held = {"from": i, "node": _pieces[i]}


func _ganh_release() -> void:
	if _held.is_empty(): return
	var from: int = _held.from; var to := _nearest(point); var ok := Ganh.legal(_shown, 1).has({"from": from, "to": to})
	_held.node.position = _at(to if ok else from)
	if ok: _pieces.erase(from); _pieces[to] = _held.node; _shown.b[to] = 1; _shown.b[from] = 0; _made({"from": from, "to": to})
	_held = {}


func _ganh_step(dt: float) -> void:
	if _go.is_empty() and g.move_no > _seen:
		_seen = g.move_no; var m: Dictionary = g.last.move; var after := Ganh.clone(g.last.before); Ganh.apply(after, g.last.team, m); var done: bool = g.last.team == 1 and _by_hand > 0
		if done: _by_hand -= 1
		else: _shown = Ganh.clone(g.last.before); _ganh_lay()
		_go = {"t": 0.9 if done else 0.0, "from": _at(m.from), "to": _at(m.to), "node": _pieces[m.to if done else m.from], "turned": Folk.turned(g.last.before, after), "after": after, "foe": not done}
	_my_hand(1.3 if _held else 1.2, 1.0 if _held else 0.0, dt)
	if _held:
		_held.node.position = Vector3(mine.position.x, TOP + 0.6, mine.position.z - TIPS)
		for n in Ganh.neighbours(_held.from): if _shown.b[n.to] == 0: _mark(_at(n.to), Color("#ffb300"), 0.45)
	elif _my_turn() and pointing: # the piece you would pick up
		var i := _nearest(point); if i >= 0 and _shown.b[i] == 1: _mark(_at(i), YELLOW, 0.72)
	if _go.is_empty(): theirs.steer(theirs.rest, 0.0, dt); return
	_go.t += dt
	if _go.foe: # reach (half a second), carry, let go
		var k := clampf((_go.t - 0.5) / 0.8, 0.0, 1.0); var p: Vector3 = _go.from.lerp(_go.to, smoothstep(0.0, 1.0, k)); var up := 1.2 if _go.t < 0.5 else 0.75 + sin(k * PI) * 0.6
		theirs.steer(Vector3(p.x, TOP + up + 0.4, p.z - TIPS), 1.0 if _go.t > 0.4 and _go.t < 1.3 else 0.0, dt)
		if _go.t >= 1.3: _go.node.position = _go.to
		elif _go.t >= 0.5: _go.node.position = Vector3(theirs.position.x, maxf(TOP + 0.08, theirs.position.y - 0.7), theirs.position.z + TIPS)
	var flip := clampf((_go.t - 1.3) / 0.5, 0.0, 1.0)
	for i in _go.turned: _mark(_at(i), RED, 0.8); _pieces[i].rotation.z = flip * PI; _pieces[i].position.y = TOP + 0.08 + sin(flip * PI) * 0.9
	if _go.t > 2.0: _shown = _go.after; _ganh_lay(); _go = {}


# ---------- Ô ăn quan ----------
var _steps: Array = []  # of the other side's sowing, still to be shown
var _step_t := 0.0
var _sow := {}          # your own, by hand: {pit, dir, log, k}: k is the next step to do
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
	_stones = _pebbles(80, Color("#9a9aa3"), Vector3.ZERO)
	for q in [0, 6]: var s := SphereMesh.new(); s.radius = 0.36; s.height = 0.6; s.radial_segments = 7; s.rings = 4; _bigs.append(mesh(s, Clay.mat(Color("#5f5f68")), _pit(q) + Vector3(0, 0.32, -0.75)))
	for t in [1, 2]:
		var at := Vector3(-4.9, TOP, 2.35) if t == 1 else Vector3(4.9, TOP, -2.75); var tag := _label(); tag.position = at + Vector3(1.5, 0.25, 0) * (1 if t == 1 else -1); tag.visible = true; tag.modulate = Color("#1f5fb8") if t == 1 else Color("#b8322a")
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


func _next() -> Dictionary: return _sow.log[_sow.k] if _sow.has("log") and _sow.k < _sow.log.size() else {}


func _oaq_press() -> void:
	var i := _square(point)
	if not _my_turn(): return
	if _sow.is_empty():
		if i in Oaq.PITS[1] and _shown.c[i] > 0: _sow = {"pit": i, "hand": _shown.c[i]}; _shown.c[i] = 0; _lay()
	elif not _next().is_empty() and _next().k in ["pick", "eat"] and i == _next().i: _go_on() # scoop the next square, or slap down to take it


## One step of your sowing is done: the board after it, then the next, or the end.
func _go_on() -> void:
	var e := _next(); _shown = Oaq.clone(e.s); _lay(); _sow.k += 1
	if e.k == "eat": _shake = 0.8
	if e.k != "drop" and prefs: prefs.sfx("drop", 0.5)
	if not _next().is_empty() and _next().k == "end": _sow.k += 1
	if _next().is_empty(): var m := {"pit": _sow.pit, "dir": _sow.dir}; _sow = {}; _made(m)


func _oaq_step(dt: float) -> void:
	if _steps.is_empty() and _sow.is_empty() and g.move_no > _seen:
		_seen = g.move_no
		if g.last.team == 1 and _by_hand > 0: _by_hand -= 1
		else: _shown = Oaq.clone(g.last.before); _lay(); Oaq.sow(Oaq.clone(_shown), g.last.team, g.last.move, _steps); _step_t = 0.0
	if _steps.is_empty():
		theirs.steer(theirs.rest, 0.0, dt)
		if _sow.is_empty() and str(_shown) != str(g.s) and g.move_no == _seen: _shown = Oaq.clone(g.s); _lay() # an empty row sown again, the last stones counted
	else:
		var e: Dictionary = _steps[0]; var p := _pit(e.i); _step_t += dt; var k := minf(1.0, _step_t / TIME[e.k])
		var up := 0.9 - sin(k * PI) * 0.4
		if e.k == "pick": up = 1.2 - sin(k * PI) * 0.9
		elif e.k == "eat": up = k / 0.55 * 1.6 if k < 0.55 else maxf(0.0, 1.6 - (k - 0.55) / 0.15 * 1.6)
		theirs.steer(Vector3(p.x, TOP + 0.5 + up, p.z - TIPS), 1.0 if e.hand and (e.k != "pick" or k > 0.5) else 0.0, dt)
		_mark(p, RED if e.k == "eat" else YELLOW, 0.95); _say(theirs.position, "+%d điểm" % e.v if e.k == "eat" else "%d viên" % e.hand if e.hand else "Hết sỏi")
		if e.k == "eat" and k > 0.7 and _shake == 0.0 and k < 0.8: _shake = 0.8
		if k >= 1.0: _shown = Oaq.clone(e.s); _lay(); _steps.pop_front(); _step_t = 0.0
	var next := _next(); var full: bool = not _sow.is_empty() and (not _sow.has("log") or next.get("k") == "drop")
	_my_hand(0.85 if full else 1.1, 1.0 if full else 0.0, dt)
	if _sow.is_empty():
		if _my_turn(): for i in Oaq.PITS[1]: if _shown.c[i] > 0: _mark(_pit(i), YELLOW if pointing and _square(point) == i else WHITE, 0.95)
		return
	var on := _square(point) if pointing else -1
	if not _sow.has("log"): # which way: the square on the left or the right
		for d in [-1, 1]:
			var n: int = _sow.pit + d; _mark(_pit(n), YELLOW, 0.95)
			if on == n:
				var from := Oaq.clone(_shown); from.c[_sow.pit] = _sow.hand; _sow.merge({"dir": d, "log": [], "k": 1}); Oaq.sow(from, 1, {"pit": _sow.pit, "dir": d}, _sow.log) # its first step was the scoop
				return
		_say(mine.position, "%d viên" % _sow.hand); tip = "Đưa tay sang ô vàng bên trái hay bên phải"; return
	_mark(_pit(next.i), RED if next.k == "eat" else YELLOW, 0.95)
	if next.k == "drop":
		_say(mine.position, "%d viên" % (next.hand + 1)); tip = "Đưa tay qua ô vàng để rải"
		if on == next.i: _go_on() # a stone drops as your hand passes over
	else: tip = "Bấm ô vàng để bốc rải tiếp" if next.k == "pick" else "Đập! Bấm ô đỏ để ăn"
