extends SceneTree
## Villagers in a few looks, to check shirt colours, hats and size against a door.
func _init():
	var Look = load("res://scripts/village/people_look.gd")
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("#bfe3f5")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.75, 0.75, 0.75); root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 25, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(3.2, 1.2, 4.2); root.add_child(cam)
	var looks := [{"body": "nam", "shirt": 0xeb4b3d}, {"body": "nu", "shirt": 0x3fae4f, "hat": "la"}, {"body": "nam", "shirt": 0x2f80ed, "height": "thap"}, {"body": "nu", "shirt": 0xffd54a, "hat": "none", "build": "tron"}, {"body": "nu", "shirt": 0xff8fb1, "hat": "la"}]
	for i in looks.size():
		var p: Node3D = Look.person(looks[i]); p.position.x = i * 1.6; root.add_child(p)
		var ap: AnimationPlayer = Look.player_of(p); ap.play(["idle", "walk", "wave", "interact-right", "sit"][i])
	var door := MeshInstance3D.new(); door.mesh = BoxMesh.new(); door.mesh.size = Vector3(1.1, 2.2, 0.1); door.position = Vector3(-1.3, 1.1, 0); root.add_child(door)
	for f in 30: await process_frame
	root.get_texture().get_image().save_png("/tmp/people.png"); quit()
