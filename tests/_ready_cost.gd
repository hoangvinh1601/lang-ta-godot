extends SceneTree
## How long building the village takes in one frame (the startup stall).
func _init():
	var t0 := Time.get_ticks_msec()
	var v = load("res://scripts/village/village_view.gd").new(); root.add_child(v)
	print("ready ms ", Time.get_ticks_msec() - t0, " reveal ", v._reveal.size(), " step ", v._reveal_step)
	var t1 := Time.get_ticks_msec(); await process_frame; print("first frame ms ", Time.get_ticks_msec() - t1)
	quit()
