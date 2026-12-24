extends SceneTree
## A very slow machine covers the same ground: through Godot's own loop, which hands a frame at most so much time.
## godot --headless --path . -s tests/slow.gd      (four frames a second, by the real clock: --fixed-fps has no such limit)
func _init() -> void:
	for f in ["life.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}")
	var main: Node = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	while not main.village_node.open: await process_frame
	await process_frame; main.village_screen.enter(); await process_frame
	var v = main.village_node; v.pos = Vector3(0, 0, 46); for i in 4: await process_frame
	for i in 2: OS.delay_msec(250); await process_frame
	var from: Vector3 = v.pos; Input.action_press("ui_up"); for i in 16: OS.delay_msec(250); await process_frame
	Input.action_release("ui_up"); var went: float = Vector2(v.pos.x - from.x, v.pos.z - from.z).length(); var want: float = 4.0 * load("res://scripts/game/walk.gd").SPEED
	print("4 khung một giây, đi 4 giây: %.1f m trên %.1f" % [went, want]); quit(0 if went > want * 0.9 else 1)
