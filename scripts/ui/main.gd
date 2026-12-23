extends Node
## The menus around the village: styles, game list, setup, lobby, settings. A match is match_screen.gd; each folk game has its own view.
## UI is built in code so every screen lives in one readable place.
## Smoke run: godot --headless --path . -- --smoke

const Modes := preload("res://scripts/core/modes.gd")
const LocalSession := preload("res://scripts/game/local_session.gd")
const OnlineSession := preload("res://scripts/net/online_session.gd")
const Joystick := preload("res://scripts/ui/joystick.gd")
const MatchScreen := preload("res://scripts/ui/match_screen.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
const Style := preload("res://scripts/ui/style.gd")
const VillageView := preload("res://scripts/village/village_view.gd")
const PrefsScript := preload("res://scripts/ui/prefs.gd")
const Minimap := preload("res://scripts/village/minimap.gd")
const FolkBoard := preload("res://scripts/render/folk_board.gd")
const ActionView := preload("res://scripts/render/action_view.gd")
const Creator := preload("res://scripts/ui/creator.gd")
const TugView := preload("res://scripts/render/tug_view.gd")
const VillageUI := preload("res://scripts/village/village_ui.gd")
const Life := preload("res://scripts/game/life.gd")
const Store := preload("res://scripts/game/store.gd")
const CREDITS := "Mô hình: nhà cửa, cây cối, dân làng tự làm; trâu và chó của Quaternius (CC0); nón lá, ấm trà, gáo dừa, guốc: Tripo AI (tripo3d.ai, CC BY 4.0, đã sửa màu). Nhạc: Pixabay. Âm thanh: Kenney (CC0). Chữ: Nunito (OFL). Godot Engine (MIT, godotengine.org/license)."

var pick := {"style": "classic", "pk": "solo", "teamSize": 2, "level": 1}
var player_name := "Bạn"
## Nothing here, no online play on the screens: there is no public server yet. To try one: ?server=wss://… or LANGTA_SERVER.
var server_url: String = str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('server') || ''")) if OS.has_feature("web") else OS.get_environment("LANGTA_SERVER")
var ui: CanvasLayer
var screen: Control
var session = null
var village_node: Node3D = null ## the village, while it is open
var _smoke := -1
var prefs: Node


func _ready() -> void:
	prefs = PrefsScript.new(); add_child(prefs)
	ui = CanvasLayer.new()
	ui.layer = 1
	add_child(ui)
	var args := OS.get_cmdline_user_args()
	if "--smoke" in args or "--smoke-online" in args:
		_smoke = 0
		pick = {"style": "team", "pk": "team", "teamSize": 2, "level": 2}
		if "--smoke-online" in args:
			_online({"t": "create", "name": "Smoke", "config": Modes.make_config(pick)})
		else:
			play(LocalSession.new(Modes.make_config(pick), "Smoke", 1))
		return
	village()  # open straight into the village; games are found by walking around or from the "Trò chơi" button
	# load timing for tests: the page can read window.langtaReady (ms since the page opened)
	if OS.has_feature("web"):
		await get_tree().process_frame; await get_tree().process_frame
		JavaScriptBridge.eval("window.langtaReady = Math.round(performance.now())")


func _swap(c: Control) -> void:
	if screen:
		screen.queue_free()
	village_node = null
	screen = c
	c.theme = Style.theme()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c)


func _page(title: String, back: Callable) -> VBoxContainer:
	var root := Style.background()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0) # in the middle, however tall it gets
	box.set_anchors_preset(Control.PRESET_CENTER); box.grow_horizontal = Control.GROW_DIRECTION_BOTH; box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 14)
	root.add_child(box)
	var head := HBoxContainer.new()
	if back.is_valid():
		head.add_child(Style.button("‹ Về", back))
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 30)
	head.add_child(t)
	box.add_child(head)
	_swap(root)
	return box


func home() -> void:
	var box := _page("Trò chơi", village)
	var tag := Label.new()
	tag.text = "Chọn nhanh một trò, hoặc về làng tìm dân làng rủ chơi"
	box.add_child(tag)
	for id in Modes.STYLES:
		var st: Dictionary = Modes.STYLES[id]
		box.add_child(Style.button("%s\n%s" % [st.name, st.hint], func(): pick.style = id; games(), true))
	box.add_child(Style.button("Cài đặt", func(): settings(home)))


## Settings: volumes, graphics, credits, privacy, bug report, wipe. Back returns where it was opened.
func settings(back: Callable) -> void:
	var box := _page("Cài đặt", back)
	for k in [["music", "Nhạc nền"], ["sfx", "Âm thanh"]]:
		var row := HBoxContainer.new(); var l := Label.new(); l.text = k[1]; l.custom_minimum_size.x = 120; row.add_child(l)
		var sl := HSlider.new(); sl.min_value = 0; sl.max_value = 1; sl.step = 0.05; sl.value = prefs.data[k[0]]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.value_changed.connect(func(v): prefs.data[k[0]] = v; prefs.apply(); prefs.save())
		row.add_child(sl); box.add_child(row)
	var q := OptionButton.new(); q.add_item("Đồ họa: Cao"); q.add_item("Đồ họa: Thấp (máy yếu)")
	q.selected = 1 if prefs.quality() == "thap" else 0
	q.item_selected.connect(func(i): prefs.set_quality("thap" if i == 1 else "cao"))
	box.add_child(q)
	var info := Label.new(); info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "%s\nLàng Ta bản %s. Dữ liệu chơi chỉ lưu trên máy này, không gửi đi đâu." % [CREDITS, prefs.VERSION]
	info.add_theme_font_size_override("font_size", 15); box.add_child(info)
	var bug := TextEdit.new(); bug.placeholder_text = "Bạn gặp lỗi gì? Đang làm gì thì bị?"; bug.custom_minimum_size.y = 70
	box.add_child(bug)
	var row2 := HBoxContainer.new()
	row2.add_child(Style.button("Chép thông tin lỗi", func(): DisplayServer.clipboard_set(prefs.report(bug.text)); _toast("Đã chép, dán vào tin nhắn gửi nhóm làm game")))
	row2.add_child(Style.button("Gửi lên GitHub", func(): OS.shell_open("https://github.com/hoangvinh1601/lang-ta-godot/issues/new?title=%s&body=%s" % [("Báo lỗi: " + bug.text.left(60)).uri_encode(), prefs.report(bug.text).uri_encode()])))
	var open_to_all := Label.new(); open_to_all.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; open_to_all.add_theme_font_size_override("font_size", 15)
	open_to_all.text = "Báo lỗi trên GitHub thì ai cũng đọc được, đừng ghi tên thật hay số điện thoại."; box.add_child(open_to_all)
	box.add_child(row2)
	var wipe := Style.button("Xoá dữ liệu trên máy này", func(): pass); box.add_child(wipe)
	var sure := HBoxContainer.new(); sure.visible = false; box.add_child(sure)
	var ask := func(on: bool) -> void: wipe.visible = not on; sure.visible = on
	wipe.pressed.connect(ask.bind(true)); sure.add_child(Style.button("Thôi, giữ lại", ask.bind(false), true))
	sure.add_child(Style.button("Xoá hết nhân vật, xu, đồ đạc", func(): Store.wipe(); ask.call(false); _toast("Đã xoá cài đặt và dữ liệu chơi")))


## Dạo làng: the same village as the web build. Back returns to the menu.
func village() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swap(root)
	village_node = VillageView.new(); village_node.prefs = prefs # after _swap: the old screen takes its village with it
	# the village draws straight onto the screen: a picture in between dulls the colours on the web renderer and costs a pass
	# PCs smooth edges with MSAA; the browser build skips it: it made no difference to speed there, but it doubles
	# the frame's video memory on laptops that share memory with the GPU (?msaa=1 turns it on to compare)
	if not OS.has_feature("web") or "msaa=1" in str(JavaScriptBridge.eval("location.search")): get_viewport().msaa_3d = Viewport.MSAA_2X
	root.add_child(village_node)
	var back := Style.button("Trò chơi", home)
	var bar := HBoxContainer.new(); bar.position = Vector2(12, 12); root.add_child(bar)
	bar.add_child(back)
	var mus := Style.button(prefs.track_label(), func(): pass)
	mus.pressed.connect(func(): mus.text = prefs.next_track())
	bar.add_child(mus)
	bar.add_child(Style.button("Góc nhìn", func(): village_node.toggle_view()))
	bar.add_child(Style.button("Nhân vật", creator))
	bar.add_child(Style.button("Cài đặt", func(): settings(village)))
	var hint := Label.new(); hint.text = "WASD hoặc phím mũi tên để đi, kéo chuột để xoay, phím V đổi góc nhìn"
	hint.add_theme_stylebox_override("normal", Style._box(Color(Style.PAPER, 0.9))); hint.add_theme_font_size_override("font_size", 17); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint); hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_left = 190; hint.offset_right = -190; hint.offset_top = -72; hint.offset_bottom = -24; hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	village_node.first_steps.connect(func(): hint.create_tween().tween_property(hint, "modulate:a", 0.0, 0.6)) # you can walk: out of the way
	var st := Joystick.new(); root.add_child(st)
	st.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); st.position = Vector2(24, -154)
	village_node.stick = st
	var mm := Minimap.new(); mm.name = "minimap"; mm.view = village_node; root.add_child(mm)
	var hud := VillageUI.new(); hud.name = "hud"; hud.view = village_node; hud.prefs = prefs; root.add_child(hud)
	village_node.on_window = [mm, bar, hud.xu.get_parent()]
	hud.play_game.connect(open_game)


## Tạo nhân vật: the same choices as the web build; Xong goes back to the village wearing the new look.
func creator() -> void:
	var c := Creator.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); _swap(c)
	var back := Style.button("‹ Về làng", village); back.position = Vector2(12, 12); c.add_child(back)
	c.done.connect(func(_a): village())


func games() -> void:
	var box := _page(Modes.STYLES[pick.style].name, home)
	var grid := GridContainer.new()
	grid.columns = 2
	for id in Modes.GAMES:
		var b := Style.button(Modes.GAMES[id].name, func(): pick_game(id), true)
		b.custom_minimum_size = Vector2(200, 120)
		grid.add_child(b)
	box.add_child(grid)


## What to play it like, from the list of games.
func pick_game(id: String) -> void:
	match Modes.GAMES[id].kind:
		"match": setup()
		"board": folk_pick(id)
		"action": action_pick(id)


## A villager asks you to play: straight to the board, or to its setup.
func open_game(id: String) -> void:
	if Modes.GAMES[id].kind == "board": folk(id, 1); return
	pick.style = "classic"; pick_game(id)


func _segment(box: Container, label: String, key: String, options: Array) -> void:
	var l := Label.new()
	l.text = label
	box.add_child(l)
	var row := HBoxContainer.new()
	var group := ButtonGroup.new()
	for o in options:
		var b := Style.button(o[1], func(): pick[key] = o[0])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = pick[key] == o[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	box.add_child(row)


func setup() -> void:
	var box := _page("Caro · " + Modes.STYLES[pick.style].name, games)
	_segment(box, "Khi ghi điểm, ai được hưởng?", "pk", [["solo", Modes.PK.solo], ["team", Modes.PK.team]])
	if pick.style == "team":
		_segment(box, "Số người mỗi đội", "teamSize", [[2, "2 vs 2"], [3, "3 vs 3"], [4, "4 vs 4"]])
	_segment(box, "Máy chơi", "level", [[1, "Dễ"], [2, "Khó"]])
	var name_in := Style.field(player_name, "Tên của bạn")
	name_in.text_changed.connect(func(t): player_name = t.strip_edges() if t.strip_edges() != "" else "Bạn")
	box.add_child(name_in)
	box.add_child(Style.button("Chơi với máy", func(): play(LocalSession.new(Modes.make_config(pick), player_name)), true))
	if server_url == "": return
	var online := Label.new()
	online.text = "Chơi với bạn qua mạng (thử nghiệm)"
	box.add_child(online)
	var url_in := Style.field(server_url, "Máy chủ")
	url_in.text_changed.connect(func(t): server_url = t.strip_edges())
	box.add_child(url_in)
	box.add_child(Style.button("Tạo phòng", func(): _online({"t": "create", "name": player_name, "config": Modes.make_config(pick)})))
	var row := HBoxContainer.new()
	var code_in := Style.field("", "Mã phòng")
	code_in.max_length = 5
	code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(code_in)
	row.add_child(Style.button("Vào phòng", func(): _online({"t": "join", "room": code_in.text.strip_edges().to_upper(), "name": player_name})))
	box.add_child(row)


func _online(hello: Dictionary) -> void:
	stop_session()
	var s := OnlineSession.new(server_url, hello)
	session = s
	s.failed.connect(_toast)
	s.room_changed.connect(func(room):
		var game: String = room.config.get("game", "caro")
		if game != "caro": # the other games have no online screen in this build yet
			stop_session(); setup(); _toast("Phòng này chơi %s. Bản này chưa chơi trò đó qua mạng được, vào bằng bản web nhé." % Modes.GAMES.get(game, {"name": "trò khác"}).name)
		elif not room.started: _lobby(s, room)
		elif not screen is MatchScreen: play(s))


func _lobby(s, room: Dictionary) -> void:
	var box := _page("Phòng " + str(room.room), func(): stop_session(); setup())
	var info := Label.new()
	info.text = "Gửi mã phòng cho bạn bè. Chỗ trống sẽ có máy chơi thay."
	box.add_child(info)
	for p in room.players:
		var l := Label.new()
		l.text = "• " + str(p.name) + (" (chủ phòng)" if p.id == room.host else "")
		box.add_child(l)
	if room.host == room.you:
		box.add_child(Style.button("Bắt đầu", s.start, true))
		if _smoke >= 0:
			s.start()
	else:
		var w := Label.new()
		w.text = "Đợi chủ phòng bắt đầu…"
		box.add_child(w)


# ---------- Play ----------
func play(s) -> void:
	session = s
	var m := MatchScreen.new(s); _swap(m)
	m.left.connect(func(): stop_session(); home())
	m.finished.connect(_reward)
	m.again.connect(func(): play(LocalSession.new(s.config(), player_name)))


func _process(dt: float) -> void:
	if session == null: return
	session.update(dt)
	if _smoke >= 0 and screen is MatchScreen:
		_smoke += 1
		var s: Dictionary = session.state()
		if not s.is_empty() and (_smoke == 1800 or s.over):
			var placed := 0
			for v in s.board: placed += 1 if int(v) != 0 else 0 # Array locally, String from the server
			print("smoke ok: %d moves, over=%s" % [placed, s.over])
			get_tree().quit(0)


## Ô ăn quan, Cờ gánh: one on one with the computer, easy or hard.
func folk_pick(game: String) -> void:
	var box := _page(Modes.GAMES[game].name, games)
	var how := Label.new(); how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; how.text = HowTo.HINT[game]
	box.add_child(how)
	box.add_child(Style.button("Chơi với máy · Dễ", func(): folk(game, 1), true))
	box.add_child(Style.button("Chơi với máy · Khó", func(): folk(game, 2), true))


## Kéo co, Ném còn, Nhảy dây: you and computer teammates against a computer side.
func action_pick(game: String) -> void:
	var box := _page(Modes.GAMES[game].name, games)
	var lvs := [1, 2, 3] if game == "keo-co" else [1, 2]
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size = Vector2(420, 520); box.add_child(scroll)
	var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(col)
	for n in [1, 2, 3, 4]:
		for lv in lvs:
			var label := ("Một chọi một" if n == 1 else "Đội %d người" % n) + (" · Dễ" if lv == 1 else (" · Khó" if lv == lvs.back() else " · Vừa"))
			col.add_child(Style.button(label, func(): action(game, n, lv), lv == 1))


func action(game: String, per_side: int, level: int) -> void:
	var root := Control.new(); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; _swap(root)
	var yard: Node3D = (TugView if game == "keo-co" else ActionView).new()
	yard.game = game; yard.per_side = per_side; yard.level = level; yard.prefs = prefs; root.add_child(yard)
	var back := Style.button("‹ Về", func(): action_pick(game)); back.position = Vector2(12, 12); root.add_child(back)
	yard.done.connect(func(w, _t): _finished(w == 1, root, -240, func(): action(game, per_side, level)))


func folk(game: String, level: int) -> void:
	var root := Style.background(); _swap(root)
	var fb := FolkBoard.new(); fb.game = game; fb.level = level
	var top := HBoxContainer.new(); top.position = Vector2(12, 12)
	top.add_child(Style.button("‹ Về", func(): folk_pick(game)))
	var st := Style.chip(); top.add_child(st)
	fb.status.connect(func(t): st.text = t)
	fb.done.connect(func(w, _t): _finished(w == 1, root, -90, func(): folk(game, level)))
	root.add_child(fb); root.add_child(top)


## A finished game counts for today's goals, and a win pays 5 xu, as on the web build.
func _reward(won: bool) -> void:
	prefs.sfx("coin" if won else "drop", 0.6)
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Life.DATA)); var l := Life.load_life(D); Life.match_done(D, l, won); Life.save(l)


func _finished(won: bool, root: Control, y: float, replay: Callable) -> void:
	_reward(won)
	var again := Style.button("Chơi lại", replay, true)
	again.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); again.position = Vector2(-80, y); root.add_child(again)


func stop_session() -> void:
	if session:
		session.close()
	session = null


func _toast(msg: String) -> void:
	var l := Style.chip()
	l.text = msg
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.position = Vector2(-200, -60)
	ui.add_child(l)
	get_tree().create_timer(3.5).timeout.connect(l.queue_free)
