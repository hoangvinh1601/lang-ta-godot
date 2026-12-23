extends Node
## Screens: home (3 styles) -> game list -> setup (PK, team size, level, online) -> lobby -> play.
## UI is built in code so every screen lives in one readable place.
## Smoke run: godot --headless --path . -- --smoke

const Modes := preload("res://scripts/core/modes.gd")
const LocalSession := preload("res://scripts/game/local_session.gd")
const OnlineSession := preload("res://scripts/net/online_session.gd")
const BoardView := preload("res://scripts/render/board_view.gd")
const ArenaView := preload("res://scripts/render/arena_view.gd")
const Joystick := preload("res://scripts/ui/joystick.gd")
const Style := preload("res://scripts/ui/style.gd")
const VillageView := preload("res://scripts/village/village_view.gd")
const PrefsScript := preload("res://scripts/ui/prefs.gd")
const Minimap := preload("res://scripts/village/minimap.gd")
const FolkBoard := preload("res://scripts/render/folk_board.gd")
const ActionView := preload("res://scripts/render/action_view.gd")
const Creator := preload("res://scripts/ui/creator.gd")
const TugView := preload("res://scripts/render/tug_view.gd")
const VillageUI := preload("res://scripts/village/village_ui.gd")
const Life := preload("res://scripts/village/life.gd")
const CREDITS := "Mô hình: Kenney, Quaternius (CC0), Polygon World Vietnam; nón lá, ấm trà, gáo dừa, guốc: Tripo AI (tripo3d.ai, CC BY 4.0, đã sửa màu). Bề mặt, trời: Poly Haven (CC0). Nhạc: Pixabay. Âm thanh: Kenney (CC0). Chữ: Nunito (OFL). Godot Engine (MIT, godotengine.org/license)."

const GAMES := [
	{"id": "caro", "name": "Caro", "ready": true},
	{"id": "o-an-quan", "name": "Ô ăn quan", "ready": true, "board": true},
	{"id": "co-ganh", "name": "Cờ gánh", "ready": true, "board": true},
	{"id": "nhay-day", "name": "Nhảy dây", "ready": true, "action": true},
	{"id": "keo-co", "name": "Kéo co", "ready": true, "action": true},
	{"id": "nem-con", "name": "Ném còn", "ready": true, "action": true},
]
const DEFAULT_SERVER := "ws://localhost:8787"

var pick := {"style": "classic", "pk": "solo", "teamSize": 2, "level": 1}
var player_name := "Bạn"
var server_url := OS.get_environment("LANGTA_SERVER") if OS.has_environment("LANGTA_SERVER") else DEFAULT_SERVER
var ui: CanvasLayer
var screen: Control
var session = null
var arena: Node3D
var board: Control
var mini: Control
var hud_turn: Label
var hud_carry: Label
var stick: Control
var me := {}
var _shown_result := false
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
	screen = c
	c.theme = Style.theme()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(c)


func _page(title: String, back: Callable) -> VBoxContainer:
	var root := Style.background()
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(-210, -260)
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
	q.selected = 1 if prefs.data.quality == "thap" else 0
	q.item_selected.connect(func(i): prefs.data.quality = "thap" if i == 1 else "cao"; prefs.apply(); prefs.save())
	box.add_child(q)
	var info := Label.new(); info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "%s\nLàng Ta bản %s. Dữ liệu chơi chỉ lưu trên máy này, không gửi đi đâu." % [CREDITS, prefs.VERSION]
	info.add_theme_font_size_override("font_size", 15); box.add_child(info)
	var bug := TextEdit.new(); bug.placeholder_text = "Bạn gặp lỗi gì? Đang làm gì thì bị?"; bug.custom_minimum_size.y = 70
	box.add_child(bug)
	var row2 := HBoxContainer.new()
	row2.add_child(Style.button("Chép thông tin lỗi", func(): DisplayServer.clipboard_set(prefs.report(bug.text)); _toast("Đã chép, dán vào tin nhắn gửi nhóm làm game")))
	row2.add_child(Style.button("Gửi lên GitHub", func(): OS.shell_open("https://github.com/hoangvinh1601/lang-ta-godot/issues/new?title=%s&body=%s" % [("Báo lỗi: " + bug.text.left(60)).uri_encode(), prefs.report(bug.text).uri_encode()])))
	box.add_child(row2)
	box.add_child(Style.button("Xoá dữ liệu trên máy này", func(): prefs.wipe(); _toast("Đã xoá cài đặt và dữ liệu chơi")))


var village_node: Node3D = null


## Dạo làng: the same village as the web build. Back returns to the menu.
func village() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swap(root)
	if village_node:
		village_node.queue_free()
	village_node = VillageView.new(); village_node.prefs = prefs
	# the village draws straight onto the screen: a picture in between dulls the colours on the web renderer and costs a pass
	# PCs smooth edges with MSAA; the browser build skips it: it made no difference to speed there, but it doubles
	# the frame's video memory on laptops that share memory with the GPU (?msaa=1 turns it on to compare)
	if not OS.has_feature("web") or "msaa=1" in str(JavaScriptBridge.eval("location.search")): get_viewport().msaa_3d = Viewport.MSAA_2X
	root.add_child(village_node)
	var back := Style.button("Trò chơi", func(): village_node.queue_free(); village_node = null; home())
	var bar := HBoxContainer.new(); bar.position = Vector2(12, 12); root.add_child(bar)
	bar.add_child(back)
	var mus := Style.button(prefs.track_label(), func(): pass)
	mus.pressed.connect(func(): mus.text = prefs.next_track())
	bar.add_child(mus)
	bar.add_child(Style.button("Góc nhìn", func(): village_node.toggle_view()))
	bar.add_child(Style.button("Nhân vật", func(): village_node.queue_free(); village_node = null; creator()))
	bar.add_child(Style.button("Cài đặt", func(): village_node.queue_free(); village_node = null; settings(village)))
	var hint := Label.new(); hint.text = "WASD hoặc phím mũi tên để đi, kéo chuột để xoay, phím V đổi góc nhìn"
	hint.add_theme_stylebox_override("normal", Style._box(Color(Style.PAPER, 0.9))); hint.add_theme_font_size_override("font_size", 17); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(hint); hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_left = 190; hint.offset_right = -190; hint.offset_top = -72; hint.offset_bottom = -24; hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.create_tween().tween_property(hint, "modulate:a", 0.0, 1.0).set_delay(12.0) # long enough to read, then out of the way
	var st := Joystick.new(); root.add_child(st)
	st.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); st.position = Vector2(24, -154)
	village_node.stick = st
	var mm := Minimap.new(); mm.view = village_node; root.add_child(mm)
	var hud := VillageUI.new(); hud.view = village_node; hud.prefs = prefs; root.add_child(hud)
	hud.play_game.connect(func(g):
		if g in ["o-an-quan", "co-ganh"]: village_node.queue_free(); village_node = null; folk(g, 1)
		elif g in ACTION_NAMES: village_node.queue_free(); village_node = null; action_pick(g)
		elif g == "caro": village_node.queue_free(); village_node = null; pick.style = "classic"; setup()
		else: _toast("Trò này sắp có trên bản Godot, bản web đã chơi được"))


## Tạo nhân vật: the same choices as the web build; Xong goes back to the village wearing the new look.
func creator() -> void:
	var c := Creator.new(); c.set_anchors_preset(Control.PRESET_FULL_RECT); _swap(c)
	var back := Style.button("‹ Về làng", village); back.position = Vector2(12, 12); c.add_child(back)
	c.done.connect(func(_a): village())


func games() -> void:
	var box := _page(Modes.STYLES[pick.style].name, home)
	var grid := GridContainer.new()
	grid.columns = 2
	for g in GAMES:
		var id: String = g.id
		var b := Style.button(g.name if g.get("ready") else g.name + "\nSắp có", (func(): folk_pick(id)) if g.get("board") else ((func(): action_pick(id)) if g.get("action") else setup), true)
		b.disabled = not g.get("ready", false)
		b.custom_minimum_size = Vector2(200, 120)
		grid.add_child(b)
	box.add_child(grid)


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
	_segment(box, "Cách tính điểm", "pk", [["solo", Modes.PK.solo], ["team", Modes.PK.team]])
	if pick.style == "team":
		_segment(box, "Số người mỗi đội", "teamSize", [[2, "2 vs 2"], [3, "3 vs 3"], [4, "4 vs 4"]])
	_segment(box, "Máy chơi", "level", [[1, "Dễ"], [2, "Khó"]])
	var name_in := Style.field(player_name, "Tên của bạn")
	name_in.text_changed.connect(func(t): player_name = t.strip_edges() if t.strip_edges() != "" else "Bạn")
	box.add_child(name_in)
	box.add_child(Style.button("Chơi với máy", func(): play(LocalSession.new(Modes.make_config(pick), player_name)), true))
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
		if room.started:
			if not arena and not board:
				play(s)
			return
		_lobby(s, room))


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
	_clear_play()
	session = s
	_shown_result = false
	me = {}
	var config: Dictionary = s.room.config if s is OnlineSession else s.g.match.config
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_swap(root)
	var top := HBoxContainer.new()
	top.position = Vector2(12, 12)
	top.add_child(Style.button("‹", func(): stop_session(); home()))
	hud_turn = Style.chip()
	hud_carry = Style.chip()
	top.add_child(hud_turn)
	top.add_child(hud_carry)
	if Modes.STYLES[config.style].arena:
		arena = ArenaView.new()
		add_child(arena)
		arena.build(config.boardSize)
		mini = BoardView.new()
		mini.mini = true
		mini.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		mini.custom_minimum_size = Vector2(150, 150)
		mini.position = Vector2(-162, 12)
		mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(mini)
		stick = Joystick.new()
		stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		stick.position = Vector2(24, -154)
		root.add_child(stick)
		var actions := HBoxContainer.new()
		actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		actions.position = Vector2(-300, -110)
		actions.add_child(Style.button("Góc nhìn", func(): arena.first_person = not arena.first_person))
		var drop := Style.button("Đặt quân", func(): session.place(), true)
		drop.custom_minimum_size = Vector2(140, 90)
		actions.add_child(drop)
		if config.style == "team": # team play: knock the piece out of an opponent's hands
			actions.add_child(Style.button("Xô (F)", func(): session.shove()))
			actions.position.x -= 100
		root.add_child(actions)
	else:
		root.add_child(Style.background()); root.get_child(-1).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		board = BoardView.new()
		board.set_anchors_preset(Control.PRESET_FULL_RECT)
		board.offset_top = 70
		board.offset_bottom = -10
		board.cell_tapped.connect(_classic_tap)
		root.add_child(board)
	root.add_child(top)


func _classic_tap(cell: int) -> void:
	var s: Dictionary = session.state()
	if s.is_empty() or s.over or me.is_empty() or int(s.turn) != int(me.team) or int(s.board[cell]) != 0:
		return
	session.place(cell)


func _process(dt: float) -> void:
	if session == null:
		return
	session.update(dt)
	if not arena and not board:
		return
	var s: Dictionary = session.state()
	if s.is_empty():
		return
	var first := me.is_empty()
	for p in s.players:
		if p.id == session.me:
			me = p
	if arena:
		if first and not me.is_empty():
			arena.yaw = PI if int(me.team) == 1 else 0.0
		_steer(dt)
		arena.draw(s, session.me, dt)
		mini.show_state(s, session.me)
	else:
		board.show_state(s, session.me)
	_hud(s)
	session.events()
	if s.over and not _shown_result:
		_shown_result = true
		_result(s)
	if _smoke >= 0:
		_smoke += 1
		if _smoke == 1800 or s.over:
			var placed := 0
			for v in s.board: # Array locally, String from the server
				placed += 1 if int(v) != 0 else 0
			print("smoke ok: %d moves, over=%s" % [placed, s.over])
			get_tree().quit(0)


func _steer(dt: float) -> void:
	if Input.is_key_pressed(KEY_Q): arena.yaw += dt * 2.2
	if Input.is_key_pressed(KEY_E): arena.yaw -= dt * 2.2
	var fwd: float = (1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0) - stick.value.y
	var side: float = (1.0 if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) else 0.0) + stick.value.x
	var fx := sin(arena.yaw)
	var fz := cos(arena.yaw) # right = (-fz, fx)
	session.move(fx * fwd - fz * side, fz * fwd + fx * side)


func _unhandled_input(event: InputEvent) -> void:
	if not arena:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE: session.place()
		if event.keycode == KEY_F: session.shove()
		if event.keycode == KEY_V: arena.first_person = not arena.first_person
	if event is InputEventScreenDrag:
		arena.yaw -= event.relative.x * 0.008


func _hud(s: Dictionary) -> void:
	var t := int(s.turn)
	var mine := not me.is_empty() and int(me.team) == t
	hud_turn.text = "" if s.over else "Lượt đội %s%s%s" % [Modes.TEAM_NAMES[t], " (bạn)" if mine else "", " · %ds" % ceili(s.turnLeft) if s.turnLeft > 0 else ""]
	hud_turn.add_theme_color_override("font_color", Modes.TEAM_COLORS[t])
	if arena and not me.is_empty():
		hud_carry.text = "Đang cầm: " + Modes.item_name(me.carry) if me.carry != "" else "Đi tìm đồ màu " + Modes.TEAM_NAMES[int(me.team)]
	hud_carry.visible = arena != null


func _result(s: Dictionary) -> void:
	var w := int(s.winner)
	var title := "Hòa rồi!" if w == 0 else ("Đội bạn thắng!" if not me.is_empty() and int(me.team) == w else "Đội %s thắng" % Modes.TEAM_NAMES[w])
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-180, -150)
	panel.custom_minimum_size = Vector2(360, 0)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var h := Label.new()
	h.text = title
	h.add_theme_font_size_override("font_size", 28)
	box.add_child(h)
	var ps: Array = s.players.duplicate()
	ps.sort_custom(func(a, b): return a.points > b.points)
	for p in ps:
		var l := Label.new()
		l.text = "%s%s: %d điểm" % [p.name, " (máy)" if p.bot else "", p.points]
		l.add_theme_color_override("font_color", Modes.TEAM_COLORS[int(p.team)])
		box.add_child(l)
	if not (session is OnlineSession):
		var cfg: Dictionary = session.g.match.config
		box.add_child(Style.button("Chơi lại", func(): play(LocalSession.new(cfg, player_name)), true))
	box.add_child(Style.button("Về làng", func(): stop_session(); home()))
	screen.add_child(panel)


func _clear_play() -> void:
	if arena:
		arena.queue_free()
	arena = null
	board = null
	mini = null


## Ô ăn quan, Cờ gánh: one on one with the computer, easy or hard.
func folk_pick(game: String) -> void:
	var name := "Ô ăn quan" if game == "o-an-quan" else "Cờ gánh"
	var box := _page(name, games)
	var how := Label.new(); how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.text = "Chạm một ô của bạn rồi chọn rải sang trái hay phải. Ăn ô trống kế tiếp, quan to được 10 điểm." if game == "o-an-quan" else "Chạm quân xanh của bạn rồi chạm điểm sáng bên cạnh. Đứng giữa hai quân đỏ thì gánh được cả hai; vây kín thì ăn cả nhóm."
	box.add_child(how)
	box.add_child(Style.button("Chơi với máy · Dễ", func(): folk(game, 1), true))
	box.add_child(Style.button("Chơi với máy · Khó", func(): folk(game, 2), true))


## Kéo co, Ném còn, Nhảy dây: you and computer teammates against a computer side.
const ACTION_NAMES := {"keo-co": "Kéo co", "nem-con": "Ném còn", "nhay-day": "Nhảy dây"}
var action_node: Node3D = null

func action_pick(game: String) -> void:
	var box := _page(ACTION_NAMES[game], games)
	var lvs := [1, 2, 3] if game == "keo-co" else [1, 2]
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size = Vector2(420, 520); box.add_child(scroll)
	var col := VBoxContainer.new(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(col)
	for n in [1, 2, 3, 4]:
		for lv in lvs:
			var label := ("Một chọi một" if n == 1 else "Đội %d người" % n) + (" · Dễ" if lv == 1 else (" · Khó" if lv == lvs.back() else " · Vừa"))
			col.add_child(Style.button(label, func(): action(game, n, lv), lv == 1))


func action(game: String, per_side: int, level: int) -> void:
	var root := Control.new(); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; _swap(root)
	if action_node: action_node.queue_free()
	action_node = (TugView if game == "keo-co" else ActionView).new(); action_node.game = game; action_node.per_side = per_side; action_node.level = level; action_node.prefs = prefs
	add_child(action_node)
	var back := Style.button("‹ Về", func(): action_node.queue_free(); action_node = null; action_pick(game)); back.position = Vector2(12, 12); root.add_child(back)
	action_node.done.connect(func(w, t):
		prefs.sfx("coin" if w == 1 else "drop", 0.6); _village_reward(w == 1)
		var again := Style.button("Chơi lại", func(): action(game, per_side, level), true)
		again.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); again.position = Vector2(-80, -240); root.add_child(again))


func folk(game: String, level: int) -> void:
	var root := Style.background(); _swap(root)
	var fb := FolkBoard.new(); fb.game = game; fb.level = level
	var top := HBoxContainer.new(); top.position = Vector2(12, 12)
	top.add_child(Style.button("‹ Về", func(): folk_pick(game)))
	var st := Style.chip(); top.add_child(st)
	fb.status.connect(func(t): st.text = t)
	fb.done.connect(func(w, t):
		prefs.sfx("coin" if w == 1 else "drop", 0.6)
		_village_reward(w == 1)
		var again := Style.button("Chơi lại", func(): folk(game, level), true)
		again.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); again.position = Vector2(-80, -90); root.add_child(again))
	root.add_child(fb); root.add_child(top)


## A finished game counts for today's goals, and a win pays 5 xu, as on the web build.
func _village_reward(won: bool) -> void:
	var D = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/village.json"))
	var l := Life.load_life(D)
	if won: l.xu += 5
	Life.progress(D, l, "game")
	Life.save(l)


func stop_session() -> void:
	if session:
		session.close()
	session = null
	_clear_play()


func _toast(msg: String) -> void:
	var l := Style.chip()
	l.text = msg
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.position = Vector2(-200, -60)
	ui.add_child(l)
	get_tree().create_timer(3.5).timeout.connect(l.queue_free)
