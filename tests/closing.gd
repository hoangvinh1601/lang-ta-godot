extends SceneTree
## A screen takes everything it opened with it: the village with all its rooms, a match, the settings page, four times over.
## godot --headless --path . -s tests/closing.gd
func _init() -> void:
	for f in ["life.json", "avatar.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	var main: Node = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	var Local := load("res://scripts/game/local_session.gd"); var bad := 0
	var screens := {"village": main.village, "settings": main.settings.bind(main.home), "creator": main.creator,
		"caro": func(): main.play(Local.new(main.Modes.make_config({"style": "duel", "pk": "solo", "teamSize": 1, "level": 1}), "Bạn", 1)),
		"tug": main.action.bind("keo-co", 2, 1), "folk": main.folk.bind("co-ganh", 1)}
	for name in screens:
		var had := []
		for r in 4: # the first time some things are loaded to stay
			screens[name].call(); await process_frame; var v = main.village_node
			if is_instance_valid(v):
				while not v.open: await process_frame
				for P in v.data.PROPS: if v.data.WALLED.has(P.kind): v.world.room(P)
			for k in 10: await process_frame
			main.home(); for k in 5: await process_frame
			had.append([Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
		var ok: bool = had[3][0] == had[1][0] and had[3][1] == had[1][1]; bad += int(not ok)
		print("%s %s: nodes left behind, nodes, objects after each time %s" % ["ok  " if ok else "FAIL", name, had])
	quit(1 if bad else 0)
