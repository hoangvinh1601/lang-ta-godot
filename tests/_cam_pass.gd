extends SceneTree
## Camera pass (game-camera-check): beside a house wall, under the eaves, indoors, by the đình, behind a banyan.
func _init():
	var v = load("res://scripts/village/village_view.gd").new(); root.add_child(v)
	for i in 30: await process_frame
	var spots := [[Vector3(-6, 0, 36.6), 0.2], [Vector3(-6, 0, 37.6), PI + 0.2], [Vector3(-6, 0, 40), 0.2], [Vector3(0, 0, -21), PI], [Vector3(-13, 0, 50.5), PI]]
	var imgs := []
	for sp in spots:
		v.pos = sp[0]; v.yaw = sp[1]
		for i in 45: await process_frame
		var im: Image = root.get_texture().get_image(); im.resize(480, 270); imgs.append(im)
	var out := Image.create(960, 810, false, imgs[0].get_format())
	for i in imgs.size(): out.blit_rect(imgs[i], Rect2i(0, 0, 480, 270), Vector2i((i % 2) * 480, (i / 2) * 270))
	out.save_png("/tmp/campass.png"); quit()
