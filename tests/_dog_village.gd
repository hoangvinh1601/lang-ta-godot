extends SceneTree
## Tũn and his dog from the side, mid-run: godot --script tests/_dog_village.gd
func _init():
	var v = load("res://scripts/village/village_view.gd").new()
	root.add_child(v)
	for i in 60: await process_frame
	v.player.visible = false
	for i in 20:
		for e in v.npcs:
			if e.n.id == "tun": v.pos = e.body.position + Vector3(2.5, 0, 2.5); v.yaw = PI / 4; print(e.body.position, " dog ", e.dog.position, " ", e.dog_ap.current_animation)
		await process_frame
	root.get_texture().get_image().save_png("/tmp/dog_village.png"); quit()
