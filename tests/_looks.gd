extends SceneTree
## Contact sheet of villagers: every row a look, every column an angle.
## xvfb-run godot --rendering-driver opengl3 --script tests/_looks.gd -- out.png [clip] [angles] [size] [look indices, e.g. 0,3]
const Look := preload("res://scripts/village/people_look.gd")
const LOOKS := [
	{"shirt": 0xeb4b3d, "hat": "la"}, {"body": "nu", "hairStyle": "bim", "shirt": 0x2f80ed, "eyes": "mi", "variant": 1, "mouth": "ha"},
	{"outfit": "ao-dai", "body": "nu", "hairStyle": "dai", "hat": "quai-thao", "shirt": 0xff8fb1, "mouth": "chum"}, {"outfit": "tu-than", "body": "nu", "hairStyle": "bui", "hat": "khan", "shirt": 0x8e5aa8, "eyes": "dai"},
	{"outfit": "hoc-tro", "hairStyle": "dinh", "hat": "coi", "mouth": "ha", "skin": 0xc98d5e, "face": "vuong"}, {"outfit": "ba-lo", "shirt": 0x3fae4f, "brows": "rau", "eyes": "cuoi", "mouth": "mim", "skin": 0x9a6a44, "hair": 0x1d1612, "face": "trai-xoan"},
	{"outfit": "ao-dai", "shirt": 0x6d4c8a, "hat": "khan", "scarf": 0x1f1d26, "hair": 0xdddddd, "beard": 0xf2f2f2, "old": true}, {"shirt": 0xf2f2f2, "hat": "none", "variant": 2, "brows": "thang"}]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var out: String = a[0]; var clip: String = a[1] if a.size() > 1 else "idle"; var n := int(a[2]) if a.size() > 2 else 8; var s := int(a[3]) if a.size() > 3 else 240
	var pick: Array = Array(a[4].split(",")).map(func(x): return int(x)) if a.size() > 4 else range(LOOKS.size())
	var sv := SubViewport.new(); sv.size = Vector2i(s, s); sv.own_world_3d = true; sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; sv.msaa_3d = Viewport.MSAA_4X; root.add_child(sv)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#bfe3f5"); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#c8d4e0"); env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new(); we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); sun.light_color = Color("#ffe6c0"); sv.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 28; cam.position = Vector3(0, 2.0, 5.2); sv.add_child(cam); cam.look_at_from_position(cam.position, Vector3(0, 1.02, 0))
	var sheet := Image.create(s * n, s * pick.size(), false, Image.FORMAT_RGB8)
	for r in pick.size():
		var who := Look.person(LOOKS[pick[r]]); sv.add_child(who)
		var ap := Look.player_of(who); ap.play(clip); ap.advance(ap.get_animation(clip).length * 0.35); ap.pause()
		for k in n:
			who.rotation.y = 0.4 + TAU * k / n
			await process_frame; await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im, Rect2i(0, 0, s, s), Vector2i(k * s, r * s))
		who.queue_free()
	sheet.save_png(out); print("saved ", out); quit()
