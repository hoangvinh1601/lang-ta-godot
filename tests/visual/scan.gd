extends SceneTree
## Walks round every house with the camera on three sides, and stands before every other thing (stalls, signs, posts,
## fences) with it at your back. Two questions: how much of the window is filled by what stands nearer than you do (a
## roof, a wall, leaves), and how much of you does it hide? The picture tour looks hard at a few chosen spots; this looks
## quickly at many, because players do not stay on the chosen ones.
## xvfb-run godot … --fixed-fps 30 --script tests/visual/scan.gd -- <out dir> [part/of]   exit 1 when one is over budget.json "front" or "hidden"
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
	v.awake = true # not the flight behind the title: this looks where the player does
	for l in main.find_children("*", "CanvasLayer", true, false): l.visible = false
	var env: Environment = v.find_children("*", "WorldEnvironment", true, false)[0].environment
	var spots := []; var seen := []; var i := -1
	for h in v.data.HOUSES: for a_b in budget.around + budget.garden: for turn in [-90, 0, 90]: # around: places in a house's own frame where a player can stand; garden: between the wall, the hedge and the bananas, where a jump takes you and the wall is a metre away
		var off := Vector2(a_b[0], a_b[1]).rotated(-h.rot); spots.append([Vector2(h.x, h.z) + off, rad_to_deg(atan2(off.x, off.y)) + turn, budget.garden_front if a_b in budget.garden else most])
	for p in v.data.PROPS: if float(p.get("r", 0)) > 0 and not v.data.WALLED.has(p.kind): for turn in [0, 90, 180, 270]:
		var at: Vector2 = Vector2(p.x, p.z) + Vector2(sin(deg_to_rad(turn)), cos(deg_to_rad(turn))) * (p.r + 1.3)
		v.walk.put(at.x, at.y); v.walk.walk(0, 0, 0.01, 40.0); var me: Dictionary = v.walk.me # where somebody can stand
		if not me.swim and Vector2(me.x, me.z).distance_to(at) < 0.05 and v.data.COLLIDERS.all(func(c): return Vector2(c.x, c.z).distance_to(at) > c.r + 0.9): spots.append([at, turn])
	for spot: Array in spots:
		i += 1
		if i % int(part[1]) != int(part[0]): continue
		await _go(v, spot[0], spot[1])
		paused = true
		var cam: Camera3D = v.cam; var far: float = cam.far; var mode := env.background_mode; var fog := env.fog_enabled
		cam.far = maxf(1.0, (v.pos + Vector3(0, 0.9, 0) - cam.global_position).dot(-cam.global_transform.basis.z) - 0.8)
		env.background_mode = Environment.BG_COLOR; env.background_color = Color.MAGENTA; env.fog_enabled = false
		await process_frame; await process_frame # only what is nearer than the player, on pink
		var im := root.get_texture().get_image(); im.resize(W, H, Image.INTERPOLATE_LANCZOS); var n := 0; var on := 0; var hid := 0; var size := root.get_visible_rect().size
		var side: Vector3 = cam.global_transform.basis.x * 0.3; var a1 := cam.unproject_position(v.player.position + Vector3(0, 2.2, 0) - side); var mine := Rect2(a1, cam.unproject_position(v.player.position + Vector3(0, 0.2, 0) + side) - a1) # where your body is
		for y in H: for x in W:
			var c := im.get_pixel(x, y)
			var at := Vector2((x + 0.5) / W, (y + 0.5) / H) * size; var near := 1.0 - c.r + c.g + 1.0 - c.b > 0.9
			if mine.has_point(at): on += 1; hid += int(near)
			if near and cam.project_position(at, cam.far * 0.99).y > 0.3: n += 1 # not the ground at your feet
		cam.far = far; env.background_mode = mode; env.fog_enabled = fog; paused = false
		seen.append([float(n) / (W * H), float(hid) / on if on > 20 else 1.0, spot[0], spot[1], spot[2] if spot.size() > 2 else most])
	seen.sort_custom(func(p, q): return p[0] > q[0])
	var over := seen.filter(func(s): return s[0] > s[4] or s[1] > budget.hidden)
	for s in over.slice(0, 3): await _go(v, s[2], s[3]); await process_frame; root.get_texture().get_image().save_png("%s/che-%s-%d.png" % [out, part[0], over.find(s)])
	var why := ["%d/%d chỗ quanh nhà bị mái, tường hay lá phía trước che quá %d%% màn hình hoặc quá %d%% người chơi" % [over.size(), seen.size(), most * 100, budget.hidden * 100]] if over.size() > 0 else []
	var f := FileAccess.open("%s/scan%s.json" % [out, part[0]], FileAccess.WRITE); f.store_string(JSON.stringify({"why": why, "worst": seen.slice(0, 8).map(func(s): return [s[0], s[1], s[2].x, s[2].y, s[3]])}, " ")); f.close()
	for s in over: print("HỎNG  che %d%% màn hình, %d%% người ở x %.1f, z %.1f, hướng %d" % [s[0] * 100, s[1] * 100, s[2].x, s[2].y, s[3]])
	print("%d chỗ, %d chỗ bị che quá mức" % [seen.size(), over.size()]); quit(1 if over.size() > 0 else 0)


func _go(v, at: Vector2, yaw: float) -> void:
	v.pos = Vector3(at.x, 0, at.y); v.yaw = deg_to_rad(yaw); v.face = v.yaw; v.player.rotation.y = v.yaw; v.follow.reset(); v.t = 40.0
	RenderingServer.render_loop_enabled = false
	for i in 30: await process_frame
	RenderingServer.render_loop_enabled = true; await process_frame
