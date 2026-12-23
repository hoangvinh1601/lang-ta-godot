extends SceneTree
## Walks round every house with the camera on three sides and asks one thing: how much of the window is filled by what
## stands nearer than you do (a roof, a wall, leaves)? The picture tour looks hard at a few chosen spots; this looks
## quickly at many, because players do not stay on the chosen ones.
## xvfb-run godot … --fixed-fps 30 --script tests/visual/scan.gd -- <out dir> [part/of]   exit 1 when one is over budget.json "front"
const W := 96
const H := 54


func _init() -> void:
	seed(7)
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var part := (a[1] if a.size() > 1 else "0/1").split("/")
	DirAccess.make_dir_recursive_absolute(out)
	var budget: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/visual/budget.json")); var most: float = budget.front
	var main: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(main)
	var v = main.village_node
	while v == null or not v.open:
		await process_frame; v = main.village_node
		if main.prefs: main.prefs.set_process(false)
	for l in main.find_children("*", "CanvasLayer", true, false): l.visible = false
	var env: Environment = v.find_children("*", "WorldEnvironment", true, false)[0].environment
	var seen := []; var i := -1
	for h in v.data.HOUSES: for a_b in budget.around: for turn in [-90, 0, 90]: # around: places in a house's own frame where a player can stand; nobody gets into the closed garden behind the hedge
		i += 1
		if i % int(part[1]) != int(part[0]): continue
		var off := Vector2(a_b[0], a_b[1]).rotated(-h.rot); var t := rad_to_deg(atan2(off.x, off.y)); var at := Vector2(h.x, h.z) + off
		await _go(v, at, t + turn)
		paused = true
		var cam: Camera3D = v.cam; var far: float = cam.far; var mode := env.background_mode; var fog := env.fog_enabled
		cam.far = maxf(1.0, (v.pos + Vector3(0, 0.9, 0) - cam.global_position).dot(-cam.global_transform.basis.z) - 0.8)
		env.background_mode = Environment.BG_COLOR; env.background_color = Color.MAGENTA; env.fog_enabled = false
		await process_frame; await process_frame # only what is nearer than the player, on pink
		var im := root.get_texture().get_image(); im.resize(W, H, Image.INTERPOLATE_LANCZOS); var n := 0; var size := root.get_visible_rect().size
		for y in H: for x in W:
			var c := im.get_pixel(x, y)
			if 1.0 - c.r + c.g + 1.0 - c.b > 0.9 and cam.project_position(Vector2((x + 0.5) / W, (y + 0.5) / H) * size, cam.far * 0.99).y > 0.3: n += 1 # not the ground at your feet
		cam.far = far; env.background_mode = mode; env.fog_enabled = fog; paused = false
		seen.append([float(n) / (W * H), at, t + turn])
	seen.sort_custom(func(p, q): return p[0] > q[0])
	var over := seen.filter(func(s): return s[0] > most)
	for s in over.slice(0, 3): await _go(v, s[1], s[2]); await process_frame; root.get_texture().get_image().save_png("%s/che-%s-%d.png" % [out, part[0], over.find(s)])
	var why := ["%d/%d chỗ quanh nhà bị mái, tường hay lá phía trước che quá %d%% màn hình" % [over.size(), seen.size(), most * 100]] if over.size() > 0 else []
	var f := FileAccess.open("%s/scan%s.json" % [out, part[0]], FileAccess.WRITE); f.store_string(JSON.stringify({"why": why, "worst": seen.slice(0, 8).map(func(s): return [s[0], s[1].x, s[1].y, s[2]])}, " ")); f.close()
	for s in over: print("HỎNG  che %d%% ở x %.1f, z %.1f, hướng %d" % [s[0] * 100, s[1].x, s[1].y, s[2]])
	print("%d chỗ, %d chỗ bị che quá mức" % [seen.size(), over.size()]); quit(1 if over.size() > 0 else 0)


func _go(v, at: Vector2, yaw: float) -> void:
	v.pos = Vector3(at.x, 0, at.y); v.yaw = deg_to_rad(yaw); v.face = v.yaw; v.player.rotation.y = v.yaw; v.follow.reset(); v.t = 40.0
	RenderingServer.render_loop_enabled = false
	for i in 30: await process_frame
	RenderingServer.render_loop_enabled = true; await process_frame
