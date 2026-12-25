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

func t_leo_cây_thì_ôm_thân_cây_tới_khi_thả_tay() -> void:
	await open({}); var v = main.village_node; var D: Dictionary = v.data
	for kind in ["dua", "tron", "fruit-tree", "banyan"]:
		var tree: Dictionary = D.TREES.filter(func(q): return q.kind == kind)[0]; await stand(tree.x + tree.r + 1.0, tree.z + 0.4); await press("Leo cây"); await wait(6.0); var p: Vector3 = v.player.position; var m: Vector2 = v.door.Ground.trunk(tree, p.y + 0.8)
		is_so([absf(Vector2(p.x - m.x, p.z - m.y).length() - tree.thick * tree.k - 0.38) < 0.05, absf(p.y - tree.top) < 0.05], [true, true], "%s: cách thân %.2f m, cao %.2f m" % [kind, Vector2(p.x - m.x, p.z - m.y).length(), p.y])
		if kind == "dua": v.hop(); await wait(2.0)
		else: await press("Tụt xuống"); await wait(3.0)
		is_so([v.act.is_empty(), v.seat_y, v.walk.me.air], [true, 0.0, null], "%s: đã xuống" % kind)

func keys(code: Key, down: bool) -> void: var e := InputEventKey.new(); e.physical_keycode = code; e.pressed = down; Input.parse_input_event(e); await wait(0.05)
func said() -> Array: return main.village_node.folk.spoken()

func t_ra_sông_thì_bơi_áo_nón_để_lại_trên_bờ() -> void:
	await open(); var v = main.village_node; v.moments._chat = INF; await stand(35.5, 22.0); v.yaw = PI / 2; var pile: MeshInstance3D = v.moments._pile; Input.action_press("ui_up"); var wet := false
	for i in 30: if not wet: await wait(0.2); wet = v.walk.me.swim
	await wait(0.3); is_so([wet, pile.visible, pile.position.x < 38.0], [true, true, true], "xuống nước"); for i in 40: if v.walk.me.swim: await wait(0.2)
	await wait(0.5); Input.action_release("ui_up"); is_so([v.pos.x > 44.0, v.walk.me.swim, pile.visible], [true, false, false], "sang bờ kia")

func t_giẫm_luống_rau_thì_rau_rạp_và_có_người_la() -> void:
	await open(); var v = main.village_node; v.moments._chat = INF; await stand(-13.6, -1.0); v.yaw = PI; Input.action_press("ui_up"); await wait(0.8); Input.action_release("ui_up"); is_so(v.walk.me.on, "bed", "đang đứng"); is_so(v.moments.react.trod.size() > 0, true, "rau không rạp")
	var heard := false; for i in 15: heard = heard or said().any(func(s): return "rau" in s.to_lower()); await wait(0.2)
	is_so(heard, true, "ai la")
	await wait(8.0); await stand(-6.1, 40.2); v.yaw = 0.0; await wait(0.3); Input.action_press("ui_up"); await wait(0.9); Input.action_release("ui_up"); is_so(v.walk.me.on, "bed", "luống sau lưng chủ"); heard = false # the owner may stand behind you
	var all := v.get_viewport().get_visible_rect() as Rect2
	for i in 15: heard = heard or v.folk._said.values().any(func(w): return w.b.visible and "rau" in w.b.words.to_lower() and all.encloses(w.b.get_rect())); await wait(0.2)
	is_so(heard, true, "ai la từ sau lưng, chữ nằm trong hình")

func t_chạy_nhảy_bằng_phím_và_nút() -> void:
	await open(); var v = main.village_node; await stand(0, 30); await keys(KEY_SPACE, true); await keys(KEY_SPACE, false); await wait(0.1); is_so(v.walk.me.air != null and v.player.position.y > 0.4, true, "phím cách nhảy: %s" % v.player.position.y); await wait(1.0); is_so(v.walk.me.air, null, "xuống đất")
	for b in shown(): if b.text.contains("Nhảy"): b.button_down.emit(); break
	await wait(0.2); is_so(v.walk.me.air != null, true, "nút Nhảy"); await wait(1.0); Input.action_press("ui_up"); await wait(0.8); var slow: float = v.walk.velocity().length()
	for b in shown(): if b.text.contains("Chạy"): b.button_pressed = true; b.pressed.emit(); break
	await wait(0.6); var quick: float = v.walk.velocity().length(); Input.action_release("ui_up"); is_so(quick > slow * 1.3, true, "đi %.1f, chạy %.1f" % [slow, quick])

func t_cổ_vũ_và_đi_quanh_sân_rồi_về_chỗ() -> void:
	await open(); var v = main.village_node
	for game in ["nem-con", "o-an-quan", "co-ganh"]:
		main.pick.merge({"game": game, "style": "classic", "paper": false, "level": 1}, true); main.start(); await wait(1.0); var yard = main.screen.yard if game == "nem-con" else main.screen.board
		if game == "nem-con": await press("Bắt đầu"); await wait(0.2); is_so(yard.loose, false, "đang tới lượt ném"); await press("Ném!"); await wait(2.0); is_so([yard.loose, main.screen._stick.visible], [true, true], "ném xong thì rảnh, có cần đi")
		else: is_so([yard.loose, main.screen._stick.visible], [true, false], "%s: ngồi thì không có cần đi đè lên bàn" % game); await press("Dạo quanh sân")
		is_so(yard.crowd._fans.size() > 4, true, "%s: %d người cổ vũ" % [game, yard.crowd._fans.size()]); var eye: Vector3 = yard.cam.global_position; await keys(KEY_D, true); await wait(0.5); is_so([yard.about, yard.cam.global_position.distance_to(eye) > 0.4], [true, true], "%s: hình đi theo" % game)
		await keys(KEY_D, false); await press("Về chỗ" if game == "nem-con" else "Ngồi vào bàn"); await wait(0.2); is_so(yard.about, false, "%s: về chỗ" % game)
	main.village(); await wait(0.2); is_so(v.pos.distance_to(Vector3(v.walk.me.x, v.pos.y, v.walk.me.z)) < 0.1, true, "về làng vẫn ở chỗ cũ")

func t_dân_làng_rảnh_quay_lại_nhìn_mình() -> void:
	await open({}); var v = main.village_node; var Walk = load("res://scripts/game/walk.gd"); var away := []; var astray := []
	for e in v.folk.npcs:
		var at: Vector2 = Walk.npc_pos(e.n, v.folk.t); await stand(at.x + 20.0, at.y); at = Walk.npc_pos(e.n, v.folk.t); var own: float = Walk.npc_at(e.n, v.folk.t).z; var next: Vector2 = Walk.npc_pos(e.n, v.folk.t + 0.02) - at
		if absf(angle_difference(e.body.rotation.y + e.body.get_child(0).rotation.y, own)) > 0.1 or (next.length() > 0.001 and absf(angle_difference(own, atan2(next.x, next.y))) > 0.1): astray.append(e.n.id)
		if Walk.activity(e.n, v.folk.t).busy or e.n.move.type != "still": continue
		for a in [0.0, 2.0, 4.0]:
			await stand(at.x + sin(a) * 2.6, at.y + cos(a) * 2.6); if Walk.activity(e.n, v.folk.t).busy: break
			if absf(angle_difference(e.body.rotation.y + e.body.get_child(0).rotation.y, atan2(v.pos.x - e.body.position.x, v.pos.z - e.body.position.z))) > 0.2: away.append(e.n.id); break
	is_so([away, astray], [[], []], "ai quay lưng lúc mình tới, ai quay sai lúc không có mình")

func t_lời_nói_tự_tắt_cả_khi_vào_nhà() -> void:
	await open({"home": {"kind": "rent", "at": 0.0, "decor": {}}}); await wait(1.2); await spot("fish-river"); await press("Câu cá"); await wait(0.2)
	var v = main.village_node; var said := func() -> bool: return not v.folk.spoken("me").is_empty()
	is_so(said.call(), true, "đang nói"); v.stop_act(); await stand(v.home.P.x, v.home.P.z); await wait(1.0); is_so(v.door.room >= 0, true, "đã vào nhà"); await wait(2.0); is_so(said.call(), false, "vẫn nói")
	is_so([v.places._rent.free.visible, v.places._rent.yours.visible], [false, true], "biển trước nhà đã thuê")

func t_ngồi_trên_chõng_ghế_xích_đu_thuyền_không_lún() -> void: # how high, not only where: seen from the side by tests/visual/touch.gd
	await open(); var v = main.village_node; var U: Dictionary = v.data.REACT.USES
	for q in v.data.PROPS.filter(func(q): return q.kind in ["chong", "bench", "swing", "boat"]):
		await stand(q.x + 1.0, q.z + 0.6); await press({"chong": "Ngồi nghỉ", "bench": "Ngồi nghỉ", "swing": "Đánh đu", "boat": "Ngồi thuyền"}[q.kind]); await wait(0.6); var p: Vector3 = v.player.position
		var on := Vector3(q.x, U[q.kind].get("top", 0.12), q.z)
		if q.kind == "swing": var s: Dictionary = v.places.swings.filter(func(w): return w.p == q)[0]; var b: AABB = s.seat.get_aabb(); on = s.seat.global_transform * Vector3(b.get_center().x, b.position.y + 0.06, b.get_center().z)
		is_so([absf(p.y - on.y) < 0.08, Vector2(p.x, p.z).distance_to(Vector2(on.x, on.z)) < (1.3 if q.kind == "boat" else 0.55), v.player.get_node("mark").visible], [true, true, false], "ngồi trên %s: người %s, chỗ ngồi %s" % [q.kind, p, on])
		await press("Đứng dậy"); await wait(0.3)

func t_giẫm_rau_nhà_mình_thuê_thì_không_bị_la_là_rau_người_ta() -> void:
	await open({"home": {"kind": "rent", "at": 0, "decor": {}}}); var v = main.village_node; v.moments._chat = INF; await wait(1.2); var heard := false
	var b: Dictionary = v.data.PATCHES.filter(func(q): return q.kind == "bed" and q.get("of", -1) >= 0 and v.data.PROPS[q.of].get("rent", false))[0]; await stand(b.x, b.z + 3.0); await wait(4.0); await stand(b.x, b.z)
	for i in 15: heard = heard or said().any(func(s): return "Rau của mình" in s); await wait(0.2)
	is_so(heard, true, "nói là rau của mình")


func t_bấm_giữa_lúc_nhảy_thì_chạm_đất_mới_ngồi_và_bấm_đi_thì_đứng_dậy_ở_chỗ_cũ() -> void:
	await open(); var v = main.village_node; await stand(6.3, 28.4); v.hop(); await wait(0.2); await press("Ngồi nghỉ"); is_so(v.seated, "", "còn trên không mà đã ngồi"); await wait(1.2); is_so([v.seated, snappedf(v.seat_y, 0.01)], ["bed", 0.54], "ngồi trên chõng")
	for at in [Vector2(6.3, 28.4), Vector2(37.8, -9.0)]:
		if at.x > 30.0: await stand(at.x, at.y); await wait(0.3); await press("Ngồi thuyền"); await wait(1.0); is_so(v.seated, "boat", "ngồi thuyền")
		var from: Vector3 = v._left; Input.action_press("ui_down"); await wait(0.05); Input.action_release("ui_down"); await wait(0.6); is_so([v.seated, v.walk.me.swim, Vector2(v.pos.x - from.x, v.pos.z - from.z).length() < 0.6], ["", false, true], "đứng dậy ở chỗ cũ")


func t_không_đi_xuyên_chõng_và_xích_đu() -> void:
	await open(); var v = main.village_node
	for q in v.data.PROPS.filter(func(q): return q.kind in ["chong", "bench"]):
		var r: float = q.rot; await stand(q.x + sin(r) * 3.0, q.z + cos(r) * 3.0); v.yaw = r + PI; Input.action_press("ui_up"); var near := 9.0
		for i in 14: await wait(0.1); near = minf(near, absf((v.pos.x - q.x) * sin(r) + (v.pos.z - q.z) * cos(r)) if Vector2(v.pos.x - q.x, v.pos.z - q.z).length() < 1.2 else 9.0)
		Input.action_release("ui_up"); is_so(near > 0.8, true, "%s: tới gần nhất %.2f m" % [q.kind, near])

func t_đồ_để_dưới_đất_đứng_yên_khi_chủ_quay_lại_nhìn() -> void: # the pot stays on its stones, the bicycle on its wheels
	await open(); var v = main.village_node
	for id in ["ba-ba", "be-sen"]:
		var e: Dictionary = v.folk.npcs.filter(func(q): return q.n.id == id)[0]; var p: Vector3 = e.body.position; var was = null
		for a in [0.5, 3.6]: # from one side, then from the other
			await stand(p.x + sin(a) * 3.0, p.z + cos(a) * 3.0); v.folk.gesture(id, "greet", 2.0); await wait(0.4); var at: Vector3 = e.extras.parts[0].global_position; if was != null: is_so(Vector2(at.x - was.x, at.z - was.z).length() < 0.05, true, "%s: đồ dời từ %s tới %s" % [id, was, at])
			was = at; is_so(absf(wrapf(e.body.rotation.y + e.body.get_child(0).rotation.y - atan2(v.pos.x - p.x, v.pos.z - p.z), -PI, PI)) < 0.2, true, "%s: chưa quay lại nhìn" % id); await wait(2.0)

func t_hát_đối_trả_lời_một_lần() -> void:
	await open(); var quiz := {"first": "a", "options": ["đúng", "sai", "sai nữa"], "answer": 0}
	hud().quiz(quiz, "Hát đối", "{first}"); for i in 3: await press("đúng")
	is_so(hud().life.xu, 13, "bấm câu đúng ba lần"); hud().quiz(quiz.duplicate().merged({"done": false}, true), "Hát đối", "{first}"); await wait(0.1); await press("sai nữa"); await press("đúng"); is_so(hud().life.xu, 13, "sai rồi mới bấm câu đúng")

func t_phím_Enter_nói_chuyện_phím_E_làm_việc_tại_chỗ() -> void:
	var key := func(code: Key) -> void: var e := InputEventKey.new(); e.physical_keycode = code; e.pressed = true; Input.parse_input_event(e); await wait(0.1); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(0.1)
	await open(); await spot("buffalo"); await key.call(KEY_ENTER); is_so(main.village_node.riding, true, "phím Enter khi chỉ có một việc"); await key.call(KEY_F); is_so(main.village_node.riding, false, "phím F xuống trâu")
	await beside("ti-lem"); await key.call(KEY_ENTER); await wait(1.5); is_so(texts().contains("Caro") and main.screen != null, true, "phím Enter nhận lời Tí Lém")

func t_tên_phím_theo_tay_người_chơi() -> void:
	var tell := func(e: InputEvent) -> void: e.pressed = true; Input.parse_input_event(e); await wait(0.05); e = e.duplicate(); e.pressed = false; Input.parse_input_event(e); await wait(0.05)
	var finger := InputEventScreenTouch.new(); finger.position = Vector2(640, 700); var key := InputEventKey.new(); key.physical_keycode = KEY_K; var click := InputEventMouseButton.new(); click.button_index = MOUSE_BUTTON_LEFT; click.position = Vector2(640, 700)
	await open(); await spot("fish-river"); await tell.call(key); is_so(has("Câu cá  (F)"), true, "dùng bàn phím"); await tell.call(click); is_so(has("(F)"), true, "bấm chuột vẫn là máy tính"); await tell.call(finger); is_so([has("Câu cá"), has("(F)")], [true, false], "chạm ngón tay")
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
	await open(); var v = main.village_node; v.moments._chat = INF; v.pos = Vector3(55, 0, 11.4); v.yaw = PI; await wait(4.0); is_so(hud().act.visible and hud().talk_btn.visible, true, "hai nút"); hud().do_act(); await wait(2.5) # their greeting, which stands in for a name, is over
	is_so([hud().act.visible, hud().talk_btn.visible], [true, false], "đang múa: chỉ còn nút đang làm"); var words := []; var window: Vector2 = root.get_visible_rect().size
	for e in v.folk.npcs: if e.has("tag") and e.tag.visible: words.append(v.folk._on_screen(v.cam, window, e.tag))
	is_so(words.size() >= 2, true, "tên hai người: %s" % [words]); for i in words.size(): for j in i: is_so(words[i].grow(20).intersects(words[j]), false, "hai cái tên chạm nhau: %s" % [words])

func t_chữ_nổi_một_cỡ_dù_sát_ống_kính() -> void: # every line of words that hangs in the village
	await open(); var v = main.village_node; v.moments._chat = INF; v.pos = Vector3(55, 0, 11.4); v.yaw = PI; await wait(4.0); var window: Vector2 = root.get_visible_rect().size; var n := 0
	for l: Label3D in v.find_children("*", "Label3D", true, false):
		if l.text.length() < 4: continue
		n += 1; is_so(l.fixed_size and l.get_aabb().size.x * window.y / (2.0 * tan(deg_to_rad(v.cam.fov) / 2)) < window.x * 0.2, true, "một cỡ dù gần hay xa, không quá một phần năm màn hình: " + l.text)
	is_so(n >= 2, true, "có tên để xem: %d" % n)

func t_việc_tiếp_theo_theo_luật() -> void:
	await open(); is_so(hud().next.is_visible_in_tree() and hud().next.text.contains("Tí Lém"), true, "người mới"); await open({"xu": 5, "played": 1}); is_so(hud().next.text.contains("thuê nhà"), true, "chơi rồi, chưa có nhà: " + hud().next.text)

func t_quà_và_chợ() -> void:
	await open({"xu": 9, "bag": {"ca-ro": 1, "banh-bo": 1}}); await beside("ti-lem"); await press("Túi đồ"); await press("Tặng Tí Lém"); await press("Đóng")
	await beside("co-lan"); await press("Cô Lan"); await wait(0.8); await press("Bán "); is_so(hud().life.xu > 9, true, "bán được"); await press("Mua %d xu" % main.village_node.data.ITEMS["ban-ghe"].price); is_so([saved().friends, saved().bag], [{"ti-lem": 1}, {"ban-ghe": 1}], "bạn và túi")
	is_so(hud().panel.visible, true, "còn đứng ở chợ"); await beside("ti-lem"); await wait(0.2); is_so(hud().panel.visible, false, "đi xa thì bảng của chợ đóng")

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
	m.over(main.session.state().merged({"winner": 1}, true), true, main.session.state().players); await wait(m.LOOK + 0.2); var p: Control = m._result; var b: Rect2 = m.board.get_global_rect(); var side := minf(b.size.x, b.size.y); var grid := Rect2(b.get_center() - Vector2.ONE * side / 2, Vector2.ONE * side)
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
