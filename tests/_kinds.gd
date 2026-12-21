extends SceneTree
## Triangles per kind of village prop (run with -- --off=batch so the props are still separate).
func _tris(n: Node) -> int:
	var t := 0
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null: continue
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t
func _init():
	var P = load("res://scripts/ui/prefs.gd").new(); root.add_child(P)
	var v = load("res://scripts/village/village_view.gd").new(); v.prefs = P; root.add_child(v)
	for i in 3: await process_frame
	var k := {}
	for c in v.get_children():
		if c.has_meta("kind"):
			var key: String = c.get_meta("kind"); if not k.has(key): k[key] = [0, 0]
			k[key][0] += _tris(c); k[key][1] += 1
	var rows := []; for key in k: rows.append([k[key][0], key, k[key][1]])
	rows.sort_custom(func(a, b): return a[0] > b[0]); for r in rows: print(r)
	quit()
