extends SceneTree
## How fast each clip's feet move backwards in stance (m/s), at the village's size: the speed that keeps feet planted.
func _initialize():
	var Look = load("res://scripts/village/people_look.gd")
	for kind in ["nam", "nu"]:
		var p: Node3D = Look.person({"body": kind}); root.add_child(p)
		await process_frame
		var ap: AnimationPlayer = Look.player_of(p)
		var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
		var foot := sk.find_bone("foot.L")
		for clip in ["walk", "run", "sprint", "carry"]:
			if not ap.has_animation(clip): continue
			ap.play(clip); var L: float = ap.get_animation(clip).length
			var zs := []; var ys := []
			for i in 61:
				ap.seek(L * i / 60.0, true)
				var g := sk.global_transform * sk.get_bone_global_pose(foot)
				zs.append(g.origin.z); ys.append(g.origin.y)
			var S: float = zs.max() - zs.min()
			print(kind, " ", clip, " len ", snappedf(L, 0.01), " stride ", snappedf(S, 0.01), " speed walk-style ", snappedf(S / (0.6 * L), 0.01), " run-style ", snappedf(S / (0.4 * L), 0.01))
		p.queue_free()
	quit()
