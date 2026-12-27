extends RefCounted
## The third-person camera, the same sums as the web build's src/game/camera.js (read the why there). It stands behind
## you; when a roof, a wall, a tree or a sign comes near its view it finds another angle by itself. Nothing ever fades.
## The browser build asks the page's own copy (web/camera.js, made from that very file), because GDScript is some thirty
## times slower there; everywhere else the sums below run, a limited number a frame. tests/run_tests.gd compares the two.

const VIEW := {"d": 8.4, "tilt": 0.6, "eye": 1.3, "near": 0.45, "fov": 50.0}
const TALL := 1.75 # a head
const HALF := 0.7  # half a hat with its room
const ROOM := {"d": 7.0, "tilt": 0.68}
const Door := preload("res://scripts/village/door.gd")
const Ground := preload("res://scripts/game/ground.gd")
const BODY := [[1.75, 0.0], [0.95, 0.38], [0.95, -0.38], [0.2, 0.0]] # what must be seen of you: [height, to the side]

class Solid:
	var x: float; var z: float; var r: float; var id: int; var thin := false; var small := false
	var h: Array[Plane] = []     # a convex shape (inside every plane), or an upright cylinder from y0 to y1
	var y0 := 0.0; var y1 := 0.0

var solids: Array[Solid] = []
var props: Array
var walled: Dictionary
var spot := Vector3.ZERO      # where the camera stands
var look := Vector3.ZERO      # what it looks at
var off := 0.0                # how far it has turned from the direction you chose
var _like := 0.6 # the tilt it likes best where you are
var _was := 0.6; var _moved := false # and where it last settled; beside a house, or away from it again: the angle of before has no claim here
var cast: Array = []         # where those stand who perform with you (ACTS in village.json)
var people: Array = []       # and who stands still about you
var wide := 1.78              # the window's width by its height
var close := false            # right at your head: do not draw you
var room := -1                # the building whose room you are in: its place in PROPS (door.gd)
var most_hits := 1500         # how many solids may be looked at in one frame (tests: no limit)

var _d := -1.0; var _tilt := 0.6; var _real := 0.0; var _aim := [0.0, 0.6, 8.4]; var _score := 0.0; var _since := 0.0; var _sweep := 0; var _best = null
var _up := 0.0; var _side := 0.0; var _side_for := 9.0; var _look := 0.6; var _last := INF; var _rush := 0.0; var _yaw := 0.0
var _v := [0.0, 0.0, 0.0]     # speeds of off, tilt and d
var _angles: Array = []; var _rays: Array = []; var _hits := 0; var _js: JavaScriptObject


func _init(data: Dictionary, page := true) -> void:
	props = data.PROPS; walled = data.WALLED
	if page and OS.has_feature("web"): _js = JavaScriptBridge.get_interface("langtaCam")
	if _js: _js.reset(); return
	_mind(data.CAMERA.SOLIDS)
	_angles = data.CAMERA.ANGLES
	for x in [-0.45, -0.25, 0.0, 0.25, 0.45]: for y in [-0.49, -0.3, 0.0, 0.38]:
		if x != 0.0 or y != 0.0: _rays.append(Vector2(x, y))


func _mind(list: Array) -> void:
	for s in list:
		var o := Solid.new(); o.x = s.x; o.z = s.z; o.r = s.r; o.id = int(s.id); o.thin = s.get("thin", false); o.small = s.get("small", false)
		if s.has("h"):
			for p in s.h: o.h.append(Plane(p[0], p[1], p[2], p[3]))
		else: o.y0 = s.y0; o.y1 = s.y1
		solids.append(o)


## Your own house stands: the camera minds it like the others, and the board on the bare plot is gone.
func raise(P: Dictionary, list: Array) -> void:
	if _js: _js.raise(props.find(P)); return
	solids = solids.filter(func(S): return not (S.small and Vector2(S.x - P.x, S.z - P.z).length() < 5.0)); _mind(list)


## Start afresh: the player was put somewhere else.
func reset() -> void:
	if _js: _js.reset()
	_d = -1.0; _last = INF; off = 0.0; _v = [0.0, 0.0, 0.0]; _rush = 0.0; _look = 0.6


## The angle it found becomes the direction you chose (when you take the view in hand): how much to add to your yaw.
func settle() -> float:
	if _js: var k := float(_js.settle()); off = 0.0; return k
	var o := off
	if _last != INF: _last += o; off = 0.0; _v[0] = 0.0; _aim = [0.0, _aim[1], _aim[2]]
	return o


## Where the ray from o (unit direction d) enters the solid, or INF. It is grown by m, but never past o.
func hit(S: Solid, o: Vector3, d: Vector3, m: float) -> float:
	_hits += 1
	var t0 := 0.0; var t1 := INF
	if S.h:
		for p: Plane in S.h:
			var s := p.distance_to(o); s -= minf(m, maxf(0.0, s - 0.01))
			var v := p.normal.dot(d)
			if absf(v) < 1e-6:
				if s > 0.0: return INF
				continue
			if v < 0.0: t0 = maxf(t0, -s / v)
			else: t1 = minf(t1, -s / v)
			if t0 > t1: return INF
		return t0
	var x := o.x - S.x; var z := o.z - S.z; var far := sqrt(x * x + z * z); var r := S.r + minf(m, maxf(0.0, far - S.r - 0.01))
	var a := d.x * d.x + d.z * d.z; var b := x * d.x + z * d.z; var q := b * b - a * (x * x + z * z - r * r)
	if a > 1e-6:
		if q < 0.0: return INF
		var k := sqrt(q); t0 = maxf(t0, (-b - k) / a); t1 = minf(t1, (-b + k) / a)
	elif far > r: return INF
	var s1 := o.y - S.y1; s1 -= minf(m, maxf(0.0, s1 - 0.01)); var s2 := S.y0 - o.y; s2 -= minf(m, maxf(0.0, s2 - 0.01))
	if absf(d.y) < 1e-6: return INF if s1 > 0.0 or s2 > 0.0 or t0 > t1 else t0
	if d.y < 0.0: t0 = maxf(t0, -s1 / d.y); t1 = minf(t1, s2 / d.y)
	else: t1 = minf(t1, -s1 / d.y); t0 = maxf(t0, s2 / d.y)
	return t0 if t0 <= t1 else INF


func _between(S: Solid, a: Vector3, b: Vector3, m: float) -> bool:
	var n := a.distance_to(b)
	return hit(S, a, (b - a) / maxf(n, 1e-6), m) < n


static func _inside(S: Solid, c: Vector3, m: float) -> bool:
	if S.h:
		for p: Plane in S.h:
			if p.distance_to(c) >= m: return false
		return true
	return Vector2(c.x - S.x, c.z - S.z).length() < S.r + m and c.y > S.y0 - m and c.y < S.y1 + m


static func _spot(p: Vector3, yaw: float, tilt: float, d: float) -> Vector3:
	return Vector3(p.x - sin(yaw) * cos(tilt) * d, p.y + 1.3 + sin(tilt) * d, p.z - cos(yaw) * cos(tilt) * d)


func _within(p: Vector3) -> Array[Solid]: # near enough to matter; in a room there is nothing but the room
	var out: Array[Solid] = []
	if room < 0: for q: Vector3 in people: var S := Solid.new(); S.x = q.x; S.z = q.z; S.r = 0.6; S.id = -1; S.y0 = q.y + 0.9; S.y1 = q.y + 1.95; S.small = true; out.append(S) # from the chest to the hat: what hides you right behind you or right before the lens
	for S in solids if room < 0 else out:
		var x := S.x - p.x; var z := S.z - p.z; var r := S.r + 10.4
		if x * x + z * z < r * r: out.append(S)
	return out


## Of a clump you stand among only its heart is a wall, as far as you are from it: the camera stays on your side of it.
static func _among(list: Array[Solid], p: Vector3) -> Array[Solid]:
	var out: Array[Solid] = []
	for S in list:
		var n := Vector2(S.x - p.x, S.z - p.z).length() if S.h.is_empty() and not S.thin and p.y + 1.0 >= S.y0 and p.y + 1.0 <= S.y1 else INF
		if n < S.r + 0.1:
			var heart := Solid.new(); heart.x = S.x; heart.z = S.z; heart.r = maxf(0.1, n - 0.3); heart.id = S.id; heart.y0 = S.y0; heart.y1 = S.y1; out.append(heart)
		else: out.append(S)
	return out


func _near(p: Vector3) -> Array[Solid]: return _among(_within(p), p)


## The direction in which the camera sees a point of the picture, -0.5 to 0.5 from its middle.
static func _through(yaw: float, tilt: float, a: float, b: float) -> Vector3:
	var k := 0.932; var sy := sin(yaw); var cy := cos(yaw); var st := sin(tilt); var ct := cos(tilt)
	return Vector3(sy * ct - cy * a * k * 1.78 + sy * st * b * k, -st + ct * b * k, cy * ct + sy * a * k * 1.78 + cy * st * b * k).normalized()


## In a doorway you are seen through it, though the camera's simple house has none: it takes you as standing just in front.
func _doorway(p: Vector3) -> Vector3:
	for P in props:
		var W = walled.get(P.kind)
		if W == null or absf(p.x - P.x) > 7.0 or absf(p.z - P.z) > 7.0: continue
		var q := Ground.own(P, p.x, p.z); var over: float = W.d / 2 + 0.32 - q.y
		if over > 0.0 and over < W.d and absf(q.x) < W.door / 2 + 0.3: return p + Vector3(sin(P.get("rot", 0.0)), 0, cos(P.get("rot", 0.0))) * over
	return p


## How bad the view from this angle is. 0: the usual place with nothing near; 10 or more: you are hidden or the camera is in something.
func cost(near: Array[Solid], p: Vector3, yaw: float, tilt: float, d: float, base: float, best: float, post := 1.0) -> float: # post: what a thin trunk before you counts for, less where you only may get to
	var c := _spot(p, yaw, tilt, d); var sx := cos(yaw); var sz := -sin(yaw); var hidden := 0; var crossed := 0
	var list: Array[Solid] = [] # only what can stand in the picture nearer than you: one short sum each, in place of fifteen long ones
	for S in near:
		var x := S.x - c.x; var z := S.z - c.z; var on := z * sx - x * sz
		if on > -S.r and on < d + S.r and absf(x * sx + z * sz) < S.r + 0.6 + minf(1.35 * (on + S.r), 0.75 * d): list.append(S)
	for e in BODY:
		var o := Vector3(p.x + sx * e[1], p.y + e[0], p.z + sz * e[1]); var solid := false
		for S in list:
			if (crossed > 2 if S.thin else solid) or not _between(S, o, c, 0.2 if S.thin else 0.12): continue
			if S.thin: crossed += 1
			else: solid = true
		if solid: hidden += 1
	for S in list:
		if not S.thin and _inside(S, c, VIEW.near): hidden += 3; break
	if hidden: return 9.0 + hidden + absf(yaw - base) * 0.1 + d * 0.03
	var full := 0.0
	for e: Vector2 in _rays:
		var r := _through(yaw, tilt, e.x, e.y); var t := INF; var flat := r.x * r.x + r.z * r.z
		for S in list:
			var side := r.x * (S.z - c.z) - r.z * (S.x - c.x)
			if side * side > S.r * S.r * flat: continue # past it, seen from above: no need to work it out
			var h := hit(S, c, r, 0.0); if h < (4.0 if S.small else t): t = minf(t, h) # a sign, a flag or a villager only when right before the lens
			if t < 4.0: break # nothing counts for more
		if t < d - 0.8: full += (0.6 if e.y < 0.0 else 1.0) * (4.0 if t < 4.0 else 1.0)
	var trunk := 0.0
	for S in list:
		if S.thin and c.y < S.y1:
			var x := S.x - c.x; var z := S.z - c.z; var n := sqrt(x * x + z * z); var mid := (x * sin(yaw) + z * cos(yaw)) / n
			if n < 4.5 and mid > 0.6: trunk += minf(2.0, 2.4 / n - 0.53) * (1.3 if mid > 0.88 else 0.6)
	return trunk + full * 0.4 + crossed * post + absf(yaw - base) * 0.95 + absf(tilt - best) * 0.9 + (1.0 - d / VIEW.d) * 0.9


## How much of the others who perform with you is missing: behind a roof, behind you, or past the side of the picture.
func missing(list: Array[Solid], p: Vector3, yaw: float, tilt: float, d: float) -> float:
	var c := _spot(p, yaw, tilt, d); var edge := tan(deg_to_rad(VIEW.fov / 2.0)) * wide; var n := 0.0
	for q: Vector3 in cast:
		var x := q.x - c.x; var z := q.z - c.z; var deep := x * sin(yaw) + z * cos(yaw); var aside := absf(z * sin(yaw) - x * cos(yaw)); var hidden := aside < HALF
		for S in list:
			if not hidden and not S.thin and _between(S, q + Vector3(0, TALL, 0), c, 0.1): hidden = true
		n += (0.6 if hidden else 0.0) + 3.0 * maxf(0.0, (aside + HALF) / maxf(1.0, deep) / edge - 1.0)
	return n


func _blocked(list: Array[Solid], c: Vector3, p: Vector3) -> bool:
	for S in list:
		if not S.thin and _between(S, Vector3(p.x, p.y + VIEW.eye, p.z), c, 0.2): return true
	return false


## The same angle, by the short way round from where it is.
static func _nearest(o: float, from: float) -> float: return o + TAU * roundf((from - o) / TAU)


## The angle [o, t, d] judged from here, from where you will be soon, and on the way there. limit: what cannot beat it is not worked out.
## The tilt it likes best here: beside a house, before or behind it, a lower one, or half the picture is roof; from lower down you see its walls.
func _rest(p: Vector3) -> float:
	for P in props:
		var W = walled.get(P.kind)
		if W == null or absf(p.x - P.x) > 11.0 or absf(p.z - P.z) > 11.0: continue
		var q := Ground.own(P, p.x, p.z); var out := Vector2(maxf(0.0, absf(q.x) - W.w / 2), maxf(0.0, absf(q.y) - W.d / 2)).length()
		if out > 0.0 and out < 6.0: return VIEW.tilt - 0.36 * minf(1.0, (6.0 - out) / 4.0)
	return VIEW.tilt


func _judge(A: Array, limit: float, list: Array[Solid], at: Vector3, soon: Array, yaw: float, vel: Vector3, first: bool) -> float: # first: starting afresh there is no way to go and nothing to pass
	var o: float = A[0]; var t: float = A[1]; var d: float = A[2]; var turn := absf(_nearest(o, _aim[0]) - _aim[0])
	var move: float = 0.0 if first else turn * 0.22 + (0.2 if turn > 0.7 else 0.0) + ((1.0 if _side_for < 2.5 else 0.3) if o * _side < 0.0 else 0.0) + absf(t - _aim[1]) * 0.15
	var least: float = move + absf(o) * 0.95 + absf(t - _like) * 0.9 + (1.0 - d / VIEW.d) * 0.9
	if least >= limit: return least
	var now := cost(list, at, yaw + o, t, d, yaw, _like) + (missing(list, at, yaw + o, t, d) if cast else 0.0)
	if now > 9.0: return now + 3.0
	if now + move >= limit: return now + move
	var next := now
	for q in soon: next = maxf(next, cost(q[1], q[0], yaw + o, t, d, yaw, _like, 0.4))
	if next > 9.0: return next
	var way := 0.0
	if o != _aim[0] and not first:
		for k: float in [0.35, 0.7]:
			var then := at + Vector3(vel.x, 0, vel.z) * k * 0.8 # where you are when that much of the swing is done
			if _blocked(list, _spot(then, yaw + off + (_nearest(o, off) - off) * k, _tilt + (t - _tilt) * minf(1.0, k * 1.8), maxf(2.5, _d + (d - _d) * k)), then): way += 0.6
	var to := _spot(at, yaw + o, t, d); var ex := to.x - spot.x; var ez := to.z - spot.z; var e2 := ex * ex + ez * ez; var brush := 0.0
	if e2 > 0.3 and not first:
		for S in list:
			if S.thin:
				var k := clampf(((S.x - spot.x) * ex + (S.z - spot.z) * ez) / e2, 0.0, 1.0)
				if Vector2(spot.x + ex * k - S.x, spot.z + ez * k - S.z).length() < 0.6: brush = 0.8
	return next + way + brush + move


## A spring without overshoot; i: which of the speeds in _v is its own.
func _spring(from: float, i: int, to: float, time: float, top: float, dt: float) -> float:
	var w := 2.0 / time; var x := w * dt; var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x); var most := top * time
	var gap := clampf(from - to, -most, most); var v: float = _v[i]; var q := (v + w * gap) * dt
	_v[i] = (v - w * q) * e
	return from - gap + (gap + q) * e


static func _places(list: Array) -> String: return JSON.stringify(list.map(func(q): return {"x": q.x, "y": q.y, "z": q.z})) if list else ""


## One step. p: the player's feet; yaw: the direction you chose; vel: how you move; held: seconds since you last turned the
## view by hand; into: the building whose room you are in, or -1. Coming in or out it starts afresh, in the dark.
func follow(p: Vector3, yaw: float, dt: float, vel := Vector3.ZERO, held := 9.0, into := -1) -> void:
	if _js:
		var a := str(_js.step(p.x, p.y, p.z, yaw, dt, vel.x, vel.y, vel.z, held, into, wide, _places(cast), _places(people))).split_floats(",")
		spot = Vector3(a[0], a[1], a[2]); look = Vector3(a[3], a[4], a[5]); off = a[6]; close = a[7] > 0.0; room = into; _yaw = yaw + off; return
	if room != into: reset(); room = into
	var first := _d < 0.0; _hits = 0
	if first:
		off = 0.0; _tilt = VIEW.tilt; _d = VIEW.d; _real = VIEW.d; _aim = [0.0, ROOM.tilt if into >= 0 else _rest(_doorway(p)), VIEW.d]; _score = 0.0; _was = _rest(_doorway(p)); _moved = false; _since = 0.0; _sweep = 0; _best = null; _up = p.y; _side = 0.0; _side_for = 9.0
		spot = Vector3(NAN, NAN, NAN)
	_up += (p.y - _up) * minf(1.0, dt * 8.0)
	var at := _doorway(Vector3(p.x, _up, p.z)) if room < 0 else Vector3(p.x, _up, p.z); var all := _within(at); var list := _among(all, at)
	if room >= 0: _aim = [0.0, ROOM.tilt, ROOM.d]; _best = null; _sweep = 0; _score = 0.0
	else:
		var go := vel if vel.length() > 0.5 else Vector3(sin(yaw) * 1.6, 0, cos(yaw) * 1.6); var soon := []
		for t in [0.6, 1.2]:
			var q := _doorway(Vector3(at.x + go.x * t, at.y + vel.y * t, at.z + go.z * t)); var free := true
			for S in list:
				if not S.thin and _between(S, at + Vector3.UP, Vector3(q.x, at.y + 1.0, q.z), 0.25): free = false; break
			if free: soon.append([q, _among(all, q)])
		_since += dt; _side_for += dt; _like = _rest(at)
		if absf(_like - _was) > 0.1: _was = _like; _moved = true
		var turned := _last != INF and absf(yaw - _last) > 1e-4; var hand := turned or held < (0.25 if _score >= 10.0 else 0.9); _last = yaw
		if hand: off = _nearest(off, 0.0) * exp(-dt * 5.0); _aim = [0.0, _aim[1], _aim[2]]; _best = null; _sweep = 0
		var n := _angles.size() if first else (26 if _score >= 10.0 else 13)
		if _sweep == 0: _best = null; _score = _judge(_aim, INF, list, at, soon, yaw, vel, first)
		while n > 0 and _sweep < _angles.size() and (first or _hits < most_hits):
			var A: Array = _angles[_sweep]; _sweep += 1; n -= 1
			if hand and A[0] != 0.0: continue
			var k := _judge(A, _best[0] if _best else INF, list, at, soon, yaw, vel, first)
			if _best == null or k < _best[0]: _best = [k, A]
		if _sweep >= _angles.size():
			if _best and (_best[0] < _score if first else (_best[0] < 9.0 or (_best[0] < _score - 1.5 and _since > 0.7)) if _score >= 10.0 else _best[0] < _score - (0.04 if _moved else 0.16) and _since > 0.8):
				_aim = _best[1]; _since = 0.0; var s := signf(_aim[0])
				if s != 0.0 and s != _side: _side = s; _side_for = 0.0
			_sweep = 0; if not hand and _since > 0.8: _moved = false
	_rush = 0.6 if _score >= 10.0 or close else maxf(0.0, _rush - dt)
	var hurry := 0.26 if _rush > 0.0 else 0.55
	if first: off = _aim[0]; _tilt = _aim[1]; _d = _aim[2]
	else: off = _spring(off, 0, _nearest(_aim[0], off), hurry, 4.0 if _rush > 0.0 else 2.2, dt); _tilt = _spring(_tilt, 1, _aim[1], hurry * 0.6, 3.0 if _rush > 0.0 else 1.2, dt); _d = _spring(_d, 2, _aim[2], hurry, 9.0, dt)
	_yaw = yaw + off
	var o := at + Vector3(0, VIEW.eye, 0); var dir := _spot(at, _yaw, _tilt, 1.0) - o; var reach := INF
	for S in list:
		if not S.thin and not S.small: reach = minf(reach, hit(S, o, dir, 0.2))
	var most := maxf(0.2, minf(_d, reach - 0.1)); _real = most if most < _real or first else minf(most, _real + dt * (2.0 + (most - _real) * 4.0))
	spot = _spot(at, _yaw, _tilt, _real); close = _real < 1.9 # you turned your back to a wall: no room behind you, so you look out past your own head (it is not drawn) until your hand lets go and a better angle is found
	var ahead := 0.0 if room >= 0 else 2.6 * (_real / VIEW.d)
	look = Vector3(at.x + sin(_yaw) * ahead, at.y + VIEW.eye + (-0.15 if room >= 0 else 0.25), at.z + cos(_yaw) * ahead)
	_look = atan2(spot.y - look.y, Vector2(look.x - spot.x, look.z - spot.z).length())


## Which walls of the room stand between you and the camera, and are left out: right, left, front with the porch, back.
func open_walls() -> Array:
	var r: float = props[room].get("rot", 0.0); var dx := -sin(_yaw); var dz := -cos(_yaw); var x := dx * cos(r) - dz * sin(r); var z := dx * sin(r) + dz * cos(r)
	return [x > 0.3, x < -0.3, z > 0.3, z < -0.3]


## Are you in plain view: straight lines from hat, body and feet to the camera, free of everything (thin posts do not count)
func sees(q: Vector3) -> bool:
	var p := _doorway(q) if room < 0 else q
	for S in _near(p):
		if S.thin: continue
		for e in BODY:
			if _between(S, p + Vector3(0, e[0], 0), spot, 0.0): return false
	return true
