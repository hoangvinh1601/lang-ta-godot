extends SceneTree
## Walks the picture tour (tour.json) in the real game and saves what check.py needs, then opens every other screen.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --fixed-fps 30 --resolution 960x540 --script tests/visual/shoot.gd -- <out dir> [part/of]
## Per spot: <id>.png the player's view · .noplayer the same without the player · .player only the player · .empty nothing
## · .on<k>/.off<k> one thing standing between camera and player, as shown now and as it looks when nobody needs to see through it.
const SKIP := ["Camera3D", "DirectionalLight3D", "WorldEnvironment"]
var out := ""
var info := {"spots": {}, "screens": {}, "errors": []}


func _init() -> void:
	seed(7)
	var a := OS.get_cmdline_user_args(); out = a[0]; var part := (a[1] if a.size() > 1 else "0/1").split("/") # 1/3: the second third, so three can run side by side
	DirAccess.make_dir_recursive_absolute(out)
	for f in ["life.json", "avatar.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main)
	var v = main.village_node
	while v == null or not v._reveal.is_empty() or v._warm_up:
		await process_frame; v = main.village_node
		if main.prefs: main.prefs.set_process(false) # drawing in software is slow: that must not lower the level the pictures show
	await _run(60)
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
	v.pos = Vector3(s.x, 0, s.z); v.yaw = deg_to_rad(s.yaw); v.face = v.yaw; v.player.rotation.y = v.yaw; v.follow.d = -1.0; v.t = 40.0
	await _run(45)


func _spot(main: Node, v, s: Dictionary) -> void:
	await _goto(v, s)
	paused = true
	var P := Performance
	await _snap(s.id)
	var row := {"draws": P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "tris": P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "ui": _off_screen(main), "things": []}
	var hud := main.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible)
	for l in hud: l.visible = false
	var parts: Array = v.get_children().filter(func(c): return c is Node3D and c.visible and not c.get_class() in SKIP)
	await _snap(s.id + ".all"); v.player.visible = false
	await _snap(s.id + ".noplayer"); v.player.visible = true
	for c in parts: c.visible = c == v.player
	await _snap(s.id + ".player"); v.player.visible = false
	await _snap(s.id + ".empty")
	# what stands in the way: everything whose box touches the line from the camera to the player's middle
	var eye: Vector3 = v.cam.global_position; var mid: Vector3 = v.pos + Vector3(0, 0.9, 0); var near: Array = []
	var folk: Array = v.npcs.map(func(e): return e.body) + v.npcs.filter(func(e): return e.has("dog")).map(func(e): return e.dog)
	for c in parts:
		if c == v.player or c == v.veil or folk.has(c): continue # buildings lift their roof on purpose: camera tests cover them
		var box := _box(c)
		if box.size.y > 0.8 and box.grow(1.0).intersects_segment(eye, mid.lerp(eye, 0.06)): near.append(c)
	# a tree that turns to glass is drawn by its own stand-in under v.veil: show those too, or it would look cut out
	var stand: Array = v.veil.get_children().filter(func(c): return c is MeshInstance3D and c.visible)
	for c in stand: c.visible = false
	v.veil.visible = true
	for k in near.size():
		near[k].visible = true; await _snap("%s.on%d" % [s.id, k]); near[k].visible = false
		row.things.append({"k": k, "name": _name(v, near[k], eye, mid)})
	for c in stand: c.visible = true
	# the same things from the same place, while the player is far away: nothing needs to open up for them
	for c in parts: c.visible = true
	paused = false
	var cam: Transform3D = v.cam.global_transform
	v.pos = Vector3(-s.x, 0, -s.z) if Vector2(s.x, s.z).length() > 30 else Vector3(0, 0, -70)
	await _run(40)
	paused = true; v.cam.global_transform = cam
	for c in parts: c.visible = false
	for k in near.size(): near[k].visible = true; await _snap("%s.off%d" % [s.id, k]); near[k].visible = false
	for c in parts: c.visible = true
	for l in hud: l.visible = true
	paused = false; info.spots[s.id] = row
	print(s.id, " draws ", row.draws, " tris ", row.tris, " in the way ", row.things.map(func(q): return q.name), " ui ", row.ui)


func _box(n: Node3D) -> AABB:
	var b := AABB(); var first := true
	for m in [n] + n.find_children("*", "VisualInstance3D", true, false):
		if not m is VisualInstance3D: continue
		var q: AABB = m.global_transform * m.get_aabb()
		b = q if first else b.merge(q); first = false
	return b


## A merged square has no name of its own: call it after the tree or prop nearest to the line of sight.
func _name(v, c: Node3D, eye: Vector3, mid: Vector3) -> String:
	var a := Vector2(eye.x, eye.z); var b := Vector2(mid.x, mid.z); var best := [INF, ""]
	for p in v.data.NATURE + v.data.PROPS:
		var q := Vector2(p.x, p.z); var d := q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b))
		if d < best[0] and _box(c).grow(0.5).has_point(Vector3(p.x, 0.5, p.z)): best = [d, p.kind]
	return best[1] if best[1] != "" else str(c.name)


## Words and buttons that stick out of the window.
func _off_screen(n: Node) -> Array:
	var bad := []; var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(1.0)
	for c in n.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is BaseButton) or c.size.x < 2: continue
		if c is Label and c.text.strip_edges() == "": continue
		var clip := false; var q: Node = c.get_parent()
		while q: clip = clip or q is ScrollContainer; q = q.get_parent()
		if not clip and not view.encloses(c.get_global_rect()): bad.append("lòi ra ngoài: %s %s" % [c.text.left(40) if "text" in c else c.name, c.get_global_rect()])
	return bad


func _screens(main: Node) -> void:
	main.village_node.queue_free(); main.village_node = null # as the game's own buttons do, or its sun shines on every board
	for q in [["menu", func(): main.home()], ["cai-dat", func(): main.settings(main.home)], ["ban-caro", func(): main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "classic", "pk": "solo", "teamSize": 2, "level": 1}), "Bạn", 1))],
			["san-caro", func(): main.play(load("res://scripts/game/local_session.gd").new(main.Modes.make_config({"style": "team", "pk": "team", "teamSize": 2, "level": 1}), "Bạn", 1))]]:
		seed(7); q[1].call()
		await _run(60)
		paused = true; await _snap("man-" + q[0]); info.screens[q[0]] = {"ui": _off_screen(main)}; paused = false
