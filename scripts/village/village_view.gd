extends Node3D
## Dạo làng: the same village as the web build. Where things are, who lives here and what they do comes from
## assets/data/village.json. What is there has files of its own: world.gd (all that stands still), air.gd (sky, light, water),
## places.gd (what can be used), folk.gd (villagers), door.gd (rooms), follow_cam.gd (the camera). Here you walk about in it. Walk with WASD / arrows or the on-screen stick; drag to turn the camera.

const DATA := "res://assets/data/village.json"

var data := {}
const Walk := preload("res://scripts/game/walk.gd")
var walk: Walk       # where you can go and how fast (no drawing in there)
const Follow := preload("res://scripts/village/follow_cam.gd")
const Clay := preload("res://scripts/render/clay.gd")
const World := preload("res://scripts/village/world.gd")
const Door := preload("res://scripts/village/door.gd")
const Shade := preload("res://scripts/village/shade.gd")
const Extras := preload("res://scripts/village/extras.gd")
const Air := preload("res://scripts/village/air.gd")
const Places := preload("res://scripts/village/places.gd")
const Folk := preload("res://scripts/village/folk.gd")
const React := preload("res://scripts/game/react.gd")
const Beasts := preload("res://scripts/village/beasts.gd")
const Moments := preload("res://scripts/village/moments.gd")
const Drift := preload("res://scripts/village/drift.gd")
const Burst := preload("res://scripts/render/burst.gd")
var follow: Follow   # where the camera stands
var world: World     # ground, houses, plants
var shade: Shade     # their shadows, in the browser build
var door: Door       # which room you are in, if any
var air: Air         # sky, light, water
var places: Places   # what can be used
var folk: Folk       # the villagers
var beasts: Beasts   # the dog and the ducks
var moments: Moments # what the village does back to you
var drift: Drift     # boats, ducks on the river, egrets
var burst: Burst     # paper in the air for who has won
var open := false    # everything stands and is ready to play
const WarmUp := preload("res://scripts/village/warm_up.gd")
var _warm_up: WarmUp = null # draws one of every kind of surface while the village opens
var yard: Mesh # what stands round the Caro yard, put together once while the village opens
var player: Node3D
var _paint: ShaderMaterial # clay for people and animals
var anim: AnimationPlayer
var cam: Camera3D
var yaw := PI
var pos := Vector3.ZERO
var face := PI
var stick: Control = null
var prefs: Node = null
var _step := 0.0
var riding := false
var on_window: Array = [] # what lies on the picture: names keep clear of it
signal act_dropped
signal first_steps # you have walked a few metres: no need to be told how
var _walked := 0.0
var seated := ""        # "bed" or "swing" while sitting; E stands up
var seat_y := 0.0
var _splash := 0.0
var _seat: Dictionary = {}
var action_anim := "" # set while the player works (interact-right)
var _buffalo: Node3D = null
const EYE := 1.6
var awake := true: # you are in the village: not while the title is up
	set(on): awake = on; folk.tags = on
var first := false # first-person: eyes at head height, own body hidden; V key or the Góc nhìn button
var pitch := 0.0
var t := 0.0
var _drag := false
var _held := 9.0     # seconds since you last turned the view by hand
var _going := false
var _keep := NAN     # through a door the picture turns, your steps do not: the old direction, until you press another way
var _pressed := Vector2.ZERO


func _ready() -> void:
	Walk._late.clear(); Walk._waits.clear() # a new day
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	follow = Follow.new(data); door = Door.new(data); walk = Walk.new(data, door.earth); var react := React.new(data)
	# full = the PC build on Forward+ (Vulkan/D3D12): the browser build runs the light OpenGL renderer instead, where the
	# clay shader does its own light and nothing else needs a lamp
	var full := Clay.full()
	world = World.new(full); add_child(world)
	_paint = world.clay.duplicate(); _paint.set_shader_parameter("alive", true)
	if not full: shade = Shade.new(world); add_child(shade); world.others.append(_paint); _paint.set_shader_parameter("shade", shade.get_texture())
	air = Air.new(world, data, prefs); places = Places.new(world, door, data, _paint); folk = Folk.new(world, door, data, _paint)
	beasts = Beasts.new(world, door, data, react, _paint); moments = Moments.new(world, door, data, react, folk, _paint, prefs); moments.home = func() -> Dictionary: return home
	drift = Drift.new(world, _paint); walk.river = drift.river; burst = Burst.new(world.head.drift.paper); for o in [air, places, folk, beasts, moments, drift, burst]: add_child(o)
	player = folk.me; add_child(player); anim = Folk.Look.player_of(player)
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.15; cam.far = 260; add_child(cam)
	var over := CanvasLayer.new(); over.layer = -1; _blink = ColorRect.new(); _blink.color = Color("#2b1d13", 0.0); _blink.set_anchors_preset(Control.PRESET_FULL_RECT); _blink.mouse_filter = Control.MOUSE_FILTER_IGNORE; over.add_child(_blink); add_child(over)
	pos = Vector3(data.SPAWN.x, 0, data.SPAWN.z)
	for n in [world.clay, world.land, _paint]: n.set_shader_parameter("shadows", 0.0) # until the shade picture is there
	_stand_firm()


# --- what can be used ----------------------------------------------------------------------------
## In the dark blink on a threshold the whole village is put away and the room stands there alone, or the other way round.
var _room: Node3D; var _blink: ColorRect
func _go_through(left: int) -> void:
	if prefs: prefs.sfx("door", 0.25)
	if not first: _keep = yaw; yaw = door.facing(door.room if door.room >= 0 else left)
	if _room:
		remove_child(_room); if _room == _mine: _mine.queue_free(); _mine = null
		_room = null
	if door.room >= 0: _room = _room_of(data.PROPS[door.room]); add_child(_room)
	_outdoors(_room == null)


func _outdoors(on: bool) -> void:
	air.env.background_mode = Environment.BG_SKY if on else Environment.BG_COLOR
	for o in [world, air, places, folk, beasts, moments, drift, burst]: o.visible = on
	for m in [world.clay, _paint]: m.set_shader_parameter("shadows", maxf(_shaded, 0.0) if on else 0.0) # in a room the roofs outside throw no shade


# --- a game out in the village ---------------------------------------------------------------------
## While a game is played on the green (render/yard.gd) the village goes on round it, without you in it.
func lend(on: bool) -> void:
	set_process(not on); set_process_unhandled_input(not on); player.visible = not on and not first; folk.tags = awake and not on; places.point_out(not on); _blink.visible = false
	if _room: _room.visible = not on; _outdoors(on)
	if not on: cam.make_current()


## Each frame from the game, whose middle is at `at`. eye: its camera; away: the villagers who have come over to cheer.
func around(at: Vector3, dt: float, eye: Camera3D, away: Array) -> void:
	t += dt; air.tick(dt, at + Vector3(0, 0, -10)); # the butterflies stay off it
	places.tick(t, at, eye.global_position); folk.tick(t, dt, at, _reach(), true, away); beasts.tick(t, dt, at, _reach(), false, true); drift.tick(t, dt, at, _reach(), false); burst.tick(dt); folk.fit_words(eye, get_viewport().get_visible_rect().size, [], false) # while a game is on, those who watch it have the word
	var free := eye.global_position.distance_to(at) - 1.0; for e in folk.npcs: if e.body.position.distance_to(eye.global_position) < free: e.body.visible = false # nobody between you and the game
	_surround(at, at)


## What this machine can draw, 0 to 3, and how far off villagers are drawn then.
func _level() -> int: return 3 if prefs == null else mini(prefs.level, 1) if prefs.data.quality == "thap" else prefs.level
func _reach() -> float: return [22.0, 24.0, 40.0, 46.0][_level()] if not world.full else 60.0


## The village as seen from `at`, with its shadows round `shaded`.
func _surround(at: Vector3, shaded: Vector3) -> void:
	world.show_near(at.x, at.z, _level())
	if shade and open:
		var on := 1.0 if _level() > 0 else 0.0
		if on != _shaded: _shaded = on; _stands.visible_instance_count = 0 if on > 0.0 else -1; for m in [world.clay, world.land, _paint]: m.set_shader_parameter("shadows", on)
		if on > 0.0: shade.follow(shaded.x, shaded.z)


## Your own house, with what you put in it: { P, decor }; the room is made anew when you go in or change something.
var home := {}; var _mine: Node3D
func _room_of(P: Dictionary) -> Node3D:
	if home.get("P") != P: return world.room(P, door.floor_of(P))
	_mine = world.room(P, door.floor_of(P), _list()); return _mine


func _list() -> Array:
	var list := []; for slot in home.decor: var at: Array = data.SLOT_AT[slot]; list.append({"item": home.decor[slot], "x": at[0], "y": 0.0 if slot == "ban" and not home.decor.has("giua") else at[1], "z": at[2], "turn": at[3]})
	return list


## P: the place that is your house now, or {}; decor: slot -> item.
func set_home(P: Dictionary, decor: Dictionary) -> void:
	if P.get("kind") == "build-plot": P.kind = "home"; door.settle(P); walk.settle(P); follow.raise(P, data.HOME.SOLIDS)
	home = {} if P.is_empty() else {"P": P, "decor": decor.duplicate()}
	places.set_rented(P.get("rent", false))
	if not P.is_empty(): walk.furnish(data.PROPS.find(P), _list())
	if _room and _room == _mine: remove_child(_room); _mine.queue_free(); _room = _room_of(P); add_child(_room)


## Height of the ground under (x, z): floors, steps, the garden beds, the bottom of the water.
func ground_y(x: float, z: float) -> float: return door.ground(x, z)


## Ride the buffalo: you sit on its back and go a bit faster; the one by the signpost is yours for the while.
func set_riding(on: bool) -> void:
	riding = on
	if places.tied: places.tied.visible = not on
	if on and _buffalo == null: _buffalo = Extras.make_buffalo(_paint); player.add_child(_buffalo); player.get_child(0).position.y = 0.95
	elif not on and _buffalo: _buffalo.queue_free(); _buffalo = null; player.get_child(0).position.y = 0.0


## The villager near enough to talk to, or {}.
func near_npc() -> Dictionary: return _nearest(folk.npcs.map(func(e): return e.n), data.TALK_RANGE, func(n): return Walk.npc_pos(n, t))


## The job, plot or pile you stand at, or {}.
func near_spot() -> Dictionary: return _nearest(data.SPOTS, data.SPOT_RANGE, func(s): return Vector2(s.x, s.z))


func _nearest(list: Array, reach: float, where: Callable) -> Dictionary:
	var best := {}
	for e in list:
		var d: float = where.call(e).distance_to(Vector2(pos.x, pos.z))
		if d < reach: reach = d; best = e
	return best


## Your body in the look saved on this device, if that has changed.
func wear() -> void:
	var now := Folk.Avatar.load_saved()
	if now == folk.look: return
	folk.dress(now); moments.dress(now); player = folk.me; add_child(player); anim = Folk.Look.player_of(player); player.position = pos; player.rotation.y = face; player.visible = not first
	if riding: riding = false; _buffalo = null; set_riding(true)


# --- walking -----------------------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
	if not awake: return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		_turn_view(-e.relative.x * 0.006)
		if first: pitch = clampf(pitch - e.relative.y * 0.005, -0.9, 0.9)
	elif e is InputEventScreenDrag and e.position.x > get_viewport().get_visible_rect().size.x * 0.4:
		_turn_view(-e.relative.x * 0.006)
		if first: pitch = clampf(pitch - e.relative.y * 0.005, -0.9, 0.9)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_V:
		toggle_view()


## Your hand on the view: the angle the camera found by itself becomes yours first, so nothing jumps.
func _turn_view(by: float) -> void:
	if by != 0.0 and not first: yaw += follow.settle(); _held = 0.0
	yaw += by


func toggle_view() -> void:
	first = not first; pitch = 0.0
	player.visible = not first
	if first: cam.position = pos + Vector3(0, EYE, 0)


var _fps_t := 0.0
## Time from frame to frame as the screen shows it. The clock is read a little early or late each frame, and walking by
## those raw numbers makes the whole view shiver at a perfect frame rate; this evens them out and never loses time.
var _even := 1.0 / 60.0; var _owed := 0.0
func _steady(dt: float) -> float:
	if dt > 0.05 or absf(dt - _even) > _even * 0.6: _even = clampf(dt, 0.004, 0.05); _owed = 0.0; return minf(dt, 0.25) # a real change of pace; walk.gd takes a long one in short steps, only a window that was away is cut off, as on the web
	_even = lerpf(_even, dt, 0.08); var out := _even + _owed * 0.1; _owed += dt - out
	return out


func _process(raw_dt: float) -> void:
	var dt := _steady(raw_dt)
	t += dt
	if not open: _open_up()
	_fps_t += dt
	if _fps_t > 1.0 and OS.has_feature("web"):
		_fps_t = 0.0
		var P := Performance
		JavaScriptBridge.eval("window.langtaFps = %d; window.langtaPerf = %s" % [Engine.get_frames_per_second(), JSON.stringify({"process_ms": P.get_monitor(P.TIME_PROCESS) * 1000.0, "physics_ms": P.get_monitor(P.TIME_PHYSICS_PROCESS) * 1000.0,
			"draws": P.get_monitor(P.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "prims": P.get_monitor(P.RENDER_TOTAL_PRIMITIVES_IN_FRAME), "objects": P.get_monitor(P.RENDER_TOTAL_OBJECTS_IN_FRAME), "nodes": P.get_monitor(P.OBJECT_NODE_COUNT),
			"pos": str(pos.snapped(Vector3.ONE * 0.1)), "cam": str(cam.global_position.snapped(Vector3.ONE * 0.1)), "first": first})])
	var input: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
		if Input.is_physical_key_pressed(k[0]):
			input += k[1]
	if awake: _turn_view((float(Input.is_physical_key_pressed(KEY_Q)) - float(Input.is_physical_key_pressed(KEY_E))) * dt * 2.2)
	if stick and stick.value.length() > 0.1:
		input = stick.value
	input = input.limit_length(1.0) if awake else Vector2.ZERO
	_held += dt; var going := input.length() > 0.05
	if not is_nan(_keep) and input.distance_to(_pressed) > 0.3: _keep = NAN
	_pressed = input; var way := yaw if is_nan(_keep) else _keep
	if going and not _going and not first and is_nan(_keep): yaw += follow.settle(); way = yaw # set off the way the picture shows; from then on your direction holds, whatever the camera does
	_going = going
	# move relative to the camera
	var fwd := Vector2(sin(way), cos(way)); var to := fwd * -input.y + Vector2(-fwd.y, fwd.x) * input.x
	if going and not act.is_empty(): let_go() # walking off leaves it undone
	if going and seated != "": sit("") # to walk is to get up first
	var me := walk.me; var still := seated != "" or not act.is_empty(); if still: to = Vector2.ZERO; me.vx = 0.0; me.vz = 0.0 # sitting or at something: the place has your body, you do not walk
	me.x = pos.x; me.z = pos.z; me.ride = riding; me.sprint = race or Input.is_physical_key_pressed(KEY_SHIFT)
	var roped := "" if still else walk.walk(to.x, to.y, dt, t)
	if roped != "": folk.say(roped, "Ui da! Dây đang quay mà, đợi tụi em nghỉ đã!", 2.5); folk.say("me", "Bị dây quất văng ra!", 1.5)
	var vel := walk.velocity(); var moving := vel.length() > 0.3; var wading: bool = me.wade; var swimming: bool = me.swim; var flying: bool = me.air != null
	if not still and door.room < 0 and awake:
		moments.live(me, t)
		for id in Walk.make_way(data, Vector2(me.x, me.z), t, dt): moments.happen("block", me, t, -1, id)
	pos = door.hold(Vector3(me.x, pos.y, me.z)); var left := door.room
	if open and door.step(pos, vel, dt): _go_through(left)
	_blink.color.a = door.dark; _blink.visible = door.dark > 0.0
	if first:
		face = yaw
	elif to.length() > 0.05:
		face = atan2(to.x, to.y)
	if _walked < 4.0:
		_walked += vel.length() * dt
		if _walked >= 4.0: first_steps.emit()
	if moving and prefs and not swimming and not riding and not flying:
		_step -= dt
		if _step <= 0.0:
			prefs.sfx("step", 0.25); _step = 0.26 if me.sprint else 0.36
	if (wading or swimming) and moving and prefs:
		_splash -= dt
		if _splash <= 0.0: prefs.sfx("splash", 0.35); _splash = 0.5
	_act(dt)
	pos.y = me.air if flying else move_toward(pos.y, door.earth.y(pos.x, pos.z, true) if swimming else ground_y(pos.x, pos.z), dt * 3.0) # a step up, not a jump
	player.position = pos + Vector3(0, seat_y + (0.16 + sin(t * 3.0) * 0.05 if swimming else 0.0), 0)
	_hop += dt / 0.4; var up := _hop < 1.0; if up: player.position = _from.lerp(player.position, _hop) + Vector3(0, sin(_hop * PI) * 0.5, 0)
	player.rotation.y = lerp_angle(player.rotation.y, face, min(1.0, dt * 12))
	var mark: Node3D = player.get_node("mark"); var lie := door.lie(pos.x, pos.z); mark.visible = not swimming and not wading and seated == "" and act.get("kind") != "climb"
	mark.position.y = 0.0 if riding else lie.y - pos.y
	mark.basis = Basis(Quaternion(Vector3.UP, Vector3(-lie.x, 1, -lie.z).normalized().rotated(Vector3.UP, -player.rotation.y)))
	_use_things(dt)
	air.tick(dt, pos)
	places.tick(t, pos, cam.global_position)
	if _room == null:
		drift.tick(t, dt, pos, _reach(), swimming, face); burst.tick(dt)
		for e in beasts.tick(t, dt, pos, _reach(), me.sprint and moving, swimming or seat_y > 0.0): moments.heard(e[0], e[1])
		moments.show_you(me, face, t, dt, moving, seated == "" and seat_y == 0.0)
		if awake: moments.chatter(me, t)
	if _buffalo: Extras.walk(_buffalo, moving)
	if anim:
		var pace := vel.length(); var want := "jump" if up else "sit" if riding else action_anim if action_anim != "" else "jump" if flying else "swim" if swimming else "idle" if not moving else "sprint" if pace > 5.0 else "run"
		Folk.Look.play(anim, want, 0.15, clampf(pace / Folk.RUN_CLIP_SPEED, 0.8, 3.0) if want == "run" else clampf(pace / 2.5, 0.8, 3.0) if want == "sprint" else 0.5 + pace * 0.35 if want == "swim" else 1.0) # legs keep pace with the ground, strokes with the water
	folk.tick(t, dt, pos, _reach(), _room == null)
	if not awake: # behind the title: slowly round over the village, as in the web build; plants are as fine as if you walked where the eye is
		var a := t * 0.1; cam.position = Vector3(cos(a) * 46, 26, 10 + sin(a) * 46); cam.look_at(Vector3(0, 0, 4), Vector3.UP)
		_surround(Vector3(cos(a) * 37, 0, 10 + sin(a) * 37), Vector3(0, 0, 4)); return
	if first: # eyes at head height, looking where you face; roofs stay on (you may be indoors)
		_show_world()
		cam.position = player.position + Vector3(0, 1.1 if swimming else EYE + (0.6 if riding else 0.0), 0) # fixed to the eyes: easing here makes the view swim
		cam.look_at(cam.position + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)), Vector3.UP)
		return
	var window := get_viewport().get_visible_rect().size; follow.wide = window.x / window.y; follow.cast = [] if act.is_empty() else folk.standing(data.ACTS[act.kind].get("cast", []))
	follow.people = [] if moving and act.is_empty() or _room else folk.still(pos)
	follow.follow(Vector3(pos.x, maxf(0.0, player.position.y + (0.95 if riding else 0.0)), pos.z), yaw, dt, vel if act.is_empty() else Acts.pace(data.ACTS[act.kind], act.at, act.t), _held, door.room)
	cam.position = follow.spot; cam.look_at(follow.look, Vector3.UP); player.visible = not follow.close
	_show_world()


## What is drawn, for the place you are at, and its shadows a little ahead of you: where you look, not behind the camera.
func _show_world() -> void:
	folk.fit_words(cam, get_viewport().get_visible_rect().size, on_window.map(func(c: Control): return c.get_global_rect()))
	if _room:
		var gone: Array = [false, false, false, false] if first else follow.open_walls()
		for i in 4: _room.get_child(i + 1).visible = not gone[i]
		return
	_surround(pos, pos + Vector3(sin(yaw), 0, cos(yaw)) * 8.0)
var _shaded := -1.0


## Where there are no shadows (the lightest level) houses, trees and things stand on a soft shade, all of them in one draw, or they seem to float.
var _stands: MultiMesh
func _stand_firm() -> void:
	var list := []
	for P in data.PROPS:
		if data.WALLED.has(P.kind): var W: Dictionary = data.WALLED[P.kind]; list.append([P, W.w + 5.0, W.d + 6.0])
		elif P.get("r", 0.0) > 0.0 and not data.FLOORS.has(P.kind): list.append([P, P.r * 3.0, P.r * 3.0])
	for n in data.NATURE: if n.get("r", 0.0) > 0.0 and n.kind != "tre": list.append([n, n.r * 3.0 + 0.8, n.r * 3.0 + 0.8])
	_stands = Clay.blobs(list.size(), air); if _stands == null: return
	for i in list.size(): var P: Dictionary = list[i][0]; _stands.set_instance_transform(i, Transform3D(Basis(Vector3.UP, P.get("rot", 0.0)) * Basis.from_scale(Vector3(list[i][1], 1.25, list[i][2]) / 1.25), Vector3(P.x, (0.0 if data.WALLED.has(P.kind) else door.ground(P.x, P.z)) + 0.065, P.z)))


## The village stands up in short steps, the nearest first: joining it and building all its shaders in one frame could
## stall a laptop's graphics card long enough for Windows to reset it (the whole screen flashes black).
func _open_up() -> void:
	if world.build(pos.x, pos.z, 10.0): return
	if _warm_up == null:
		if shade: shade.fill(); shade.follow(pos.x, pos.z)
		yard = world.by_name(data.YARD); _warm_up = WarmUp.new(); _warm_up.position.z = -1.0; _warm_up.start(self, WarmUp.to_come()); cam.add_child(_warm_up); return
	if _warm_up.step(): return
	_warm_up.queue_free(); _warm_up = null; open = true


# --- run and jump ------------------------------------------------------------------------------------------
var race := false # the Chạy button; Shift does it while held
## Jump: Space or the Nhảy button. Up a tree you leap off, from a seat you get up.
func hop() -> void:
	if act.get("at", {}).has("tree"):
		if seat_y < 0.3: return
		var r: float = act.at.rot; walk.me.air = pos.y + seat_y; walk.me.up = 3.2; walk.me.kx = -sin(r) * 5.0; walk.me.kz = -cos(r) * 5.0; pos.y = walk.me.air; stop_act(); moments.happen("leap", walk.me, t)
	elif seated != "": sit("")
	elif act.is_empty(): walk.me.hop = true


# --- things to use: beds, the swing, the bell, the garden gate, the pond -------------------------------------
var _hop := 1.0; var _from := Vector3.ZERO # up onto it and down from it is a hop, never a jerk: how far along, and from where
var _left := Vector3.ZERO; var _swam := false # where you sat down from, and whether you were swimming there
## Sit down on a bamboo bed, in a boat or on the swing (the village UI calls this on E), or get up again.
## P: what you sit on; U: its row in the table of things to use, which says where on it and how high.
func sit(kind: String, P := {}, U := {}) -> void:
	if kind == "":
		if seated == "swing": _seat.seat.rotation.x = 0.0
		seated = ""; seat_y = 0.0; action_anim = ""; _seat = {}; _hop = 0.0; _from = player.position
		pos = _left; walk.stand_at(pos.x, pos.z, _swam); return # back where you sat down from
	seated = kind; action_anim = "sit"; _left = pos; _swam = walk.me.swim; if kind != "swing": _hop = 0.0; _from = player.position
	var r: float = P.get("rot", 0.0); var along: float = U.get("at", 0.0); var side: float = U.get("side", 0.0); pos = Vector3(P.x + sin(r) * along + cos(r) * side, ground_y(P.x, P.z), P.z + cos(r) * along - sin(r) * side); face = r + (0.0 if kind == "boat" else PI); walk.me.swim = false; walk.me.wade = false; walk.me.on = ""
	if kind == "swing": _seat = places.swings.filter(func(w): return w.p == P)[0]; _seat.v = 1.4; pos.y = 0.0 # a push to start
	else: seat_y = U.get("top", 0.0)


func ring(P: Dictionary) -> void:
	for b in places.bells: if b.p == P: b.v = 2.2
	if prefs: prefs.sfx("bell", 0.6)


func _use_things(dt: float) -> void:
	dt = minf(dt, 0.05) # the first frame after loading can be seconds long: a pendulum stepped that far blows up to NaN, and one NaN node hides the whole village
	for s in places.swings: # a pendulum: the seat swings and slowly comes to rest unless you keep pumping
		var on: bool = seated == "swing" and _seat == s
		s.v += -9.8 / 1.95 * sin(s.a) * dt
		if on and absf(s.a) < 0.05 and absf(s.v) < 1.2: s.v += signf(s.v if s.v != 0 else 1.0) * 0.8 * dt * 10 # pump at the bottom
		s.v *= 1.0 - dt * (0.15 if on else 0.6); s.a += s.v * dt
		s.seat.rotation.x = s.a
		if on: # ride the seat
			var r: float = s.p.get("rot", 0.0); var off := Vector3(sin(r), 0, cos(r)) * -sin(s.a) * 1.95 # turned about its beam, the seat goes back as the angle grows
			pos = Vector3(s.p.x, 0, s.p.z) + off; seat_y = 0.68 + (1.0 - cos(s.a)) * 1.95
	for b in places.bells:
		b.v += -9.8 * sin(b.a) * dt; b.v *= 1.0 - dt * 0.8; b.a += b.v * dt; b.node.rotation.x = b.a
	for gt in places.gates: # the garden gate swings open as you come near, and shuts behind you
		var near := Vector2(pos.x - gt.x, pos.z - gt.z).length() < 2.4
		gt.a = move_toward(gt.a, 1.6 if near else 0.0, dt * 3.0); gt.node.rotation.y = gt.a


# --- what you do at a place (acts.gd): your body goes where the act has it, with what it holds in your hands ---------------
const Acts := preload("res://scripts/game/acts.gd")
var act := {} # {kind, at, t, seconds, done}
var _tools: Array = []; var _team: Node3D; var _tufts: Array = []
func start_act(kind: String, at: Dictionary, done := Callable(), seconds := -1.0) -> void:
	stop_act(); for o in _tufts: o.queue_free()
	_tufts = []; var A: Dictionary = data.ACTS[kind]
	if walk.me.swim: var q := Acts.pose(A, at, 0.0); pos.x = q.x; pos.z = q.z; walk.stand_at(q.x, q.z); _hop = 0.0; _from = player.position # out of the water first
	act = {"kind": kind, "at": at, "t": 0.0, "seconds": A.get("seconds", INF) if seconds < 0 else seconds, "done": done}; action_anim = A.clip
	if at.has("tree"): moments.happen("climb", walk.me, t) # up there you stay until you let go; done is called at the top
	if A.has("hold"): _tools = Extras.hold(A.hold, player, world)
	if kind == "plough": _team = Extras.make_buffalo(_paint); add_child(_team); Extras.walk(_team, true)
	if kind == "transplant":
		for k in 9:
			var q := Acts.pose(A, at, k * data.TUFT); var f := Vector3(sin(q.face), 0, cos(q.face)); var side := Vector3(f.z, 0, -f.x) * 0.3; var mid := Vector3(q.x, 0, q.z) + f * 0.75
			var o := world.group([-1.0, 1.0].map(func(w): return [int(world.head.names["lua-non"]), Transform3D(Basis.from_scale(Vector3.ONE * 0.7), mid + side * w)])); o.visible = false; places.add_child(o); _tufts.append(o)


## You leave it undone; down a tree you slide.
func let_go() -> void:
	if act.at.has("tree"): act.at.merge({"off": act.t})
	else: stop_act(); act_dropped.emit()


func stop_act() -> void:
	act = {}; action_anim = ""; seat_y = 0.0
	for o in _tools: o.queue_free()
	_tools = []; if _team: _team.queue_free(); _team = null


func _act(dt: float) -> void:
	if act.is_empty(): return
	act.t += dt; var A: Dictionary = data.ACTS[act.kind]; var q := Acts.pose(A, act.at, act.t); var to := Vector2(q.x, q.z)
	var now := Vector2(pos.x, pos.z).move_toward(to, maxf(3.0, float(A.get("speed", 0.0))) * dt); pos.x = now.x; pos.z = now.y; face = q.face; seat_y = q.up # the first step over to it is walked, not jumped
	if _team: var b := Acts.pose(A, act.at, act.t + Extras.AHEAD / A.speed); _team.position = Vector3(b.x, 0, b.z); _team.rotation.y = b.face
	for k in _tufts.size(): _tufts[k].visible = act.t >= (k + 1) * data.TUFT
	if act.at.has("tree"):
		var up := Acts.climbed(A, act.at, act.t); if up >= act.at.tree.top and act.done.is_valid(): var top: Callable = act.done; act.done = Callable(); top.call()
		if act.at.has("off") and up <= 0.0: stop_act()
		return
	if act.t >= act.seconds: var done: Callable = act.done; stop_act(); if done.is_valid(): done.call()
