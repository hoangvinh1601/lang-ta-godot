extends SceneTree
## Contact sheet of the rigged chibi: each animation at two moments, front and side.
func _init():
	var path: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "res://assets/models/rig/chibi-nam.glb"
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#bfe3f5")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.8, 0.8); root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2.6; cam.position = Vector3(4.2, 1.0, 6); root.add_child(cam)
	var names := ["pull", "climb", "fish", "plant", "carry", "hoe", "throw", "fold-arms"]
	for i in names.size():
		for k in 2:
			var n: Node3D = load(path).instantiate(); root.add_child(n)
			n.position = Vector3(i * 1.1, 0 if k == 0 else 1.3, 0); n.rotation.y = 0.0 if k == 0 else PI / 2
			n.scale = Vector3.ONE * 1.0
			var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
			if ap and ap.has_animation(names[i]): ap.play(names[i]); ap.seek(ap.get_animation(names[i]).length * (0.3 if k == 0 else 0.55), true); ap.pause()
	cam.size = 5.0; cam.position = Vector3(3.85, 1.2, 6)
	var ap0: AnimationPlayer = root.find_child("AnimationPlayer", true, false); print("ANIMS ", ap0.get_animation_list())
	for f in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/rig.png"); quit()
