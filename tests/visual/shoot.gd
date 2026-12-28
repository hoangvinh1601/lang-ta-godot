extends SceneTree
## Walks the picture tour (tour.json) in the real game and saves what check.py needs, then opens every other screen.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 960x540 --script tests/visual/shoot.gd -- <out dir> [part/of]
## Per spot: <id>.png the player's view · .noplayer the same without the player · .player only the player · .empty nothing
const SKIP := ["Camera3D", "DirectionalLight3D", "WorldEnvironment"]
var out := ""
var info := {"spots": {}, "screens": {}, "errors": []}


func _init() -> void:
	seed(7)
	var a := OS.get_cmdline_user_args(); out = a[0]; var part := (a[1] if a.size() > 1 else "0/1").split("/") # 1/3: the second third, so three can run side by side
	DirAccess.make_dir_recursive_absolute(out)
	for f in ["life.json", "avatar.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}") # has been here before: no creator
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/visual/life.json"), ProjectSettings.globalize_path("user://life.json")) # a garden that is ripe, a house with furniture
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main)
	var v = main.village_node
	while v == null or not v.open:
		await process_frame; v = main.village_node
		if main.prefs: main.prefs.set_process(false) # drawing in software is slow: that must not lower the level the pictures show
	await process_frame; main.village_screen.enter()
	if part[0] == "0": # the first moments: the line about the keys and the button for what is near, both there
		await _goto(v, {"x": -4.2, "z": 22.3, "yaw": 270}); paused = true; await _snap("man-mo-lang"); info.screens["mo-lang"] = {"ui": _off_screen(main)}; paused = false
	v.first_steps.emit(); await _run(60) # the line about the keys goes, or a picture shows it half faded
	var tour: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/visual/tour.json"))
	for i in tour.size():
		if i % int(part[1]) == int(part[0]): await _spot(main, v, tour[i])
	if part[0] == "0": await _screens(main)
	var f := FileAccess.open(out + "/info%s.json" % part[0], FileAccess.WRITE); f.store_string(JSON.stringify(info, " ")); f.close()
	quit()


## Let the game run without drawing it: a software renderer is slow, the game is not.
func _run(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in frames: await process_frame
	RenderingServer.render_loop_enabled = true


func _snap(name: String) -> void:
	await process_frame; await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _goto(v, s: Dictionary) -> void:
	# the same words every time (rand), and nobody chats: a picture may differ only where the game does
	v.stop_act(); v.pos = Vector3(s.x, 0, s.z); v.yaw = deg_to_rad(s.yaw); v.face = v.yaw; v.player.rotation.y = v.yaw; v.follow.reset(); v.t = 40.0; v.moments._chat = INF; v.moments._loa = INF; v.moments.react.rand = func() -> float: return 0.0; v.walk.put(s.x, s.z)
	for b in v.folk.find_children("*", "Label3D", true, false) + v.player.find_children("*", "Label3D", true, false): b.set_meta("until", 0.0) # the clock goes back for each picture: nothing said before it is still in the air
	for i in v.drift.river.boats.size(): v.drift.river.rowed[i] = float(v.drift.river.boats[i].from) # how long the village took to open is not in the picture
	await _run(45)


func _spot(main: Node, v, s: Dictionary) -> void:
	await _goto(v, s)
	if s.has("do"): main.find_child("hud", true, false).do_act(); await _run(int(s.do * 30))
	paused = true
	var P := Performance
	await _snap(s.id)
	var row := {"draws": P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "tris": P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "ui": _off_screen(main)}
	var hud := main.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
	for l in hud: l.visible = false
	var parts: Array = v.get_children().filter(func(c): return c is Node3D and c.visible and not c.get_class() in SKIP)
	await _snap(s.id + ".all"); v.player.visible = false
	await _snap(s.id + ".noplayer"); v.player.visible = true
	for c in parts: c.visible = c == v.player
	await _snap(s.id + ".player"); v.player.visible = false
	await _snap(s.id + ".empty")
	for c in parts: c.visible = true
	for l in hud: l.visible = true
	paused = false; info.spots[s.id] = row
	print(s.id, " draws ", row.draws, " tris ", row.tris, " ui ", row.ui)


## Words and buttons that stick out of the window or lie on each other.
func _off_screen(n: Node) -> Array:
	var bad := []; var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	for c in n.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is BaseButton) or c.size.x < 2: continue
		if c is Label and c.text.strip_edges() == "": continue
		var clip := false; var q: Node = c.get_parent()
		while q: clip = clip or q is ScrollContainer; q = q.get_parent()
		if not clip and not view.encloses(c.get_global_rect()): bad.append("lòi ra ngoài: %s %s" % [c.text.left(40) if "text" in c else c.name, c.get_global_rect()])
	var on: Array = n.find_children("*", "Control", true, false).filter(func(c): return c.is_visible_in_tree() and (c is BaseButton or c is Label and c.text.strip_edges() != "" or c.name == "minimap") and c.modulate.a > 0.1)
	for i in on.size(): for k in range(i + 1, on.size()):
		var both: Rect2 = on[i].get_global_rect().intersection(on[k].get_global_rect())
		if both.size.x > 6 and both.size.y > 6 and not on[i].is_ancestor_of(on[k]) and not on[k].is_ancestor_of(on[i]): bad.append("đè lên nhau: %s và %s" % [on[i].get("text"), on[k].get("text")])
	return bad


func _screens(main: Node) -> void:
	var board := func(game: String): main.pick.merge({"game": game, "style": "classic", "level": 1, "paper": false}, true); main.start()
	for q in [["menu", func(): main.home()], ["cai-dat", func(): main.settings(main.home)], ["nhan-vat", func(): main.creator()], ["o-an-quan", board.bind("o-an-quan")], ["co-ganh", board.bind("co-ganh")], ["keo-co", board.bind("keo-co")], ["ban-caro", func(): main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "classic", "pk": "solo", "teamSize": 2, "level": 1}), "Bạn", 1))],
			["san-caro", func(): main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "team", "pk": "team", "teamSize": 2, "level": 1}), "Bạn", 1))]]:
		seed(7); q[1].call()
		await _run(60)
		paused = true; await _snap("man-" + q[0]); info.screens[q[0]] = {"ui": _off_screen(main)}; paused = false
