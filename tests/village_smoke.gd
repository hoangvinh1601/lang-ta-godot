extends SceneTree
func _init():
	var V = load("res://scripts/village/village_view.gd")
	var v = V.new()
	root.add_child(v)
	await process_frame
	for i in 30:
		await process_frame
	print("village ok: colliders ", v.colliders.size(), " npcs ", v.npcs.size(), " anim ", v.anim != null, " player at ", v.pos)
	quit()
