extends Node3D
## What the games out in the village share: the place they are played at, the how-to card that holds the clock, the players in
## team colours (you in your own look, on a yellow ring), the camera and the end of a game.

const Action := preload("res://scripts/games/action.gd")
const Clay := preload("res://scripts/render/clay.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Style := preload("res://scripts/render/style.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
const SAND := Color("#ffe1a2") # the green in front of the đình, as it looks in the sun
const SHIRT := {1: 0x2f80ed, 2: 0xeb4b3d}

## Where in the village each game is played: clear ground, with something of the village behind it.
const PLACE := {"nem-con": Vector3(3, 0, -13), "nhay-day": Vector3(3, 0, -14), "keo-co": Vector3(3, 0, -13), "o-an-quan": Vector3(12, 0, -14), "co-ganh": Vector3(12, 0, -14)}

signal done

var game := ""
var per_side := 1
var level := 1
var village: Node3D # village_view.gd: it goes on round the game
var prefs: Node:
	get: return village.prefs
var g := {}
var people := {} ## everyone the game has put out here, whoever plays: the camera keeps them all in view
var cam: Camera3D
var hud: Control
var low: VBoxContainer
var started := false # the clock waits for Bắt đầu on the how-to card
var _card: PanelContainer
var _ended := false


## The game and everyone who plays it.
func players() -> void:
	g = Action.create(game, per_side, level); for p in g.players: person(p)


func scene() -> void:
	position = PLACE[game]; cam = Camera3D.new(); cam.fov = 50; cam.near = 0.15; cam.far = 260; add_child(cam); cam.make_current()


## The village behind it all, each frame.
func round_it(dt: float) -> void: village.around(position, dt)


## The middle of everyone out here and half the width they take, from the brim of the hat to the feet, however they lean. Room once needed is kept,
## so the picture never pumps in and out (the web build's action3d.js, gather).
const BODY := [Vector3(-0.65, 1.9, 0), Vector3(0.65, 1.9, 0), Vector3(0, 1.9, -0.65), Vector3(0, 1.9, 0.65), Vector3.ZERO]
## How far they may lean from one frame to the next: there is room for it before it happens, the camera is slower than a fall.
func furthest(c: Node3D) -> Transform3D: return c.transform


var _mid := NAN; var _half := 0.0
func _gather() -> Array:
	var lo := INF; var hi := -INF; var front := -INF
	for c: Node3D in people.values():
		front = maxf(front, c.position.z)
		var at := furthest(c)
		for b: Vector3 in BODY: var x := (at * b).x; lo = minf(lo, x); hi = maxf(hi, x)
	var ease := minf(1.0, get_process_delta_time() * 8.0); var want := (lo + hi) / 2.0
	if is_nan(_mid): _mid = want; ease = 1.0
	_mid += (want - _mid) * ease; _half += maxf(0.0, maxf(hi - _mid, _mid - lo) - _half) * ease
	return [Vector3(_mid - _half, 0, front), Vector3(_mid + _half, 0, front), Vector3(_mid - _half, 2, front), Vector3(_mid + _half, 2, front)]


## The camera stands at `from` looking at `to`, or as much further back as it takes for everyone and `more` to be in the part
## of the window that no words, buttons or result cover, whatever its shape (the web build's stage.aim). rise: the further back, the higher.
func aim(from: Vector3, to: Vector3, more: Array = [], rise := false) -> void:
	var size := get_viewport().get_visible_rect().size; var tall := tan(deg_to_rad(cam.fov) / 2.0) * 0.96; var free: Rect2 = hud.stage.get_rect()
	if low and low.visible: # in the corner of a low window, else along the bottom
		if low.anchor_left == 1.0: free.end.x = minf(free.end.x, low.position.x)
		else: free.end.y = minf(free.end.y, low.position.y)
	var wide := tall * maxf(0.1, free.size.x / size.y); var high := tall * maxf(0.1, free.size.y / size.y)
	if not people.is_empty(): more = more + _gather(); from.x += _mid; to.x += _mid
	var least := from.distance_to(to); var d := (from - to).normalized(); var at := (free.get_center() - size / 2.0) * Vector2(2, -2) * tall / size.y # the middle of what is free
	var far := _back(d, to, more, wide, high, at, least)
	if rise and wide < high and far > least: d.y *= far / least; d = d.normalized(); far = _back(d, to, more, wide, high, at, least)
	cam.position = to + d * far; cam.basis = Basis.looking_at(-d); cam.h_offset = -at.x * far; cam.v_offset = -at.y * far


func _back(d: Vector3, to: Vector3, points: Array, wide: float, high: float, at: Vector2, least: float) -> float:
	var side := Vector3(d.z, 0, -d.x).normalized(); var over := d.cross(side); var far := least
	for q: Vector3 in points: var p := q - to; var near := p.dot(d); far = maxf(far, near + maxf(absf(p.dot(side) + at.x * near) / wide, absf(p.dot(over) + at.y * near) / high))
	return far


func mesh(shape: Mesh, m: Material, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = shape; n.material_override = m; n.position = at; parent.add_child(n)
	return n


## The game's buttons in the middle at the bottom, one group under the other, or at your thumb on a phone on its side; hud is the screen the yard is shown on
## (game_screen.gd), with its line about whose turn it is and its line about what to do.
func buttons() -> VBoxContainer:
	low = VBoxContainer.new(); low.add_theme_constant_override("separation", 8); low.mouse_filter = Control.MOUSE_FILTER_IGNORE; var size := hud.get_viewport_rect().size; Style.pin(low, hud, Control.PRESET_BOTTOM_RIGHT if size.x > size.y and size.y < 520 else Control.PRESET_CENTER_BOTTOM)
	return low


## The card comes a frame after the yard.
func show_card() -> void:
	low.visible = false
	for i in 2: await get_tree().process_frame
	_card = HowTo.card(hud, game, func(): started = true); _card.tree_exited.connect(func(): low.visible = true)


## The space bar on the how-to card; false once the game runs.
func start_by_key() -> bool:
	if started: return false
	if _card: _card.queue_free(); started = true
	return true


func person(p: Dictionary) -> Node3D:
	if not people.has(p.id):
		var look := Avatar.load_saved() if p.id == "me" else {"outfit": "ba-ba", "shirt": SHIRT[p.team], "hat": "none", "variant": p.id.hash()}
		look.merge({"shirt": SHIRT[p.team], "team": true}, true)
		var c := Look.person(look, 3.0, Clay.mat()); add_child(c); Clay.blob(c); people[p.id] = c
		if p.id == "me":
			var r := TorusMesh.new(); r.inner_radius = 0.62; r.outer_radius = 0.8; mesh(r, Clay.mat(Color("#ffd54a")), Vector3(0, 0.04, 0), c).scale.y = 0.1
	return people[p.id]


func anim(c: Node3D, want: String) -> void:
	var ap := Look.player_of(c)
	if ap and ap.current_animation != want and ap.has_animation(want): ap.play(want, 0.2)


## True once, on the frame the game ends.
func just_ended() -> bool:
	if not g.over or _ended: return false
	_ended = true
	hud.status.text = "Hết ván"; done.emit()
	return true
