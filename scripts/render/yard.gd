extends Node3D
## What the games out in the village share: the place they are played at, the how-to card that holds the clock, the players in
## team colours (you in your own look, on a yellow ring), the people round it, your walk about it while the game does without
## you (game/playground.gd), the camera and the end of a game.

const Action := preload("res://scripts/games/action.gd")
const Clay := preload("res://scripts/render/clay.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Style := preload("res://scripts/render/style.gd")
const HowTo := preload("res://scripts/ui/howto.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Playground := preload("res://scripts/game/playground.gd")
const Walk := preload("res://scripts/game/walk.gd")
const Crowd := preload("res://scripts/render/crowd.gd")
const SAND := Color("#ffe1a2") # the green in front of the đình, as it looks in the sun
const SHIRT := {1: 0x2f80ed, 2: 0xeb4b3d}

## Where in the village each game is played: clear ground, with something of the village behind it.
const PLACE := {"nem-con": Vector3(3, 0, -13), "nhay-day": Vector3(3, 0, -14), "keo-co": Vector3(3, 0, -13), "o-an-quan": Vector3(12, 0, -14), "co-ganh": Vector3(12, 0, -14)}

signal done
signal strolling # loose or about has changed: the screen shows other buttons

var game := ""
var per_side := 1
var level := 1
var first := false # your first match of this game: only its main thing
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
	g = Action.create(game, per_side, level, first); for p in g.players: person(p)


func scene() -> void:
	position = PLACE[game]; cam = Camera3D.new(); cam.fov = 50; cam.near = 0.15; cam.far = 260; add_child(cam); cam.make_current()
	var P: Dictionary = village.data.PLAYGROUND; crowd = Crowd.new(village, P.FANS[game], P.STANDS[game]); add_child(crowd)


## The village behind it all, the people round it and you among them, each frame.
func round_it(dt: float) -> void:
	_dt = dt; _stroll(dt); village.around(position, dt, cam, crowd.ids); crowd.tick(dt, [4, 6, 9, 9][village._level()], cam, hud.stage.position.y, -hud.stage.offset_right)
	if (started or not low) and not busy(): for e in Playground.watch(_saw, g):
		crowd.cheer(e[0], e[1]); if e[0] == "won": for at in [Vector3(-3, 0.6, -2), Vector3(3, 0.6, -2), Vector3(0, 0.6, -4)]: village.burst.throw(position + at)


func busy() -> bool: return false ## a move is still being shown: nobody has seen how it ends


# --- off the game for a while ---------------------------------------------------------------------------------
var crowd: Crowd
var loose := false   # the game does without you just now
var about := false  # and you walk about
var up := false     # you want to get up, though no key or stick says where to
var stick: Control  # joystick.gd, put there by the screen
var yaw := PI
var _dt := 0.0; var _saw := {}; var _walk: Walk; var _since := 9.0; var _foot := 0.0; var _own: Node3D


func _stroll(dt: float) -> void:
	var ok: bool = (started or not low) and not g.is_empty() and Playground.at_large(g, "me")
	if ok != loose: loose = ok; strolling.emit()
	if not ok: up = false; home(); return
	var way: Vector2 = stick.way() if stick else Vector2.ZERO
	if not about:
		if (way.length() < 0.3 or keys_taken()) and not up: return
		up = false; about = true; yaw = PI; _since = 9.0; village.follow.reset(); _walk = village.walk # it stands still meanwhile
		var at: Vector3 = position + (people.me.position if people.has("me") else Vector3(village.data.PLAYGROUND.START[game][0], 0, village.data.PLAYGROUND.START[game][1])); _walk.put(at.x, at.z); _walk.me.ride = false; strolling.emit()
	_since += dt; var f := Vector2(sin(yaw), cos(yaw)); var to := f * -way.y + Vector2(-f.y, f.x) * way.x; var me := _walk.me
	me.sprint = Input.is_physical_key_pressed(KEY_SHIFT); Playground.roam(_walk, to.x, to.y, dt, village.t, game)
	var c: Node3D = people.me if people.has("me") else _own; c.visible = true; var v := _walk.velocity(); var pace := v.length(); var y: float = me.air if me.air != null else village.ground_y(me.x, me.z)
	c.position = Vector3(me.x, y, me.z) - position; c.set_meta("far", true)
	c.rotation = Vector3(0, lerp_angle(c.rotation.y, atan2(to.x, to.y), minf(1.0, dt * 12.0)) if to.length() > 0.05 else c.rotation.y, 0)
	var move := "jump" if me.air != null else "idle" if pace < 0.3 else "sprint" if pace > 5.0 else "run"; Look.play(Look.player_of(c), move, 0.15, clampf(pace / (2.5 if move == "sprint" else 2.0), 0.8, 3.0) if move in ["run", "sprint"] else 1.0)
	_foot -= dt; if pace > 0.3 and me.air == null and _foot <= 0.0 and prefs: prefs.sfx("step", 0.25); _foot = 0.26 if me.sprint else 0.36
	crowd.greet(Vector2(c.position.x, c.position.z))
	var w := get_viewport().get_visible_rect().size; village.follow.wide = w.x / w.y; village.follow.cast = []; village.follow.people = [] if pace > 0.3 else village.folk.still(Vector3(me.x, y, me.z)) + crowd.standing(); village.follow.follow(Vector3(me.x, y, me.z), yaw, dt, v, _since, -1)
	cam.h_offset = 0.0; cam.v_offset = 0.0; cam.global_position = village.follow.spot; cam.look_at(village.follow.look, Vector3.UP); c.visible = not village.follow.close


## The game has another use for the arrow keys just now.
func keys_taken() -> bool: return false


## Back to your place: you walk there, and the picture shows the game again.
func home() -> void:
	if not about: return
	about = false; village.follow.reset(); _walk.put(village.pos.x, village.pos.z); if _own: _own.visible = false
	if people.has("me"): people.me.visible = true
	strolling.emit()


func jump() -> void: if about: _walk.me.hop = true


func _exit_tree() -> void: home() # you left from out there


## What a key or a drag means while you walk about; true when it was for that.
func on_foot(e: InputEvent) -> bool:
	if not about: return false
	if e is InputEventKey:
		if e.pressed and not e.echo and e.physical_keycode == KEY_SPACE: jump()
		if e.pressed and not e.echo and e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]: home()
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: yaw += village.follow.settle() - e.relative.x * 0.006; _since = 0.0
	return true


func _unhandled_input(e: InputEvent) -> void: if e is InputEventMouse: on_foot(e)


## Where the game wants somebody: they walk over there, and once there do what it says. lean: backwards.
func put(c: Node3D, at: Vector3, turn: float, move := "idle", lean := 0.0) -> void:
	if about and c == people.get("me"): return
	var way := Vector2(at.x - c.position.x, at.z - c.position.z); var d := way.length()
	if not c.has_meta("came") or d < 0.35 and not (c.get_meta("far", false) and d > 0.08): c.set_meta("came", true); c.set_meta("far", false); c.position = at; c.rotation = Vector3(-lean, turn, 0); anim(c, move); return
	way *= minf(1.0, 6.0 * _dt / d); c.set_meta("far", true); c.position = Vector3(c.position.x + way.x, 0, c.position.z + way.y); c.rotation = Vector3(0, atan2(way.x, way.y), 0); Look.play(Look.player_of(c), "sprint", 0.2, 2.4)


## The middle of everyone out here and half the width they take, from the brim of the hat to the feet, however they lean. Room once needed is kept,
## so the picture never pumps in and out (the web build's action3d.js, gather).
const BODY := [Vector3(-0.65, 1.9, 0), Vector3(0.65, 1.9, 0), Vector3(0, 1.9, -0.65), Vector3(0, 1.9, 0.65), Vector3.ZERO]
## How far they may lean from one frame to the next: there is room for it before it happens, the camera is slower than a fall.
func furthest(c: Node3D) -> Transform3D: return c.transform


var _mid := NAN; var _half := 0.0
func _gather() -> Array:
	var lo := INF; var hi := -INF; var front := -INF
	for c: Node3D in people.values():
		if c.get_meta("far", false): continue # on the way back to their place
		front = maxf(front, c.position.z)
		var at := furthest(c)
		for b: Vector3 in BODY: var x := (at * b).x; lo = minf(lo, x); hi = maxf(hi, x)
	if lo == INF: lo = _mid - _half; hi = _mid + _half; front = 0.0
	var ease := minf(1.0, get_process_delta_time() * 8.0); var want := (lo + hi) / 2.0
	if is_nan(_mid): _mid = want; ease = 1.0
	_mid += (want - _mid) * ease; _half += maxf(0.0, maxf(hi - _mid, _mid - lo) - _half) * ease
	return [Vector3(_mid - _half, 0, front), Vector3(_mid + _half, 0, front), Vector3(_mid - _half, 2, front), Vector3(_mid + _half, 2, front)]


## The camera stands at `from` looking at `to`, or as much further back as it takes for everyone and `more` to be in the part
## of the window that no words, buttons or result cover, whatever its shape (the web build's stage.aim). rise: the further back, the higher.
func aim(from: Vector3, to: Vector3, more: Array = [], rise := false) -> void:
	if about: return # it follows you
	var size := get_viewport().get_visible_rect().size; var tall := tan(deg_to_rad(cam.fov) / 2.0) * 0.96; var free: Rect2 = hud.stage.get_rect()
	var hands := at_hand()
	if hands and hands.visible: # in the corner of a low window, else along the bottom
		if hands.anchor_left == 1.0: free.end.x = minf(free.end.x, hands.position.x)
		else: free.end.y = minf(free.end.y, hands.position.y)
	if g.get("over", false) and stick and stick.visible and size.x > size.y: free = free.grow_side(SIDE_LEFT, minf(0.0, free.position.x - stick.get_global_rect().end.x)) # nobody stands behind the stick you are to take
	var wide := tall * maxf(0.1, free.size.x / size.y); var high := tall * maxf(0.1, free.size.y / size.y)
	if not people.is_empty(): more = more + _gather(); from.x += _mid; to.x += _mid
	var least := from.distance_to(to); var d := (from - to).normalized(); var at := (free.get_center() - size / 2.0) * Vector2(2, -2) * tall / size.y # the middle of what is free
	var far := _back(d, to, more, wide, high, at, least)
	if rise and wide < high and far > least: d.y *= far / least; d = d.normalized(); far = _back(d, to, more, wide, high, at, least)
	cam.position = to + d * far; cam.basis = Basis.looking_at(-d); cam.h_offset = -at.x * far; cam.v_offset = -at.y * far


func at_hand() -> Control: return low ## what you play with just now: nobody stands behind it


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
	low = VBoxContainer.new(); low.add_theme_constant_override("separation", 8); low.mouse_filter = Control.MOUSE_FILTER_IGNORE; Style.pin(low, hud, func(): return Control.PRESET_BOTTOM_RIGHT if hud.size.x > hud.size.y and hud.size.y < 520 else Control.PRESET_CENTER_BOTTOM)
	return low


## The card comes a frame after the yard.
func show_card() -> void:
	low.visible = false
	for i in 2: await get_tree().process_frame
	_card = HowTo.card(hud, game, func(): started = true, first, level, ["Ván tập: chỉ bấm nhịp", hud.practice.emit] if game == "keo-co" and not first else []); _card.tree_exited.connect(func(): low.visible = true)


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
		if p.id == "me": ringed(c)
	return people[p.id]


## You, among all the others, stand on a yellow ring.
func ringed(c: Node3D) -> void: var r := TorusMesh.new(); r.inner_radius = 0.62; r.outer_radius = 0.8; mesh(r, Clay.mat(Color("#ffd54a")), Vector3(0, 0.04, 0), c).scale.y = 0.1


func anim(c: Node3D, want: String) -> void:
	var ap := Look.player_of(c); if ap: Look.play(ap, want)


## True once, on the frame the game ends.
func just_ended() -> bool:
	if not g.over or _ended: return false
	_ended = true
	hud.status.text = "Hết ván"; done.emit()
	return true
