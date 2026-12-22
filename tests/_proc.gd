extends SceneTree
## Which _process costs what (call each by hand, many times).
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	var ui = load("res://scripts/village/village_ui.gd").new(); ui.view = v; ui.prefs = P; root.add_child(ui)
	var mm = load("res://scripts/village/minimap.gd").new(); mm.view = v; root.add_child(mm)
	for i in 20: await process_frame
	for n in [["view", v], ["ui", ui], ["minimap", mm]]:
		var t0 := Time.get_ticks_usec()
		for i in 50: n[1]._process(0.016)
		print(n[0], " ms per call ", (Time.get_ticks_usec() - t0) / 50000.0)
	quit()
