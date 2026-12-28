extends RefCounted
## Walking in the village: walls, trees, people, the river, the island's edge and the jump rope. The same rules as the web
## build's src/game/village.js (walk, stepPlayer, npcPos, activity); tests/walk_cases.json holds both to the same steps.

const Ground := preload("res://scripts/game/ground.gd")
const River := preload("res://scripts/game/drift.gd")
const HAT := 1.0 # nón lá brim: keep it clear of trunks and walls
const BODY := 0.7 # radius of a person
const ROPE := 2.6 # radius of the turning rope around the jumper
const SQUARE := 6.0

var data: Dictionary
var river: River # what floats by, where there is any
var earth: Ground
## x, z, vx, vz (pace, eased), kx, kz (knocked back), sprint, ride; hop: jump now; air: how high your feet are off the ground, or null,
## and up how fast they rise; face: which way you go; on: the ground under you (a SOIL) or "", swim and wade say it of water; hit: what you walked into, {npc} or a solid thing, or {}
var me := {}
var _squares := {} # the solid things you could touch from each 6 m square: a step tries a few dozen, not all 1,400


func _init(village: Dictionary, ground: Ground = null) -> void:
	data = village; earth = ground if ground else Ground.new(village); put(data.SPAWN.x, data.SPAWN.z)
	for c in data.COLLIDERS: _mind(c)


func _mind(c: Dictionary) -> void:
	var far: float = c.r + HAT + 2.0
	for i in range(floori((c.x - far) / SQUARE), floori((c.x + far) / SQUARE) + 1):
		for j in range(floori((c.z - far) / SQUARE), floori((c.z + far) / SQUARE) + 1):
			_squares.get_or_add(Vector2i(i, j), []).append(c)


## Your own house stands: walls in place of the closed plot.
func settle(P: Dictionary) -> void:
	for l: Array in _squares.values():
		for c in l.duplicate():
			if c.get("kind") == "build-plot": l.erase(c)
	for c in data.HOME.COLLIDERS: _mind(c)


## Your room holds what you put in it and nothing else: i is its place in PROPS, list as World.room takes it.
func furnish(i: int, list: Array) -> void:
	for l: Array in _squares.values():
		for c in l.duplicate():
			if int(c.get("of", -1)) == i: l.erase(c)
	var P: Dictionary = data.PROPS[i]; var r: float = P.get("rot", 0.0)
	for q in list:
		for f in data.FOOT.get(q.item, []):
			var a := Vector2(q.x + f[0] * cos(q.turn) + f[1] * sin(q.turn), q.z - f[0] * sin(q.turn) + f[1] * cos(q.turn))
			_mind({"kind": "thing", "x": P.x + a.x * cos(r) + a.y * sin(r), "z": P.z - a.x * sin(r) + a.y * cos(r), "r": f[2], "thin": true, "of": i})


func put(x: float, z: float) -> void:
	me = {"x": x, "z": z, "vx": 0.0, "vz": 0.0, "kx": 0.0, "kz": 0.0, "sprint": false, "ride": me.get("ride", false), "hop": false, "face": me.get("face", 0.0), "air": null, "up": 0.0, "on": "", "swim": false, "wade": false, "hit": {}}


## Standing (or in the water) at another place, and nothing else.
func stand_at(x: float, z: float, swim := false) -> void: put(x, z); me.on = earth.soil(x, z, swim).get("kind", ""); me.swim = me.on == "deep"; me.wade = me.on == "shallow"


## Where you cannot go for what you do: the buffalo not into the river nor under a roof, a swimmer not into the bank a bridge stands on.
func _shut(x: float, z: float) -> bool:
	if me.ride: var f := earth.floor_of(x, z); return earth.soil(x, z).get("kind") == "deep" or not f.is_empty() and (data.WALLED.has(f[0]) or f[0] == "stage")
	return me.swim and earth.floor_of(x, z).slice(0, 1) == ["bridge"] and earth.soil(x, z, true).get("kind") != "deep"


func solids_near(x: float, z: float) -> Array:
	return _squares.get(Vector2i(floori(x / SQUARE), floori(z / SQUARE)), [])


## One frame of walking towards (mx, mz), however long the frame took: the pace eases in and out, and a slow frame is walked
## in short steps, so a slow machine covers the same ground and never skips through a wall. Returns the villager whose rope hit you, or "".
func walk(mx: float, mz: float, dt: float, t: float) -> String:
	var n := maxi(1, ceili(dt / 0.05 - 1e-9)); var h := dt / n; var hit := ""; var into := {}
	var k := 1.0 - exp(-h * (14.0 if Vector2(mx, mz).length() > 0.05 else 18.0)) # quick to start, quicker to stop
	for i in n:
		me.vx += (mx - me.vx) * k; me.vz += (mz - me.vz) * k
		var r := _step(h, t); if hit == "": hit = r
		if into.is_empty(): into = me.hit
	me.hit = into; return hit


func velocity() -> Vector3: # metres a second
	return Vector3(me.vx, 0, me.vz) * _top()


func _top() -> float:
	return (data.SPRINT if me.sprint else data.SPEED) * (float(data.SOIL[me.on].get("pace", 1.0)) if me.on != "" else 1.0) * (1.5 if me.ride else 1.0) # slow in water and among crops, quick on the buffalo


func _step(dt: float, t: float) -> String:
	var from := Vector2(me.x, me.z); var v := Vector2(me.vx, me.vz).limit_length(1.0); var going := v.length() > 0.3; if v.length() > 0.05: me.face = atan2(v.x, v.y)
	v *= _top(); var hit := ""; me.hit = {}
	if me.hop and me.air == null and not me.swim and not me.ride: me.air = maxf(0.0, earth.y(me.x, me.z)); me.up = data.JUMP.up * (0.75 if me.wade else 1.0)
	me.hop = false
	me.x += (v.x + me.kx) * dt; me.z += (v.y + me.kz) * dt
	var drag := maxf(0.0, 1.0 - dt * (5.0 if me.air == null else 1.0)); me.kx *= drag; me.kz *= drag # feet on the ground stop you, air hardly does
	_keep_ashore()
	for c in solids_near(me.x, me.z):
		if me.swim and c.get("kind") == "rail": continue # it is over your head
		if _push_out(c.x, c.z, c.r + (data.WALL_GAP if c.get("thin") else HAT)) and going: me.hit = c # walls only push the body, so doors stay open
	for n in data.NPCS:
		var s := npc_pos(n, t); var d := Vector2(me.x, me.z) - s
		if n.get("jump") and activity(n, t).busy and d.length() < ROPE:
			_push_out(s.x, s.y, ROPE); d = d.normalized() * 9.0; me.kx = d.x; me.kz = d.y; hit = n.id
		elif _push_out(s.x, s.y, BODY * 2.0) and going: me.hit = {"npc": n.id}
	_keep_ashore()
	if me.swim: # you lie in the water, your head ahead of you: what stops it stops all of you
		for c in solids_near(me.x, me.z) + (river.afloat(me.x, me.z) if river else []):
			if c.get("kind") != "rail": for k in [0.0, River.AHEAD]:
				var to := Vector2(sin(me.face), cos(me.face)) * k; me.x += to.x; me.z += to.y; if _push_out(c.x, c.z, c.r + 0.45) and going: me.hit = c
				me.x -= to.x; me.z -= to.y
	if _shut(me.x, me.z): # along it, where that is free
		if not _shut(me.x, from.y): me.z = from.y
		elif not _shut(from.x, me.z): me.x = from.x
		else: me.x = from.x; me.z = from.y
	if me.air != null:
		me.up -= data.JUMP.fall * dt; me.air += me.up * dt
		if me.up < 0.0 and me.air <= maxf(0.0, earth.y(me.x, me.z)): me.air = null; me.up = 0.0
	var on: String = "" if me.air != null else "deep" if me.swim and earth.soil(me.x, me.z, true).get("kind") == "deep" else earth.soil(me.x, me.z).get("kind", "")
	me.on = on; me.swim = on == "deep"; me.wade = on == "shallow"
	return hit


func _keep_ashore() -> void:
	var p := Vector2(me.x, me.z).limit_length(data.RADIUS); me.x = p.x; me.z = p.y


func _push_out(x: float, z: float, gap: float) -> bool:
	var d := Vector2(me.x - x, me.z - z); var l := d.length()
	if l >= gap: return false
	d = d * (gap / l) if l > 1e-6 else Vector2(gap, 0)
	me.x = x + d.x; me.z = z + d.y; return true


# --- villagers: where they are and whether they are busy at time t --------------------------------------------
## Whoever is on their way stops for you when you stand in front of them, and goes on when the way is free: their day stands
## still meanwhile. _late: by how many seconds, _waits: who waits just now.
static var _late := {}; static var _waits := {}


static func _day(n: Dictionary, t: float) -> float: return maxf(0.0, t - _late.get(n.id, 0.0)) if _late.has(n.id) else t


## p: where you are; returns the ids of who is waiting.
static func make_way(village: Dictionary, p: Vector2, t: float, dt: float) -> Array:
	var out := []
	for n in village.NPCS:
		if n.move.type == "still": continue
		var q := npc_at(n, t); var d := p - Vector2(q.x, q.y); var ahead := d.dot(Vector2(sin(q.z), cos(q.z))); var aside := absf(d.dot(Vector2(cos(q.z), -sin(q.z))))
		var far := BODY * 2.0 + 0.5 + (3.9 if n.get("buffalo") else 0.9 if n.get("bicycle") else 0.0) # the buffalo and the front wheel go before them
		if n.get("activity") is Dictionary and not activity(n, t).busy or ahead <= 0.0 or ahead >= far or aside >= BODY * 2.0: _waits.erase(n.id); continue
		out.append(n.id); _waits[n.id] = true; _late[n.id] = _late.get(n.id, 0.0) + dt
	return out


static func activity(n: Dictionary, t: float) -> Dictionary:
	var a = n.get("activity")
	if not a is Dictionary: return {"busy": false, "left": 0.0}
	var c := fmod(_day(n, t) + float(a.get("offset", 0)), float(a.busy + a.free))
	return {"busy": true, "left": a.busy - c} if c < a.busy else {"busy": false, "left": 0.0}


## Moving villagers only move while busy; on their break they stop where they are.
static func npc_pos(n: Dictionary, t: float) -> Vector2: var p := npc_at(n, t); return Vector2(p.x, p.y)


static func moving(n: Dictionary, t: float) -> bool: return not _waits.has(n.id) and n.move.type != "still" and (not n.get("activity") is Dictionary or activity(n, t).busy)


## Where, and which way they face there (z): the way they go, or the way they sit when nobody is near.
static func npc_at(n: Dictionary, t: float) -> Vector3:
	var m: Dictionary = n.move; var a = n.get("activity"); t = _day(n, t); var w := t
	if m.type == "still": return Vector3(m.x, m.z, m.get("face", 0.0))
	if a is Dictionary:
		var cycle: float = a.busy + a.free; var k := t + float(a.get("offset", 0)); var c := floorf(k / cycle)
		w = c * a.busy + minf(k - c * cycle, a.busy)
	if m.type == "loop":
		var r: float = w * m.speed / m.r
		return Vector3(m.cx + cos(r) * m.r, m.cz + sin(r) * m.r, atan2(-sin(r), cos(r)))
	var len := Vector2(m.bx - m.ax, m.bz - m.az).length(); var d := fmod(w * m.speed, len * 2.0); var u := d / len if d < len else 2.0 - d / len
	var way := 1.0 if d < len else -1.0; return Vector3(lerpf(m.ax, m.bx, u), lerpf(m.az, m.bz, u), atan2((m.bx - m.ax) * way, (m.bz - m.az) * way))
