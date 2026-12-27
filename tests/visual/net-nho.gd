extends SceneTree
## Where does the memory of a game stay? (branch do-net only)
func _init() -> void:
	for f in ["life.json", "avatar.json", "settings.json", "keo-co.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	await process_frame; root.size = Vector2i(1280, 720); var main: Node = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
	while not main.village_node or not main.village_node.open: await process_frame
	main.village_screen.enter(); for k in 30: await process_frame
	var P := Performance; var see := func(): return [int(P.get_monitor(P.MEMORY_STATIC) / 1024), int(P.get_monitor(P.OBJECT_COUNT)), int(P.get_monitor(P.OBJECT_RESOURCE_COUNT)), int(P.get_monitor(P.RENDER_VIDEO_MEM_USED) / 1024)]
	var idle := [see.call()]; for r in 4: for k in 300: await process_frame
	idle.append(see.call()); print("đứng yên 1200 khung: ", idle)
	for o in [{"game": "caro"}, {"game": "caro", "style": "team", "teamSize": 2}, {"game": "o-an-quan"}, {"game": "co-ganh"}, {"game": "keo-co", "style": "team", "teamSize": 2}, {"game": "nem-con", "style": "team", "teamSize": 2}, {"game": "nhay-day", "style": "team", "teamSize": 2}]:
		var had := []
		for r in 10:
			seed(1); main.pick.merge({"style": "classic", "pk": "solo", "teamSize": 1, "level": 1, "paper": false}, true); main.pick.merge(o, true); main.start(); for k in 40: await process_frame
			main.village(); for k in 10: await process_frame
			had.append(see.call())
		print("%s %s: KB, vật, tài nguyên, KB hình: %s ... %s ... %s; mỗi ván thêm %.1f KB" % [o.game, o.get("style", ""), had[0], had[4], had[9], (had[9][0] - had[2][0]) / 7.0])
	quit()
