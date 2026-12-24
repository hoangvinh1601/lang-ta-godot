extends SceneTree
## One close picture, from the side, of everything a player can touch, at the moment it is used: sat on, bumped into, climbed, swum in, worked at,
## and of every villager. Right means: not sunk, not through, not apart. Looked at BEFORE the long checks (tests/visual/touch.py joins them into sheets).
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 640x400 --script tests/visual/touch.gd -- <out dir> [part/of]
var main: Node; var v; var hud: Control; var out := ""; var part := 0; var of := 1; var k := 0


func _init() -> void:
	seed(7); var a := OS.get_cmdline_user_args(); out = a[0]; var s := (a[1] if a.size() > 1 else "0/1").split("/"); part = int(s[0]); of = int(s[1]); DirAccess.make_dir_recursive_absolute(out)
	for f in ["life", "avatar", "settings"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://%s.json" % f))
	FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}")
	main = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main); v = main.village_node
	while v == null or not v.open:
		await process_frame; v = main.village_node
		if main.prefs: main.prefs.set_process(false)
	await process_frame; main.village_screen.enter(); v.first_steps.emit(); hud = main.find_child("hud", true, false); await run(60)
	for n in get_method_list(): if n.name.begins_with("p_"): await call(n.name)
	quit()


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
		var q: Dictionary = of_kind(kind)[0] if kind in ["well", "bell"] else v.data.SPOTS.filter(func(s): return s.kind == kind)[0]; await stand(q.x + (2.2 if kind in ["well", "bell"] else 0.4), q.z); hud.do_act(); await run(50); await you("lam-" + kind, v.face + 2.2, 6.0, 2.6)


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


func p_games() -> void: # the people round each yard, and you on a walk about it
	for game in ["keo-co", "nem-con", "nhay-day", "o-an-quan", "co-ganh", "caro"]:
		if not mine(): continue
		if game == "caro": main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "team", "pk": "team", "teamSize": 2, "level": 1}), "Bạn", 1))
		else: main.pick.merge({"game": game, "style": "classic", "paper": false, "level": 1}, true); main.start()
		await run(150)
		root.get_texture().get_image(); await process_frame; await process_frame; root.get_texture().get_image().save_png("%s/tro-%s.png" % [out, game]); main.village(); await run(10)
