extends SceneTree
func _init():
	var a := OS.get_cmdline_user_args(); var anim: String = a[0]
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#bfe3f5")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.8, 0.8, 0.8); root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.3; cam.position = Vector3(2.2, 0.55, 6); root.add_child(cam)
	for i in 5:
		var n: Node3D = load("res://assets/models/rig/chibi-nam.glb").instantiate(); root.add_child(n); n.position.x = i * 1.1
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false); ap.play(anim); ap.seek(ap.get_animation(anim).length * i / 4.0, true); ap.pause()
	cam.size = 1.6; cam.position = Vector3(2.2, 0.5, 6)
	for f in 4: await process_frame
	root.get_texture().get_image().save_png("/tmp/rig2.png"); quit()
