extends SceneTree
## Presses the real buttons of the real game: the village, bag, market, house, songs, settings, a match won, a room.
## godot --headless --path . --fixed-fps 60 -s tests/press.gd   (-- <words of the checks to run>)
const Life := preload("res://scripts/game/life.gd")
var main: Node; var bad := 0; var ran := 0


func _init() -> void:
	await process_frame; root.size = Vector2i(1280, 720); await process_frame
	RenderingServer.render_loop_enabled = false
	var only := " ".join(OS.get_cmdline_user_args())
	for m in get_method_list():
		if m.name.begins_with("t_") and (only == "" or only in m.name):
			ran += 1; var before := bad; await call(m.name); print("ok    " if bad == before else "FAIL  ", m.name.substr(2).replace("_", " "))
	print("%d checks, %d faults" % [ran, bad]); quit(1 if bad or ran == 0 else 0)


# --- how to play it --------------------------------------------------------------------------------
func put(file: String, v) -> void: var f := FileAccess.open("user://%s.json" % file, FileAccess.WRITE); f.store_string(v if v is String else JSON.stringify(v)); f.close()
func saved() -> Dictionary: var v = JSON.parse_string(FileAccess.get_file_as_string("user://life.json")); return v if v is Dictionary else {}
func is_so(got, want, what: String) -> void:
	if JSON.stringify(got) != JSON.stringify(want): bad += 1; printerr("FAIL: %s: %s, phải là %s" % [what, JSON.stringify(got), JSON.stringify(want)])


## Opens the game anew with this life saved.
func open(life := {}, files := {}, server := "") -> void:
	if main: main.queue_free(); await process_frame
	for f in ["life", "avatar", "settings"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://%s.json" % f))
	if not life.is_empty(): life.merge({"xu": 10, "bag": {}}); put("life", life)
	put("avatar", {"name": "An"})
	for f in files: put(f, files[f])
	OS.set_environment("LANGTA_SERVER", server); main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await wait(0.1)
	while not main.village_node.open: await process_frame
	await wait(0.05); await press("Vào làng")


func wait(secs: float) -> void: for i in maxi(1, roundi(secs * 60)): await process_frame
func hud(): return main.find_children("*", "Control", true, false).filter(func(n): return n.get("life") is Dictionary)[0]
func stand(x: float, z: float) -> void: main.village_node.pos = Vector3(x, 0, z); await wait(0.1)
func spot(id: String) -> void: var sp = main.village_node.data.SPOTS.filter(func(s): return s.id == id)[0]; await stand(sp.x + 0.5, sp.z)
func beside(id: String) -> void:
	var body: Node3D = main.village_node.folk.npcs.filter(func(e): return e.n.id == id)[0].body; await stand(body.position.x + 1.2, body.position.z)
func shown() -> Array: return main.find_children("*", "BaseButton", true, false).filter(func(b): return b.is_visible_in_tree() and b is Button)
func texts() -> String: return "\n".join(main.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))
func has(text: String) -> bool: return shown().any(func(b): return b.text.contains(text))
func press(text: String) -> void:
	for b in shown():
		if b.text.contains(text) and not b.disabled: b.pressed.emit(); await wait(0.05); return
	bad += 1; printerr("FAIL: không có nút \"%s\" trong %s" % [text, shown().map(func(b): return b.text)])


# --- the village -----------------------------------------------------------------------------------
func t_xây_nhà_thì_thấy_nhà() -> void:
	await open({"xu": 100, "bag": {"ban-ghe": 1}}); await spot("build")
	var stage := func(): var h: Dictionary = main.village_node.places._home; return h.keys().filter(func(k): return h[k].visible)
	is_so(stage.call(), ["none"] if main.village_node.places._home.has("none") else [], "trước khi xây"); await press("Xây nhà"); await wait(1.2)
	is_so([hud().life.xu, stage.call()], [40, ["building"]], "đang xây"); hud().life.home.at -= 61.0; await wait(1.2); is_so(stage.call(), ["built"], "xây xong")
	var P: Dictionary = main.village_node.home.P; await stand(P.x, P.z); await wait(1.0); await press("Trang trí nhà"); await press("Bày vào nhà"); is_so(saved().home.decor, {"giua": "ban-ghe"}, "đồ trong nhà")

func t_người_mới_thấy_dấu_ở_nơi_được_chỉ_và_đi_thẳng_là_gặp() -> void:
	await open({}); var v = main.village_node; await stand(0, 46); await wait(1.2); var lem: Dictionary = v.data.NPCS.filter(func(n): return n.id == "ti-lem")[0]
	var gems := func(): return v.places._gems.filter(func(g): return g.visible).map(func(g): return [snappedf(g.position.x, 0.1), snappedf(g.position.z, 0.1), snappedf(g.position.y, 0.1)])
	is_so(gems.call(), [[float(lem.move.x), float(lem.move.z), 2.8]], "dấu trên đầu Tí Lém")
	Input.action_press("ui_up"); var met := false
	for i in 80: if not met: await wait(0.25); met = has("với Tí Lém")
	Input.action_release("ui_up"); is_so([met, gems.call()], [true, []], "đi thẳng thì có nút chơi với Tí Lém, tới nơi thì dấu thôi che")
	var at := func(id: String) -> Array: var p: Dictionary = v.data.SPOTS.filter(func(q): return q.id == id)[0]; return [[p.x, p.z, 3.4]]
	hud().life.played = 1; hud().life.xu = 5; await wait(1.2); is_so(gems.call(), [], "kiếm xu: nơi nào cũng được"); hud().life.xu = 20; await wait(1.2); is_so(gems.call(), at.call("rent"), "thuê nhà")
	hud().life.home = {"kind": "rent", "at": 0.0, "decor": {"giua": "ban-ghe"}}; hud().life.daily = {"day": Time.get_date_string_from_system(), "kinds": ["fish", "talk", "gift"], "n": {}}; await wait(1.2); is_so(gems.call(), at.call("fish-river"), "việc hôm nay")

func t_leo_cây_thì_ôm_thân_cây() -> void:
	await open({}); var D: Dictionary = main.village_node.data
	for tree in D.FRUIT_TREES:
		await stand(tree.x + 1.6, tree.z + 0.4); await press("Leo cây"); await wait(1.6); var p: Vector3 = main.village_node.player.position
		is_so([absf(Vector2(p.x - tree.x, p.z - tree.z).length() + D.ACTS.climb.out) < 0.05, p.y > 1.0], [true, true], "%s: cách thân %.2f m, cao %.2f m" % [tree.id, Vector2(p.x - tree.x, p.z - tree.z).length(), p.y]); await wait(2.5)

func t_dân_làng_rảnh_quay_lại_nhìn_mình() -> void:
	await open({}); var v = main.village_node; var Walk = load("res://scripts/game/walk.gd"); var away := []; var astray := []
	for e in v.folk.npcs:
		var at: Vector2 = Walk.npc_pos(e.n, v.folk.t); await stand(at.x + 20.0, at.y); at = Walk.npc_pos(e.n, v.folk.t); var own: float = Walk.npc_at(e.n, v.folk.t).z; var next: Vector2 = Walk.npc_pos(e.n, v.folk.t + 0.02) - at
		if absf(angle_difference(e.body.rotation.y, own)) > 0.1 or (next.length() > 0.001 and absf(angle_difference(own, atan2(next.x, next.y))) > 0.1): astray.append(e.n.id)
		if Walk.activity(e.n, v.folk.t).busy or e.n.move.type != "still": continue
		for a in [0.0, 2.0, 4.0]:
			await stand(at.x + sin(a) * 2.6, at.y + cos(a) * 2.6); if Walk.activity(e.n, v.folk.t).busy: break
			if absf(angle_difference(e.body.rotation.y, atan2(v.pos.x - e.body.position.x, v.pos.z - e.body.position.z))) > 0.2: away.append(e.n.id); break
	is_so([away, astray], [[], []], "ai quay lưng lúc mình tới, ai quay sai lúc không có mình")

func t_lời_nói_tự_tắt_cả_khi_vào_nhà() -> void:
	await open({"home": {"kind": "rent", "at": 0.0, "decor": {}}}); await wait(1.2); await spot("fish-river"); await press("Câu cá"); await wait(0.2)
	var v = main.village_node; var said := func() -> bool: return v.player.has_meta("bubble") and v.player.get_meta("bubble").visible
	is_so(said.call(), true, "đang nói"); v.stop_act(); await stand(v.home.P.x, v.home.P.z); await wait(1.0); is_so(v.door.room >= 0, true, "đã vào nhà"); await wait(2.0); is_so(said.call(), false, "vẫn nói")
	is_so([v.places._rent.free.visible, v.places._rent.yours.visible], [false, true], "biển trước nhà đã thuê")

func t_ngồi_chõng_và_xích_đu() -> void:
	await open()
	for q in main.village_node.data.PROPS.filter(func(q): return q.kind in ["chong", "swing"]):
		await stand(q.x + 1.0, q.z + 0.6); await press("Ngồi nghỉ" if q.kind == "chong" else "Đánh đu"); is_so(Vector2(q.x, q.z).distance_to(Vector2(main.village_node.pos.x, main.village_node.pos.z)) < 0.5, true, "ngồi đúng chỗ %s" % q.kind)
		await wait(0.2); await press("Đứng dậy")

func t_hát_đối_trả_lời_một_lần() -> void:
	await open(); var quiz := {"first": "a", "options": ["đúng", "sai", "sai nữa"], "answer": 0}
	hud().quiz(quiz, "Hát đối", "{first}"); for i in 3: await press("đúng")
	is_so(hud().life.xu, 13, "bấm câu đúng ba lần"); hud().quiz(quiz.duplicate().merged({"done": false}, true), "Hát đối", "{first}"); await wait(0.1); await press("sai nữa"); await press("đúng"); is_so(hud().life.xu, 13, "sai rồi mới bấm câu đúng")

func t_phím_cách_nói_chuyện_phím_E_làm_việc_tại_chỗ() -> void:
	var key := func(code: Key) -> void: var e := InputEventKey.new(); e.physical_keycode = code; e.pressed = true; Input.parse_input_event(e); await wait(0.1); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(0.1)
	await open(); await spot("buffalo"); await key.call(KEY_SPACE); is_so(main.village_node.riding, true, "phím cách khi chỉ có một việc"); await key.call(KEY_E); is_so(main.village_node.riding, false, "phím E xuống trâu")
	await beside("ti-lem"); await key.call(KEY_SPACE); await wait(1.5); is_so(texts().contains("Caro") and main.screen != null, true, "phím cách nhận lời Tí Lém")

func t_tên_phím_theo_tay_người_chơi() -> void:
	var tell := func(e: InputEvent) -> void: e.pressed = true; Input.parse_input_event(e); await wait(0.05); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(0.05)
	var finger := InputEventScreenTouch.new(); finger.position = Vector2(640, 700); var key := InputEventKey.new(); key.physical_keycode = KEY_K; var click := InputEventMouseButton.new(); click.button_index = MOUSE_BUTTON_LEFT; click.position = Vector2(640, 700)
	await open(); await spot("fish-river"); await tell.call(key); is_so(has("Câu cá  (E)"), true, "dùng bàn phím"); await tell.call(click); is_so(has("(E)"), true, "bấm chuột vẫn là máy tính"); await tell.call(finger); is_so([has("Câu cá"), has("(E)")], [true, false], "chạm ngón tay")
	main.pick.merge({"game": "caro", "style": "team", "teamSize": 2}, true); main.start(); await wait(0.1); is_so([has("Xô"), has("(F)")], [true, false], "sân Caro bằng ngón tay"); await tell.call(key); is_so(has("Xô (F)"), true, "quay lại bàn phím")

func t_mở_trò_khi_đang_ở_trong_nhà() -> void:
	await open(); var v = main.village_node; var h: Dictionary = v.data.PROPS.filter(func(q): return q.kind == "house")[0]; await stand(h.x, h.z); await wait(1.0); is_so([v._room != null, v.world.visible], [true, false], "đang ở trong nhà")
	main.pick.merge({"game": "nhay-day", "style": "team", "teamSize": 2}, true); main.start(); await wait(0.1); is_so([v.world.visible, v._room.visible, v.air.env.background_mode == Environment.BG_SKY], [true, false, true], "trò chơi ở ngoài sân")
	main.pick.merge({"game": "caro"}, true); main.start(); await wait(0.1); is_so(v.is_inside_tree(), false, "sân Caro thì làng cất đi"); main.pick.game = "nem-con"; main.start(); await wait(0.1); is_so([v.is_inside_tree(), v.cam.current], [true, false], "trò ngoài trời thì làng có lại")
	main.village(); await wait(0.1); is_so([v.world.visible, v._room.visible, v.cam.current, v.air.env.background_mode == Environment.BG_SKY], [false, true, true, false], "về lại trong nhà")

func t_máy_chậm_vẫn_đi_đủ_đường() -> void:
	await open(); var v = main.village_node; var went := {}
	for fps in [60, 20, 4]:
		v.pos = Vector3(0, 0, 46); v.yaw = PI; await wait(0.5); v.set_process(false); v.stick.value = Vector2(0, -1); var from: Vector3 = v.pos
		for i in fps * 4: v._process(1.0 / fps)
		went[fps] = v.pos.distance_to(from); v.stick.value = Vector2.ZERO; v.set_process(true); await wait(0.5)
	is_so(went[20] > went[60] * 0.93 and went[4] > went[60] * 0.93, true, "đi 4 giây ở 60, 20 và 4 khung hình một giây: %s m" % went)

func t_múa_quạt_giữa_liền_anh_liền_chị() -> void:
	await open(); var v = main.village_node; v.pos = Vector3(55, 0, 11.4); v.yaw = PI; await wait(0.5); is_so(hud().act.visible and hud().talk_btn.visible, true, "hai nút"); hud().do_act(); await wait(2.5)
	is_so([hud().act.visible, hud().talk_btn.visible], [true, false], "đang múa: chỉ còn nút đang làm"); var words := []; var window: Vector2 = root.get_visible_rect().size
	for e in v.folk.npcs: if e.has("tag") and e.tag.visible: words.append(v.folk._on_screen(v.cam, window, e.tag))
	is_so(words.size() >= 2, true, "tên hai người: %s" % [words]); for i in words.size(): for j in i: is_so(words[i].grow(20).intersects(words[j]), false, "hai cái tên chạm nhau: %s" % [words])

func t_việc_tiếp_theo_theo_luật() -> void:
	await open(); is_so(hud().next.is_visible_in_tree() and hud().next.text.contains("Tí Lém"), true, "người mới"); await open({"xu": 5, "played": 1}); is_so(hud().next.text.contains("thuê nhà"), true, "chơi rồi, chưa có nhà: " + hud().next.text)

func t_quà_và_chợ() -> void:
	await open({"xu": 9, "bag": {"ca-ro": 1, "banh-bo": 1}}); await beside("ti-lem"); await press("Túi đồ"); await press("Tặng Tí Lém"); await press("Đóng")
	await beside("co-lan"); await press("Cô Lan"); await wait(0.8); await press("Bán "); is_so(hud().life.xu > 9, true, "bán được"); await press("Mua %d xu" % main.village_node.data.ITEMS["ban-ghe"].price); is_so([saved().friends, saved().bag], [{"ti-lem": 1}, {"ban-ghe": 1}], "bạn và túi")

func t_rời_làng_thì_lời_mời_và_câu_cá_hết() -> void:
	await open({"bag": {}}); await beside("ti-lem"); await press("Tí Lém"); await wait(0.3); await press("Cài đặt"); var on = main.screen; await wait(3.0); is_so(main.screen == on, true, "vẫn ở Cài đặt")
	await open({"bag": {}}); await spot("fish-river"); await press("Câu cá"); await wait(0.3); await press("Cài đặt"); await wait(4.0); is_so(saved().bag, {}, "túi")

func t_leo_cây_một_lần_hai_trái() -> void:
	await open({"bag": {}}); var t: Dictionary = main.village_node.data.FRUIT_TREES[1]; await stand(t.x + 1.6, t.z); await press("Leo cây"); await wait(4.0); is_so(saved().bag, {"trai-xoai": 2}, "túi")

func t_dữ_liệu_hỏng_vẫn_vào_làng() -> void:
	for text in ["{oops", '{"xu":10,"bag":{"hat-rau":[1]}}', '{"xu":10,"plots":{"plot-0":{"seed":"hat-rau"}}}', '{"xu":10,"route":{}}', '{"xu":10,"home":{"kind":"rent"}}', '{"xu":10,"daily":{"day":"x"}}']:
		await open({}, {"life": text}); await wait(1.1); await press("Việc làng"); is_so(hud().life.get("xu"), 10, text)

func t_xuống_trâu_ở_bất_cứ_đâu() -> void:
	await open(); await spot("buffalo"); await press("Cưỡi trâu"); await stand(0, 30); await press("Xuống trâu"); is_so(main.village_node.riding, false, "còn cưỡi")

func t_bảng_kết_quả_không_che_bàn() -> void:
	await open(); main.pick.game = "caro"; main.start(); await wait(0.2); var m = main.screen
	m.over(1, true, main.session.state().players); await wait(m.LOOK + 0.2); var p: Control = m._result; var b: Rect2 = m.board.get_global_rect(); var side := minf(b.size.x, b.size.y); var grid := Rect2(b.get_center() - Vector2.ONE * side / 2, Vector2.ONE * side)
	is_so(p.get_global_rect().intersection(grid).get_area() / grid.get_area() < 0.1, true, "bảng %s, bàn %s" % [p.get_global_rect(), grid]); is_so(m.get_global_rect().encloses(p.get_global_rect()), true, "bảng nằm trong màn")

# --- settings --------------------------------------------------------------------------------------
func t_tắt_nhạc_lần_sau_vẫn_tắt() -> void:
	await open(); for i in 6:
		if not has("Nhạc: tắt"): await press("Nhạc: ")
	var kept := FileAccess.get_file_as_string("user://settings.json"); await open({}, {"settings": kept}); is_so(has("Nhạc: tắt"), true, "nhạc tắt")

func t_xoá_dữ_liệu_thì_hỏi_lại() -> void:
	await open({"xu": 77}); await press("Cài đặt"); await press("Xoá dữ liệu"); is_so(saved().get("xu"), 77, "bấm một lần")
	await press("Xoá hết"); is_so([FileAccess.file_exists("user://life.json"), FileAccess.file_exists("user://avatar.json")], [false, false], "đồng ý xoá")
	await press("‹ Về"); while not main.village_node.open: await process_frame
	await wait(0.1); await press("Vào làng"); await wait(0.1); is_so([has("Xong, vào làng"), main.village_screen.hud.life.xu], [true, 10], "chơi lại từ đầu")

func t_báo_lỗi_nói_rõ_ai_cũng_đọc_được() -> void:
	await open(); await press("Cài đặt"); is_so(texts().contains("ai cũng đọc được"), true, "câu nhắc")

# --- matches and the net ---------------------------------------------------------------------------
func t_thắng_một_ván_trả_một_lần() -> void:
	await open({"xu": 10}); main.pick.game = "nhay-day"; main.start(); await wait(0.1); var yard = main.screen.yard
	yard.g.over = true; yard.g.winner = 1; await wait(3.0); var goal := 5 if "game" in saved().get("daily", {}).get("kinds", []) else 0; is_so(saved().xu, 15 + goal, "xu sau khi thắng")

func t_nước_đi_sai_luật_không_tính() -> void:
	await open(); main.pick.merge({"game": "o-an-quan", "paper": true}, true); main.start(); await wait(0.1); var m = main.screen; var was = m.g.s.duplicate(true)
	for pit in [8, 0]: m.board.moved.emit({"pit": pit, "dir": 1}); await wait(0.1)
	is_so([m.g.s, m.g.turn], [was, 1], "bàn cờ")

func t_chưa_có_máy_chủ_thì_không_mời_chơi_mạng() -> void:
	await open(); main.pick.game = "caro"; main.setup("Đơn truyền thống"); await wait(0.1); is_so([has("Tạo phòng"), texts().contains("mạng")], [false, false], "chơi mạng")

func t_phòng_sai_mã_và_trò_không_chơi_mạng_được() -> void:
	var tcp := TCPServer.new(); tcp.listen(0, "127.0.0.1"); await open({}, {}, "ws://127.0.0.1:%d" % tcp.get_local_port())
	var asked := func(answer: Dictionary) -> void: # one player comes, says hello, gets this answer
		main.pick.game = "caro"; main.setup("Đơn truyền thống"); await wait(0.1); await press("Vào phòng"); var ws := WebSocketPeer.new()
		for i in 600:
			if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED and tcp.is_connection_available(): ws.accept_stream(tcp.take_connection())
			ws.poll(); if ws.get_available_packet_count(): break
			await process_frame; OS.delay_msec(1)
		ws.send_text(JSON.stringify(answer)); 
		for i in 100: ws.poll(); await process_frame; OS.delay_msec(1)
	await asked.call({"t": "error", "msg": "no-room"}); is_so([texts().contains("no-room"), texts().contains("Không có phòng này")], [false, true], "báo sai mã phòng")
	var players := [{"id": "p1", "name": "Bình"}, {"id": "p2", "name": "An"}]
	await asked.call({"t": "room", "room": "ABCDE", "host": "p1", "you": "p2", "players": players, "started": true, "config": {"game": "co-ganh", "style": "classic", "pk": "solo", "teamSize": 1, "boardSize": 15, "level": 1}})
	is_so([main.screen.get_script() != null and "match_screen" in main.screen.get_script().resource_path, texts().contains("Cờ gánh")], [false, true], "trò bản này chưa chơi qua mạng được")
