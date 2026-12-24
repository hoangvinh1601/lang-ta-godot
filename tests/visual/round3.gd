extends "res://tests/visual/touch.gd"
## One shared set of pictures for the people who test the whole build: the map on a grid and round and in every building, every game being
## played, won and lost, the screens beside the games, and a few chains of moves (the same list as the web build's round3.mjs).
## … --script tests/visual/round3.gd -- <out dir> <part/of> map|games|phones|screens|chains
const TurnGame := preload("res://scripts/game/turn_game.gd")
const Tables := preload("res://scripts/core/match_state.gd")
const NAMES := ["caro", "o-an-quan", "co-ganh", "nhay-day", "keo-co", "nem-con"]


func before_entering() -> void: if OS.get_cmdline_user_args()[2] == "screens": await run(20); await shot("01 mở đầu")
func shot(name: String) -> void: await snap(size_name() + name)
func size_name() -> String: var s := root.get_visible_rect().size; return "máy tính " if s.x > 900 else "dọc " if s.y > s.x else "ngang "
func n3(x: float) -> String: return ("m" if x < 0 else "") + "%02d" % absi(roundi(x))
func free_at(x: float, z: float) -> bool: v.walk.put(x, z); v.walk.walk(0, 0, 0.01, 40.0); return Vector2(v.walk.me.x, v.walk.me.z).distance_to(Vector2(x, z)) < 0.05
func hold(key: int, on: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = key; e.pressed = on; Input.parse_input_event(e)


# ---- the map ----
func r_map() -> void:
	var spots := []
	for z in range(-84, 85, 12): for x in range(-84, 85, 12):
		var at = null
		for o in [[0, 0], [2, 0], [-2, 0], [0, 2], [0, -2], [3, 3], [-3, -3]]: if at == null and absf(x + o[0]) < 86 and absf(z + o[1]) < 86 and free_at(x + o[0], z + o[1]): at = Vector2(x + o[0], z + o[1])
		if at == null: continue
		var away := rad_to_deg(atan2(signf(x) if absi(x) >= absi(z) else 0.0, signf(z) if absi(z) >= absi(x) else 0.0))
		for d in [away, away + 180.0] if maxi(absi(x), absi(z)) == 84 else [0.0, 120.0, 240.0]: spots.append(["luoi x%s z%s h%03d" % [n3(at.x), n3(at.y), int(d + 720) % 360], at, d])
	for p in v.data.PROPS:
		var inside: bool = v.data.WALLED.has(p.kind); if not inside and not p.kind in ["chua", "mieu", "stage", "kiln", "terrace", "gate"]: continue
		var W: Dictionary = v.data.WALLED[p.kind] if inside else {"w": p.r * 1.6, "d": p.r * 1.6}; var r: float = p.get("rot", 0.0); var list := [["hien", 0.0, W.d / 2 + 0.9, 180.0], ["truoc", 0.0, W.d / 2 + 4.5, 180.0], ["sau", 0.5, -W.d / 2 - 1.6, 0.0], ["ben", W.w / 2 + 1.5, 0.0, 270.0]]
		if inside: list += [["trong-nhin-vao", 0.0, 0.0, 180.0], ["trong-nhin-ra", 0.0, 0.4, 0.0]]
		for e in list:
			var at := Vector2(p.x + e[1] * cos(r) + e[2] * sin(r), p.z - e[1] * sin(r) + e[2] * cos(r)); if free_at(at.x, at.y): spots.append(["nha %s x%s z%s %s" % [p.kind, n3(p.x), n3(p.z), e[0]], at, rad_to_deg(r) + e[3]])
	for l in main.find_children("*", "CanvasLayer", true, false): l.visible = false
	for s in spots:
		if not mine(): continue
		await stand(s[1].x, s[1].y, deg_to_rad(s[2])); await run(40); await snap(s[0])
	print(spots.size(), " chỗ")


# ---- the games ----
func open(game: String) -> void:
	if game == "caro": main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "team", "pk": "team", "teamSize": 2, "level": 1}), "Bạn", 1))
	else: main.pick.merge({"game": game, "style": "classic", "paper": false, "level": 1}, true); main.start()
	await run(25)


func rules() -> Dictionary: return main.screen.session.g if "session" in main.screen else main.screen.g if "g" in main.screen else main.screen.yard.g


## A board is played on by both sides, side well and the other at random; elsewhere the score stands one step from the end.
func turns(g: Dictionary, side: int, most: int) -> void:
	var R = TurnGame.RULES[g.game]; var bots: Array = g.players.map(func(p): return p.bot); for p in g.players: p.bot = false
	for i in most:
		if g.over: break
		if g.game == "o-an-quan": R.refill(g.s, g.turn)
		var all: Array = R.legal(g.s, g.turn); if all.is_empty(): break
		TurnGame.step(g, 1.0, R.ai_move(g.s, g.turn, 2) if g.turn == side else all[randi() % all.size()])
	for i in g.players.size(): g.players[i].bot = bots[i]


func finish(won: bool) -> void:
	var g := rules(); var side := 1 if won else 2
	if g.has("match"):
		var m: Dictionary = g.match; var row := int(m.n) / 2; var a := row - 2; for i in m.board.size(): m.board[i] = 0
		var put := func(c: int, t: int): m.board[c] = t; m.kinds[c] = "non-la" if t == 1 else "gao-dua"; m.owners[c] = m.players.filter(func(p): return p.team == t)[0].id; m.moves += 1
		for k in 4: put.call(row * int(m.n) + a + k, side); put.call((row + 2) * int(m.n) + a + k * 2, 3 - side)
		m.turn = side; Tables.place_piece(m, m.players.filter(func(p): return p.team == side)[0].id, row * int(m.n) + a + 4, "non-la" if side == 1 else "gao-dua"); return
	if g.has("move_no"): turns(g, side, 400); return
	match g.game:
		"keo-co": g.s.rope = -3.2 if won else 3.2; g.s.pause = 0.0
		"nhay-day": for p in g.players: if p.team != side: g.s.out[p.id] = true
		"nem-con":
			var n: int = g.players.size(); g.s.throws = []
			for k in n * 3 - 1: var p: Dictionary = g.players[k % n]; g.s.throws.append({"player": p.id, "team": p.team, "hit": p.team == side and k < n * 2})
			for p in g.players: p.points = g.s.throws.filter(func(x): return x.player == p.id and x.hit).size()
			g.s.ball = {}; g.s.turn = n * 3 - 1


func ended() -> void: for i in 60: if main.screen._result == null: await press("Ném!"); await run(15)


func r_games() -> void:
	for id in NAMES:
		if not mine(): continue
		await open(id); await snap(id + " 1 lúc mở"); await press("Bắt đầu"); await run(90); await snap(id + " 2 đang chơi")
		if id in ["o-an-quan", "co-ganh"]: turns(rules(), 0, 8); await run(270); await snap(id + " 3 giữa ván")
		for i in 12 if id == "keo-co" else 0:
			await run(90)
			if rules().s.pause > 0.0: await snap(id + " 3b mini game"); break
		for won in [true, false]:
			var w := "thắng" if won else "thua"; var k := 4 if won else 5; main.village(); await run(10); await open(id); await press("Bắt đầu"); await run(45); finish(won); await run(18); await snap("%s %da vừa %s" % [id, k, w]); await ended(); await run(15); await snap("%s %db bảng %s" % [id, k, w]); await run(75); await snap("%s %dc %s sau 3 giây" % [id, k, w])
			if id != "caro" and not won: hold(KEY_D, true); await run(48); await snap(id + " 6a đi quanh sân khi đã hết ván"); hold(KEY_D, false)
		if id != "caro": # the match ends while you are up and about
			main.village(); await run(10); await open(id); await press("Bắt đầu"); await run(30); var y = main.screen._walks
			if id == "nem-con": finish(false)
			for i in 40: if not y.loose: await run(30)
			await press("Dạo quanh sân"); hold(KEY_A, true); await run(40); await snap(id + " 7a đang dạo, chưa hết ván"); hold(KEY_A, false)
			if id != "nem-con": finish(false)
			await ended(); await run(25); await snap(id + " 7b hết ván lúc đang dạo")
		main.village(); await run(10)


func r_phones() -> void:
	for id in NAMES: for won in [true, false]:
		if not mine(): continue
		await open(id); if won: await shot(id + " 1 lúc mở")
		await press("Bắt đầu"); await run(60); if won: await shot(id + " 2 đang chơi")
		finish(won); await ended(); await run(30); await shot("%s 3 bảng %s" % [id, "thắng" if won else "thua"]); main.village(); await run(10)


# ---- the screens beside the games ----
func r_screens() -> void:
	await shot("02 vào làng"); await press("Thêm"); await shot("03 nút Thêm"); await press("Bớt")
	main.creator(); await run(30); await shot("04 tạo nhân vật"); for s in main.find_children("*", "ScrollContainer", true, false): if s.is_visible_in_tree(): s.scroll_vertical = 100000
	await run(10); await shot("05 tạo nhân vật, cuối trang"); main.village(); await run(10)
	hud.bag(); await run(10); await shot("06 túi đồ"); hud.panel.visible = false; hud.jobs(); await run(10); await shot("07 việc làng"); hud.panel.visible = false
	main.settings(main.village); await run(20); await shot("08 cài đặt"); main.village(); await run(10)
	await stand(-10.4, 22.3, deg_to_rad(270)); await run(40); await shot("09 trong nhà mình"); hud.do_act(); await run(15); await shot("10 trang trí nhà"); hud.panel.visible = false; await stand(0, 30, PI)
	main.home(); await run(20); await shot("12 chọn trò"); main.ways("caro"); await run(20); await shot("13 chọn cách chơi"); main.pick.style = "team"; main.setup("Đấu đội"); await run(20); await shot("14 chọn chế độ"); main.village(); await run(10)


# ---- one thing after another ----
func wear(look: Dictionary) -> void: var f := FileAccess.open("user://avatar.json", FileAccess.WRITE); f.store_string(JSON.stringify(look)); f.close(); v.wear()
func walk_on(frames: int) -> void: Input.action_press("ui_up"); await run(frames); Input.action_release("ui_up"); await run(2)


func r_chains() -> void:
	var b: Dictionary = of_kind("boat")[0]; var side := 1.0 if b.x < 41 else -1.0; var n := "bơi rồi lên thuyền "
	await stand(37, b.z + 5, PI / 2); await snap(n + "1 trên bờ"); await walk_on(42); await snap(n + "2 đang bơi"); await stand(b.x + side * 1.9, b.z + 1.2, atan2(-side, -0.6)); await snap(n + "3 bơi tới cạnh thuyền"); hud.do_act(); await run(36); await snap(n + "4 trên thuyền"); await walk_on(24); await snap(n + "5 rời thuyền"); await run(45); await snap(n + "6 rời thuyền sau 1,5 giây")
	var near_by := func(t): return minf(absf(t.x - 44), absf(t.x - 38))
	var trees: Array = v.data.TREES.filter(func(t): return t.x > 44 or t.x < 38); trees.sort_custom(func(p, q): return near_by.call(p) < near_by.call(q)); var t: Dictionary = trees[0]; var to := -1.0 if t.x > 41 else 1.0; n = "leo rồi nhảy xuống nước "
	await stand(t.x + to * (t.r + 0.7), t.z, -to * PI / 2); await snap(n + "1 cạnh cây"); hud.do_act(); await run(150); await snap(n + "2 trên cây"); v.hop(); await run(8); await snap(n + "3 vừa nhảy"); await run(15); await snap(n + "4 đang rơi"); await run(24); await snap(n + "5 chạm"); await walk_on(30); await snap(n + "6 bơi tiếp")
	var woman: Dictionary = v.data.NPCS.filter(func(q): return q.id == "co-lan")[0].look; wear(woman); n = "bơi khi mặc đồ nữ "
	await stand(36.5, 24, PI / 2); await snap(n + "1 trên bờ"); await walk_on(48); await snap(n + "2 đang bơi"); await run(30); await snap(n + "3 nổi tại chỗ"); await walk_on(105); await snap(n + "4 sang bờ kia"); wear({})
	n = "chui dưới cầu "; await stand(41, 8, PI); await run(15); await snap(n + "1 bơi tới cầu"); await walk_on(66); await snap(n + "2 dưới cầu"); await walk_on(75); await snap(n + "3 qua cầu")
	n = "chạy nhảy qua mương "; await stand(-60.5, -3, PI / 2); await snap(n + "1 lấy đà"); v.race = true; Input.action_press("ui_up"); await run(9); v.hop(); await run(8); await snap(n + "2 trên không"); await run(18); await snap(n + "3 đã qua"); Input.action_release("ui_up"); v.race = false
	var w: Dictionary = of_kind("swing")[0]; n = "ngồi xích đu rồi nhảy xuống "; await stand(w.x + 1.2, w.z + 1.2, PI); hud.do_act(); await run(60); await snap(n + "1 đang đu"); v.hop(); await run(9); await snap(n + "2 vừa nhảy"); await run(30); await snap(n + "3 đã xuống")
	n = "mở lại game lúc đang bơi "; await stand(36.5, 24, PI / 2); await walk_on(48); await snap(n + "1 đang bơi"); main.queue_free(); await process_frame; await process_frame
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main); v = main.village_node
	while v == null or not v.open: await process_frame; v = main.village_node
	await process_frame; await snap(n + "2 vừa mở lại"); main.village_screen.enter(); await run(30); await snap(n + "3 vào lại làng")


# ---- what the test groups asked for besides ---- asks.json, the same list as the web build's: a few small commands, one after another
func window_name() -> String: var s := root.get_visible_rect().size; return "doc" if s.y > s.x else "ngang" if s.y < 500 else "pc"
func save_as(file: String, what: Variant) -> void: var f := FileAccess.open("user://%s.json" % file, FileAccess.WRITE); f.store_string(JSON.stringify(what)); f.close()
func villager(id: String) -> Dictionary: return v.folk.npcs.filter(func(e): return e.n.id == id)[0]


func anew(enter := true) -> void:
	main.queue_free(); await process_frame; await process_frame
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main); v = main.village_node
	while v == null or not v.open:
		await process_frame; v = main.village_node
		if main.prefs: main.prefs.set_process(false)
	await process_frame; hud = main.find_child("hud", true, false)
	if enter: main.village_screen.enter(); v.first_steps.emit(); await run(40)


func r_asks() -> void:
	var tag := window_name(); var key := ""; var usual: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/visual/life.json"))
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://tests/visual/asks.json")):
		if q.size != tag or not mine(): continue
		var of_it := JSON.stringify([q.get("avatar"), q.get("life")])
		if of_it != key: key = of_it; save_as("avatar", q.get("avatar", {})); save_as("life", q.get("life", usual)); await anew()
		var name: String = ("" if tag == "pc" else tag + " ") + q.name
		for c: String in q.do.split("; "): await ask(name, c.split(" "))
		v.set_riding(false)
	if tag == "pc" and mine(): await space_after("chuột", false); await space_after("mũi tên", true)


func ask(name: String, w: PackedStringArray) -> void:
	var label := func(n: int) -> String: return " ".join(PackedStringArray([name]) + w.slice(n))
	var f := func(i: int) -> float: return float(w[i])
	match w[0]:
		"stand":
			var up: bool = v.riding; await stand(f.call(1), f.call(2), deg_to_rad(f.call(3))); await run(25)
			if up: v.set_riding(true)
		"wait": await run(maxi(1, int(f.call(1) * 30)))
		"walk": await walk_on(int(f.call(1) * 30))
		"race": v.race = true; await walk_on(int(f.call(1) * 30)); v.race = false
		"snap": await snap(label.call(1))
		"act": hud.do_act(); await run(1)
		"hop": v.hop(); await run(1)
		"ride": v.set_riding(w[1] == "1")
		"go":
			var at := func() -> float: return v.pos.x if w[1] == "x" else v.pos.z
			var side := signf(at.call() - f.call(2)); Input.action_press("ui_up")
			for i in 90: if signf(at.call() - f.call(2)) == side: await run(3)
			Input.action_release("ui_up"); await run(1)
		"close": await near(label.call(4), v.player.global_position, v.player.rotation.y + deg_to_rad(f.call(1)), f.call(2), f.call(3))
		"look": await near(label.call(7), Vector3(f.call(1), f.call(2) - 0.7, f.call(3)), deg_to_rad(f.call(4)), f.call(5), f.call(6) + 0.7)
		"beside": var p: Vector3 = villager(w[1]).body.position; await stand(p.x + 2.4, p.z + 2.4, atan2(-1, -1) + deg_to_rad(f.call(2)))
		"npc": var e := villager(w[1]); await near(label.call(5), e.body.global_position + Vector3(0, 0.9, 0), e.body.rotation.y + deg_to_rad(f.call(2)), f.call(3), f.call(4) - 0.9)
		"spot": var s: Dictionary = v.data.SPOTS.filter(func(p): return p.kind == w[1])[0]; await stand(s.x, s.z, 0.0)
		"meet": for i in 900: if villager(w[1]).body.position.distance_to(v.pos) > f.call(2): await run(6)
		"door": var p: Dictionary = of_kind("house").filter(func(h): return Vector2(h.x, h.z).distance_to(Vector2(f.call(1), f.call(2))) < 1.5)[0]; var r: float = p.get("rot", 0.0); await stand(p.x + sin(r) * 5, p.z + cos(r) * 5, r + PI); await run(25)
		"room":
			var p: Dictionary = of_kind(w[1])[int(w[2])]
			for d in [0, 90, 180, 270]: await stand(p.x, p.z, p.get("rot", 0.0) + deg_to_rad(d)); await run(35); await snap("%s hướng %d" % [name, d])
		"beds":
			var i := 0
			for b in v.data.PATCHES:
				if b.kind != "bed" or b.get("of", -1) < 0 or b.get("plot"): continue
				var p: Dictionary = v.data.PROPS[int(b.of)]; i += 1; await stand(b.x, b.z, atan2(b.x - p.x, b.z - p.z)); await run(30); await snap("%s %d" % [name, i])
		"burst":
			Input.action_press("ui_up"); await run(24)
			for i in int(w[1]): await process_frame; root.get_texture().get_image().save_png("%s/%s khung %d.png" % [out, name, i + 1])
			Input.action_release("ui_up")
		"reload": await anew(false)
		"enter": main.village_screen.enter(); await run(5)
		"panel":
			if w[1] == "bag": hud.bag()
			else: main.creator()
			await run(12)


## Việc làng opened and shut, then Space: do you jump, or does it open again?
func space_after(how: String, arrows: bool) -> void:
	await anew(); await stand(0, 30, PI)
	for b in main.find_children("*", "Button", true, false): if b.is_visible_in_tree() and b.text.contains("Việc làng"):
		var at: Vector2 = b.get_global_rect().get_center()
		for down in [true, false]: var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = at; e.global_position = at; Input.parse_input_event(e); await run(3)
	var opened: bool = hud.panel.visible; hud.panel.visible = false; await run(3)
	if arrows: for i in 3: for down in [true, false]: hold(KEY_RIGHT, down); await run(2)
	for down in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = KEY_SPACE; e.keycode = KEY_SPACE; e.pressed = down; Input.parse_input_event(e); await run(3)
	print("PHÍM CÁCH sau %s: bảng mở lúc bấm nút %s, bấm phím cách thì bảng mở lại %s, đang nhảy %s, nút đang được chọn %s" % [how, opened, hud.panel.visible, v.walk.me.air != null, root.gui_get_focus_owner()]); await snap("tương tác 14 phím cách sau " + how)


# ---- the games, more of them ----
func r_more() -> void:
	var tag := window_name(); var list: Array = {
		"pc": [["o-an-quan", "trống"], ["o-an-quan", "rải"], ["nem-con", "ném"], ["caro", "mắt"], ["co-ganh", "dạo"], ["nhay-day", "bốn"]],
		"doc": [["co-ganh", "lật"], ["keo-co", "bốn"], ["nhay-day", "bốn"], ["caro", "giấy"], ["o-an-quan", "giấy"], ["keo-co", "ghep"], ["keo-co", "xep"], ["keo-co", "nut"]], "ngang": [["caro", "năm"]]}[tag]
	for e in list:
		if not mine(): continue
		print("LÀM ", e)
		var id: String = e[0]; var how: String = e[1]; var name := ("" if tag == "pc" else tag + " ") + id + " thêm "
		if how == "bốn": main.pick.merge({"game": id, "style": "team", "pk": "team", "teamSize": 4, "paper": false, "level": 1}, true); main.start(); await run(25)
		elif how == "giấy" and id == "caro": main.pick.merge({"game": id, "style": "classic", "pk": "solo", "level": 1}, true); main.start(); await run(25)
		elif how == "giấy": main.pick.merge({"game": id, "style": "classic", "pk": "solo", "paper": true, "level": 1}, true); main.start(); await run(25)
		else: await open(id)
		await press("Bắt đầu"); await run(6 if id == "nhay-day" else 25); var g := rules()
		match how:
			"trống":
				for i in [1, 2, 3, 4, 5]: g.s.c[i] = 0
				g.s.score = {1: 8, 2: 6}
				for i in 3: await run(2 if i == 0 else 15); await snap(name + "hàng mình trống %d" % (i + 1))
			"rải": g.turn = 2; for i in 6: await run(16); await snap(name + "tay đang rải %d" % (i + 1))
			"ném":
				for t in [["trúng", true], ["hụt", false]]:
					g.s.turn = 0; var was: int = g.s.throws.size()
					for i in 400:
						if g.s.throws.size() > was: break
						g.s.ball = {}; await run(1); await press("Ném!")
						if g.s.throws.size() > was and g.s.throws[-1].hit != t[1]: g.s.throws.pop_back(); g.s.ball = {}; g.s.turn = 0; await run(5)
					for i in 4: await run(9); print(g.s.throws.size()); await snap(name + "quả còn %s %d" % [t[0], i + 1])
					await run(30)
			"mắt": await press("Góc nhìn"); await run(20); await snap(name + "góc nhìn thứ nhất")
			"năm": finish(true); await run(9); await snap(name + "5 quân thắng")
			"dạo":
				await press("Dạo quanh sân")
				for k in [[KEY_W, 36, "sát mép bàn 1"], [KEY_D, 24, "sát mép bàn 2"], [KEY_W, 48, "sát người cổ vũ"]]: hold(k[0], true); await run(k[1]); hold(k[0], false); await snap(name + "dạo " + k[2])
			"lật": finish(true); for i in 3: await run(13); await snap(name + "quân bị gánh đang lật %d" % (i + 1))
			"bốn":
				if id == "keo-co": await run(90); await snap(name + "4 đấu 4 giữa ván")
				else:
					for i in 4: await run(24); await snap(name + "4 đấu 4 dây quét %d" % (i + 1))
					if main.screen._walks.loose: hold(KEY_D, true); await run(30); await snap(name + "4 đấu 4 đang dạo"); hold(KEY_D, false)
			"giấy":
				if g.has("move_no"): turns(g, 0, 6)
				await run(200); await snap(name + "giấy, giữa ván")
			_: # a mini game of this kind
				for i in 60: if g.s.pause <= 0.0: await run(10)
				await run(20); await snap(name + "mini game đang mở, " + str(g.players[0].get("mini", ""))) # which one comes is up to chance
		main.village(); await run(10)
