extends Node3D
## What the yards of the real-time games share: the how-to card that holds the clock, the players in team
## colours (you in your own look, on a yellow ring), materials and the end of a game.

const Action := preload("res://scripts/games/action.gd")
const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Style := preload("res://scripts/ui/style.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
const SHIRT := {1: 0x2f80ed, 2: 0xeb4b3d}

signal done(winner: int, text: String)

var game := ""
var per_side := 1
var level := 1
var prefs: Node
var g := {}
var people := {}
var hud: Control
var status: Label
var started := false # the clock waits for Bắt đầu on the how-to card
var _card: PanelContainer
var _ended := false


func mat(c: Color, tex := "", tile := 4.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if tex != "":
		m.albedo_texture = load("res://assets/textures/ph/%s.jpg" % tex); m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE / tile
	return m


func mesh(shape: Mesh, m: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = shape; n.material_override = m; n.position = at; parent.add_child(n)
	return n


## The layer for buttons and texts; the game's status chip is already on it.
func add_hud() -> void:
	var layer := CanvasLayer.new(); add_child(layer)
	hud = Control.new(); hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.theme = Style.theme(); layer.add_child(hud)
	status = Style.chip(); status.position = Vector2(110, 14); hud.add_child(status)


func show_card() -> void:
	_card = HowTo.card(hud, game, func(): started = true)


## The space bar on the how-to card; false once the game runs.
func start_by_key() -> bool:
	if started: return false
	_card.queue_free(); started = true
	return true


func person(p: Dictionary) -> Node3D:
	if not people.has(p.id):
		var look := Avatar.load_saved() if p.id == "me" else {"outfit": "ba-ba", "shirt": SHIRT[p.team], "hat": "none", "variant": p.id.hash()}
		var c := Look.person(look); add_child(c); people[p.id] = c
		if p.id == "me":
			var r := TorusMesh.new(); r.inner_radius = 0.62; r.outer_radius = 0.8; mesh(r, mat(Color("#ffd54a")), Vector3(0, 0.04, 0), c).scale.y = 0.1
	return people[p.id]


func anim(c: Node3D, want: String) -> void:
	var ap := Look.player_of(c)
	if ap and ap.current_animation != want and ap.has_animation(want): ap.play(want, 0.2)


## True once, on the frame the game ends.
func just_ended() -> bool:
	if not g.over or _ended: return false
	_ended = true
	status.text = "Đội bạn thắng!" if g.winner == 1 else ("Đội kia thắng" if g.winner == 2 else "Hoà")
	done.emit(g.winner, status.text)
	return true
