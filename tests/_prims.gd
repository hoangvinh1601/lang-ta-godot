extends SceneTree
## Triangles and draw calls the village sends per frame from the start view (same on every machine).
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	for i in 20: await process_frame
	print("PRIMS ", OS.get_cmdline_user_args(), " ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
