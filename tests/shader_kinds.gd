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
	print("%d kinds" % kinds.size()); quit(1 if most > 0 and kinds.size() > most else 0)
