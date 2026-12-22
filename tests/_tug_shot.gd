extends SceneTree
## Render kéo co with a mini game open: godot --script tests/_tug_shot.gd -- ghep|xep|nut
func _init():
	var kind: String = OS.get_cmdline_user_args()[0]
	var v = load("res://scripts/render/tug_view.gd").new(); v.per_side = 2; v.level = 2
	root.add_child(v); v.started = true
	for i in 5: await process_frame
	v.g.s.next = 999.0
	for i in 140:
		var ph: float = fmod(v.g.s.beat, 1.0)
		if ph < 0.05 or ph > 0.97: v._pull()
		await process_frame
	v.me.mini = kind; v._open_mini(kind)
	for i in 20: await process_frame
	for c in v.find_children("*", "CanvasLayer", true, false): c.visible = false
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/tug_%s.png" % kind)
	print("saved ", kind, " rope ", v.g.s.rope, " tension ", v.g.s.tension)
	quit()
