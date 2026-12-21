extends SceneTree
## The game as it starts (main scene), after a few seconds: /tmp/main.png
func _init():
	var s: Node = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate(); root.add_child(s)
	for i in 120: await process_frame
	var v = root.find_children("*", "Node3D", true, false).filter(func(n): return n.has_method("inside_of"))
	if v.size() > 0: print("pos ", v[0].pos, " cam ", v[0].cam.global_position, " inside ", v[0].inside.get("p", {}).get("kind", "-"))
	root.get_texture().get_image().save_png("/tmp/main.png"); quit()
