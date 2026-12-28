extends "res://tests/screens.gd"
## Temporary (round of 28/12): pictures before and after, played by what is seen. Runs on the old build and on the new one.
## godot --path . --fixed-fps 60 -s tests/visual/vong.gd -- <size 0-3> <folder>
func fan_dance() -> void: pass
func village() -> void: pass
func menus() -> void: pass
func games() -> void: await ganh(); await tug(); await river()


func pic(what: String, cross := Vector2.INF) -> void:
	RenderingServer.render_loop_enabled = true; for i in 2: await process_frame
	var im := root.get_texture().get_image(); RenderingServer.render_loop_enabled = false
	if cross != Vector2.INF:
		var c := Vector2i(root.get_final_transform() * cross)
		for k in range(-14, 15): for w in range(-1, 2): for p in [c + Vector2i(k, w), c + Vector2i(w, k)]: if Rect2i(Vector2i.ZERO, im.get_size()).has_point(p): im.set_pixelv(p, Color.MAGENTA)
	im.save_png("%s/%d-%s.png" % [shots, nr, what])


## The middle of a thing as it lies on the screen, from the shape that is drawn.
func seen(cam: Camera3D, node: Node3D) -> Vector2:
	var r := Rect2(); var on := false
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if m.mesh is BoxMesh or m.mesh is CylinderMesh and m.mesh.bottom_radius < 0.1: continue
		var b := m.mesh.get_aabb()
		for i in 8:
			var p := cam.unproject_position(m.global_transform * b.get_endpoint(i)); r = r.expand(p) if on else Rect2(p, Vector2.ZERO); on = true
	return r.get_center()


func words(m) -> String: return m.told.text.replace("\n", " ") if "told" in m and m.told is Label and m.told.visible else m.hint.text


func ganh() -> void:
	await enter("Cờ gánh", "Đấu với máy", "Bàn 3D"); await wait(1.0); var m = main.screen; var b = m.board
	for row in 5: for way in [0, 1]: # way 0: until the PIECE lies on the spot; 1: the pointer beside the spot, by a third of a step
		var c := 1 if row % 2 else 2; var from := (row + 1) * 5 + c if row < 4 else 15 + c; var to := row * 5 + c
		while m.g.turn != 1 or b.busy() or b._seen != m.g.move_no: await wait(0.1)
		var B := []; B.resize(25); B.fill(0); B[from] = 1; B[24 if row < 3 else 0] = 1; B[4 if row > 1 else 20] = 2; B[9 if row > 1 else 15] = 2; m.g.s = {"b": B, "moves": 0}; b._shown = {}; b._held = {}; await wait(0.2)
		var spot: Vector2 = b.cam.unproject_position(b.to_global(b._at(to) + Vector3(0, 0.03, 0))); var at: Vector2 = seen(b.cam, b._pieces[from]); var step: float = absf(b.cam.unproject_position(b.to_global(b._at(row * 5))).x - b.cam.unproject_position(b.to_global(b._at(row * 5 + 1))).x)
		await touch(at, true); await wait(0.2); await slide(at.lerp(spot, 0.5)); await wait(0.4)
		if b._held.is_empty(): print("CG hàng %d: không cầm được" % (row + 1)); await touch(at, false); continue
		var off: Vector2 = seen(b.cam, b._held.node) - _finger
		if way == 0:
			for k in 6: await slide(_finger + spot - seen(b.cam, b._held.node), 2); await wait(0.3)
		else: await slide(spot + Vector2(0.33, 0.1 if row % 2 else -0.15) * step); await wait(0.4)
		var last: Vector2 = seen(b.cam, b._held.node) - spot; await pic("cg-hang%d-%d" % [row + 1, way], _finger); var was: int = m.g.move_no; await touch(_finger, false); await wait(0.15)
		print("CG hàng %d cách %d: giữa đường quân lệch con trỏ %.0f, %.0f điểm; lúc thả quân lệch chấm %.0f, %.0f; ô rộng %.0f; %s %s" % [row + 1, way, off.x, off.y, last.x, last.y, step, "ĐẶT ĐƯỢC" if m.g.move_no > was and m.g.last.move.to == to else "KHÔNG ĐẶT (%s)" % m.g.last.get("move", ""), words(m)])
		if row == 1 and way == 0: await wait(1.4); await pic("cg-may-di")
		if not b._held.is_empty(): await tap(at)
	# the last move, and the card
	while m.g.turn != 1 or b.busy() or b._seen != m.g.move_no: await wait(0.1)
	var B := []; B.resize(25); B.fill(0); B[17] = 1; B[13] = 2; B[11] = 2; B[22] = 1; m.g.s = {"b": B, "moves": 0}; b._shown = {}; await wait(0.2)
	await tap(b.cam.unproject_position(b.to_global(b._at(17)))); await wait(0.3); await tap(b.cam.unproject_position(b.to_global(b._at(12)))); await wait(0.5); await pic("cg-nuoc-cuoi"); await wait(4.0); await pic("cg-het"); await press("Về làng")


func tug() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://keo-co.json")); await enter("Kéo co", "Đấu với máy"); await pic("kc-the"); await press("Bắt đầu"); await wait(0.5); var y = main.screen.yard; var at: Vector2 = y.pull_btn.get_global_rect().get_center(); var t := 0; var minis := 0; var beat := -1; var praised := false; var soon := false
	while not y.g.over and t < 60 * 90:
		await process_frame; t += 1; var b: float = y.g.s.beat
		if not soon and y.g.s.pulled > 0 and y.g.s.next - y.g.s.pulled < 2.0 and y.g.s.pause <= 0.0: soon = true; await pic("kc-bao-truoc")
		if y.panel.visible:
			minis += 1; await wait(0.8); await pic("kc-mini-%d" % minis); await follow_hand(y); await wait(0.6); await pic("kc-them-suc"); await wait(1.5); continue
		if not y.pull_btn.disabled and floori(b) != beat and fposmod(b, 1.0) < 0.1:
			beat = floori(b); await tap(at)
			if not praised and y.g.s.pulled > 1.0: praised = true; await pic("kc-khen")
	print("KC ván đầu: hết ván %s, thắng %s, %d mini game, sau %.1f giây kéo" % [y.g.over, y.g.winner, minis, y.g.s.pulled]); var s = main.screen; var presses := 0
	for k in 10: # the finger goes on for five seconds
		await wait(0.45); await tap(at); presses += 1
		if main.screen != s: print("KC bấm theo đà: cú thứ %d đã bấm nhầm Chơi lại hoặc Về làng" % presses); break
		if k == 5: await pic("kc-bang")
	if main.screen == s: print("KC bấm theo đà: bảng còn nguyên sau %d cú" % presses); await pic("kc-bang-cuoi")
	main.village(); await wait(0.5)


func swim(what: String, from: Vector2, to: Callable, secs := 4.0) -> void:
	var v = main.village_node; v.walk.stand_at(from.x, from.y, true); v.pos = Vector3(from.x, v.door.earth.y(from.x, from.y, true), from.y); v.follow.reset(); var most := INF; var k := 0
	Input.action_press("ui_up")
	for i in int(secs * 20):
		var q: Vector2 = to.call(); var d := q - Vector2(v.pos.x, v.pos.z); v.yaw = atan2(d.x, d.y); await wait(0.05); most = minf(most, d.length())
		if d.length() < 1.6 and k == 0: k = 1; Input.action_release("ui_up"); Input.action_press("ui_up"); await wait(0.6); await pic("boi-" + what); break
	print("BOI %s: tới gần nhất %.2f m, đang ở %.2f m" % [what, most, (to.call() as Vector2).distance_to(Vector2(v.pos.x, v.pos.z))]); Input.action_release("ui_up"); await wait(0.3)


func river() -> void:
	if main.screen != main.village_screen and not main.village_screen.is_visible_in_tree(): main.village(); await wait(0.3)
	var v = main.village_node; var moored: Dictionary = v.data.PROPS.filter(func(p): return p.kind == "boat" and p.x < 45)[0]; var M := Vector2(moored.x, moored.z)
	for e in [["neo-man", Vector2(signf(41.0 - M.x) * 3.2, 0.3)], ["neo-dau", Vector2(0.2, 4.5)]]: await swim(e[0], M + e[1], func(): return M)
	var g: Node3D = v.drift._boats[0].g
	for e in [["cheo-man", Vector2(-2.2 if g.position.x > 41 else 2.2, 0.0)], ["cheo-mui", Vector2(0, 5.0)]]: var a := g.position; await swim(e[0], Vector2(a.x, a.z) + e[1], func(): return Vector2(g.position.x, g.position.z))
	await swim("vit", Vector2(37, 9), func(): return Vector2(43, 9), 1.6); await pic("vit"); var P := Vector2(v.pos.x, v.pos.z); var near := INF
	for i in v.drift._ducks.multimesh.instance_count: var q: Vector3 = v.drift._ducks.multimesh.get_instance_transform(i).origin; near = minf(near, Vector2(q.x, q.z).distance_to(P))
	print("BOI vịt: người ở %s, vịt gần nhất %.2f m" % [P, near])
