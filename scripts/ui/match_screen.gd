extends "res://scripts/ui/game_screen.gd"
## One Caro match on screen: the paper board, or the yard of the đối kháng styles with its small map, stick and buttons.
## The session (on this device or online) is updated by main.gd; here it is shown and steered.

const BoardView := preload("res://scripts/render/board_view.gd")
const ArenaView := preload("res://scripts/render/arena_view.gd")

## A press that does nothing says why.
const NO := {"empty-hands": "Tay chưa cầm gì: chạy tới món đồ màu %s để nhặt", "off-board": "Bước vào trong bàn rồi mới đặt được", "cell-taken": "Ô này có quân rồi, bước sang ô trống", "not-your-turn": "Chưa tới lượt bạn, cứ cầm sẵn trên tay", "no-one": "Chưa có ai đứng đủ gần để xô"}

var session
var me := {}
var arena: Node3D ## the yard, or null on the paper board
var board: Control ## the paper board, or the small map in the yard
var stick: Control
var _village: Node3D
var _finished := false
var _doing: BoxContainer ## the yard's buttons


func _init(s, village: Node3D) -> void:
	super(); session = s; _village = village


func _ready() -> void:
	var config: Dictionary = session.config()
	board = BoardView.new()
	if Modes.STYLES[config.style].arena: _yard(config); return
	var paper := ColorRect.new(); paper.color = Style.PAPER; add_child(paper); paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	open_hud(); stage.add_child(board); board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10); board.cell_tapped.connect(_tap)


func _yard(config: Dictionary) -> void:
	arena = ArenaView.new(); add_child(arena); arena.build(config.boardSize, _village); open_hud()
	board.mini = true; board.mouse_filter = Control.MOUSE_FILTER_IGNORE; board.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; head.add_child(board)
	stick = Joystick.new(); Style.pin(stick, self, Control.PRESET_BOTTOM_LEFT, 24)
	_doing = BoxContainer.new(); _doing.alignment = BoxContainer.ALIGNMENT_END; _doing.add_theme_constant_override("separation", 10); Style.pin(_doing, self, Control.PRESET_BOTTOM_RIGHT, 20)
	_doing.add_child(Style.button("Góc nhìn", _turn_view))
	if config.style == "team": _doing.add_child(Keys.tell(Style.button("", session.shove), "Xô (F)")) # team play: knock the piece out of an opponent's hands
	var drop := Style.button("Đặt quân", func(): session.place(), true); drop.custom_minimum_size = Vector2(130, 84); _doing.add_child(drop)
	resized.connect(_shape); _shape()


## A small map in the corner; on a phone held upright the buttons stand under each other.
func _shape() -> void: board.custom_minimum_size = Vector2.ONE * (110.0 if minf(size.x, size.y) < 600 else 150.0); _doing.vertical = Fit.narrow(self)


func _turn_view() -> void:
	arena.first_person = not arena.first_person


func _tap(cell: int) -> void:
	var s: Dictionary = session.state()
	if s.is_empty() or s.over or me.is_empty(): return
	if int(s.turn) == int(me.team) and int(s.board[cell]) == 0: tell(""); session.place(cell)
	else: board.refuse(); tell("Ô này có quân rồi, chọn ô trống" if int(s.turn) == int(me.team) else "Chờ đội kia đi xong")


func _process(dt: float) -> void:
	var s: Dictionary = session.state()
	if s.is_empty(): return
	var first := me.is_empty()
	for p in s.players:
		if p.id == session.me: me = p
	if arena:
		if first and not me.is_empty(): arena.yaw = PI if int(me.team) == 1 else 0.0
		_steer(dt); arena.under = (stage.offset_top + stage.offset_bottom) / size.y
		arena.draw(s, session.me, dt)
	board.show_state(s, session.me)
	_chips(s)
	for e in session.events():
		if e.type == "no" and e.player == session.me and e.why in NO: say(NO[e.why].replace("%s", Modes.TEAM_NAMES[int(me.team)]))
		if e.type == "timeout": say("Hết giờ, %s mất lượt" % ("bạn" if int(e.team) == int(me.get("team", 0)) else "đội " + Modes.TEAM_NAMES[int(e.team)]))
	if s.over and not _finished:
		_finished = true; over(s, not me.is_empty() and int(me.team) == int(s.winner), s.players)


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
	status.text = "Lượt đội %s%s%s" % [Modes.TEAM_NAMES[t], " (bạn)" if mine else "", " · %ds" % ceili(s.turnLeft) if s.turnLeft > 0 else ""]
	status.add_theme_color_override("font_color", Modes.TEAM_COLORS[t]); status.visible = not s.over; hint.visible = not s.over
	if not arena: guide(HowTo.HINT.caro)
	elif not me.is_empty(): hint.text = "Đang cầm: " + Modes.item_name(me.carry) if me.carry != "" else "Đi tìm đồ màu " + Modes.TEAM_NAMES[int(me.team)]


func can_repeat() -> bool: return not session.online()
func ended() -> void: if arena: for c in [_doing, stick, board]: c.visible = false
