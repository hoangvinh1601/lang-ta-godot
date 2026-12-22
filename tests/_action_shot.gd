extends SceneTree
## Render a real-time folk game after a few seconds of bot play: godot --script tests/_action_shot.gd -- keo-co
func _init():
	var game: String = OS.get_cmdline_user_args()[0]
	var v = load("res://scripts/render/action_view.gd").new(); v.game = game; v.per_side = 2
	root.add_child(v); v.started = true
	for i in 10: await process_frame
	v.g.players[0].bot = true
	for i in 150:
		await process_frame
		if game == "nem-con" and i == 60 and v.g.s.ball.is_empty() == false: break
	for c in v.find_children("*", "CanvasLayer", true, false): c.visible = false # the people, not the buttons
	await process_frame; await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/act_%s.png" % game)
	print("saved ", game, " over ", v.g.over)
	quit()
