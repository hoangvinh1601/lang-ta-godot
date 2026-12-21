extends SceneTree
## The village from several places (same camera as play): godot --script tests/_map_shot.gd -- <name> <x> <z> <yaw> [inside]
## Writes /tmp/map-<name>.png
func _init():
	var a := OS.get_cmdline_user_args()
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	for i in 10: await process_frame
	v.pos = Vector3(float(a[1]), 0, float(a[2])); v.yaw = float(a[3]); v.face = v.yaw + PI
	if a.size() > 4 and a[4] == "first": v.toggle_view()
	for i in 50: await process_frame
	root.get_viewport().get_texture().get_image().save_png("/tmp/map-%s.png" % a[0])
	quit()
