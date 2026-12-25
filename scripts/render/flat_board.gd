extends Control
## The paper boards of Ô ăn quan and Cờ gánh: tap to move, and every move is shown slowly enough to follow.
## The same use as the 3D board (hand_board.gd): show_state(g, team, dt), busy(), moved(move).

const Folk := preload("res://scripts/render/folk2d.gd")
const Turn := preload("res://scripts/game/turn_game.gd")
const Style := preload("res://scripts/render/style.gd")
const STEP := {"pick": 0.7, "drop": 0.38, "eat": 1.1, "end": 1.0}

signal moved(move: Dictionary)

var g := {}
var team := 1
var sel := -1
var _steps: Array = [] # of a sowing, still to be shown
var _t := 0.0
var _seen := 0
var _fx := {}
var _ways := HBoxContainer.new() # which way the stones go


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for w in [[-1, "◀ Rải trái"], [1, "Rải phải ▶"]]: _ways.add_child(Style.button(w[1], func(): _play({"pit": sel, "dir": w[0]}), true))
	Style.pin(_ways, self, Control.PRESET_CENTER_BOTTOM); _ways.visible = false


func shown() -> Dictionary: return _steps[0].s if busy() else g.s
func busy() -> bool: return not _steps.is_empty()


func show_state(game: Dictionary, my_team: int, dt: float) -> void:
	g = game; team = my_team
	if g.move_no != _seen:
		_seen = g.move_no; var after: Dictionary = Turn.RULES[g.game].clone(g.last.before); var log := []
		Turn.play(g.game, after, g.last.team, g.last.move, log)
		_steps = log; _t = 0.0
		if g.game == "co-ganh": _fx = {"from": g.last.move.from, "to": g.last.move.to, "turned": Folk.turned(g.last.before, after), "left": 2.2}
	_t += dt
	if busy() and _t > STEP[_steps[0].k]: _steps.pop_front(); _t = 0.0
	if not _fx.is_empty():
		_fx.left -= dt
		if _fx.left <= 0.0: _fx = {}
	_ways.visible = g.game == "o-an-quan" and sel >= 0 and _mine()
	queue_redraw()


func _mine() -> bool: return not g.is_empty() and not g.over and g.turn == team and not busy()


func _play(move: Dictionary) -> void: sel = -1; moved.emit(move)


## Where the board is drawn: Cờ gánh in a square; Ô ăn quan is a strip across the window, with room for the points and the two buttons under it.
func _at() -> Rect2:
	var long: bool = g.game == "o-an-quan"
	var w := minf(minf(size.x - 28, 900.0), (size.y - 120) / 0.46) if long else minf(size.x - 28, size.y - 16)
	if not long: return Rect2((size.x - w) / 2, (size.y - w) / 2, w, w)
	var h := clampf(size.y - 220, w * 0.314, w * 0.63); return Rect2((size.x - w) / 2, (size.y - h) / 2 - 30, w, h) # taller squares on a phone held upright


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or g.is_empty(): return
	if busy(): _steps.clear(); return # a tap skips the replay
	if not _mine(): return
	if g.game == "o-an-quan":
		for i in Folk.Oaq.PITS[team]: if g.s.c[i] > 0 and Folk.pit(_at(), i).has_point(e.position): sel = i
		return
	for i in 25:
		if Folk.point(_at(), i).distance_to(e.position) > _at().size.x / 11.0: continue
		if g.s.b[i] == team: sel = i
		elif sel >= 0: _play({"from": sel, "to": i})
		return


func _draw() -> void:
	if g.is_empty(): return
	if g.game == "o-an-quan": Folk.oaq(self, g.s, _at(), _mine(), {"sel": sel, "step": _steps[0] if busy() else {}})
	else: Folk.ganh(self, g.s, _at(), {"sel": sel, "fx": _fx})
