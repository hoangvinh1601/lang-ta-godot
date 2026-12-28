extends "res://scripts/ui/game_screen.gd"
## Kéo co, Ném còn or Nhảy dây: you and computer teammates against a computer side, in a yard.

const Match := preload("res://scripts/core/match_state.gd")
const ActionView := preload("res://scripts/render/action_view.gd")
const TugView := preload("res://scripts/render/tug_view.gd")

var yard: Node3D
var _config: Dictionary
var _name: String


func _init(config: Dictionary, player_name: String, village: Node3D) -> void:
	super(); outdoors = true; _config = config; _name = player_name
	yard = (TugView if config.game == "keo-co" else ActionView).new(); yard.game = config.game; yard.per_side = config.teamSize; yard.level = config.level; yard.first = config.first; yard.village = village; yard.hud = self


func before() -> void: yard.players()


func _ready() -> void:
	open_hud(); add_child(yard); move_child(yard, 0); walk_about(yard, false); yard.strolling.connect(func(): hint.text = tip(HowTo.HINT[yard.game]); hint.visible = not yard.g.over)
	yard.done.connect(func(): over(yard.g, yard.g.winner == 1, _players(), "" if yard.game == "keo-co" and _config.teamSize == 1 else "điểm"))


func thumb() -> bool: return true
func ended() -> void: yard.low.visible = false


## Names for the seats, and in PK theo team three points more for everybody of the side that won.
func _players() -> Array:
	var out: Array = Match.create(_config, [{"id": "me", "name": _name, "team": 1}]).players
	for i in out.size(): out[i].points = yard.g.players[i].points + (3 if _config.pk == "team" and out[i].team == yard.g.winner else 0)
	return out
