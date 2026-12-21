extends SceneTree
func _init():
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#bfe3f5"); root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.2; cam.position = Vector3(0, 0.55, 6); root.add_child(cam)
	var n: Node3D = load("res://assets/models/rig/chibi-nam.glb").instantiate(); root.add_child(n)
	var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false); ap.play(OS.get_cmdline_user_args()[0])
	for f in 20: await process_frame
	root.get_texture().get_image().save_png("/tmp/rig1.png"); quit()
