extends RefCounted
## The third-person camera, the same sums as the web build's src/game/camera.js. It keeps your angle and never leaves
## the player hidden: past a roof edge it tilts lower or higher, and whatever else stands in
## between (a building, a tree, a bamboo clump, a rock) turns, whole, to a light veil until it is out of the way.

const VIEW_D := 9.7       # metres back
const PITCH := 0.506      # the usual tilt, 29 degrees
const EYE := 1.45         # height of the look-at point
const NEAR := 0.35        # how close to a solid
const ROOM_D := 6.2       # indoors: from above, with the roof lifted off
const ROOM_TILT := 0.99
const FEET := 0.3         # the lowest part of the player that must show past a building
const WAIST := 0.75       # and past a bush
const VEIL := 0.75        # how much of a building in the way disappears
const TILTS := [0.506, 0.4, 0.29, 0.17, 0.62, 0.74, 0.87, 1.05]
const PARTS := ["roof", "body", "right", "left", "front", "back"] # body: what stands inside; the others: roof, walls and porch

class Solid:
	var x: float; var z: float; var r: float; var id: int
	var h: Array[Plane] = []     # a convex shape (inside every plane), or an upright cylinder from y0 to y1
	var y0 := 0.0; var y1 := 0.0; var tree := -1 # tree: which tree or sign it is a part of

var solids: Array[Solid] = []
var leafy: Array[Solid] = []  # the trees and signs among them
var props: Array
var walled: Dictionary
var spot := Vector3.ZERO      # where the camera stands
var look := Vector3.ZERO      # what it looks at
var veils := {}               # prop id -> {part: 0 solid … 1 gone}
var thin := {}                # tree -> how far the whole tree is gone
var d := -1.0
var _go := {}                 # tree -> how far it should go
var _tilt := PITCH
var _room := 0.0
var _aim := PITCH
var _tick := 0
var _was_in := false


func _init(data: Dictionary) -> void:
	props = data.PROPS; walled = data.WALLED
	for s in data.CAMERA.SOLIDS:
		var o := Solid.new(); o.x = s.x; o.z = s.z; o.r = s.r; o.id = int(s.id)
		if s.has("h"):
			for p in s.h: o.h.append(Plane(p[0], p[1], p[2], p[3]))
		else: o.y0 = s.y0; o.y1 = s.y1
		o.tree = int(s.get("tree", -1))
		solids.append(o)
		if o.tree >= 0: leafy.append(o)


## Where the ray from o (unit direction dir) enters the solid, or INF. It is grown by m, but never past o.
static func hit(S: Solid, o: Vector3, dir: Vector3, m: float) -> float:
	var t0 := 0.0; var t1 := INF
	if not S.h.is_empty():
		for p in S.h:
			var s := p.normal.dot(o) - p.d; s -= minf(m, maxf(0.0, s - 0.01))
			var v := p.normal.dot(dir)
			if absf(v) < 1e-6:
				if s > 0.0: return INF
				continue
			if v < 0.0: t0 = maxf(t0, -s / v)
			else: t1 = minf(t1, -s / v)
			if t0 > t1: return INF
		return t0
	var x := o.x - S.x; var z := o.z - S.z; var far := sqrt(x * x + z * z); var r := S.r + minf(m, maxf(0.0, far - S.r - 0.01))
	var a := dir.x * dir.x + dir.z * dir.z; var b := x * dir.x + z * dir.z; var q := b * b - a * (x * x + z * z - r * r)
	if a > 1e-6:
		if q < 0.0: return INF
		var k := sqrt(q); t0 = maxf(t0, (-b - k) / a); t1 = minf(t1, (-b + k) / a)
	elif far > r: return INF
	for e in [[o.y - S.y1 - m, dir.y], [S.y0 - m - o.y, -dir.y]]:
		if absf(e[1]) < 1e-6:
			if e[0] > 0.0: return INF
			continue
		if e[1] < 0.0: t0 = maxf(t0, -e[0] / e[1])
		else: t1 = minf(t1, -e[0] / e[1])
	return t0 if t0 <= t1 else INF


static func _ray(yaw: float, tilt: float) -> Vector3:
	return Vector3(-sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt))


## Only the buildings that the camera could meet when it looks from this side.
func _behind(o: Vector3, yaw: float) -> Array[Solid]:
	var bx := -sin(yaw); var bz := -cos(yaw); var out: Array[Solid] = []
	for S in solids:
		if S.id < 0: break # buildings come first
		var x := S.x - o.x; var z := S.z - o.z; var along := x * bx + z * bz; var r := S.r + NEAR
		if along > -r and along < VIEW_D + r and absf(x * bz - z * bx) < r: out.append(S)
	return out


## Buildings (kind -1) or trees (1) that the camera could be near.
func _near(o: Vector3, kind: int) -> Array[Solid]:
	var out: Array[Solid] = []
	for S in (leafy if kind > 0 else solids):
		if kind < 0 and S.id < 0: break # buildings come first
		var x := S.x - o.x; var z := S.z - o.z; var r := VIEW_D + S.r + 1.0
		if x * x + z * z < r * r: out.append(S)
	return out


## Is S between the camera (len along dir from the head o) and the player: the head, or the body at height low?
static func _blocks(S: Solid, o: Vector3, dir: Vector3, len: float, m: float, low: float) -> bool:
	if hit(S, o, dir, m) < len + 0.3: return true
	var from := o - Vector3(0, EYE - low, 0); var e := o + dir * len - from; var n := e.length()
	return hit(S, from, e / n, m) < n + 0.3


## The camera at c is in S, or that close: a roof would fill the picture.
static func _inside(S: Solid, c: Vector3, m: float) -> bool:
	for p in S.h:
		if p.normal.dot(c) - p.d >= m: return false
	return true


## How much of a tree or sign should go, seen from the camera: all of it when the camera is in it; most of it when it
## hides you, or when its crown hangs large in the picture in front of you (was: it has begun to fade; it then stays longer).
func _thinned(S: Solid, o: Vector3, dir: Vector3, was: bool) -> float:
	var far := Vector2(spot.x - S.x, spot.z - S.z).length()
	if (_inside(S, spot, 0.5) if not S.h.is_empty() else far < S.r + 0.6 and spot.y > S.y0 - 0.6 and spot.y < S.y1 + 0.6): return 1.0
	if _blocks(S, o, dir, d, 0.5 if was else 0.25, WAIST): return VEIL
	if not S.h.is_empty() or S.r < 0.9: return 0.0
	var to := Vector3(S.x, clampf(spot.y, S.y0, S.y1), S.z) - spot; var n := to.length() # to the nearest point of its axis
	return VEIL if S.r / n > (0.27 if was else 0.32) and n < d and acos(clampf(-to.dot(dir) / n, -1.0, 1.0)) - asin(minf(1.0, S.r / n)) < 0.25 + 0.7 * S.r / n + (0.1 if was else 0.0) else 0.0 # the nearer, the further to the side it still counts


## The best tilt for a player looked at from behind (yaw): the usual one when no building is in the way.
func _choose(o: Vector3, yaw: float) -> float:
	var best := PITCH; var cost := INF; var side := _behind(o, yaw)
	for tilt: float in TILTS:
		var dir := _ray(yaw, tilt); var veiled := side.any(func(S): return _blocks(S, o, dir, VIEW_D, NEAR, FEET)); var off := tilt - PITCH
		var c := (0.5 if veiled else 0.0) + (-off * 0.75 if off < 0.0 else off * 0.95) + absf(tilt - _aim) * 0.2
		if c < cost - 1e-6: cost = c; best = tilt
		if tilt == PITCH and not veiled: break
	return best


## One step. p: the player's feet; room: the prop id of the building they are in, or -1.
func follow(p: Vector3, yaw: float, dt: float, room := -1) -> void:
	var o := p + Vector3(0, EYE, 0); var start := d < 0.0
	if start: d = VIEW_D
	_tick += 1
	if room >= 0: _aim = ROOM_TILT
	elif start or _tick % 4 == 0 or _was_in: _aim = _choose(o, yaw) # a fifteenth of a second old at most
	_was_in = room >= 0
	var ease := func(rate: float) -> float: return 1.0 if start else 1.0 - exp(-dt * rate)
	_tilt += (_aim - _tilt) * ease.call(5.0)
	_room += ((1.0 if room >= 0 else 0.0) - _room) * ease.call(6.0)
	d += ((ROOM_D if room >= 0 else VIEW_D) - d) * ease.call(12.0 if room >= 0 else 3.0)
	var dir := _ray(yaw, _tilt)
	spot = o + dir * d
	var ahead := 2.5 * (1.0 - _room) * (d / VIEW_D)
	look = p + Vector3(sin(yaw) * ahead, 1.2 - 0.3 * _room, cos(yaw) * ahead)
	var want := {}
	if room >= 0: # the roof lifts off, and the walls on the camera's side turn to a veil
		var r: float = props[room].get("rot", 0.0); var x := dir.x * cos(r) - dir.z * sin(r); var z := dir.x * sin(r) + dir.z * cos(r); var k := 0.35 * sqrt(x * x + z * z)
		want[room] = {"roof": 1.0, "body": 0.0, "right": VEIL if x > k else 0.0, "left": VEIL if x < -k else 0.0, "front": VEIL if z > k else 0.0, "back": VEIL if z < -k else 0.0}
	for S in _near(o, -1):
		if S.id != room and not want.has(S.id) and (_blocks(S, o, dir, d, 0.35, FEET) or _inside(S, spot, 1.6 if veils.has(S.id) else 1.2)): want[S.id] = {"roof": VEIL, "body": VEIL, "right": VEIL, "left": VEIL, "front": VEIL, "back": VEIL}
	for id in want:
		if not veils.has(id): veils[id] = {"roof": 0.0, "body": 0.0, "right": 0.0, "left": 0.0, "front": 0.0, "back": 0.0}
	for id in veils.keys():
		var v: Dictionary = veils[id]; var w: Dictionary = want.get(id, {}); var k: float = ease.call(9.0)
		for i in PARTS:
			var to: float = w.get(i, 0.0); v[i] += (to - v[i]) * k
			if absf(to - v[i]) < 0.02: v[i] = to
		if w.is_empty() and v.roof == 0.0 and v.body == 0.0: veils.erase(id)
	if start or _tick % 4 == 0:
		_go.clear()
		for S in _near(o, 1):
			var g := _thinned(S, o, dir, thin.has(S.tree))
			if g > _go.get(S.tree, 0.0): _go[S.tree] = g
	for i in _go:
		if not thin.has(i): thin[i] = 0.0
	for i in thin.keys():
		var to: float = _go.get(i, 0.0); var k: float = thin[i] + (to - thin[i]) * ease.call(9.0)
		if to == 0.0 and k < 0.02: thin.erase(i)
		else: thin[i] = to if absf(to - k) < 0.02 else k


## Is the player in plain view: are the straight lines from head and feet to the camera free of everything still solid?
## (Legs behind a stone or a bush are fine; behind a roof they are not.)
func sees(p: Vector3, room := -1) -> bool:
	for y in [EYE, FEET]:
		var o := p + Vector3(0, y, 0); var len := (spot - o).length(); var dir := (spot - o) / len
		if room >= 0: # each wall on the way out: passed above it, or it is a veil
			var P: Dictionary = props[room]; var W: Dictionary = walled[P.kind]; var v: Dictionary = veils.get(room, {}); var c := cos(P.get("rot", 0.0)); var s := sin(P.get("rot", 0.0))
			var x: float = (o.x - P.x) * c - (o.z - P.z) * s; var z: float = (o.x - P.x) * s + (o.z - P.z) * c; var dx := dir.x * c - dir.z * s; var dz := dir.x * s + dir.z * c
			for e in [[x, dx, W.w / 2, "right"], [-x, -dx, W.w / 2, "left"], [z, dz, W.d / 2, "front"], [-z, -dz, W.d / 2, "back"]]:
				if e[1] > 1e-6 and o.y + dir.y * (e[2] - e[0]) / e[1] < 2.95 and v.get(e[3], 0.0) < 0.5: return false
			if v.get("roof", 0.0) < 0.5: return false
		for S in solids:
			if S.id == room and room >= 0 or S.id < 0 and y == FEET: continue
			if hit(S, o, dir, 0.0) <= len - 0.05 and not (S.id >= 0 and veils.get(S.id, {}).get("roof", 0.0) > 0.5) and thin.get(S.tree, 0.0) <= 0.5: return false
	return true
