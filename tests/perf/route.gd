extends SceneTree
## Where a player clicks in a 1280x720 window to open each game, for games.mjs: written as JSON to the file named after --.
## godot --headless --path . -s tests/perf/route.gd -- <file>
const GAMES := {"Sân Caro": ["Caro", "Team đối kháng"], "Caro giấy": ["Caro", "Đơn truyền thống"], "Ô ăn quan": ["Ô ăn quan", "Đấu với máy"], "Cờ gánh": ["Cờ gánh", "Đấu với máy"],
	"Kéo co": ["Kéo co", "Đấu đội", "Bắt đầu"], "Nhảy dây": ["Nhảy dây", "Đấu đội", "Bắt đầu"], "Ném còn": ["Ném còn", "Đấu đội", "Bắt đầu"]}
var main: Node


func _init() -> void:
	await process_frame; root.size = Vector2i(1280, 720); await process_frame
	for f in ["life.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}")
	main = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	while not main.village_node.open: await process_frame
	await process_frame; main.village_screen.enter(); for i in 5: await process_frame
	var out := {"music": await press("Nhạc: ", false), "games": {}}
	for g in GAMES:
		var way := [await press("Trò chơi"), await press(GAMES[g][0]), await press(GAMES[g][1]), await press("Chơi với máy")]
		if GAMES[g].size() > 2: way.append(await press(GAMES[g][2]))
		out.games[g] = {"open": way, "close": await press("‹")}
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(out)); quit()


func press(text: String, really := true) -> Array:
	for b in main.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled or not b.text.begins_with(text): continue
		var c: Vector2 = root.get_final_transform() * b.get_global_rect().get_center()
		if not Rect2(0, 0, 1280, 720).has_point(c): break
		if really: b.pressed.emit(); for i in 12: await process_frame # a game opens over several frames, and its card finds its place in one more
		return [roundi(c.x), roundi(c.y)]
	printerr("ERROR: không thấy nút \"%s\" trong cửa sổ" % text); quit(1); return [0, 0]
