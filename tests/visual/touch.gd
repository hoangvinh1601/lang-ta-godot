extends SceneTree
## One close picture, from the side, of everything a player can touch, at the moment it is used: sat on, bumped into, climbed, swum in, worked at,
## and of every villager. Right means: not sunk, not through, not apart. Looked at BEFORE the long checks (tests/visual/touch.py joins them into sheets).
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 640x400 --script tests/visual/touch.gd -- <out dir> [part/of]
var main: Node; var v; var hud: Control; var out := ""; var part := 0; var of := 1; var k := 0


func _init() -> void:
	seed(7); var a := OS.get_cmdline_user_args(); out = a[0]; var s := (a[1] if a.size() > 1 else "0/1").split("/"); part = int(s[0]); of = int(s[1]); DirAccess.make_dir_recursive_absolute(out)
	for f in ["life", "avatar", "settings"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://%s.json" % f))
	FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}")
	if a.size() > 2: DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/visual/life.json"), ProjectSettings.globalize_path("user://life.json"))
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main); v = main.village_node
	while v == null or not v.open:
		await process_frame; v = main.village_node
		if main.prefs: main.prefs.set_process(false)
	await process_frame; await before_entering(); main.village_screen.enter(); v.first_steps.emit(); hud = main.find_child("hud", true, false); await run(60)
	if a.size() > 2: await call("r_" + a[2])
	else: for n in get_method_list(): if n.name.begins_with("p_"): await call(n.name)
	quit()


func before_entering() -> void: pass


func run(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames: await process_frame
	RenderingServer.render_loop_enabled = true


## Is the next one of this share?
func mine() -> bool: k += 1; return (k - 1) % of == part


func stand(x: float, z: float, yaw := 0.0) -> void:
	v.stop_act(); v.sit(""); if v.riding: v.set_riding(false)
	v.pos = Vector3(x, 0, z); v.walk.put(x, z); v.yaw = yaw; v.face = yaw; v.player.rotation.y = yaw; v.follow.reset(); v.moments._chat = INF; v.moments._loa = INF; await run(20)


## at: what to look at; a: from which side; the lines of the screen are put away.
func near(name: String, at: Vector3, a: float, d := 5.0, h := 2.2) -> void:
	paused = true; var top := main.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible); for l in top: l.visible = false
	v.cam.global_position = at + Vector3(sin(a) * d, h, cos(a) * d); v.cam.look_at(at + Vector3(0, 0.7, 0)); await process_frame; await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name]); for l in top: l.visible = true
	paused = false


func you(name: String, a: float, d := 5.0, h := 2.2) -> void: await near(name, v.player.global_position, a, d, h)
func of_kind(kind: String) -> Array: return v.data.PROPS.filter(func(p): return p.kind == kind)


func p_seats() -> void:
	for kind in ["chong", "bench", "boat", "swing"]:
		for q in of_kind(kind):
			if not mine(): continue
			var r: float = q.get("rot", 0.0); await stand(q.x + 1.0, q.z + 0.6, r); hud.do_act(); await run(55); var id := "ngoi-%s-%d" % [kind, int(q.x)]
			await you(id, r + PI + 0.6); await you(id + "-sau", r + 0.7); v.sit(""); await run(15); await you("dung-day-%s-%d" % [kind, int(q.x)], r + PI + 0.6)


func p_bumps() -> void:
	for kind in ["chong", "bench", "swing", "bell", "well", "stove", "haystack", "pots", "caro-table", "oaq-board", "stall", "sign", "loa", "flag", "hat-rack", "painting-stall", "calligraphy", "code-stall", "banyan", "fruit-tree"]:
		if not mine(): continue
		var q: Dictionary = of_kind(kind)[0]; var d: float = maxf(1.0, q.r) + 3.0; var a := PI / 2 if kind in ["stove", "loa"] else PI if kind == "flag" else 0.0
		await stand(q.x + sin(a) * d, q.z + cos(a) * d, a + PI); Input.action_press("ui_up"); await run(48); await you("dung-" + kind, a + (PI / 2 if kind != "chong" else -PI / 2) + (PI if kind in ["loa", "stove"] else 0.0), 6.0, 2.6); Input.action_release("ui_up")


func p_trees() -> void:
	for kind in ["dua", "tron", "fruit-tree", "banyan"]:
		if not mine(): continue
		var q: Dictionary = v.data.TREES.filter(func(e): return e.kind == kind)[0]; await stand(q.x + q.r + 1.0, q.z + 0.4); hud.do_act(); await run(180); await you("leo-" + kind, v.face + 2.2)


func p_jobs() -> void:
	for kind in ["fish", "plough", "transplant", "dance", "ride", "well", "bell"]:
		if not mine(): continue
		var q: Dictionary = of_kind(kind)[0] if kind in ["well", "bell"] else v.data.SPOTS.filter(func(s): return s.kind == kind)[0]; await stand(q.x + (2.2 if kind in ["well", "bell"] else 0.4), q.z); hud.do_act(); await run(50); await you("lam-" + kind, v.face + (0.5 if kind == "dance" else 2.2), 6.0, 2.6)


func p_ground() -> void:
	var bed: Dictionary = v.data.PATCHES.filter(func(p): return p.kind == "bed")[0]; var rice: Dictionary = v.data.PATCHES.filter(func(p): return p.kind == "rice")[0]
	for g in [["boi-song", v.data.RIVER.x0 - 1.0, 20.0, PI / 2, 60, ""], ["loi-ao", 4.0, -38.5, PI, 45, ""], ["loi-muong", -58.9, -3.0, PI / 2, 15, ""], ["luong-rau", bed.x, bed.z - 2.6, 0.0, 28, ""], ["ruong-lua", rice.x, rice.z, 0.3, 15, ""], ["nhay", 0.0, 40.0, PI, 11, "hop"], ["chay", 0.0, 40.0, PI, 40, "race"], ["nhay-muong", -58.9, -3.0, PI / 2, 24, "both"]]:
		if not mine(): continue
		await stand(g[1], g[2], g[3]); v.race = g[5] in ["race", "both"]; Input.action_press("ui_up")
		if g[5] == "both": await run(12); v.hop(); await run(g[4] - 12)
		else: if g[5] == "hop": v.hop()
		if g[5] != "both": await run(g[4])
		await you(g[0], g[3] + 1.3, 5.5, 2.4); Input.action_release("ui_up"); v.race = false


func p_people() -> void:
	for n in v.data.NPCS:
		if not mine(): continue
		var e: Dictionary = v.folk.npcs.filter(func(q): return q.n.id == n.id)[0]; var p: Vector3 = e.body.position; await stand(p.x + 3.4, p.z + 1.0); await run(20); p = e.body.global_position; await near("nguoi-" + n.id, p, e.body.rotation.y + 0.5, 4.2, 1.6)


func p_animals() -> void:
	if mine(): await stand(v.beasts.dog.x + 2.0, v.beasts.dog.z); await near("cho", Vector3(v.beasts.dog.x, 0, v.beasts.dog.z), v.beasts.dog.face + 0.9, 3.0, 1.4)
	if mine(): var d: Dictionary = v.beasts._ducks[0]; await stand(d.x + 7.0, d.z + 3.0); await near("vit", Vector3(d.x, 0, d.z), 0.6, 4.0, 1.8)
	if mine(): var b: Dictionary = v.data.SPOTS.filter(func(s): return s.kind == "ride")[0]; await stand(b.x + 3.4, b.z + 2.0); await near("trau", Vector3(b.x - 1.0, 0, b.z), 0.6, 6.0, 2.4)


func snap(name: String) -> void: await process_frame; await process_frame; root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func p_trodden() -> void: # as you see it yourself, with who calls out
	if not mine(): return
	for kind in ["bed", "rice"]:
		v.moments.react._cool.clear() # an earlier picture may have trodden here just before
		var q: Dictionary = v.data.PATCHES.filter(func(p): return p.kind == kind)[0]; await stand(q.x, q.z - (2.6 if kind == "bed" else 0.0), 0.0); Input.action_press("ui_up"); await run(28 if kind == "bed" else 16); Input.action_release("ui_up"); await run(15); await snap("giam-" + kind); await run(30); await snap("giam-%s-sau-1-giay" % kind)


func p_bicycle() -> void: # every place on the way where he gets off, seen from the side of the machine
	if not mine(): return
	var e: Dictionary = v.folk.npcs.filter(func(q): return q.n.get("bicycle", false))[0]; var seen := 0
	for i in 40:
		await run(90); if e.extras.parts[0].position.x < 0.5: continue
		var p: Vector3 = e.body.global_position; await stand(p.x + 5.0, p.z + 5.0); p = e.body.global_position; await near("xe-dap-%d" % seen, p, e.body.rotation.y + 1.2, 4.0, 1.8); await near("xe-dap-%d-truoc" % seen, p, e.body.rotation.y, 4.0, 1.8); seen += 1; if seen > 1: return
		await run(900)


func p_games() -> void: # the people round each yard, then you on a walk about it as soon as the game can do without you
	for game in ["keo-co", "nem-con", "nhay-day", "o-an-quan", "co-ganh", "caro"]:
		if not mine(): continue
		if game == "caro": main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "team", "pk": "team", "teamSize": 2, "level": 1}), "Bạn", 1))
		else: main.pick.merge({"game": game, "style": "classic", "paper": false, "level": 1}, true); main.start()
		await run(60); await press("Bắt đầu"); await run(90); await snap("tro-" + game)
		if game != "caro":
			var yard = main.screen.yard if game in ["keo-co", "nem-con", "nhay-day"] else main.screen.board; await press("Dạo quanh sân")
			for i in 80: if not yard.loose: await press("Ném!"); await run(30)
			var e := InputEventKey.new(); e.physical_keycode = KEY_D; e.pressed = true; Input.parse_input_event(e); await run(40); await snap("dao-" + game); var off := InputEventKey.new(); off.physical_keycode = KEY_D; Input.parse_input_event(off)
		main.village(); await run(10)


func press(text: String) -> void:
	for b in main.find_children("*", "Button", true, false): if b.is_visible_in_tree() and not b.disabled and b.text.contains(text): b.pressed.emit(); await run(2); return
