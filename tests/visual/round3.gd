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
