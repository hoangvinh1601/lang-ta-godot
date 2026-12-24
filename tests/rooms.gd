extends SceneTree
## Walks round every building with a room, onto its porch, in at the door, about, and out again, in the real village.
## The user's rule: whoever stands outside sees a whole, closed house; the room is on the screen only for who is in it.
## godot --headless --path . -s tests/rooms.gd   (-- <folder> [place in PROPS]: with pictures, under xvfb)
const Stick := preload("res://scripts/ui/joystick.gd")
var v; var hand := Stick.new(); var bad := {}; var shots := ""; var n := 0; var frames := 0; var close := []; var lost := 0; var gone := 0; var tight := 0; var above := 0; var near := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() > 0: shots = a[0]; DirAccess.make_dir_recursive_absolute(shots)
	for f in ["life.json", "avatar.json", "settings.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	FileAccess.open("user://avatar.json", FileAccess.WRITE).store_string("{}") # has been here before: no creator
	var main: Node = load("res://scenes/main.tscn").instantiate(); root.add_child(main); await process_frame
	v = main.village_node; v.stick = hand
	if main.prefs: main.prefs.set_process(false); main.prefs.level = 3
	RenderingServer.render_loop_enabled = false
	while not v.open: await process_frame
	await process_frame; main.village_screen.enter()
	for l in main.find_children("*", "CanvasLayer", true, false): l.visible = l == v._blink.get_parent()
	for e in v.folk.npcs: e.body.position.y = -50.0
	v.folk.npcs = []; v.walk.data = v.data.duplicate(); v.walk.data.NPCS = [] # nobody in the way
	var seen := 0
	for i in v.data.PROPS.size():
		var P: Dictionary = v.data.PROPS[i]; var W = v.data.WALLED.get(P.kind)
		if W == null or (a.size() > 1 and int(a[1]) != i): continue
		seen += 1; await walk(i, P, W)
	print("%d buildings, %d frames" % [seen, frames])
	for k in bad: printerr("FAIL: ", k, " (", bad[k], " frames)")
	if a.size() > 1: print("\n".join(close.map(str)))
	quit(1 if bad or seen == 0 else 0)


func still() -> void: v.walk.me.vx = 0.0; v.walk.me.vz = 0.0
func at(P: Dictionary, x: float, z: float) -> Vector3:
	var r: float = P.get("rot", 0.0); return Vector3(P.x + x * cos(r) + z * sin(r), 0, P.z - x * sin(r) + z * cos(r))


func walk(i: int, P: Dictionary, W: Dictionary) -> void:
	var name := "%s %d (%s, %s)" % [P.kind, i, P.x, P.z]; var x: float = W.w / 2 + 1.2; var z: float = W.d / 2 + 1.6; var off := 0.6 # the school has a post in the middle of its porch
	var begun := frames; lost = 0; near = 0; above = 0; gone = 0
	still(); v.yaw = v.door.facing(i); v.follow.reset()
	var back := -z
	if P.kind == "house": x = 7.4; back = -6.6 # round the hedge; behind it nobody can stand
	var ring := [at(P, off, z + 2.6), at(P, x, z + 2.6), at(P, x, back), at(P, -x, back), at(P, -x, z + 2.6), at(P, off, z + 2.6)]
	v.pos = ring[0]
	for k in 5: await go(name, ring[k + 1]) # round it
	await go(name, at(P, W.w / 2 - 1.2, W.d / 2 + 0.55)); await go(name, at(P, 1.2 - W.w / 2, W.d / 2 + 0.55)); await go(name, at(P, off, W.d / 2 + 0.55)) # up onto the porch and along it
	await go(name, at(P, off, z + 2.0)); v.pos = at(P, off, z + 2.0); v.yaw = v.door.facing(i); still(); v.follow.reset(); hand.value = Vector2.ZERO
	for s in 20: await look(name)
	hand.value = Vector2(0, -1); for s in 75: await look(name)
	hand.value = Vector2.ZERO; for s in 20: await look(name)
	if v.door.room != i: fault(name + ": you cannot get in")
	hand.value = Vector2(0, 1); for s in 90: await look(name)
	hand.value = Vector2.ZERO; for s in 30: await look(name)
	if v.door.room >= 0: fault(name + ": you cannot get out")
	if lost > (frames - begun) * 0.04: fault("%s: hidden in %d of %d frames" % [name, lost, frames - begun])
	if above > (frames - begun) * 0.01: fault("%s: seen from above, only the hat, in %d frames" % [name, above])
	if near > (frames - begun) * 0.02: fault("%s: the camera is on top of you in %d frames" % [name, near])


## Walks there the way a player does, by the stick; what stands in the way is stepped over.
func go(name: String, to: Vector3) -> void:
	var stuck := 0
	for s in 400:
		var d := Vector2(to.x - v.pos.x, to.z - v.pos.z); if d.length() < 0.25: return
		var y: float = v.yaw if is_nan(v._keep) else v._keep; if not v._going: y += v.follow.off
		d = d.normalized(); hand.value = Vector2(-d.x * cos(y) + d.y * sin(y), -(d.x * sin(y) + d.y * cos(y)))
		var was: Vector3 = v.pos; await look(name); stuck = stuck + 1 if v.pos.distance_to(was) < 0.02 else 0
		if stuck > 12: v.pos += Vector3(d.x, 0, d.y) * 0.6; stuck = 0


func state() -> Array: return [v.pos.snapped(Vector3.ONE * 0.1), v.cam.position.snapped(Vector3.ONE * 0.1), snappedf(v.follow.off, 0.1), snappedf(v.follow._real, 0.1), snappedf(v.follow._score, 0.1), v.door.dark]


func fault(what: String) -> void: bad[what] = bad.get(what, 0) + 1


## Between the outer faces of its walls, the doorway included?
func within(i: int) -> bool:
	var P: Dictionary = v.data.PROPS[i]; var W: Dictionary = v.data.WALLED[P.kind]; var q: Vector2 = v.Door.Ground.own(P, v.pos.x, v.pos.z); return absf(q.x) < W.w / 2 and absf(q.y) < W.d / 2


## One frame, and what is on the screen in it.
func look(name: String) -> void:
	await process_frame; frames += 1
	var inside: int = v.door.inside_of(v.pos.x, v.pos.z); var room: bool = v._room != null and v._room.is_inside_tree()
	if v._blink.color.a < 1.0:
		if room and not within(v.door.room): fault(name + ": its inside is seen from outside")
		if not room and inside >= 0 and not v.door.going: fault(name + ": you are in it and see it from outside")
		if v.world.visible == room: fault(name + ": the village and a room together")
		tight = tight + 1 if v.follow.close else 0 # swinging past a wall you walk along: your head is not drawn, and it is over in a moment
		if tight == 30: fault(name + ": squeezed against a wall for half a second")
		if v.cam.position.distance_to(v.pos) < 2.2 and v.player.visible: near += 1; close.append(["close"] + state())
	if not room and v._blink.color.a < 1.0:
		var hid: bool = not v.follow.sees(v.pos); gone = gone + 1 if hid else 0
		if hid: lost += 1; close.append(["hidden"] + state())
		if gone == 24: fault(name + ": something stands before you for 0.4 seconds")
		if atan2(v.cam.position.y - v.pos.y - 1.0, Vector2(v.cam.position.x - v.pos.x, v.cam.position.z - v.pos.z).length()) > 0.85: above += 1; close.append(["above"] + state())
	if shots and frames % 6 == 0:
		RenderingServer.render_loop_enabled = true; await process_frame; RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [shots, n], 0.85); print(n, " ", v.pos.snapped(Vector3.ONE * 0.1), " ", v.door.room, " ", snappedf(v.door.dark, 0.01)); n += 1
