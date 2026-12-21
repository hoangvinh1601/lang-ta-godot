extends SceneTree
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	if "ui" == "ui":
		var ui = load("res://scripts/village/village_ui.gd").new(); ui.view = v; ui.prefs = P; root.add_child(ui)
	for i in 30: await process_frame
	var proc := 0.0
	for i in 60:
		await process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
	print("ui process ms ", proc / 60.0 * 1000.0)
	quit()
