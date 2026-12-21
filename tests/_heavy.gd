extends SceneTree
## Largest meshes in the village (triangles x instances), with their visibility range.
func _tris(mesh: Mesh) -> int:
	var t := 0
	for s in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(s)
		t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	for i in 5: await process_frame
	var rows := []; var tot := 0
	for g in v.find_children("*", "GeometryInstance3D", true, false):
		var n := 0; var name := str(g.get_path()).get_file()
		if g is MeshInstance3D and g.mesh: n = _tris(g.mesh); name += " " + g.mesh.resource_path.get_file()
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh: n = _tris(g.multimesh.mesh) * g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else _tris(g.multimesh.mesh) * g.multimesh.instance_count
		tot += n
		rows.append([n, g.get_class(), name, g.visibility_range_end, g.cast_shadow, (g as Node3D).global_position.round()])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("TOTAL ", tot, " nodes ", rows.size())
	for r in rows.slice(0, 30): print(r)
	quit()
