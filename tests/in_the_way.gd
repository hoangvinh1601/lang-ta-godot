extends SceneTree
## What really stands between the camera and the player? Rays against the drawn triangles, not the camera's own simple
## shapes: whatever they meet must be fading as a whole. godot --headless --script tests/in_the_way.gd -- --off=batch
const VIEWS := 4000
var v: Node3D
var what := {} # body -> [kind, tree, building]

func _solid(faces: PackedVector3Array, xf: Transform3D, kind: String, tree := -1, id := -1) -> void:
	var s := ConcavePolygonShape3D.new(); s.backface_collision = true; s.set_faces(xf * faces)
	var c := CollisionShape3D.new(); c.shape = s; var b := StaticBody3D.new(); b.add_child(c); root.add_child(b); what[b.get_rid()] = [kind, tree, id]


func _init():
	v = load("res://scripts/village/village_view.gd").new(); root.add_child(v); await process_frame
	var trees: Array = v.data.CAMERA.TREES; var skip: Array = [v.player, v.veil] + v.npcs.map(func(e): return e.body)
	for m: MeshInstance3D in v.find_children("*", "MeshInstance3D", true, false):
		var q: Node = m; var tree := -1; var bad := false; var kind := "?"
		while q != v:
			if skip.has(q) or q is Skeleton3D: bad = true
			if q.has_meta("tree"): tree = q.get_meta("tree")
			if q.has_meta("kind"): kind = q.get_meta("kind")
			q = q.get_parent()
		if bad or m.mesh == null or (m.global_transform * m.get_aabb()).end.y < 0.75: continue # nothing lower than the waist matters
		_solid(m.mesh.get_faces(), m.global_transform, trees[tree].kind if tree >= 0 else kind, tree)
	for id in v.veil.list: _solid(v.veil.list[id].mesh.mesh.get_faces(), v.veil.list[id].mesh.global_transform, v.data.PROPS[id].kind, -1, id)
	for n in v.veil._parts:
		for p in v.veil._parts[n]: _solid(p[0].get_faces(), p[2], trees[n].kind, n) # bamboo stems
	v.set_process(false); await physics_frame; await physics_frame
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var met := {}; var hidden := {}; var where := []
	for i in VIEWS:
		var a := rng.randf() * TAU; var r: float = sqrt(rng.randf()) * (v.data.RADIUS - 2.0); var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if i % 2: var T: Dictionary = trees[rng.randi() % trees.size()]; p = Vector3(T.x + rng.randf_range(-4, 4), 0, T.z + rng.randf_range(-4, 4)) # half of them beside a tree
		for c in v.walk.solids_near(p.x, p.z):
			var d := Vector2(p.x - c.x, p.z - c.z)
			if d.length() < c.r + 0.35: d = d.normalized() * (c.r + 0.35); p.x = c.x + d.x; p.z = c.z + d.y
		if v.inside_of(p.x, p.z): continue
		p.y = v.ground_y(p.x, p.z); v.follow.d = -1.0; v.follow.veils.clear(); v.follow.thin.clear(); v.follow.follow(p, rng.randf() * TAU, 0.1)
		var solid := {} # what is met on the way to the head and to the chest: a thin pole meets only one of them
		for h in [1.45, 0.95]:
			var seen: Array[RID] = []
			while true:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(v.follow.spot, p + Vector3(0, h, 0), 1, seen))
				if hit.is_empty(): break
				seen.append(hit.rid); var o: Array = what[hit.rid]; met[o[0]] = met.get(o[0], 0) + 1
				if v.follow.thin.get(o[1], 0.0) <= 0.5 and v.follow.veils.get(o[2], {}).get("roof", 0.0) <= 0.5: solid[hit.rid] = solid.get(hit.rid, 0) + 1
		for q in solid:
			if solid[q] < 2: continue
			var k: String = what[q][0]; hidden[k] = hidden.get(k, 0) + 1
			if where.size() < 12: where.append([k, p.snapped(Vector3.ONE * 0.1), v.follow.spot.snapped(Vector3.ONE * 0.1)])
	print("%d views, met %s, still solid in the way: %s %s" % [VIEWS, met, hidden, where]); quit(1 if hidden else 0)
