extends RefCounted
## The village answers you. What you do becomes a word (went into the water, stood in the lettuce, bumped into someone, climbed,
## won…); the tables in village.json (REACT, from the web build's src/game/react.js) say who or what answers to it, and how.
const Walk := preload("res://scripts/game/walk.gd")
const Ground := preload("res://scripts/game/ground.gd")
var data: Dictionary
var T: Dictionary          # the tables
var quiet := 0.0           # nobody speaks before then, so the village never talks all at once
var trod: Array = []     # where you trod on what grows, newest last: {x, y, z, t}
var rand := func() -> float: return randf()
var _cool := {}            # who has just answered to what, until when
var _was := {}; var _beside := {}


func _init(village: Dictionary) -> void: data = village; T = data.REACT


func _order(row: Dictionary, id: String) -> int: return 0 if row.who == id else (2 if row.who == "any" else (1 if row.who == T.KIND_OF[id] else 9))


## Something happened at (x, z). Returns who answers: [{id, say, act}], the first one speaks; or [{house, say}], a voice from indoors.
## of: whose bed it is; only: this one villager and nobody else.
func answer(on: String, x: float, z: float, t: float, of := -1, only := "") -> Array:
	var near: Array = []; var out: Array = []; var rows: Array = T.ANSWERS.filter(func(r): return r.on == on)
	for n in data.NPCS:
		if only != "" and n.id != only: continue
		var d := Walk.npc_pos(n, t).distance_to(Vector2(x, z)); var mine: Array = rows.filter(func(r): return _order(r, n.id) < 9 and d < r.within)
		if mine.is_empty(): continue
		var row: Dictionary = mine[0]
		for r in mine: if _order(r, n.id) < _order(row, n.id): row = r
		near.append([0 if row.who == n.id else 1, d, n.id, row])
	near.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for e in near:
		var row: Dictionary = e[3]; if out.size() >= int(row.get("crowd", 1)): break
		var key := "%s %s" % [on, e[2]]
		if t < _cool.get(key, 0.0): # the one who would answer just did: the next one along does not take over
			if row.has("crowd"): continue
			return out
		_cool[key] = t + row.cool; out.append({"id": e[2], "act": row.act, "say": _speak(row, t) if out.is_empty() else ""})
	var home: Array = rows.filter(func(r): return r.get("home", false))
	if near.is_empty() and not home.is_empty() and of >= 0 and t >= _cool.get(on, 0.0):
		_cool[on] = t + home[0].cool; var say := _speak(home[0], t); if say != "": out.append({"house": of, "say": say})
	return out


## What somebody says of their own accord: their own lines only when they have time for you, small talk of their kind any time;
## no line twice in a while, whoever says it. "" when everything has been said lately.
var _said := {}; var _spoke := {}
func chat(n: Dictionary, t: float) -> String:
	if t < _spoke.get(n.id, 0.0): return ""
	var C: Dictionary = T.TALK; var fresh: Array = ([] if Walk.activity(n, t).busy else n.get("lines", [])) + C[T.KIND_OF[n.id]]; fresh = fresh.filter(func(l): return t >= _said.get(l, 0.0))
	if fresh.is_empty(): return ""
	var line: String = fresh[mini(int(rand.call() * fresh.size()), fresh.size() - 1)]; _said[line] = t + C.again; _spoke[n.id] = t + C.rest; return line


func _speak(row: Dictionary, t: float) -> String:
	if t < quiet and row.act != "scold": return "" # who scolds you does not wait
	quiet = t + 2.8; return row.say[mini(int(rand.call() * row.say.size()), row.say.size() - 1)]


## What you have just done, from one look at you (walk.gd me) to the next: [[what, more], …]
func happened(p: Dictionary, earth: Ground, t: float) -> Array:
	var was: Dictionary = p.duplicate() if _was.is_empty() else _was; var out := []; _was = p.duplicate()
	if p.on != was.on:
		if p.swim: out.append(["swim", -1])
		elif p.wade: out.append(["wade", -1])
		elif was.swim or was.wade: out.append(["ashore", -1])
		if p.on == "bed": var b := earth.soil(p.x, p.z); out.append(["plot" if b.has("plot") else "bed", int(b.get("of", -1))])
		if p.on == "rice": out.append(["rice", -1])
	if p.air != null and was.air == null: out.append(["hop", -1])
	if p.air == null and was.air != null: out.append(["land", -1])
	if not p.hit.is_empty() and p.hit != was.hit: out.append(["bump", p.hit.npc] if p.hit.has("npc") else ["thing", p.hit])
	if p.sprint and Vector2(p.vx, p.vz).length() > 0.7: out.append(["race", -1])
	for n in data.NPCS: # coming up to somebody who has time for you
		var d := Walk.npc_pos(n, t).distance_to(Vector2(p.x, p.z))
		if d > 6.0: _beside[n.id] = false
		elif d < 4.5 and not _beside.get(n.id, false):
			_beside[n.id] = true
			if not Walk.activity(n, t).busy: out.append(["near", n.id])
	return out


## A new footprint on what grows? It lies flat, and stands up again after a while.
func tread(p: Dictionary, y: float, t: float) -> bool:
	var P: Dictionary = T.PRINT
	while not trod.is_empty() and t - trod[0].t > P.stay: trod.pop_front()
	if p.on == "" or not data.SOIL[p.on].get("soft", false): return false
	if not trod.is_empty() and Vector2(trod[-1].x - p.x, trod[-1].z - p.z).length() < P.gap: return false
	if trod.size() >= int(P.most): trod.pop_front()
	trod.append({"x": p.x, "y": y, "z": p.z, "t": t}); return true


## How flat, 0 to 1: quickly down, slowly up again; the oldest ones begin to rise when there are many.
func flatness(i: int, t: float) -> float:
	var P: Dictionary = T.PRINT; var age: float = t - trod[i].t
	return minf(minf(1.0, age * 8.0 + 0.2), minf(maxf(0.0, (P.stay - age) / P.rise), (i + 1 + P.most - trod.size()) / 5.0))


# --- animals that move by themselves: {x, z, face}, one step of dt seconds -------------------------------------
static func _go(a: Dictionary, x: float, z: float, most: float, dt: float) -> void:
	var d := Vector2(x - a.x, z - a.z); if d.length() <= 0.02: return
	var step := d.limit_length(most * dt); a.x += step.x; a.z += step.y; a.face = lerp_angle(a.face, atan2(d.x, d.y), minf(1.0, dt * 6.0))


## A duck keeps to its pond ({x, z, r}): it paddles about, and away from whoever comes close. True when it takes fright.
func duck(a: Dictionary, pond: Dictionary, you: Vector2, t: float, dt: float) -> bool:
	var D: Dictionary = T.ANIMALS.duck; var off := Vector2(a.x, a.z) - you; var d := maxf(off.length(), 1e-3); var was: bool = a.get("scared", false); a.scared = d < D.flee
	var to: Vector2 = Vector2(sin(t * 0.11 + a.i * 2.1), cos(t * 0.13 + a.i * 2.1)) * pond.r * 0.55; var mid := Vector2(pond.x, pond.z)
	if a.scared: to = Vector2(a.x, a.z) + off / d * 2.0 + Vector2(-off.y, off.x) / d * (a.i - 1) * 2.5 - mid
	to = mid + to.limit_length(pond.r - 0.5); _go(a, to.x, to.y, D.speed if a.scared else D.idle, dt); return a.scared and not was


## The dog trots after its master; run past it and it runs along with you. True when it sets off after you.
func dog(a: Dictionary, master: Vector2, you: Vector2, race: bool, wet: bool, t: float, dt: float) -> bool:
	var D: Dictionary = T.ANIMALS.dog; var near := Vector2(a.x, a.z).distance_to(you); var start: bool = race and near < D.follow and t > a.get("until", 0.0) + 12.0
	if start: a.until = t + D.secs
	var with_you: bool = t < a.get("until", 0.0) and not wet and near < 16.0; var to := you if with_you else master; var keep: float = D.keep if with_you else 0.2
	var off := Vector2(a.x, a.z) - to; var d := maxf(off.length(), 1e-3); a.speed = minf(D.speed, (d - keep) * 3.0) if d > keep + 0.15 else 0.0
	if a.speed > 0.0: var by := to + off / d * keep; _go(a, by.x, by.y, a.speed, dt)
	return start


func pond() -> Dictionary: # the ducks' own
	for P in data.PROPS:
		if P.kind == "pond":
			for q in data.PATCHES: if q.kind == "shallow" and q.has("r") and q.x == P.x and q.z == P.z: return q
	return {}
