extends SceneTree
## Frame cost of the village with its HUD (software GL, so compare before/after, not absolute).
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	var ui = load("res://scripts/village/village_ui.gd").new(); ui.view = v; ui.prefs = P; root.add_child(ui)
	var mm = load("res://scripts/village/minimap.gd").new(); mm.view = v; root.add_child(mm)
	for i in 30: await process_frame
	var t0 := Time.get_ticks_usec(); var proc := 0.0
	for i in 120:
		await process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS)
	print("frame ms ", (Time.get_ticks_usec() - t0) / 120000.0, " process ms ", proc / 120.0 * 1000.0,
		" draw calls ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " objects ", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), " nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	quit()
