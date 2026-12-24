extends "res://scripts/ui/game_screen.gd"
## Ô ăn quan or Cờ gánh against the computer, on the 3D board your hand plays on or on the paper one.

const Turn := preload("res://scripts/game/turn_game.gd")
const FlatBoard := preload("res://scripts/render/flat_board.gd")
const HandBoard := preload("res://scripts/render/hand_board.gd")
const HowTo := preload("res://scripts/ui/howto.gd")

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
	else: board.hud = self; add_child(board); open_hud()
	board.moved.connect(func(m): _move = m)


func _process(dt: float) -> void:
	dt = minf(dt, 0.1)
	if not board.busy(): Turn.step(g, dt, _move); _move = {} # the computer waits until your move has been shown
	board.show_state(g, 1, dt)
	var mine: bool = g.turn == 1; var busy: bool = board.busy(); var counted := [Turn.points(g, 1), Turn.points(g, 2)]
	status.text = "" if g.over else "Lượt %s · %d và %d %s" % ["của bạn" if mine else "của máy", counted[0], counted[1], unit()]
	status.visible = not g.over; status.add_theme_color_override("font_color", Modes.TEAM_COLORS[g.turn])
	hint.text = "Chạm để xem nhanh" if busy else board.tip if not flat and board.tip != "" else HowTo.HINT[g.game] if flat else HowTo.HINT_3D[g.game]
	hint.visible = not g.over
	if g.over and not busy and not _ended: _ended = true; over(g.winner, g.winner == 1, g.players, unit())


func unit() -> String: return "điểm" if g.game == "o-an-quan" else "quân"
