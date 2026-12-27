extends Node
## Which screen is on: the village, the menus over it (games, how to play, settings, your character), or a game.
## The village (village_screen.gd) is made once and kept while other screens are on (some games are played out in it); every other screen is made when opened
## and gone when closed. The menus are pages (page.gd), the games have screens of their own (game_screen.gd and its kinds).
## Smoke run: godot --headless --path . -- --smoke

const Modes := preload("res://scripts/core/modes.gd")
const LocalSession := preload("res://scripts/game/local_session.gd")
const OnlineSession := preload("res://scripts/net/online_session.gd")
const GameScreen := preload("res://scripts/ui/game_screen.gd")
const MatchScreen := preload("res://scripts/ui/match_screen.gd")
const BoardScreen := preload("res://scripts/ui/board_screen.gd")
const YardScreen := preload("res://scripts/ui/yard_screen.gd")
const VillageScreen := preload("res://scripts/ui/village_screen.gd")
const Lesson := preload("res://scripts/ui/lesson.gd")
const Creator := preload("res://scripts/ui/creator.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const Page := preload("res://scripts/ui/page.gd")
const Style := preload("res://scripts/render/style.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Fit := preload("res://scripts/ui/fit.gd")
const PrefsScript := preload("res://scripts/ui/prefs.gd")
const Life := preload("res://scripts/game/life.gd")
const Store := preload("res://scripts/game/store.gd")
const CREDITS := "Mô hình: nhà cửa, cây cối, dân làng tự làm; trâu và chó của Quaternius (CC0); nón lá, ấm trà, gáo dừa: Tripo AI (tripo3d.ai, CC BY 4.0, đã sửa màu). Nhạc: Pixabay. Âm thanh: Kenney (CC0). Chữ: Nunito (OFL). Godot Engine (MIT, godotengine.org/license)."

## Playing online is for testing only: it shows when a server is named (LANGTA_SERVER, or ?server= in the address).
var server_url := OS.get_environment("LANGTA_SERVER") if not OS.has_feature("web") else str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('server') || ''"))
var pick := {"game": "caro", "style": "classic", "pk": "solo", "teamSize": 2, "level": 1, "paper": false}
var player_name := ""
var ui: CanvasLayer
var village_screen: VillageScreen ## kept, also while it is not in the picture
var village_node: Node3D: ## the village itself, once it has been opened
	get: return village_screen.view if village_screen else null
var screen: Control ## what is on instead of the village, or null
var session = null
var prefs: Node
var _smoke := -1


func _ready() -> void:
	get_window().size_changed.connect(func(): Fit.apply(get_window())); Fit.apply(get_window())
	prefs = PrefsScript.new(); add_child(prefs)
	# smooth edges take memory on the graphics card: none on a machine that ran out of it, and in the browser two points for each
	# one, not four (33 MB less at 1920x1080, hardly to be told apart)
	if not prefs.light: get_viewport().msaa_3d = Viewport.MSAA_2X if OS.has_feature("web") else Viewport.MSAA_4X
	player_name = Avatar.load_saved().name
	ui = CanvasLayer.new(); add_child(ui)
	var args := OS.get_cmdline_user_args()
	village() # open straight into the village; games are found by walking around or from the "Trò chơi" button
	if "--smoke" in args or "--smoke-online" in args: # as a player does it: out of the village into a yard
		await get_tree().process_frame
		_smoke = 0; pick.merge({"style": "team", "pk": "team", "level": 2}, true)
		if "--smoke-online" in args: _online({"t": "create", "name": "Smoke", "config": Modes.make_config(pick)})
		else: play(LocalSession.new(Modes.make_config(pick), "Smoke", 1))
		return
	# load timing for tests: the page can read window.langtaReady (ms since the page opened)
	if OS.has_feature("web"):
		await get_tree().process_frame; await get_tree().process_frame
		JavaScriptBridge.eval("window.langtaReady = Math.round(performance.now())")


func _input(e: InputEvent) -> void: Keys.heard(e, get_tree())


## What is on stops at once, and is gone at the end of the frame: the press that closes it may still be going round in it.
func _close() -> void:
	if screen: screen.process_mode = PROCESS_MODE_DISABLED; screen.queue_free(); screen = null


## Shows c in place of whatever is on.
func _swap(c: Control) -> void:
	if c is GameScreen and c.outdoors: # the village comes back, the players are made, the game stands: a frame for each, or a weak machine's picture stops
		var away := village_screen.where == VillageScreen.AWAY
		if away: screen.process_mode = PROCESS_MODE_DISABLED; village_screen.turn(VillageScreen.LENT); for i in 2: await get_tree().process_frame # the first comes still within the frame of the press
		c.before()
		if away: await get_tree().process_frame
	_close()
	_put_village_away.call_deferred(); screen = c; c.theme = Style.theme(); ui.add_child(c); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Once the press that opened the screen has been dealt with: it still goes round among the village's buttons.
func _put_village_away() -> void:
	if screen and village_screen: village_screen.turn(VillageScreen.LENT if screen is GameScreen and screen.outdoors else VillageScreen.AWAY)


## Back to the village, where you left it.
func village() -> void:
	stop_session()
	_close()
	if village_screen == null:
		village_screen = VillageScreen.new(prefs)
		village_screen.menu.connect(home); village_screen.creator.connect(creator); village_screen.settings.connect(func(): settings(village)); village_screen.hud.play_game.connect(ways)
		village_screen.entered.connect(func(): if not Store.read("avatar") is Dictionary: creator()) # the first time: who are you?
		ui.add_child(village_screen)
	village_screen.turn(VillageScreen.HERE)


# --- menus -------------------------------------------------------------------------------------------
func _page(title: String, back: Callable, back_text := "‹ Về") -> VBoxContainer:
	var p := Page.new(title, back, back_text); _swap(p); return p.box


## All the games.
func home() -> void:
	var box := _page("Trò chơi trong làng", village, "‹ Về làng"); var grid := GridContainer.new(); grid.columns = 2 if box.get_viewport_rect().size.aspect() < 1.0 else 3; box.add_child(grid)
	for k in ["h_separation", "v_separation"]: grid.add_theme_constant_override(k, 12)
	for id in Modes.GAMES:
		var b := Style.button(Modes.GAMES[id].name, ways.bind(id)); b.custom_minimum_size.y = 112; b.icon = load("res://assets/icons/%s.svg" % id); b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP; b.add_theme_constant_override("icon_max_width", 56); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_size_override("font_size", 21); grid.add_child(b)


## The ways to play a game: from the list, or because a villager asked you.
func ways(game: String) -> void:
	pick.game = game; var box := _page(Modes.GAMES[game].name, village, "‹ Về làng")
	for w in Modes.ways(game):
		var b := Style.button("%s\n%s" % [w[1], w[2]], func(): pick.style = w[0]; pick.pk = "team" if w[0] == "team" else "solo"; setup(w[1])); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; box.add_child(b)
	if Lesson.STEPS.has(game): box.add_child(Style.button("Cách chơi: xem từng bước", lesson))
	if game == "o-an-quan" and village_node and not Life.has_oaq_set(village_node.data, Life.load_life(village_node.data)):
		box.add_child(Style.label("Bạn chơi bằng bộ sỏi mượn của Bà Năm. Nhặt đủ bộ của riêng mình để được thưởng %d xu." % village_node.data.SET_XU, 17))


func lesson() -> void:
	var l := Lesson.new(pick.game); l.closed.connect(func(): ways(pick.game)); _swap(l)


## A question and its answer on one row where there is room, or the answer under it.
func _ask(box: Container, words: String, answer: Control) -> void:
	var l := Style.label(words); answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if words.length() > 20 or Fit.narrow(box): box.add_child(l); box.add_child(answer); return
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); l.custom_minimum_size.x = 160; l.size_flags_horizontal = Control.SIZE_FILL; l.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(l); row.add_child(answer); box.add_child(row)


func _segment(box: Container, words: String, key: String, options: Array) -> void:
	var row := HFlowContainer.new(); var group := ButtonGroup.new()
	for o in options:
		var b := Style.button(o[1], func(): pick[key] = o[0]); b.toggle_mode = true; b.button_group = group; b.button_pressed = pick[key] == o[0]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(b)
	_ask(box, words, row)


## How to play it: only what makes a difference in this game and this way of playing.
func setup(way: String) -> void:
	var box := _page("%s · %s" % [Modes.GAMES[pick.game].name, way], func(): ways(pick.game))
	if pick.style == "team":
		_segment(box, "Số người mỗi đội", "teamSize", [[2, "2 vs 2"], [3, "3 vs 3"], [4, "4 vs 4"]])
		_segment(box, "Khi ghi điểm, ai được hưởng?", "pk", [["solo", Modes.PK.solo], ["team", Modes.PK.team]])
	if Modes.GAMES[pick.game].kind == "board": _segment(box, "Bàn chơi", "paper", [[false, "Bàn 3D, tay bốc"], [true, "Bàn giấy"]])
	var levels: Array = Modes.TUG_LEVELS if pick.game == "keo-co" else Modes.LEVELS; pick.level = mini(pick.level, levels.size())
	_segment(box, "Máy chơi", "level", range(levels.size()).map(func(i): return [i + 1, levels[i]]))
	var name_in := Style.field(player_name, "Tên của bạn"); name_in.max_length = 16; name_in.text_changed.connect(func(t): player_name = t.strip_edges() if t.strip_edges() != "" else "Bạn"); _ask(box, "Tên của bạn", name_in)
	box.add_child(Style.button("Chơi với máy", start, true))
	if server_url != "" and pick.game == "caro": _online_setup(box)


func _online_setup(box: Container) -> void:
	box.add_child(Style.label("Chơi với bạn qua mạng (thử nghiệm)"))
	box.add_child(Style.button("Tạo phòng", func(): _online({"t": "create", "name": player_name, "config": Modes.make_config(pick)})))
	var row := HBoxContainer.new(); var code := Style.field("", "Mã phòng"); code.max_length = 5; code.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(code); box.add_child(row)
	row.add_child(Style.button("Vào phòng", func(): _online({"t": "join", "room": code.text.strip_edges().to_upper(), "name": player_name})))


## Settings: volumes, graphics, credits, privacy, bug report, wipe. Back returns where it was opened.
func settings(back: Callable) -> void:
	var box := _page("Cài đặt", back)
	for k in [["music", "Nhạc nền"], ["sfx", "Âm thanh"]]:
		var row := HBoxContainer.new(); var l := Style.label(k[1], 20, false); l.size_flags_horizontal = Control.SIZE_FILL; l.custom_minimum_size.x = 110; row.add_child(l)
		var sl := HSlider.new(); sl.min_value = 0; sl.max_value = 1; sl.step = 0.05; sl.value = prefs.data[k[0]]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sl.custom_minimum_size.y = 45
		sl.value_changed.connect(func(v): prefs.data[k[0]] = v; prefs.apply(); prefs.save())
		row.add_child(sl); box.add_child(row)
	var q := OptionButton.new(); q.add_item("Đồ họa: Cao"); q.add_item("Đồ họa: Thấp (máy yếu)")
	q.selected = 1 if prefs.quality() == "thap" else 0
	q.item_selected.connect(func(i): prefs.set_quality("thap" if i == 1 else "cao"))
	box.add_child(q)
	var info := Style.label("", 16)
	info.text = "%s\nLàng Ta bản %s. Dữ liệu chơi chỉ lưu trên máy này, không gửi đi đâu." % [CREDITS, prefs.VERSION]
	box.add_child(info)
	var bug := TextEdit.new(); bug.placeholder_text = "Bạn gặp lỗi gì? Đang làm gì thì bị?"; bug.custom_minimum_size.y = 90; bug.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.add_child(bug)
	var row2 := HFlowContainer.new()
	row2.add_child(Style.button("Chép thông tin lỗi", func(): DisplayServer.clipboard_set(prefs.report(bug.text)); _toast("Đã chép, dán vào tin nhắn gửi nhóm làm game")))
	row2.add_child(Style.button("Gửi lên GitHub", func(): OS.shell_open("https://github.com/hoangvinh1601/lang-ta-godot/issues/new?title=%s&body=%s" % [("Báo lỗi: " + bug.text.left(60)).uri_encode(), prefs.report(bug.text).uri_encode()])))
	box.add_child(Style.label("Báo lỗi trên GitHub thì ai cũng đọc được, đừng ghi tên thật hay số điện thoại.", 16))
	box.add_child(row2)
	var wipe := Style.button("Xoá dữ liệu trên máy này", func(): pass); box.add_child(wipe)
	var sure := HFlowContainer.new(); sure.visible = false; box.add_child(sure)
	var ask := func(on: bool) -> void: wipe.visible = not on; sure.visible = on
	wipe.pressed.connect(ask.bind(true)); sure.add_child(Style.button("Thôi, giữ lại", ask.bind(false), true))
	sure.add_child(Style.button("Xoá hết nhân vật, xu, đồ đạc", func(): Store.wipe(); village_screen.free(); village_screen = null; player_name = Avatar.DEFAULT.name; ask.call(false); _toast("Đã xoá cài đặt và dữ liệu chơi")))


## Tạo nhân vật: the same choices as the web build; Xong goes back to the village wearing the new look.
func creator() -> void:
	var c := Creator.new(); c.closed.connect(village); c.done.connect(func(av): player_name = av.name; village()); _swap(c)


func _online(hello: Dictionary) -> void:
	stop_session()
	var s := OnlineSession.new(server_url, hello)
	session = s
	s.failed.connect(_toast)
	s.room_changed.connect(func(room):
		var game: String = room.config.get("game", "caro")
		if game != "caro": # the other games have no online screen in this build yet
			stop_session(); ways("caro"); _toast("Phòng này chơi %s. Bản này chưa chơi trò đó qua mạng được, vào bằng bản web nhé." % Modes.GAMES.get(game, {"name": "trò khác"}).name)
		elif not room.started: _lobby(s, room)
		elif not screen is MatchScreen: play(s))


func _lobby(s, room: Dictionary) -> void:
	var box := _page("Phòng " + str(room.room), func(): stop_session(); ways("caro"))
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
## The game as picked, against the computer; "Chơi lại" starts the same once more.
## The first match of Kéo co on this machine is only its beat, whatever level is picked; its card offers that match again later (practice).
func start(practice := false) -> void:
	var config := Modes.make_config(pick.merged({"first": practice or pick.game == "keo-co" and Store.read("keo-co") == null}, true))
	match Modes.GAMES[pick.game].kind:
		"match": play(LocalSession.new(config, player_name))
		"board": _game(BoardScreen.new(config, player_name, pick.paper, village_node))
		"action": _game(YardScreen.new(config, player_name, village_node))


func play(s) -> void:
	session = s; _game(MatchScreen.new(s, village_node))


func _game(g: Control) -> void:
	_swap(g); g.left.connect(village); g.finished.connect(_reward); g.again.connect(start); g.practice.connect(start.bind(true))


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


## A finished game counts for today's goals, and a win pays 5 xu, as on the web build.
func _reward(won: bool) -> void:
	if pick.game == "keo-co": Store.write("keo-co", 1)
	prefs.sfx("coin" if won else "drop", 0.6); village_screen.hud.played = "won" if won else "lost"
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Life.DATA)); var l := Life.load_life(D); Life.match_done(D, l, won); Life.save(l)


func stop_session() -> void:
	if session: session.close()
	session = null


func _toast(msg: String) -> void:
	var l := Style.chip(msg); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = minf(440.0, get_viewport().get_visible_rect().size.x - 24); l.theme = Style.theme(); l.z_index = 9
	Style.pin(l, ui, Control.PRESET_CENTER_BOTTOM); l.create_tween().tween_callback(l.queue_free).set_delay(3.5)
