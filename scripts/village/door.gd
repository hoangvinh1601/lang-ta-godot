extends RefCounted
## Going in at a door and out again, as the web build's src/game/door.js. A house is a closed house for as long as you are
## outside it: no roof lifts, no wall goes. The room is a place of its own, shown alone. Between the two the picture goes
## dark for a blink, right on the threshold, and that is the only moment at which one is swapped for the other.
const SHUT := 0.16
const OPEN := 0.24
var props: Array
var walled: Dictionary
var _floors: Dictionary
const Ground := preload("res://scripts/game/ground.gd")
var earth: Ground # what you stand on, everywhere
var room := -1         # the building whose room is shown: its place in PROPS
var dark := 0.0
var going := false


func _init(data: Dictionary) -> void: props = data.PROPS; walled = data.WALLED; _floors = data.FLOORS; earth = Ground.new(data)


## The building the point is inside (a little inside the walls), or -1.
func inside_of(x: float, z: float) -> int:
	for i in props.size():
		var W = walled.get(props[i].kind)
		if W == null or absf(x - props[i].x) > 7.0 or absf(z - props[i].z) > 7.0: continue
		var q := Ground.own(props[i], x, z)
		if absf(q.x) < W.w / 2 - 0.25 and absf(q.y) < W.d / 2 - 0.25: return i
	return -1


## Height of what you stand on (game/ground.gd): you, the villagers and the ring at your feet all read it here.
func ground(x: float, z: float) -> float: return earth.y(x, z)


## The floor of a building's room.
func floor_of(P: Dictionary) -> float: return _floors[P.kind][0][4]


## Your own house stands: from now on it has a floor and a door like the others.
func settle(P: Dictionary) -> void: earth.settle(P)


## How the ground lies under a ring 1.4 m wide: how steeply it rises along x and z, and between them its height, so on a
## flight of steps the ring lies on them and does not cut into them. A slope is half way up at half the way; the edge of a floor is
## not, and there it stays level.
func lie(x: float, z: float) -> Vector3:
	var y := ground(x, z); var to := func(a: float, b: float) -> float: var far := ground(x + a, z + b); return far if absf(ground(x + a / 2, z + b / 2) - (y + far) / 2) < 0.12 else y
	var e: float = to.call(0.7, 0.0); var w: float = to.call(-0.7, 0.0); var s: float = to.call(0.0, 0.7); var n: float = to.call(0.0, -0.7); var dx := (e - w) / 1.4; var dz := (s - n) / 1.4
	return Vector3(dx, maxf(y, maxf(e + w, s + n) / 2) + 0.2 * Vector2(dx, dz).length(), dz)


## Will you be over a threshold just before it is dark?
func _ahead(p: Vector3, vel: Vector3) -> bool:
	var q := p + vel * SHUT * 0.75; var next := inside_of(q.x, q.z)
	if next == room: return false
	var P: Dictionary = props[room if room >= 0 else next]; var at := Ground.own(P, p.x, p.z); return at.y > 0.0 and absf(at.x) < walled[P.kind].door / 2 + 0.3 # through its door, not up against a wall


## In the room you are held on the threshold until it is dark: where you may stand.
func hold(p: Vector3) -> Vector3:
	if room < 0: return p
	var P: Dictionary = props[room]; var q := Ground.own(P, p.x, p.z); var over: float = q.y - (walled[P.kind].d / 2 - 0.05)
	return p - Vector3(sin(P.get("rot", 0.0)), 0, cos(P.get("rot", 0.0))) * over if over > 0.0 and absf(q.x) < walled[P.kind].w / 2 else p


## One step, after hold(); true at the moment the two are swapped, when it is quite dark.
func step(p: Vector3, vel: Vector3, dt: float) -> bool:
	if not going and dark == 0.0 and (inside_of(p.x, p.z) != room or _ahead(p, vel)): going = true
	if not going: dark = maxf(0.0, dark - dt / OPEN); return false
	dark = minf(1.0, dark + dt / SHUT)
	if dark < 1.0: return false
	var now := inside_of(p.x, p.z); var swap := now != room; room = now; going = false; return swap


## The direction in which you look at a building's front: in the room and on stepping out alike, so "down" always leads out.
func facing(i: int) -> float: return props[i].get("rot", 0.0) + PI
