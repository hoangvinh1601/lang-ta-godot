extends RefCounted
## The third-person camera, the same sums as the web build's src/game/camera.js. It keeps your angle and never leaves
## the player hidden: near a roof edge or a tree it tilts lower or higher, a rock pulls it closer, it looks through leaves and trunks but never stops inside them, and a
## building that stands in between turns, whole, to a light veil until it is out of the way.

const VIEW_D := 9.7       # metres back
const PITCH := 0.506      # the usual tilt, 29 degrees
const EYE := 1.45         # height of the look-at point
const NEAR := 0.35        # how close to a solid
const MIN_D := 2.2        # never closer to you
const ROOM_D := 6.2       # indoors: from above, with the roof lifted off
const ROOM_TILTS := [0.99, 1.2, 0.8, 0.62]
const FEET := 0.3         # the lowest part of the player that must show too
const VEIL := 0.75        # how much of a building in the way disappears
const TILTS := [0.506, 0.4, 0.29, 0.17, 0.62, 0.74, 0.87, 1.05]
const TURNS := [0.0, 0.35, -0.35, 0.7, -0.7]
const PARTS := ["roof", "body", "right", "left", "front", "back"] # body: what stands inside; the others: roof, walls and porch

class Solid:
	var x: float; var z: float; var r: float; var id: int
	var h: Array[Plane] = []     # a convex shape (inside every plane), or an upright cylinder from y0 to y1
	var y0 := 0.0; var y1 := 0.0; var leaf := false # leaf: thins out round the player

var solids: Array[Solid] = []
var props: Array
var walled: Dictionary
var spot := Vector3.ZERO      # where the camera stands
var look := Vector3.ZERO      # what it looks at
var veils := {}               # prop id -> {part: 0 solid … 1 gone}
var d := -1.0
var _tilt := PITCH
var _turn := 0.0
var _room := 0.0
var _best := [PITCH, 0.0, VIEW_D] # tilt, turn, distance
var _tick := 0
var _was_in := false


func _init(data: Dictionary) -> void:
	props = data.PROPS; walled = data.WALLED
	for s in data.CAMERA.SOLIDS:
		var o := Solid.new(); o.x = s.x; o.z = s.z; o.r = s.r; o.id = int(s.id)
		if s.has("h"):
			for p in s.h: o.h.append(Plane(p[0], p[1], p[2], p[3]))
		else: o.y0 = s.y0; o.y1 = s.y1
		o.leaf = s.has("leaf")
		solids.append(o)


static func hit(S: Solid, o: Vector3, dir: Vector3, m: float) -> float:
	return _span(S, o, dir, m).x


## Where the ray from o (unit direction dir) enters and leaves the solid, or (INF, INF). It is grown by m, but never past o.
const MISS := Vector2(INF, INF)
static func _span(S: Solid, o: Vector3, dir: Vector3, m: float) -> Vector2:
	var t0 := 0.0; var t1 := INF
	if not S.h.is_empty():
		for p in S.h:
			var s := p.normal.dot(o) - p.d; s -= minf(m, maxf(0.0, s - 0.01))
			var v := p.normal.dot(dir)
			if absf(v) < 1e-6:
				if s > 0.0: return MISS
				continue
			if v < 0.0: t0 = maxf(t0, -s / v)
			else: t1 = minf(t1, -s / v)
			if t0 > t1: return MISS
		return Vector2(t0, t1)
	var x := o.x - S.x; var z := o.z - S.z; var far := sqrt(x * x + z * z); var r := S.r + minf(m, maxf(0.0, far - S.r - 0.01))
	var a := dir.x * dir.x + dir.z * dir.z; var b := x * dir.x + z * dir.z; var q := b * b - a * (x * x + z * z - r * r)
	if a > 1e-6:
		if q < 0.0: return MISS
		var k := sqrt(q); t0 = maxf(t0, (-b - k) / a); t1 = minf(t1, (-b + k) / a)
	elif far > r: return MISS
	for e in [[o.y - S.y1 - m, dir.y], [S.y0 - m - o.y, -dir.y]]:
		if absf(e[1]) < 1e-6:
			if e[0] > 0.0: return MISS
			continue
		if e[1] < 0.0: t0 = maxf(t0, -e[0] / e[1])
		else: t1 = minf(t1, -e[0] / e[1])
	return Vector2(t0, t1) if t0 <= t1 else MISS


static func _ray(yaw: float, tilt: float) -> Vector3:
	return Vector3(-sin(yaw) * cos(tilt), sin(tilt), -cos(yaw) * cos(tilt))


## Only what the camera could meet when it looks from this side.
func _behind(o: Vector3, yaw: float) -> Array[Solid]:
	var bx := -sin(yaw); var bz := -cos(yaw); var out: Array[Solid] = []
	for S in solids:
		var x := S.x - o.x; var z := S.z - o.z; var along := x * bx + z * bz; var r := S.r + NEAR
		if along > -r and along < VIEW_D + r and absf(x * bz - z * bx) < r: out.append(S)
	return out


## How far back the camera can go: up to the first hard thing, and not to a stop inside leaves or a trunk.
static func _in_way(list: Array[Solid], o: Vector3, dir: Vector3, len := VIEW_D) -> float:
	var t := len; var leaves := []
	for S in list:
		if S.id >= 0: continue
		var s := _span(S, o, dir, NEAR)
		if not S.leaf: t = minf(t, s.x)
		elif s.x < t: leaves.append(s)
	leaves.sort_custom(func(a, b): return a.y > b.y)
	for s in leaves:
		if s.x < t and t < s.y: t = s.x
	return t


## The buildings between the camera (len along dir from the head o) and the player, head or feet.
static func _between(list: Array[Solid], o: Vector3, dir: Vector3, len: float, m: float, first := false) -> Array:
	var low := o - Vector3(0, EYE - FEET, 0); var e := o + dir * len - low; var n := e.length(); e /= n; var out := []
	for S in list:
		if S.id >= 0 and (hit(S, o, dir, m) < len + 0.3 or hit(S, low, e, m) < n + 0.3):
			if not out.has(S.id): out.append(S.id)
			if first: break
	return out


## The best tilt and distance for a player looked at from behind (yaw): full distance and the usual tilt when free.
func _choose(o: Vector3, yaw: float) -> Array:
	var best := []; var cost := INF
	for turn in TURNS:
		var side := _behind(o, yaw + turn)
		for tilt in TILTS:
			var dir := _ray(yaw + turn, tilt); var len := maxf(MIN_D, _in_way(side, o, dir)); var veiled := not _between(side, o, dir, len, NEAR, true).is_empty(); var off: float = tilt - PITCH
			var c: float = (0.5 if veiled else 0.0) + (-off * 0.75 if off < 0.0 else off * 0.95) + (1.0 - len / VIEW_D) * 1.3 + (0.3 if len < 3.5 else 0.0) + absf(tilt - _best[0]) * 0.2 + absf(turn) * 0.5 + absf(turn - _best[1]) * 0.2
			if c < cost - 1e-6: cost = c; best = [tilt, turn, len]
			if tilt == PITCH and not veiled and len == VIEW_D: break
		if cost < 0.7: break
	return best


## Indoors: the first tilt with room to stand back (a palm may lean over the house).
func _above(o: Vector3, yaw: float) -> Array:
	var best := []; var side := _behind(o, yaw)
	for tilt in ROOM_TILTS:
		var len := _in_way(side, o, _ray(yaw, tilt), ROOM_D)
		if best.is_empty() or len > best[2]: best = [tilt, 0.0, len]
		if best[2] >= 4.0: break
	return best


## One step. p: the player's feet; room: the prop id of the building they are in, or -1.
func follow(p: Vector3, yaw: float, dt: float, room := -1) -> void:
	var o := p + Vector3(0, EYE, 0); var start := d < 0.0
	if start: d = VIEW_D
	_tick += 1
	if room >= 0: _best = _above(o, yaw)
	elif start or _tick % 4 == 0 or _was_in: _best = _choose(o, yaw) # a fifteenth of a second old at most
	_was_in = room >= 0
	var ease := func(rate: float) -> float: return 1.0 if start else 1.0 - exp(-dt * rate)
	_tilt += (_best[0] - _tilt) * ease.call(5.0); _turn += (_best[1] - _turn) * ease.call(4.0); yaw += _turn
	_room += ((1.0 if room >= 0 else 0.0) - _room) * ease.call(6.0)
	d += (_best[2] - d) * ease.call(12.0 if _best[2] < d else 3.0)
	var dir := _ray(yaw, _tilt); var side := _behind(o, yaw)
	if room < 0: d = minf(d, maxf(MIN_D, _in_way(side, o, dir))) # never inside a tree or a rock, even half-way through a move
	spot = o + dir * d
	var ahead := 2.5 * (1.0 - _room) * minf(1.0, d / VIEW_D)
	look = p + Vector3(sin(yaw) * ahead, 1.2 - 0.3 * _room, cos(yaw) * ahead)
	var want := {}
	if room >= 0: # the roof lifts off, and the walls on the camera's side turn to a veil
		var r: float = props[room].get("rot", 0.0); var x := dir.x * cos(r) - dir.z * sin(r); var z := dir.x * sin(r) + dir.z * cos(r); var k := 0.35 * sqrt(x * x + z * z)
		want[room] = {"roof": 1.0, "body": 0.0, "right": VEIL if x > k else 0.0, "left": VEIL if x < -k else 0.0, "front": VEIL if z > k else 0.0, "back": VEIL if z < -k else 0.0}
	for id in _between(side, o, dir, d, 0.2):
		if id != room: want[id] = {"roof": VEIL, "body": VEIL, "right": VEIL, "left": VEIL, "front": VEIL, "back": VEIL}
	for id in want:
		if not veils.has(id): veils[id] = {"roof": 0.0, "body": 0.0, "right": 0.0, "left": 0.0, "front": 0.0, "back": 0.0}
	for id in veils.keys():
		var v: Dictionary = veils[id]; var w: Dictionary = want.get(id, {}); var k: float = ease.call(9.0)
		for i in PARTS:
			var to: float = w.get(i, 0.0); v[i] += (to - v[i]) * k
			if absf(to - v[i]) < 0.02: v[i] = to
		if w.is_empty() and v.roof == 0.0 and v.body == 0.0: veils.erase(id)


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
			if S.leaf:
				var s := _span(S, o, dir, 0.0)
				if s.x < len and len < s.y: return false # the camera itself is in the leaves
				continue
			if hit(S, o, dir, 0.0) <= len - 0.05 and not (S.id >= 0 and veils.get(S.id, {}).get("roof", 0.0) > 0.5): return false
	return true
