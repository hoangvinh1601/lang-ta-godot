extends SceneTree
## Plays the game as a person does, with touches and keys only, on one shape of window (0 to 3): nothing sticks out, nothing you
## press is smaller than a fingertip or lies under something else, what is pressed does what it says, every game can be played to
## its end and the way back leads to where you stood.
## godot --headless --path . --fixed-fps 60 -s tests/screens.gd -- 0   (-- 0 <folder>: with pictures, under xvfb)
const SIZES := [Vector2i(844, 390), Vector2i(390, 844), Vector2i(1366, 768), Vector2i(1920, 1080)]
const FINGER := 44.0 # points
const Caro := preload("res://scripts/core/caro_rules.gd")
const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
var main: Node; var shots := ""; var bad := {}; var nr := 0; var name := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args(); nr = int(a[0]) if a.size() else 0
	if a.size() > 1: shots = a[1]; DirAccess.make_dir_recursive_absolute(shots)
	RenderingServer.render_loop_enabled = false # software drawing is slow, the game is not: drawn only for a picture
	for f in ["life.json", "avatar.json", "settings.json", "keo-co.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	seed(3); await process_frame; root.size = SIZES[nr]; await process_frame
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	if shots != "": main.prefs.set_process(false)
	await first_time(); await fan_dance(); await village(); await menus(); await games()
	for b in bad: printerr("FAIL: %dx%d %s" % [SIZES[nr].x, SIZES[nr].y, b])
	print("%dx%d: %d hỏng" % [SIZES[nr].x, SIZES[nr].y, bad.size()]); main.free(); quit(1 if bad else 0)


func check(ok: bool, what: String) -> bool:
	if not ok: bad["%s: %s" % [name, what]] = true
	return ok


func wait(sec: float) -> void:
	for i in maxi(1, int(sec * 60)): await process_frame


# --- a finger ------------------------------------------------------------------------------------------
var _finger := Vector2.ZERO
func touch(at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new(); e.position = root.get_final_transform() * at; e.pressed = down; _finger = at; Input.parse_input_event(e); await process_frame; await process_frame


func slide(to: Vector2, steps := 6) -> void:
	var from := _finger
	for i in steps:
		var e := InputEventScreenDrag.new(); var at := from.lerp(to, (i + 1.0) / steps); e.position = root.get_final_transform() * at; e.relative = root.get_final_transform().basis_xform(at - _finger); _finger = at; Input.parse_input_event(e); await process_frame


func tap(at: Vector2) -> void: await touch(at, true); await touch(at, false)


func button(text: String) -> BaseButton:
	for b in main.find_children("*", "BaseButton", true, false): if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(text) and not b.is_queued_for_deletion(): return b
	return null


## Presses the button that begins with this text, scrolling to it first where it is in a list.
func press(text: String) -> bool:
	var b := button(text)
	if not check(b != null, "không có nút \"%s\"" % text): return false
	var q: Node = b.get_parent()
	while q:
		if q is ScrollContainer: q.ensure_control_visible(b); await process_frame; await process_frame
		q = q.get_parent()
	await tap(b.get_global_rect().get_center()); await process_frame
	return true


## What a player sees now: every word and button in the window, large enough, on top.
func look(what: String) -> void:
	name = what; await wait(0.2); var says := RegEx.create_from_string("\\((E|F|Shift|phím cách)\\)|WASD"); var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0); var seen := []
	for c in root.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is BaseButton or c is LineEdit or c is TextEdit) or c.size.x < 2 or c.modulate.a < 0.1 or "text" in c and c.text == "" and c is Label: continue
		var r: Rect2 = c.get_global_rect(); var cut := false; var q: Node = c.get_parent()
		while q: cut = cut or q is ScrollContainer and not q.get_global_rect().encloses(r); q = q.get_parent()
		var id: String = (c.text.left(28).replace("\n", " ") if "text" in c else "") + " " + c.get_class()
		if cut: continue
		check(view.encloses(r), "lòi ra ngoài: %s %s" % [id, r])
		if not c is Label: check(minf(r.size.x, r.size.y) >= FINGER, "nhỏ hơn đầu ngón tay: %s %s" % [id, r.size])
		if c is Button and c.autowrap_mode != TextServer.AUTOWRAP_OFF: # its words fit in it
			var need: Vector2 = c.get_theme_font("font").get_multiline_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24, c.get_theme_font_size("font_size")); check(need.y <= r.size.y, "chữ tràn nút: %s cần %d, có %d" % [id, need.y, r.size.y])
		if c is LineEdit or c is TextEdit: # dark on light, the hint in it too
			var paper: Color = c.get_theme_stylebox("normal").bg_color; for k in ["font_color", "font_placeholder_color"]: check(paper.get_luminance() - paper.blend(c.get_theme_color(k)).get_luminance() > 0.35, "chữ khó đọc trong ô nhập: %s" % k)
		if "text" in c: check(says.search(c.text) == null, "nhắc phím khi đang chơi bằng ngón tay: %s" % id)
		if "text" in c and c.text != "": check(c.get_theme_font_size("font_size") >= 14, "chữ nhỏ: %s" % id)
		seen.append([c, r, id])
	for x in seen: # words or buttons lying on each other; a panel in the middle may cover what is behind it
		for y in seen:
			if x[0] == y[0] or not x[0] is BaseButton or y[0].is_ancestor_of(x[0]) or x[0].is_ancestor_of(y[0]) or _panel(x[0]) != _panel(y[0]): continue
			var both: Rect2 = x[1].grow(-3).intersection(y[1].grow(-3)); check(both.get_area() <= 0.0, "đè nhau: %s và %s" % [x[2], y[2]])
	if shots != "":
		RenderingServer.render_loop_enabled = true; for i in 3: await process_frame
		root.get_texture().get_image().save_png("%s/%dx%d-%s.png" % [shots, SIZES[nr].x, SIZES[nr].y, what]); RenderingServer.render_loop_enabled = false


func _panel(c: Node) -> Node:
	while c and not c is PanelContainer: c = c.get_parent()
	return c


# --- the village --------------------------------------------------------------------------------------
func first_time() -> void:
	name = "mở đầu"; check(button("Vào làng") == null, "bấm được Vào làng khi làng chưa dựng xong")
	while not main.village_node.open: await process_frame
	await look("mo-dau"); await press("Vào làng"); await look("tao-nhan-vat"); check(button("Xong") != null, "lần đầu không mời tạo nhân vật")
	await press("Nữ" if button("Nữ") else "Dáng nữ"); await press("Xong"); await look("lang")
	check(main.village_screen.is_visible_in_tree() and main.village_node.folk.look.body == "nu", "nhân vật mới không vào làng")
	check(main.village_screen.hud.next.text != "" and main.village_screen.hud.next.is_visible_in_tree(), "không có dòng chỉ việc tiếp theo")


## Walks to a place with the stick, turning as a player would.
func go(x: float, z: float, near := 0.7, most := 40.0) -> void:
	var v = main.village_node; var c: Vector2 = main.village_screen.stick.get_global_rect().get_center(); await touch(c, true); await slide(c - Vector2(0, 60)); var t := 0.0; var was := Vector2.INF; var stuck := 0
	while t < most:
		var d := Vector2(x - v.pos.x, z - v.pos.z); if d.length() < near: break
		v.yaw = atan2(d.x, d.y); await wait(0.2); t += 0.2; stuck = stuck + 1 if was.distance_to(Vector2(v.pos.x, v.pos.z)) < 0.1 else 0; was = Vector2(v.pos.x, v.pos.z)
		if stuck > 5: break
	await touch(c, false); await wait(0.5)


func village() -> void:
	name = "đi trong làng"; var v = main.village_node; var st: Control = main.village_screen.stick; var from: Vector3 = v.pos; var c := st.get_global_rect().get_center()
	check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(st.get_global_rect()), "cần gạt nằm ở %s" % st.get_global_rect())
	await touch(c, true); await slide(c - Vector2(0, 60)); await wait(2.0); await touch(c, false); await wait(0.5)
	check(v.pos.distance_to(from) > 3.0, "gạt cần 2 giây mà chỉ đi %.1f m" % v.pos.distance_to(from))
	var at: Vector3 = v.pos; await wait(0.5); check(v.pos.distance_to(at) < 0.05, "buông cần mà vẫn đi")
	# to the front of Tí Lém's table, as the first line asks
	var lem: Vector2 = v.Walk.npc_pos(v.data.NPCS.filter(func(n): return n.id == "ti-lem")[0], 0.0)
	await go(lem.x, lem.y + 5.0); await go(lem.x, lem.y + 2.0); await look("ban-caro"); print("cách Tí Lém %.1f m" % Vector2(v.pos.x - lem.x, v.pos.z - lem.y).length())
	check(button("Chơi Caro với Tí Lém") != null, "đứng trước bàn Caro mà không có nút chơi")


## Opens something from the village and comes back: the same village, the same place.
func there_and_back(open: Callable) -> void:
	var v = main.village_node; var at: Vector3 = v.pos; var id: int = v.get_instance_id(); var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	await open.call()
	if not check(main.village_screen.is_visible_in_tree(), "không về được làng"): main.village(); await process_frame
	check(main.village_node.get_instance_id() == id and main.village_node.pos.distance_to(at) < 0.1, "về làng thì đứng ở %s, lúc đi ở %s" % [main.village_node.pos.snapped(Vector3.ONE * 0.1), at.snapped(Vector3.ONE * 0.1)])


func side(text: String) -> void: # one of the buttons that a narrow window keeps behind "Thêm"
	if button(text) == null: await press("Thêm"); await look("them")
	await press(text)


func menus() -> void:
	await there_and_back(func(): await side("Cài đặt"); await look("cai-dat"); await press("‹ Về"))
	await there_and_back(func(): await side("Nhân vật"); await look("nhan-vat"); await press("‹ Về làng"))
	await there_and_back(func(): await press("Trò chơi"); await look("tro-choi"); await press("Cờ gánh"); await look("cach-choi"); await press("‹ Về làng"))
	for p in [["Túi đồ", "tui-do"], ["Việc làng", "viec-lang"]]:
		await press(p[0]); await look(p[1])
		if p[1] == "viec-lang":
			for w in ["Bơi", "Leo cây", "Cày ruộng", "Cưỡi trâu", "Giao báo", "Múa", "Hát", "Làm thơ", "Thuê nhà"]: check(main.village_screen.hud.list.get_children().any(func(l): return l is Label and l.text.begins_with(w)), "thiếu mục %s" % w)
		await press("Đóng"); check(not main.village_screen.hud.panel.visible, "Đóng không đóng")
	# an invitation ends when you walk away from it
	if button("Chơi Caro với Tí Lém"):
		name = "lời mời"; await there_and_back(func(): await press("Chơi Caro với Tí Lém"); await side("Nhân vật"); await wait(2.0); check(main.screen is Control and button("Xong") != null, "bị kéo khỏi màn nhân vật"); await press("‹ Về làng"); await wait(2.0))
	name = "bảng trong làng"; var h = main.village_screen.hud; var D: Dictionary = main.village_node.data; h.life.home = {"kind": "rent", "at": 0.0, "decor": {"giua": "ban-ghe"}}; main.village_node.set_home(D.PROPS.filter(func(p): return p.get("rent", false))[0], h.life.home.decor)
	h.home_panel(); await look("nha"); h.bag(D.NPCS.filter(func(n): return n.get("shop", false))[0]); await look("cho"); h.quiz(h.Jobs.song_quiz(D), "Hát đối", "Liền chị hát: {first}"); await look("hat-doi"); h.panel.visible = false; h.life.home = null; main.village_node.set_home({}, {})
	# catching fish: the green part is there, and stopping in it catches
	name = "bắt cá"; var hud = main.village_screen.hud; hud.catch_panel(); await look("bat-ca"); var z: Array = main.village_node.data.CATCH_ZONE; var fish: int = _fish(); var t := 0
	while t < 600 and not (hud._swing > z[0] + 0.06 and hud._swing < z[1] - 0.06): await process_frame; t += 1
	button("Chụp!").pressed.emit(); check(_fish() == fish + 1, "dừng kim trong vùng xanh mà không được cá")


func _fish() -> int: var b: Dictionary = main.village_screen.hud.life.bag; return b.get("ca-ro", 0) + b.get("ca-loc", 0)


# --- the games ----------------------------------------------------------------------------------------
func games() -> void:
	await there_and_back(func():
		name = "Caro"
		if button("Chơi Caro với Tí Lém"): await press("Chơi Caro với Tí Lém"); await wait(1.5) # as he says: on paper or out in the yard
		else: main.ways("caro")
		await look("caro-chon"); check(button("Đơn đối kháng") != null, "Tí Lém rủ ra sân mà không chọn được sân")
		await press("Đơn truyền thống"); await look("caro-dat"); await press("Chơi với máy"); await caro(); await home("caro"))
	await there_and_back(func(): await press("Trò chơi"); await press("Kéo co"); await press("Đấu đội"); await look("keo-co-dat"); await press("‹ Về"); await press("‹ Về làng"))
	for style in ["Đơn đối kháng", "Team đối kháng"]:
		await there_and_back(func(): await enter("Caro", style); await caro_yard(); await look("san-caro" + ("-doi" if style[0] == "T" else "")); await yard_walk(); await press("‹"))
	for q in [["Ô ăn quan", "Bàn 3D"], ["Cờ gánh", "Bàn 3D"], ["Ô ăn quan", "Bàn giấy"], ["Cờ gánh", "Bàn giấy"]]:
		await there_and_back(func(): await board(q[0], q[1], ["Bàn 3D", "Bàn giấy"].find(q[1]) * 2 + int(q[0] == "Cờ gánh") == nr))
	for g in ["Ném còn", "Nhảy dây", "Kéo co"]: for side in [1, 4]: await there_and_back(func(): await crowd(g, side))
	for q in [["Ném còn", 0], ["Nhảy dây", 1], ["Kéo co", 2]]: await there_and_back(func(): await action(q[0], q[1] == nr))


func enter(game: String, style: String, more := "") -> void:
	name = game; await press("Trò chơi"); await press(game); await press(style)
	if more != "": await press(more)
	await press("Chơi với máy"); await wait(0.3)


## The result is up, says who won and what it paid; then home.
func home(what: String) -> void:
	var before: int = main.village_screen.hud.life.xu
	var t := 0; var b = main.screen.get("board")
	while b and b.has_method("busy") and b.busy() and t < 600: await wait(0.1); t += 1 # the last move is shown to its end first
	check(t < 600, "nước cuối diễn mãi không xong"); t = 0
	while main.screen._result == null and t < 30: await wait(0.1); t += 1
	await look(what + "-het"); var res: Node = main.screen._result
	if not check(res != null and res.is_visible_in_tree(), "hết ván mà không có bảng kết quả"): return
	var words := " ".join(res.find_children("*", "Label", true, false).map(func(l): return l.text)); check("điểm" in words or "quân" in words, "bảng kết quả không có điểm"); check(button("Chơi lại") != null, "không có nút Chơi lại")
	var won := "Đội bạn thắng" in words; check(won == ("thưởng 5 xu" in words), "thắng mà không báo xu, hay ngược lại: " + words)
	await press("Về làng"); await wait(0.1); var paid: int = main.village_screen.hud.life.xu - before; check(paid in ([5, 10, 15] if won else [0, 5, 10]), "được %d xu" % paid); print(what, ": ", words, " +", paid)


## A square is smaller than a finger: put it down nearby, slide to the square that lights up, let go.
func caro() -> void:
	var m = main.screen; var n := 0
	while not m.session.state().over and n < 120:
		var s: Dictionary = m.session.state()
		if s.turn != 1: await wait(0.1); continue
		var cell := Caro.ai_move(s.board, s.n, 1, 2, main.screen.session.g.rng); var lay: Array = m.board._layout(); var at: Vector2 = m.board.get_global_transform() * (lay[0] + Vector2(cell % int(s.n) + 0.5, cell / int(s.n) + 0.5) * lay[1]); await touch(at + (Vector2(3, 2) if cell < s.board.size() / 2 else Vector2(3, -2)) * Vector2(1 if cell % int(s.n) < 7 else -1, 1) * lay[1], true); check(m.board._on >= 0, "đặt ngón tay mà ô không sáng"); await slide(at, 3); await touch(at, false); await wait(0.1); n += 1
		if n == 3: await look("caro")
		check(m.session.state().board[cell] == 1, "chạm ô %d mà quân không xuống" % cell)


## From where you start you see the other side and the hall behind it, whole, under the lines at the top.
func caro_yard() -> void:
	var m = main.screen; name = "sân Caro"; await wait(0.1); var free: Rect2 = m.stage.get_global_rect()
	for p in m.session.state().players:
		if int(p.team) == int(m.me.team): continue
		for h in [0.0, 1.7]: var c: Vector2 = m.arena._cam.unproject_position(Vector3(p.x, h, p.z)); check(free.has_point(c), "đội kia bị chữ che ở %s" % c)
	var hall: Array = main.village_node.data.YARD.filter(func(e): return e[0] == "vn/dinh")[0]; var top: Vector2 = m.arena._cam.unproject_position(Vector3(hall[1], 6.4, hall[2])); check(free.has_point(top), "nóc đình bị chữ che ở %s" % top)


## The village itself stands round a game played on its green, in the same paint, and nothing of it is in the way.
func in_the_village(cam: Camera3D, see: Array) -> void:
	var v = main.village_node; check(v.is_inside_tree() and v.world.is_visible_in_tree() and v.world.get_children().any(func(o): return o.visible and cam.is_position_in_frustum(o.get_aabb().get_center())), "không có cảnh làng phía sau"); check(cam.current, "không nhìn bằng máy quay của trò")
	check(not v.player.visible and not v.folk.tags, "còn thấy mình hay chữ của làng trong trò"); check(v.air.env.background_mode == Environment.BG_SKY, "không có trời")
	for q: Vector3 in see: # the camera's own idea of what is solid
		for S in v.follow.solids: check(not v.follow._between(S, cam.global_position, q, 0.0), "nhà hay cây che người chơi ở %s" % q)


func yard_walk() -> void:
	var m = main.screen; await process_frame; var at := Vector2(m.me.x, m.me.z); var c: Vector2 = m.stick.get_global_rect().get_center(); await touch(c, true); await slide(c - Vector2(0, 60)); await wait(1.0); await touch(c, false)
	check(Vector2(m.me.x, m.me.z).distance_to(at) > 1.0, "gạt cần ở sân Caro mà không đi")


func board(game: String, on: String, whole: bool) -> void:
	await enter(game, "Đấu với máy", on); if on == "Bàn 3D": in_the_village(main.screen.board.cam, main.screen.board._corners.map(func(q): return main.screen.board.to_global(q)))
	var tag := ("oaq" if game[0] == "Ô" else "ganh") + ("-3d" if on == "Bàn 3D" else "-giay"); await look(tag); var m = main.screen; var n := 0; if tag == "ganh-3d": await by_sight(m)
	while not m.g.over and n < (200 if whole else 1):
		if on == "Bàn 3D": off_the_board()
		if m.g.turn != 1 or m.board.busy() or (on == "Bàn 3D" and m.board._seen != m.g.move_no): # their move is in, but not yet on the board
			await wait(0.1)
			if m.board.busy(): await tap(root.get_visible_rect().size * Vector2(0.5, 0.45)) # see it quickly
			continue
		await wait(0.25) # nobody presses in the very moment their turn begins
		n += 1; var no: int = m.g.move_no; var move: Dictionary = (Oaq if game[0] == "Ô" else Ganh).ai_move(m.g.s, 1, 2)
		if on == "Bàn 3D": await by_hand(m.board, game, move, n)
		else: await on_paper(m.board, game, move)
		await wait(0.1); if not check(m.g.move_no > no, "đi %s mà bàn không nhận" % move): break
	if whole: check(m.g.over, "%d nước chưa hết ván" % n); await home(tag)
	else: await press("‹")


## The middle of a thing as it lies on the screen, from the shape that is drawn.
func seen(cam: Camera3D, node: Node3D) -> Vector2:
	var r := Rect2(); var on := false
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false): for i in 8: var p := cam.unproject_position(m.global_transform * m.mesh.get_aabb().get_endpoint(i)); r = r.expand(p) if on else Rect2(p, Vector2.ZERO); on = true
	return r.get_center()


## Played by what is seen, on every row: the piece in your hand is under the pointer, near a spot it lies on that spot, and let go it is down there.
func by_sight(m: Control) -> void:
	var b: Node3D = m.board; name = "Cờ gánh nhìn mà đặt"
	for row in 5:
		var c := 1 if row % 2 else 2; var from := (row + 1) * 5 + c if row < 4 else 15 + c; var to := row * 5 + c; while m.g.turn != 1 or b.busy(): await process_frame
		var B := []; B.resize(25); B.fill(0); for i in [from, 24 if row < 3 else 0]: B[i] = 1
		for i in [4, 9] if row > 1 else [20, 15]: B[i] = 2
		m.g.s = {"b": B, "moves": 0}; b._shown = {}; b._held = {}; await wait(0.1); var spot: Vector2 = seen(b.cam, b._pieces[from]); await touch(spot, true); await wait(0.1); if not check(not b._held.is_empty(), "hàng %d: không cầm được" % row): await touch(spot, false); continue
		var at := func(i: int) -> Vector2: return b.cam.unproject_position(b.to_global(b._at(i) + Vector3(0, 0.03, 0)))
		spot = at.call(to); var step: float = at.call(row * 5).distance_to(at.call(row * 5 + 1)); var off := at.call(24 if row < 3 else 0) as Vector2; await slide(off); await wait(0.4)
		check(seen(b.cam, b._held.node).distance_to(off) < step * 0.1, "hàng %d: quân đang cầm cách con trỏ %.0f điểm, ô rộng %.0f" % [row, seen(b.cam, b._held.node).distance_to(off), step])
		off = spot + Vector2(0.33, 0.12 if row % 2 else -0.15) * step; await slide(off); await wait(0.4); check(seen(b.cam, b._held.node).distance_to(spot) < step * 0.1, "hàng %d: con trỏ gần chấm mà quân nằm cách chấm %.0f điểm, ô rộng %.0f" % [row, seen(b.cam, b._held.node).distance_to(spot), step])
		var no: int = m.g.move_no; await touch(off, false); await wait(0.1); check(m.g.move_no > no and m.g.last.move.to == to, "hàng %d: thả ở chấm đang sáng mà quân không xuống" % row)
	while m.g.turn != 1 or b.busy(): await process_frame
	m.g.s = Ganh.initial(); b._shown = {}; await wait(0.1); name = "Cờ gánh"


func on_paper(b: Control, game: String, m: Dictionary) -> void:
	var on := b.get_global_transform()
	if game[0] == "Ô": await tap(on * b.Folk.pit(b._at(), m.pit).get_center()); await press("◀" if m.dir < 0 else "Rải phải")
	else: await tap(on * b.Folk.point(b._at(), m.from)); await tap(on * b.Folk.point(b._at(), m.to))


## With clumsy hands, as somebody new to it: beside the point, let go outside, slowly, on the wrong thing first. Every press either
## does something or a line says why not.
func by_hand(b: Node3D, game: String, m: Dictionary, n: int) -> void:
	var at := func(p: Vector3) -> Vector2: return b.cam.unproject_position(b.to_global(Vector3(p.x, b.TOP, p.z)))
	if game[0] != "Ô":
		var from: Vector3 = b._at(m.from); var to: Vector3 = b._at(m.to); var off := Vector3(0.5, 0, 0.1) * (1 if n / 4 % 2 == 0 else -1)
		if n == 1:
			await tap(at.call(b._at(12))); told("quân của bạn", "bấm ô trống lúc tay không")
			await tap(at.call(b._at(range(25).filter(func(i): return b._shown.b[i] == 2)[0]))); told("quân của máy", "bấm quân của máy")
		match n % 4:
			0:
				await touch(at.call(from), true); await slide(at.call(to + off)); await touch(at.call(to + off), false)
			1:
				await tap(at.call(from + off)); check(b._held.get("from", -1) == m.from, "bấm một cái mà không cầm quân"); await turned("ganh-3d-xoay", n == 1); await tap(at.call(to + off))
			2:
				await touch(at.call(from), true); await slide(at.call(Vector3(0, 0, 4.25))); await touch(at.call(Vector3(0, 0, 4.25)), false); told("chấm vàng", "thả ra ngoài bàn"); check(not b._held.is_empty(), "thả lệch ra ngoài thì mất quân đang cầm")
				if n == 2: await look("ganh-3d-cam"); short_sleeve(b)
				await tap(at.call(to))
			3:
				await tap(at.call(from)); await wait(2.0); var far := range(25).filter(func(i): return b._shown.b[i] == 0 and not i in b._ways(m.from))
				if far: await tap(at.call(b._at(far[0]))); told("một bước", "đi quá một bước")
				await tap(at.call(to))
		return
	if n == 1:
		await tap(at.call(b._pit(9))); told("Hàng này của máy", "bấm hàng của máy"); await tap(at.call(b._pit(6))); told("Ô quan", "bấm ô quan")
		var other: int = 1 if m.pit != 1 else 2; await tap(at.call(b._pit(other))); check(b._pit_on == other and b.busy() == false, "bấm một ô mà không chọn")
	if b._pit_on != m.pit: await tap(at.call(b._pit(m.pit) + Vector3(0.45, 0, -0.4))) # hurrying their move along may have pressed it already
	check(b._pit_on == m.pit, "bấm lệch trong ô %d mà không chọn ô đó" % m.pit)
	if n == 1: await look("oaq-3d-chon"); await turned("oaq-3d-xoay")
	await tap(at.call(b._way_at(m.dir).at + Vector3(0.2, 0, 0.15)))
	if n == 1: await wait(1.2); check(b.busy(), "bấm mũi tên mà tay không rải"); await look("oaq-3d-rai"); short_sleeve(b)


## Beside the place of the last press a line says why nothing happened.
func told(words: String, when: String) -> void: var t: Label = main.screen.told; off_the_board(); check(t.visible and words in t.text.replace("\n", " "), "%s mà không nói \"%s\": %s" % [when, words, t.text if t.visible else "im lặng"])


## No such line lies on the board, or it hides what you are to press.
func off_the_board() -> void:
	var t: Label = main.screen.told; var b = main.screen.board; if not t.visible: return
	var r := Rect2(t.position, t.size); var table := PackedVector2Array([0, 1, 3, 2].map(func(k): return b.cam.unproject_position(b.to_global(b._corners[k]))))
	check(Geometry2D.intersect_polygons(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), table).is_empty(), "lời \"%s\" nằm trên mặt bàn: %s, bàn %s, từ %d" % [t.text.replace("\n", " "), r, table, main.screen.stage.offset_top])
	check(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(r) and not main.screen.top.get_global_rect().intersects(r), "lời \"%s\" ra ngoài màn hay đè dòng trên cùng: %s, %s" % [t.text.replace("\n", " "), r, main.screen.top.get_global_rect()])


## The phone is turned, or the window made smaller, in the middle of a game, and then back: everything finds its place.
func turned(what: String, now := true) -> void:
	if not now: return
	var was: Vector2i = SIZES[nr]; root.size = Vector2i(was.y, was.x) if nr < 2 else Vector2i(1100, 700); await wait(0.3); await look(what); root.size = was; await wait(0.3)


## Your sleeve is a little one: a whole arm lay over the squares in front of it.
func short_sleeve(b: Node3D) -> void:
	var s: Transform3D = b.mine._sleeve.global_transform; var size: Vector2 = root.get_visible_rect().size; var long: float = b.cam.unproject_position(s * Vector3(0, 0.5, 0)).distance_to(b.cam.unproject_position(s * Vector3(0, -0.5, 0)))
	check(long < minf(size.x, size.y) * 0.16, "tay áo dài %d điểm trên màn" % long)


## From the brim of the hat to the feet, as they stand or lean, and nobody left out: those who turn the rope too.
const BODY := [Vector3(-0.6, 1.8, 0), Vector3(0.6, 1.8, 0), Vector3(0, 1.8, -0.6), Vector3(0, 1.8, 0.6), Vector3(0, 0.05, 0)]
func whole_people(cam: Camera3D, who: Array, free: Rect2, what: String) -> void:
	for c: Node3D in who:
		var worst := 0.0
		for b: Vector3 in BODY: var at := cam.unproject_position(c.to_global(b)); worst = maxf(worst, maxf(maxf(free.position.x - at.x, at.x - free.end.x), maxf(free.position.y - at.y, at.y - free.end.y)))
		check(worst <= 2.0, "%s: có người bị cắt hay bị che %d điểm" % [what, worst])


func crowd(game: String, side: int) -> void:
	main.pick.teamSize = side; await enter(game, "Đấu với máy" if side == 1 else "Đấu đội"); name = "%s %d chọi %d" % [game, side, side]; await press("Bắt đầu"); await wait(1.0); var y = main.screen.yard
	var who: Array = y.get_children().filter(func(c): return c is Node3D and not c.find_children("*", "Skeleton3D", true, false).is_empty()); check(who.size() >= side * 2 + (2 if game == "Nhảy dây" else 0), "chỉ có %d người" % who.size())
	for k in 480: # every frame of eight seconds: a fall takes a tenth of one
		if y.g.over: break
		var free: Rect2 = main.screen.stage.get_global_rect(); var low: Rect2 = y.low.get_global_rect()
		if low.position.x > free.get_center().x: free.end.x = low.position.x
		else: free.end.y = low.position.y
		whole_people(y.cam, who, free, game); await process_frame
	await press("‹"); main.pick.teamSize = 2


## On the stage the two singers are in the picture with you, whatever the shape of the window.
func fan_dance() -> void:
	var v = main.village_node; var was := [v.pos, v.yaw]; name = "múa quạt"; v.pos = Vector3(55, 0, 11.4); v.yaw = PI; await wait(1.0); main.village_screen.hud.do_act(); await wait(2.5)
	whole_people(v.cam, v.folk.npcs.filter(func(e): return e.n.get("singing", false)).map(func(e): return e.body), Rect2(Vector2.ZERO, root.get_visible_rect().size), "liền anh liền chị"); await look("mua-quat"); await wait(6.0); v.pos = was[0]; v.yaw = was[1]; await wait(0.5)


func action(game: String, whole: bool) -> void:
	var tag: String = {"Ném còn": "nem-con", "Nhảy dây": "nhay-day", "Kéo co": "keo-co"}[game]; await enter(game, "Đấu đội"); await look(tag + "-huong-dan"); await press("Bắt đầu"); await wait(1.0); await look(tag); var y = main.screen.yard; in_the_village(y.cam, y.people.values().map(func(p): return p.global_position + Vector3.UP)); await turned(tag + "-xoay"); var t := 0
	if not whole: # nobody stands behind a button or a line of words
		for p in y.people.values(): for h in [0.1, 1.0, 2.0]: var c: Vector2 = y.cam.unproject_position(y.to_global(p.position + Vector3(0, h, 0))); check(main.screen.stage.get_global_rect().has_point(c) and not y.low.get_global_rect().has_point(c), "người chơi bị nút hay chữ che ở %s" % c)
		if tag == "keo-co": for kind in ["ghep", "xep", "nut"]: await mini_game(y, kind)
		await press("‹"); return
	if tag == "keo-co": await first_pull(y)
	while tag != "keo-co" and not y.g.over and t < 60 * 120:
		t += 1; await process_frame; var s: Dictionary = y.g.s
		match tag:
			"nem-con" when s.ball.is_empty() and y.Action.current(y.g).id == "me" and y._power > 0.52 and y._power < 0.57: await press("Ném!")
			"nhay-day" when y.Action.jump_now(y.g) and not s.air.get("me", 0.0) > 0 and not s.out.get("me", false): await press("Nhảy!")
	check(y.g.over, "chưa hết ván"); await drum((y.pull_btn if tag == "keo-co" else y.button).get_global_rect().get_center()); await home(tag)
	if tag == "keo-co": # the next one has a mini game in it, and the way back to the simple match
		await enter(game, "Đấu đội"); check(button("Ván tập") != null, "ván sau không có nút Ván tập"); await press("Bắt đầu"); y = main.screen.yard; var most := 60 * 40
		while not y.panel.visible and most > 0: most -= 1; await on_beat(y)
		if check(y.panel.visible and y.g.s.pause > 0.0, "ván hai không có mini game"): await wait(3.0); at_rest(); await look("keo-co-giua-van"); check(y.g.s.pause == y.Tug.MINI_TIME, "chưa bấm gì mà đồng hồ mini game đã chạy"); await follow_hand(y); await wait(1.5); check(not y.Tug.paused(y.g), "xong mini game mà chưa kéo tiếp")
		await press("‹")


## A finger that was pressing goes on for five seconds: the result stands there and nothing has been answered.
func drum(at: Vector2) -> void:
	var s = main.screen; for k in 12: await wait(0.4); await tap(at)
	check(main.screen == s and s._result != null and s._result.visible, "bấm tiếp theo đà thì mất bảng kết quả")


## Presses once a beat, the few frames late that a finger takes: that wins every first match. (Later still wins 98 of 100: run_tests.gd counts those.)
var _beat := -1
func on_beat(y: Node3D) -> void: var b: float = y.g.s.beat; await process_frame; if floori(b) != _beat and fposmod(b, 1.0) < 0.1 and not y.pull_btn.disabled: _beat = floori(b); await press("Kéo!")


## Somebody's first match: the beat and one mini game, it waits for them, hammering is told off, and pulling a little late wins it.
func first_pull(y: Node3D) -> void:
	check(y.g.first and not y.brace_btn.visible and not y.breath.visible, "ván đầu đã có Ghì hay hơi sức"); await wait(4.0); check(y.g.s.pulled == 0.0, "chưa bấm trúng nhịp nào mà trận đã chạy")
	for k in 9: await press("Kéo!"); await wait(0.1)
	check("nhịp" in main.screen.hint.text or "sớm" in main.screen.hint.text or "trễ" in main.screen.hint.text, "bấm loạn mà không có lời: " + main.screen.hint.text); var t := 0
	var minis := 0; var soon := false
	while not y.g.over and t < 60 * 90:
		t += 1; soon = soon or main.screen.note.visible and "Mini game sau" in main.screen.note.text
		if y.panel.visible: minis += 1; await look("keo-co-van-dau"); await follow_hand(y)
		else: await on_beat(y)
	check(y.g.winner == 1, "ván đầu bấm theo nhịp mà không thắng"); check(minis == 1 and soon, "ván đầu có %d mini game, báo trước: %s" % [minis, soon])


## The lines at the top say that nobody pulls while the mini games are open.
func at_rest() -> void: var s = main.screen; check(s.status.text == "Mini game" and s.note.visible and "Nghỉ kéo" in s.note.text and not s.hint.visible, "đang mini game mà dòng trên cùng nói: %s, %s" % [s.status.text, s.note.text])


func mini_game(y: Node3D, kind: String) -> void:
	while y.Tug.paused(y.g): await process_frame # the others are still at the last one
	y.g.s.ready = 0; y.g.s.next = 0.0; for i in 30: if not y.panel.visible: await process_frame # as in a match: everybody stops for it
	y.me.mini = kind; await y._open_mini(kind); name = "keo-co-" + kind; at_rest(); await look(name); if kind == "xep": await turned("keo-co-xep-xoay")
	var p = y.panel; await wait(2.0); check(p.m.left == p.Minis.TIME[kind], "%s: chưa bấm mà đồng hồ đã chạy" % kind); var on: Transform2D = p._table.get_global_transform()
	if kind == "ghep": await tap(on * p._square(Vector2i(0, 0)).get_center()); await tap(on * p._square(Vector2i(4, 4)).get_center()); check("cạnh nhau" in p._info.text, "đổi hai món xa nhau mà không nói gì")
	if kind == "xep": await tap(on * p._square(Vector2i(0, 0)).get_center()); check("mảnh" in p._info.text, "chưa chọn mảnh mà không nói gì")
	await follow_hand(y)


## Does what the showing hand does, and that is enough to win.
func follow_hand(y: Node3D) -> void:
	var p = y.panel; var kind: String = p.m.kind; var t := 0; while p._early(): await process_frame # the last pulls are not its answer
	while not p.m.done and t < 400:
		t += 1; var on: Transform2D = p._table.get_global_transform()
		if kind == "nut":
			await process_frame; if p.m.x > p.m.zone + 0.03 and p.m.x < p.m.zone + p.m.w - 0.06: await tap(p._tie.get_global_rect().get_center()); await wait(0.1)
		else: for r in p._lesson() if kind == "xep" else p._plan.duplicate(): await tap(on * r.get_center()); await wait(0.1)
	check(p.m.ok, "%s: làm theo bàn tay mẫu mà không xong" % kind); await wait(1.6); check(not p.visible, "%s: xong mà bảng không cất" % kind)
