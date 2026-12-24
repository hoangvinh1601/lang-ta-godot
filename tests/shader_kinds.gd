extends SceneTree
## Every kind of surface the village needs (scripts/village/warm_up.gd): the browser compiles five or six shaders for each,
## so this list has to stay short. godot --headless --script tests/shader_kinds.gd -- --max=12 fails when there are more.
const WarmUp := preload("res://scripts/village/warm_up.gd")

func _init():
	var v = load("res://scripts/village/village_view.gd").new(); root.add_child(v)
	while not v.open: await process_frame
	var kinds := WarmUp.kinds(v); var most := 0
	for k in kinds:
		var m: Material = kinds[k][0]
		print(kinds[k][2], "x ", "many " if kinds[k][1] else "", m.shader.code.left(60).replace("\n", " ") if m is ShaderMaterial else "standard " + " ".join(WarmUp.FLAGS.filter(func(f): return m.get(f)).map(func(f): return "%s=%s" % [f, m.get(f)])))
	for a in OS.get_cmdline_user_args(): if a.begins_with("--max="): most = int(a.get_slice("=", 1))
	print("%d kinds" % kinds.size()); v.free(); var missed := await in_games(kinds)
	quit(1 if most > 0 and kinds.size() > most or missed else 0)


## A kind that only a game draws would be compiled when it opens, all in one frame: warm_up.gd has to know of it.
func in_games(village: Dictionary) -> int:
	await process_frame; root.size = Vector2i(1280, 720); FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}"); var hold := Node3D.new(); var warm := WarmUp.to_come()
	var known := village.keys(); var words := []; var missed := 0; for w in warm: if w is Array: known.append(WarmUp.kind(w[0]) + (" many" if w[1] else ""))
	else: words.append(like(w)); hold.add_child(w)
	var main: Node = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	while not main.village_node.open: await process_frame
	await process_frame; main.village_screen.enter(); for i in 5: await process_frame
	for l in main.village_node.find_children("*", "Label3D", true, false): if not like(l) in words: missed += 1; printerr("FAIL: làng: chưa làm nóng chữ %s" % l.text); break # a villager's words come up only when you are near
	for w in [["caro", "team"], ["o-an-quan", "classic"], ["co-ganh", "classic"], ["keo-co", "team"], ["nhay-day", "team"], ["nem-con", "team"]]:
		main.pick.merge({"game": w[0], "style": w[1], "pk": "team" if w[1] == "team" else "solo", "teamSize": 2, "level": 1, "paper": false}, true); main.start(); for i in 12: await process_frame
		var here := WarmUp.kinds(main.screen); for k in here: if not k in known: missed += 1; printerr("FAIL: %s: chưa làm nóng %s%s" % [w[0], "nhiều bản " if here[k][1] else "", here[k][0].shader.resource_path if here[k][0] is ShaderMaterial else k])
		for l in main.screen.find_children("*", "Label3D", true, false): if not like(l) in words: missed += 1; printerr("FAIL: %s: chưa làm nóng chữ %s" % [w[0], l.text]); break
	hold.free(); main.free(); return missed


func like(l: Label3D) -> String: return "%s %s %s %s" % [l.billboard, l.no_depth_test, l.fixed_size, l.shaded]
