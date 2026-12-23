extends SceneTree
## The village is made once and kept: going to a screen or a game and back, over and over, leaves no node or object more than
## before, and it is the same village, where you stood. When the game closes nothing of it stays.
## godot --headless --path . -s tests/closing.gd
func _init() -> void:
	for f in ["life.json", "avatar.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	await process_frame; root.size = Vector2i(1280, 720)
	var P := Performance; var count := func(): return [P.OBJECT_ORPHAN_NODE_COUNT, P.OBJECT_NODE_COUNT, P.OBJECT_COUNT].map(func(k): return int(P.get_monitor(k)))
	var main: Node; var bad := 0; var closed := []
	for r in 4: # opened and closed whole
		main = load("res://scenes/main.tscn").instantiate(); root.add_child(main)
		while not main.village_node or not main.village_node.open: await process_frame
		main.village_screen.enter(); await process_frame; main.home(); for k in 3: await process_frame
		if r < 3: main.free()
		for k in 5: await process_frame; OS.delay_msec(40) # the sound thread lets go of what was playing in its own time
		closed.append(count.call())
	if closed[2] != closed[1]: bad += 1
	print("%s the whole game, closed three times: %s" % ["ok  " if closed[2] == closed[1] else "FAIL", closed.slice(0, 3)])
	main.village(); await process_frame; var v = main.village_node; var at := Vector3(3.5, 0, 12.0); v.pos = at; v.yaw = 1.0
	for q in v.data.PROPS: if v.data.WALLED.has(q.kind): v.world.room(q)
	var pick := func(o: Dictionary): return func(): main.pick.merge({"style": "classic", "pk": "solo", "teamSize": 1, "level": 1, "paper": false}, true); main.pick.merge(o, true); main.start()
	var screens := {"settings": func(): main.settings(main.village), "creator": main.creator, "games": main.home, "lesson": func(): main.pick.game = "co-ganh"; main.lesson(),
		"caro on paper": pick.call({"game": "caro"}), "caro in the yard": pick.call({"game": "caro", "style": "team", "teamSize": 2}), "ô ăn quan 3D": pick.call({"game": "o-an-quan"}), "ô ăn quan on paper": pick.call({"game": "o-an-quan", "paper": true}),
		"cờ gánh 3D": pick.call({"game": "co-ganh"}), "kéo co": pick.call({"game": "keo-co", "style": "team", "teamSize": 2}), "ném còn": pick.call({"game": "nem-con", "style": "team", "teamSize": 2}), "nhảy dây": pick.call({"game": "nhay-day", "style": "team", "teamSize": 2})}
	for name in screens:
		var had := []
		for r in 4: # the first time some things are loaded to stay
			seed(1); screens[name].call(); for k in 10: await process_frame
			var away: bool = not main.village_screen.is_visible_in_tree(); main.village(); for k in 5: await process_frame
			had.append(count.call())
			if not away or main.village_node != v or v.pos.distance_to(at) > 0.1 or absf(v.yaw - 1.0) > 0.01: bad += 1; print("FAIL %s: the village stayed on: %s, the same one: %s, you at %s" % [name, not away, main.village_node == v, v.pos]); break
		var ok: bool = had[-1] == had[-2]; bad += int(not ok)
		print("%s %s: nodes left behind, nodes, objects after each time %s" % ["ok  " if ok else "FAIL", name, had])
	quit(1 if bad else 0)
