extends "res://tests/visual/touch.gd"
## Pictures at the player's own screen, before and after (branch do-net only): net.gd -- <out> 0/1 <list.json>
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
	main.prefs._set_level(1); if "msaa" in OS.get_cmdline_user_args(): root.msaa_3d = Viewport.MSAA_2X
	for S in JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[2])):
		main.prefs._set_level(int(S.get("level", 1))); var y := deg_to_rad(S.yaw); if S.name.begins_with("trong"): await stand(0, 8, 0) # out of the last room first
		await stand(S.x, S.z, y); await run(60); v.t = S.at; await run(3)
		for shape in ([["", Vector2i(1920, 1080)], ["-dt", Vector2i(585, 1266)]] if not S.has("look") and not S.name.begins_with("trong") else [["", Vector2i(1920, 1080)]]):
			root.size = shape[1]; await run(20); paused = true; var top := main.find_children("*", "CanvasLayer", true, false).filter(func(l): return l.visible); for l in top: l.visible = false
			if S.has("look"): var q: Array = S.look; v.cam.global_position = Vector3(q[0], q[1], q[2]); v.cam.look_at(Vector3(q[3], q[4], q[5]))
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw; RenderingServer.force_draw(false)
			print("%s%s: %d lệnh vẽ, %d tam giác" % [S.name, shape[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
			root.get_texture().get_image().save_png("%s/%s%s.png" % [out, S.name, shape[0]]); for l in top: l.visible = true
			paused = false
