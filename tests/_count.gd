extends SceneTree
## How many things the village asks the renderer to draw (the web build has a ceiling): must stay under 1,000.
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	for i in 3: await process_frame
	var g: Array = v.find_children("*", "GeometryInstance3D", true, false)
	print("COUNT geometry ", g.size(), " multimesh ", g.filter(func(x): return x is MultiMeshInstance3D).size(), " nodes ", v.find_children("*", "Node", true, false).size())
	var kinds := {}
	for x in g:
		var k: String = x.get_class() + ("/merged" if x is MeshInstance3D and x.get_parent() == v and x.mesh is ArrayMesh and x.name.begins_with("@") else "")
		kinds[k] = kinds.get(k, 0) + 1
	print(kinds)
	quit()
