extends SceneTree
func _count(n: Node) -> int:
	var t := 0
	for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var mesh: Mesh = m.mesh
		if mesh == null: continue
		for s in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(s)
			t += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return t
func _init():
	var out := []
	for d in ["res://assets/models/vn", "res://assets/models/pw", "res://assets/models/nature", "res://assets/models/tripo", "res://assets/models/props", "res://assets/models"]:
		var da := DirAccess.open(d)
		if da == null: continue
		for f in da.get_files():
			if f.ends_with(".glb") or f.ends_with(".gltf"):
				var ps = load(d + "/" + f)
				if ps is PackedScene:
					var n: Node = ps.instantiate(); out.append([_count(n), d.get_file() + "/" + f]); n.free()
	out.sort_custom(func(a, b): return a[0] > b[0])
	for o in out.slice(0, 25): print(o)
	quit()
