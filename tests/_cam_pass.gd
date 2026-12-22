extends SceneTree
## Camera pass (game-camera-check): pictures at a list of spots, each with "sees" (is the player in plain view?).
## godot --script tests/_cam_pass.gd -- out.png columns width height '[["label", x, z, yaw degrees], ...]'
func _init():
	var a := OS.get_cmdline_user_args(); var cols := int(a[1]); var W := int(a[2]); var H := int(a[3]); var spots: Array = JSON.parse_string(a[4])
	var v = load("res://scripts/village/village_view.gd").new(); root.add_child(v)
	for i in 70: await process_frame
	var out := Image.create(W * cols, H * ceili(spots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i in spots.size():
		var s: Array = spots[i]; v.pos = Vector3(s[1], 0, s[2]); v.yaw = deg_to_rad(s[3]); v.face = v.yaw; v.follow.d = -1.0
		if s.size() > 4: v.face = deg_to_rad(s[4])
		for k in 12: await process_frame
		var im: Image = root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(W, H, Image.INTERPOLATE_LANCZOS); out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % cols) * W, (i / cols) * H))
		print(s[0], "  d %.1f tilt %.0f veils %s sees %s draws %d" % [v.follow.d, rad_to_deg(v.follow._tilt), v.follow.veils.keys().map(func(q): return v.data.PROPS[q].kind), v.follow.sees(v.pos, v.inside.get("id", -1)), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	out.save_png(a[0]); quit()
