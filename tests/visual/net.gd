extends "res://tests/visual/touch.gd"
## Pictures at the player's own screen, before and after (branch do-net only): net.gd -- <out> <part/of> <list.json>
func p_seats() -> void: pass
func p_bumps() -> void: pass
func p_trees() -> void: pass
func p_jobs() -> void: pass
func p_ground() -> void: pass
func p_people() -> void: pass
func p_animals() -> void: pass
func p_trodden() -> void: pass
func p_bicycle() -> void: pass
func p_games() -> void: pass


func p_a_net() -> void:
	for S in JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[2])):
		if not mine(): continue
		main.prefs._set_level(int(S.get("level", 3))); if S.has("msaa"): root.msaa_3d = int(S.msaa)
		var y := deg_to_rad(S.yaw); await stand(S.x, S.z, y); await run(40); v.t = S.at
		if v.get("drift"): for e in v.drift._boats: e.d = e.b.from + e.b.speed * S.at
		await run(2)
		if S.has("burst"): v.burst.throw(Vector3(S.burst[0], S.burst[1], S.burst[2])); v.burst.throw(Vector3(S.burst[0] - 3, S.burst[1], S.burst[2] + 2)); await run(24)
		paused = true; var top := main.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible); for l in top: l.visible = false
		if S.has("look"): var q: Array = S.look; v.cam.global_position = Vector3(q[0], q[1], q[2]); v.cam.look_at(Vector3(q[3], q[4], q[5]))
		var took := []; for i in 7: await process_frame; await RenderingServer.frame_post_draw; var t0 := Time.get_ticks_usec(); RenderingServer.force_draw(false); root.get_texture().get_image(); took.append((Time.get_ticks_usec() - t0) / 1000)
		took.sort(); print("%s: tỉ lệ %.2f, msaa %d, %d lệnh vẽ, %d tam giác, %d ms" % [S.name, root.scaling_3d_scale, root.msaa_3d, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), took[3]])
		root.get_texture().get_image().save_png("%s/%s.png" % [out, S.name]); for l in top: l.visible = true
		paused = false
