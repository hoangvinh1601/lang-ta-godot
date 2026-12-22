extends SceneTree
## Two showcase views (a house front, the đình) side by side: godot --script tests/_hero_shot.gd -- <out.png>
func _init():
	var v = load("res://scripts/village/village_view.gd").new(); root.add_child(v)
	for i in 30: await process_frame
	var imgs := []
	await process_frame; print("reveal ", v._reveal.size(), " step ", v._reveal_step)
	v.pos = Vector3(-2, 0, 30); for i in 40: await process_frame
	while not v._reveal.is_empty(): await process_frame
	v.set_process(false)
	# fixed showcase cameras: the thatched house at (-6, 40) from its porch side, the đình from its yard
	for sp in [[Vector3(-1.5, 3.2, 47.5), Vector3(-6, 1.8, 40)], [Vector3(6, 4.5, -10), Vector3(0, 2.5, -26)]]:
		v.cam.global_position = sp[0]; v.cam.look_at(sp[1], Vector3.UP)
		for i in 20: await process_frame
		var im: Image = root.get_texture().get_image(); im.resize(640, 360); imgs.append(im)
	var out := Image.create(1280, 360, false, imgs[0].get_format())
	for i in 2: out.blit_rect(imgs[i], Rect2i(0, 0, 640, 360), Vector2i(i * 640, 0))
	out.save_png(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "/tmp/hero.png"); quit()
