extends "res://scripts/ui/game_screen.gd"
## Ô ăn quan or Cờ gánh against the computer, on the 3D board your hand plays on or on the paper one.

const Turn := preload("res://scripts/game/turn_game.gd")
const FlatBoard := preload("res://scripts/render/flat_board.gd")
const HandBoard := preload("res://scripts/render/hand_board.gd")

var g := {}
var board: Node
var flat := false
var _move := {}
var _ended := false


func _init(config: Dictionary, player_name: String, on_paper: bool, village: Node3D) -> void:
	super(); flat = on_paper; outdoors = not flat; board = FlatBoard.new() if flat else HandBoard.new(); if not flat: board.village = village
	g = Turn.create(config, [{"id": "me", "name": player_name, "team": 1}])


func before() -> void:
	if not flat: board.game = g.game; board.players()


func _ready() -> void:
	if flat:
		var paper := ColorRect.new(); paper.color = Style.PAPER; add_child(paper); paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		open_hud(); stage.add_child(board)
	else: board.hud = self; add_child(board); open_hud(); walk_about(board, true)
	board.moved.connect(func(m): _move = m)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if not board.busy(): Turn.step(g, dt, _move); _move = {} # the computer waits until your move has been shown
	board.show_state(g, 1, dt)
	for e in g.events: if e.type == "refill": say("Hàng của %s hết sỏi: lấy 5 điểm rải lại mỗi ô 1 viên" % ("bạn" if e.team == 1 else "máy"))
	g.events.clear()
	var busy: bool = board.busy(); var who: int = g.last.team if busy else g.turn; var mine := who == 1; var lies: Dictionary = board.shown() # the board as you see it: the rules are ahead of the hands
	status.text = "%s · %d và %d %s" % [("Bạn đang %s" if mine else "Máy đang %s") % ("rải sỏi" if g.game == "o-an-quan" else "đi") if busy else "Lượt của bạn" if mine else "Lượt của máy", Turn.points(g.game, lies, 1), Turn.points(g.game, lies, 2), unit()]
	status.visible = busy or not g.over; status.add_theme_color_override("font_color", Modes.TEAM_COLORS[who])
	hint.text = "Chạm để xem nhanh" if busy else HowTo.HINT[g.game] if flat else tip( board.tip if board.tip != "" else HowTo.HINT_3D[g.game] if mine else "")
	if not _ended: hint.visible = busy or not g.over
	if g.over and not busy and not _ended: _ended = true; over(g, g.winner == 1, g.players, unit())


func unit() -> String: return "điểm" if g.game == "o-an-quan" else "quân"
