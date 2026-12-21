extends SceneTree
## Render the Caro arena after bots play a while: godot --script tests/_arena_shot.gd -- --smoke
func _init():
	var m = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	root.add_child(m)
	for i in 400: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/arena.png"); print("saved"); quit()
