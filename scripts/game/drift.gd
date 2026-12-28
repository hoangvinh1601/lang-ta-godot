extends RefCounted
## What comes and goes along the river by itself, the same as the web build's src/game/drift.js: where each thing is and what of it is solid, not how it looks.

const AHEAD := 0.62 # your head, ahead of your middle as you swim (the clip in chibi.glb)
const CLEAR := 0.95 # ducks keep this far from you
## A rowed hull as discs along its keel: [metres from its middle, radius]. Those tied up stand in village.json.
const SAMPAN := [[-1.9, 0.5], [-1.3, 0.65], [-0.6, 0.68], [0.1, 0.67], [0.8, 0.62], [1.4, 0.48], [2.0, 0.34], [2.5, 0.15]]

var boats: Array; var ducks: Dictionary
var rowed: Array # how far each boat has been rowed


func _init(of: Dictionary) -> void: boats = of.boats; ducks = of.ducks; rowed = boats.map(func(b): return float(b.from))


## d metres along a course: up one side, round the end, down the other side, round again. x, z, and which way it faces.
static func lap(c: Dictionary, d: float) -> Vector3:
	var turn: float = PI * c.r; d = fposmod(d, 2.0 * (c.len + turn)); var back: bool = d >= c.len + turn; var s := -1.0 if back else 1.0; var way := PI if back else 0.0
	if back: d -= c.len + turn
	if d < c.len: return Vector3(c.x + s * c.r, c.z + s * (d - c.len / 2.0), way)
	var a: float = (d - c.len) / c.r; return Vector3(c.x + s * cos(a) * c.r, c.z + s * (c.len / 2.0 + sin(a) * c.r), way - a)


func boat_at(i: int) -> Vector3: return lap(boats[i], rowed[i])


## you: where you are; wet: in the water, and then a boat you are in the way of waits.
func row(dt: float, you: Vector2, wet: bool) -> void:
	for i in boats.size(): var q := boat_at(i); if not (wet and Vector2(q.x, q.y).distance_to(you) < 4.0): rowed[i] += boats[i].speed * dt


## What floats by near you just now, as solid as what stands (walk.gd).
func afloat(x: float, z: float) -> Array:
	var out := []; if absf(x - 41.0) > 5.0: return out
	for i in boats.size():
		var q := boat_at(i)
		if absf(q.y - z) < 5.0: for d in SAMPAN: out.append({"kind": "boat", "x": q.x + sin(q.z) * d[0], "z": q.y + cos(q.z) * d[0], "r": d[1]})
	return out


func duckling(i: int, t: float) -> Vector3: return lap(ducks, t * ducks.speed - i * ducks.gap - (0.25 if i else 0.0)) # the first is their mother


## Ducks are nobody's wall: they paddle out of your way, clear of you from head to foot, and never up the bank. you: x, z, which way you face.
static func shy(q: Vector3, you: Vector3) -> Vector2:
	var at := Vector2(q.x, q.y); var way := Vector2(sin(you.z), cos(you.z)); var me := Vector2(you.x, you.y); me += way * clampf((at - me).dot(way), 0.0, AHEAD)
	var d := at - me; var l := d.length(); if l >= CLEAR: return at
	var x := clampf(me.x + (d.x / l * CLEAR if l > 1e-3 else CLEAR), 38.45, 43.55); var side := sqrt(maxf(0.0, CLEAR * CLEAR - (x - me.x) * (x - me.x)))
	return Vector2(x, me.y + (-side if d.y < 0.0 else side))
