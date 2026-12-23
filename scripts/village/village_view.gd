extends Node3D
## Dạo làng: the same village as the web build. Where things are, who lives here and what they do comes from
## assets/data/village.json. What is there has files of its own: world.gd (all that stands still), air.gd (sky, light, water),
## places.gd (what can be used), folk.gd (villagers), door.gd (rooms), follow_cam.gd (the camera). Here you walk about in it. Walk with WASD / arrows or the on-screen stick; drag to turn the camera.

const DATA := "res://assets/data/village.json"
const HAT := 1.0      # nón lá brim: keep it clear of trunks and walls (same as the web build)
const SPEED := 4.2 # a chibi's jog: the run clip at 2.1x keeps the feet planted (tests/_stride.gd)
const SPRINT := 5.8 # Shift
var vel := Vector3.ZERO

var data := {}
var colliders: Array = []
const Follow := preload("res://scripts/village/follow_cam.gd")
const World := preload("res://scripts/village/world.gd")
const Door := preload("res://scripts/village/door.gd")
const Shade := preload("res://scripts/village/shade.gd")
const Extras := preload("res://scripts/village/extras.gd")
const Air := preload("res://scripts/village/air.gd")
const Places := preload("res://scripts/village/places.gd")
const Folk := preload("res://scripts/village/folk.gd")
var follow: Follow   # where the camera stands
var world: World     # ground, houses, plants
var shade: Shade     # their shadows, in the browser build
var door: Door       # which room you are in, if any
var air: Air         # sky, light, water
var places: Places   # what can be used
var folk: Folk       # the villagers
var open := false    # everything stands and is ready to play
const WarmUp := preload("res://scripts/village/warm_up.gd")
var _warm_up: WarmUp = null # draws one of every kind of surface while the village opens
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
var wading := false     # in the pond up to the knees: slow, with splashes
var seated := ""        # "bed" or "swing" while sitting; E stands up
var seat_y := 0.0
var _splash := 0.0
var _seat: Dictionary = {}
var action_anim := "" # set while the player works (interact-right)
var _buffalo: Node3D = null
const EYE := 1.6
var first := false # first-person: eyes at head height, own body hidden; V key or the Góc nhìn button
var pitch := 0.0
var t := 0.0
var _drag := false
var _held := 9.0     # seconds since you last turned the view by hand
var _going := false
var _keep := NAN     # through a door the picture turns, your steps do not: the old direction, until you press another way
var _pressed := Vector2.ZERO
var swimming := false


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	colliders = data.COLLIDERS.duplicate() # the web build's list: props, wall posts, gate posts, trees and rocks
	for c in colliders: # in 12 m squares, so a step tests a few dozen, not all of them
		var k := Vector2i(floori(c.x / 12.0), floori(c.z / 12.0))
		if not _grid.has(k): _grid[k] = []
		_grid[k].append(c)
	follow = Follow.new(data); door = Door.new(data)
	# full = the PC build on Forward+ (Vulkan/D3D12): the browser build runs the light OpenGL renderer instead, where the
	# clay shader does its own light and nothing else needs a lamp
	var full := str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus" and RenderingServer.get_rendering_device() != null and not OS.has_feature("web")
	world = World.new(full); add_child(world)
	_paint = world.clay.duplicate(); _paint.set_shader_parameter("alive", true)
	if not full: shade = Shade.new(world); add_child(shade); world.others.append(_paint); _paint.set_shader_parameter("shade", shade.get_texture())
	air = Air.new(world, data, prefs); places = Places.new(world, data, _paint); folk = Folk.new(world, door, data, _paint)
	for o in [air, places, folk]: add_child(o)
	if air.sun: add_child(air.sun)
	player = folk.me; add_child(player); anim = Folk.Look.player_of(player)
	cam = Camera3D.new(); cam.fov = 50; cam.near = 0.15; cam.far = 260; add_child(cam)
	var over := CanvasLayer.new(); over.layer = -1; _blink = ColorRect.new(); _blink.color = Color("#2b1d13", 0.0); _blink.set_anchors_preset(Control.PRESET_FULL_RECT); _blink.mouse_filter = Control.MOUSE_FILTER_IGNORE; over.add_child(_blink); add_child(over)
	pos = Vector3(data.SPAWN.x, 0, data.SPAWN.z)
	for n in [world.clay, world.land, _paint]: n.set_shader_parameter("shadows", 0.0) # until the shade picture is there


# --- what can be used ----------------------------------------------------------------------------
var _grid := {}


## Solid things within reach of (x, z): the 3 x 3 squares around it (nothing pushes further than 12 m).
func near_colliders(x: float, z: float) -> Array:
	var out: Array = []; var cx := floori(x / 12.0); var cz := floori(z / 12.0)
	for i in range(-1, 2):
		for j in range(-1, 2):
			out.append_array(_grid.get(Vector2i(cx + i, cz + j), []))
	return out


## In the dark blink on a threshold the whole village is put away and the room stands there alone, or the other way round.
var _room: Node3D; var _blink: ColorRect
func _go_through(left: int) -> void:
	if prefs: prefs.sfx("door", 0.25)
	if not first: _keep = yaw; yaw = door.facing(door.room if door.room >= 0 else left)
	if _room: remove_child(_room); _room = null
	if door.room >= 0: _room = world.room(data.PROPS[door.room]); add_child(_room)
	air.env.background_mode = Environment.BG_COLOR if _room else Environment.BG_SKY
	for o in [world, air, places, folk]: o.visible = _room == null
	for m in [world.clay, _paint]: m.set_shader_parameter("shadows", 0.0 if _room else maxf(_shaded, 0.0)) # in a room the roofs outside throw no shade


## Height of the floor under (x, z): house plinths and porches, the đình's terrace, the school's.
func ground_y(x: float, z: float) -> float: return door.ground(x, z)


## Ride the buffalo: you sit on its back and go a bit faster; the one by the signpost is yours for the while.
func set_riding(on: bool) -> void:
	riding = on
	if places.tied: places.tied.visible = not on
	if on and _buffalo == null: _buffalo = Extras.make_buffalo(_paint); player.add_child(_buffalo); player.get_child(0).position.y = 0.95
	elif not on and _buffalo: _buffalo.queue_free(); _buffalo = null; player.get_child(0).position.y = 0.0


## The nearest villager or spot within reach of the player, or {}.
func near() -> Dictionary:
	var best := {}; var bd := 2.6
	for e in folk.npcs:
		var d: float = Vector2(e.body.position.x - pos.x, e.body.position.z - pos.z).length()
		if d < bd:
			bd = d; best = {"npc": e}
	var sr: float = data.get("SPOT_RANGE", 1.8) + 0.6
	for sp in data.get("SPOTS", []):
		var d := Vector2(sp.x - pos.x, sp.z - pos.z).length()
		if d < minf(bd, sr):
			bd = d; best = {"spot": sp}
	return best


# --- walking -----------------------------------------------------------------------------------
func _unhandled_input(e: InputEvent) -> void:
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
	if dt > 0.05 or absf(dt - _even) > _even * 0.6: _even = clampf(dt, 0.004, 0.05); _owed = 0.0; return minf(dt, 0.1) # a real change of pace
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
	if stick and stick.value.length() > 0.1:
		input = stick.value
	input = input.limit_length(1.0)
	_held += dt; var going := input.length() > 0.05
	if not is_nan(_keep) and input.distance_to(_pressed) > 0.3: _keep = NAN
	_pressed = input; var way := yaw if is_nan(_keep) else _keep
	if going and not _going and not first and is_nan(_keep): yaw += follow.settle(); way = yaw # set off the way the picture shows; from then on your direction holds, whatever the camera does
	_going = going
	# move relative to the camera
	var fwd := Vector3(sin(way), 0, cos(way)); var right := Vector3(-cos(way), 0, sin(way))
	var top := (SPRINT if Input.is_physical_key_pressed(KEY_SHIFT) else SPEED) * (0.55 if wading or swimming else 1.0) * (1.5 if riding else 1.0)
	var want_vel := (fwd * -input.y + right * input.x) * top
	if seated != "": want_vel = Vector3.ZERO; vel = Vector3.ZERO # sitting on a bed or a swing: E gets up
	vel = vel.lerp(want_vel, 1.0 - exp(-dt * (14.0 if want_vel.length() > 0.1 else 18.0))) # quick to start, quicker to stop, never a jolt
	if vel.length() < 0.05 and want_vel == Vector3.ZERO: vel = Vector3.ZERO
	var move := vel * dt
	var moving := vel.length() > 0.3
	if first:
		face = yaw
	elif want_vel.length() > 0.1:
		face = atan2(want_vel.x, want_vel.z)
	var from := pos; pos += move
	if moving and prefs and not swimming and not riding:
		_step -= dt
		if _step <= 0.0:
			prefs.sfx("step", 0.25); _step = 0.36
	for c in near_colliders(pos.x, pos.z): # same push-out as the web build: wall posts only push the body, so doors stay open
		var d := Vector2(pos.x - c.x, pos.z - c.z); var min_d: float = c.r + (data.WALL_GAP if c.get("thin") else HAT)
		if d.length() < min_d:
			d = d.normalized() * min_d if d.length() > 0.001 else Vector2(min_d, 0)
			pos.x = c.x + d.x; pos.z = c.z + d.y
	for e in folk.npcs: # and people: you walk round them, and stay out of the turning rope
		var d := Vector2(pos.x - e.body.position.x, pos.z - e.body.position.z); var min_d := 2.6 if e.n.get("jump") and folk.activity(e.n).busy else 1.4
		if d.length() < min_d and d.length() > 0.001: d = d.normalized() * min_d; pos.x = e.body.position.x + d.x; pos.z = e.body.position.z + d.y
	var R: float = data.RADIUS
	if Vector2(pos.x, pos.z).length() > R:
		var v := Vector2(pos.x, pos.z).normalized() * R; pos.x = v.x; pos.z = v.y
	pos = door.hold(pos); var left := door.room
	if open and door.step(pos, vel if seated == "" else Vector3.ZERO, dt): _go_through(left)
	_blink.color.a = door.dark; _blink.visible = door.dark > 0.0
	wading = _in_water(pos.x, pos.z); swimming = pos.x > data.RIVER.x0 and pos.x < data.RIVER.x1 and absf(pos.z) > data.RIVER.bridge
	if swimming and riding: pos.x = from.x; pos.z = from.z; swimming = false # a buffalo will not go in
	if (wading or swimming) and moving and prefs:
		_splash -= dt
		if _splash <= 0.0: prefs.sfx("splash", 0.35); _splash = 0.5
	var floor_y := ground_y(pos.x, pos.z) - (0.95 + sin(t * 4.0) * 0.06 if swimming else 0.45 if wading else 0.0)
	pos.y = move_toward(pos.y, floor_y, dt * 3.0) # a step up, not a jump
	player.position = pos + Vector3(0, seat_y, 0)
	player.rotation.y = lerp_angle(player.rotation.y, face, min(1.0, dt * 12))
	_use_things(dt)
	air.tick(dt, pos)
	places.tick(t)
	if _buffalo: Extras.walk(_buffalo, moving)
	var level: int = 3 if prefs == null else mini(prefs.level, 1) if prefs.data.quality == "thap" else prefs.level; var reach: float = [22.0, 26.0, 40.0, 46.0][level] if not world.full else 60.0
	if anim:
		var want := "sit" if riding else (action_anim if action_anim != "" else ("run" if moving else "idle"))
		if anim.current_animation != want and anim.has_animation(want):
			anim.play(want, 0.15)
		anim.speed_scale = clampf(vel.length() / Folk.RUN_CLIP_SPEED, 0.8, 3.0) if want == "run" else 1.0 # legs keep pace with the ground
	folk.tick(t, dt, pos, reach, _room == null)
	if first: # eyes at head height, looking where you face; roofs stay on (you may be indoors)
		_show_world(level)
		cam.position = pos + Vector3(0, EYE + (0.6 if riding else 0.0), 0) # fixed to the eyes: easing here makes the view swim
		cam.look_at(cam.position + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)), Vector3.UP)
		return
	follow.follow(Vector3(pos.x, maxf(0.0, player.position.y + (0.95 if riding else 0.0)), pos.z), yaw, dt, vel if seated == "" else Vector3.ZERO, _held, door.room)
	cam.position = follow.spot; cam.look_at(follow.look, Vector3.UP); player.visible = not follow.close
	_show_world(level)


## What is drawn, for the place you are at, and its shadows a little ahead of you: where you look, not behind the camera.
func _show_world(level: int) -> void:
	if _room:
		var gone: Array = [false, false, false, false] if first else follow.open_walls()
		for i in 4: _room.get_child(i + 1).visible = not gone[i]
		return
	world.show_near(pos.x, pos.z, level)
	if shade and open:
		var on := 1.0 if level > 0 else 0.0
		if on != _shaded: _shaded = on; for m in [world.clay, world.land, _paint]: m.set_shader_parameter("shadows", on)
		if on > 0.0: shade.follow(pos.x + sin(yaw) * 8.0, pos.z + cos(yaw) * 8.0)
var _shaded := -1.0


## The village stands up in short steps, the nearest first: joining it and building all its shaders in one frame could
## stall a laptop's graphics card long enough for Windows to reset it (the whole screen flashes black).
func _open_up() -> void:
	if world.build(pos.x, pos.z, 10.0): return
	if _warm_up == null:
		if shade: shade.fill(); shade.follow(pos.x, pos.z)
		_warm_up = WarmUp.new(); _warm_up.position.z = -1.0; _warm_up.start(self); cam.add_child(_warm_up); return
	if _warm_up.step(): return
	_warm_up.queue_free(); _warm_up = null; open = true
	if OS.has_feature("web"): JavaScriptBridge.eval("window.langtaOpen = true") # all in and warm: tests measure play from here


# --- things to use: beds, the swing, the bell, the garden gate, the pond -------------------------------------
func _in_water(x: float, z: float) -> bool:
	for p in data.PROPS:
		if p.has("water") and Vector2(x - p.x, z - p.z).length() < p.water - 0.6: return true
	return false


## Sit down on a bamboo bed or the swing (the village UI calls this on E), or get up again.
func sit(kind: String, at: Dictionary) -> void:
	if kind == "":
		if seated == "swing": _seat.seat.rotation.x = 0.0
		seated = ""; seat_y = 0.0; action_anim = ""; _seat = {}
		return
	seated = kind; action_anim = "sit"
	var r: float = at.p.get("rot", 0.0)
	if kind == "swing":
		_seat = at; at.v = 1.4 # a push to start
		pos = Vector3(at.p.x, 0, at.p.z); face = r + PI
	else:
		pos = Vector3(at.x, 0, at.z) + Vector3(sin(r + PI / 2), 0, cos(r + PI / 2)) * 0.25; face = r + PI; seat_y = 0.08


func ring(b: Dictionary) -> void:
	b.v = 2.2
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
			var r: float = s.p.get("rot", 0.0); var off := Vector3(sin(r), 0, cos(r)) * sin(s.a) * 1.95
			pos = Vector3(s.p.x, 0, s.p.z) + off; seat_y = 0.65 - cos(s.a) * 0.05 + (1.0 - cos(s.a)) * 1.95
	for b in places.bells:
		b.v += -9.8 * sin(b.a) * dt; b.v *= 1.0 - dt * 0.8; b.a += b.v * dt; b.node.rotation.x = b.a
	for gt in places.gates: # the garden gate swings open as you come near, and shuts behind you
		var near := Vector2(pos.x - gt.x, pos.z - gt.z).length() < 2.4
		gt.a = move_toward(gt.a, 1.6 if near else 0.0, dt * 3.0); gt.node.rotation.y = gt.a


## Climb a fruit tree: up the trunk with the climbing move, a moment in the branches, then down.
func climb(tree: Dictionary) -> void:
	var d := Vector2(pos.x - tree.x, pos.z - tree.z).normalized()
	pos = Vector3(tree.x + d.x * 0.55, 0, tree.z + d.y * 0.55); face = atan2(-d.x, -d.y)
	seated = "tree"; action_anim = "climb"
	var tw := create_tween(); tw.tween_property(self, "seat_y", 2.2, 1.2); tw.tween_interval(0.8)
	tw.tween_property(self, "seat_y", 0.0, 0.7); tw.tween_callback(func(): seated = ""; action_anim = "")


