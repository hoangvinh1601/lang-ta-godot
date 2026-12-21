extends SceneTree
## Render a villager's face to /tmp/godot_shot.png: godot --script tests/_shot.gd -- <npc id>
func _init():
	var v = load("res://scripts/village/village_view.gd").new()
	v._front = true
	root.add_child(v)
	for i in 10:
		await process_frame
	var who := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	if who == "field":
		v.pos = Vector3(-28, 0, -6); v.yaw = PI / 2 + 0.4; v._front = false
	if who == "first":
		v._front = false; v.toggle_view(); v.pos = Vector3(0, 0, 41); v.yaw = PI
	if who == "ride":
		v.set_riding(true); v.pos = Vector3(0, 0, 30); v.yaw = PI / 2; v.face = 0.0
	for e in v.npcs:
		if e.n.id == who:
			v.pos = e.body.position + Vector3(0, 0, 3.2); v.face = PI; v.yaw = PI; v.player.visible = false
			e.n.move = {"type": "still", "x": e.body.position.x, "z": e.body.position.z, "face": 0.0}
	for i in 40:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/godot_shot.png")
	print("saved")
	quit()
