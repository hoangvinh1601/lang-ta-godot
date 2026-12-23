extends Control
## One Caro match on screen: the paper board, or the yard of the đối kháng styles with its small map, stick and buttons.
## The session (on this device or online) is updated by main.gd; here it is shown and steered.

const Modes := preload("res://scripts/core/modes.gd")
const BoardView := preload("res://scripts/render/board_view.gd")
const ArenaView := preload("res://scripts/render/arena_view.gd")
const Joystick := preload("res://scripts/ui/joystick.gd")
const Style := preload("res://scripts/ui/style.gd")

signal left ## back to the menu
signal finished(won: bool)
signal again ## the same match once more (only on this device)

var session
var me := {}
var arena: Node3D ## the yard, or null on the paper board
var board: Control ## the paper board, or the small map in the yard
var stick: Control
var turn_chip: Label
var carry_chip: Label
var _finished := false


func _init(s) -> void:
	session = s; mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var config: Dictionary = session.config()
	board = BoardView.new()
	if Modes.STYLES[config.style].arena: _yard(config)
	else:
		var paper := Style.background(); add_child(paper); paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		board.set_anchors_preset(Control.PRESET_FULL_RECT); board.offset_top = 70; board.offset_bottom = -10
		board.cell_tapped.connect(_tap)
		add_child(board)
	var top := HBoxContainer.new(); top.position = Vector2(12, 12); add_child(top)
	turn_chip = Style.chip(); carry_chip = Style.chip(); carry_chip.visible = arena != null
	top.add_child(Style.button("‹", left.emit)); top.add_child(turn_chip); top.add_child(carry_chip)


func _yard(config: Dictionary) -> void:
	arena = ArenaView.new(); add_child(arena); arena.build(config.boardSize)
	board.mini = true; board.custom_minimum_size = Vector2(150, 150); board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.set_anchors_preset(Control.PRESET_TOP_RIGHT); board.position = Vector2(-162, 12); add_child(board)
	stick = Joystick.new(); stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); stick.position = Vector2(24, -154); add_child(stick)
	var actions := HBoxContainer.new(); actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); actions.position = Vector2(-300, -110); add_child(actions)
	actions.add_child(Style.button("Góc nhìn", _turn_view))
	var drop := Style.button("Đặt quân", func(): session.place(), true); drop.custom_minimum_size = Vector2(140, 90); actions.add_child(drop)
	if config.style == "team": # team play: knock the piece out of an opponent's hands
		actions.add_child(Style.button("Xô (F)", session.shove)); actions.position.x -= 100


func _turn_view() -> void:
	arena.first_person = not arena.first_person


func _tap(cell: int) -> void:
	var s: Dictionary = session.state()
	if s.is_empty() or s.over or me.is_empty() or int(s.turn) != int(me.team) or int(s.board[cell]) != 0: return
	session.place(cell)


func _process(dt: float) -> void:
	var s: Dictionary = session.state()
	if s.is_empty(): return
	var first := me.is_empty()
	for p in s.players:
		if p.id == session.me: me = p
	if arena:
		if first and not me.is_empty(): arena.yaw = PI if int(me.team) == 1 else 0.0
		_steer(dt)
		arena.draw(s, session.me, dt)
	board.show_state(s, session.me)
	_chips(s)
	session.events()
	if s.over and not _finished:
		_finished = true; _result(s)


func _steer(dt: float) -> void:
	var held := func(a: Key, b: Key) -> float: return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0
	if Input.is_physical_key_pressed(KEY_Q): arena.yaw += dt * 2.2
	if Input.is_physical_key_pressed(KEY_E): arena.yaw -= dt * 2.2
	var fwd: float = held.call(KEY_W, KEY_UP) - held.call(KEY_S, KEY_DOWN) - stick.value.y
	var side: float = held.call(KEY_D, KEY_RIGHT) - held.call(KEY_A, KEY_LEFT) + stick.value.x
	var fx := sin(arena.yaw); var fz := cos(arena.yaw) # right = (-fz, fx)
	session.move(fx * fwd - fz * side, fz * fwd + fx * side)


func _unhandled_input(event: InputEvent) -> void:
	if not arena: return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: session.place()
			KEY_F: session.shove()
			KEY_V: _turn_view()
	if event is InputEventScreenDrag: arena.yaw -= event.relative.x * 0.008


func _chips(s: Dictionary) -> void:
	var t := int(s.turn); var mine := not me.is_empty() and int(me.team) == t
	turn_chip.text = "" if s.over else "Lượt đội %s%s%s" % [Modes.TEAM_NAMES[t], " (bạn)" if mine else "", " · %ds" % ceili(s.turnLeft) if s.turnLeft > 0 else ""]
	turn_chip.add_theme_color_override("font_color", Modes.TEAM_COLORS[t])
	if arena and not me.is_empty():
		carry_chip.text = "Đang cầm: " + Modes.item_name(me.carry) if me.carry != "" else "Đi tìm đồ màu " + Modes.TEAM_NAMES[int(me.team)]


func _result(s: Dictionary) -> void:
	var w := int(s.winner); var won: bool = not me.is_empty() and int(me.team) == w
	finished.emit(won)
	var panel := PanelContainer.new(); panel.custom_minimum_size = Vector2(280, 0); add_child(panel) # beside the board: the winning row stays in view
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN; panel.grow_vertical = Control.GROW_DIRECTION_BOTH; panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	var box := VBoxContainer.new(); panel.add_child(box)
	var h := Label.new(); h.add_theme_font_size_override("font_size", 28); box.add_child(h)
	h.text = "Hòa rồi!" if w == 0 else ("Đội bạn thắng!" if won else "Đội %s thắng" % Modes.TEAM_NAMES[w])
	var ps: Array = s.players.duplicate(); ps.sort_custom(func(a, b): return a.points > b.points)
	for p in ps:
		var l := Label.new(); l.text = "%s%s: %d điểm" % [p.name, " (máy)" if p.bot else "", p.points]
		l.add_theme_color_override("font_color", Modes.TEAM_COLORS[int(p.team)]); box.add_child(l)
	if not session.online(): box.add_child(Style.button("Chơi lại", again.emit, true))
	box.add_child(Style.button("Về", left.emit))
