extends SceneTree
## The village kit in a row, in the village's light, to check shapes, texture scale and colours.
func _init():
	var a := OS.get_cmdline_user_args()
	var names: Array = a[0].split(",") if a.size() > 0 else ["nha-ngoi", "nha-tranh", "dinh"]
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#a9d8f0")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color("#d8e4f0"); env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC; root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -35, 0); sun.light_color = Color("#fff1d6"); sun.light_energy = 1.25; sun.shadow_enabled = true; root.add_child(sun)
	var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = Vector2(200, 200); var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#8cc63f"); g.material_override = gm; root.add_child(g)
	var x := 0.0
	for n in names:
		var s: Node3D = load("res://assets/models/vn/%s.gltf" % n).instantiate(); root.add_child(s)
		var box := AABB(); var first := true
		for m in s.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (m as MeshInstance3D).get_aabb(); if first: box = b; first = false
			else: box = box.merge(b)
		x += box.size.x / 2 + 0.6; s.position.x = x; x += box.size.x / 2 + 0.6
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 40
	var view := a[1] if a.size() > 1 else "front"
	if view == "front": cam.look_at_from_position(Vector3(x / 2, 3.5 + x * 0.08, 7 + x * 0.5), Vector3(x / 2, 1.8, 0))
	else: cam.look_at_from_position(Vector3(float(a[2]), 1.6, float(a[3])), Vector3(float(a[2]), 1.4, float(a[3]) + 5))
	for f in 6: await process_frame
	root.get_texture().get_image().save_png("/tmp/kit.png"); quit()
