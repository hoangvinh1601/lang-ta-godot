extends SceneTree
## The pond, the sky and the air near the đình: godot --script tests/_life_shot.gd -- <out.png>
func _init():
	var v = load("res://scripts/village/village_view.gd").new()
	root.add_child(v)
	for i in 30: await process_frame
	v.pos = Vector3(4, 0, -34); v.yaw = PI
	for i in 60: await process_frame
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/life.png"
	root.get_texture().get_image().save_png(out); quit()
