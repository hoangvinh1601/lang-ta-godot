extends SceneTree
## What the villagers' skeletons cost a frame: process time with their animation on and off.
func _init():
	var v = load("res://scripts/village/village_view.gd").new(); root.add_child(v)
	for i in 30: await process_frame
	for mode in ["on", "off", "on"]:
		var sum := 0.0
		for i in 60:
			if mode == "off":
				for e in v.npcs: if e.ap: e.ap.active = false
				if v.anim: v.anim.active = false
			await process_frame
			sum += Performance.get_monitor(Performance.TIME_PROCESS)
		print(mode, " process ms ", snappedf(sum / 60.0 * 1000.0, 0.01), " npcs ", v.npcs.size())
		if mode == "off":
			for e in v.npcs: if e.ap: e.ap.active = true
			if v.anim: v.anim.active = true
	quit()
