extends RefCounted
## Kéo co v2, the same rules as the web build (src/game/tug.js).
## Pull on the "Dô ta" beat for full strength; off the beat is weak and tiring. Hold "Ghì" to dig in:
## you stop pulling, get your breath back and soak up the other side's pull. Run out of breath and you slip.
## Mini games pop up at random times for each player (a random kind, never the same as a teammate's);
## winning one gives your team a jolt on the rope plus your role's boost for a few seconds.
## Team roles: kéo (pulls harder), trụ (anchor, digs in harder), hô (caller, widens the beat window).

const WIN := 3.0            # metres the red ribbon must cross
const SECONDS := 45.0
const PERIOD := 1.1         # seconds per "Dô ta"
const MINIS := ["ghep", "xep", "nut"]
const ROLES := ["keo", "tru", "ho", "keo"]
const ROLE_NAME := {"keo": "Người kéo", "tru": "Người trụ", "ho": "Người hô"}
const BOOST := {"keo": "Sức kéo x1.6", "tru": "Trụ chắc hơn", "ho": "Nhịp rộng hơn"}
const BUFF_TIME := 6.0
const LEVELS := {1: {"noise": 0.16, "mini": 0.5, "rest": false}, 2: {"noise": 0.08, "mini": 0.7, "rest": true}, 3: {"noise": 0.04, "mini": 0.85, "rest": true}}


static func setup(g: Dictionary) -> void:
	g.s = {"rope": 0.0, "beat": 0.25, "beats": 0, "F": {1: 0.0, 2: 0.0}, "tension": 0.0}
	for t in [1, 2]:
		var mates: Array = g.players.filter(func(p): return p.team == t)
		for i in mates.size():
			var p: Dictionary = mates[i]
			p.merge({"stam": 1.0, "brace": false, "slip": 0.0, "buff": 0.0, "role": ROLES[i % 4] if mates.size() > 1 else "keo",
				"mini": "", "mini_t": 0.0, "last": "", "next": randf_range(5.0, 10.0), "hits": 0}, true)


static func _lv(g: Dictionary) -> Dictionary:
	return LEVELS.get(int(g.level), LEVELS[2])


static func _team_buff(g: Dictionary, team: int, role: String) -> bool:
	return g.players.any(func(p): return p.team == team and p.role == role and p.buff > 0)


## How close the press was to the beat: 1 perfect, 0.6 good, 0.25 off.
static func quality(g: Dictionary, team: int) -> float:
	var ph: float = fmod(g.s.beat, 1.0); var d := minf(ph, 1.0 - ph)
	var win := 0.2 if _team_buff(g, team, "ho") else 0.12
	return 1.0 if d < 0.06 else (0.6 if d < win else 0.25)


## Moves: {"tap": true} pull, {"brace": bool} dig in or let go, {"mini": true/false} a mini game won or lost.
static func act(g: Dictionary, p: Dictionary, move: Dictionary) -> String:
	var s: Dictionary = g.s
	if move.has("brace"):
		p.brace = bool(move.brace); return ""
	if move.has("mini"):
		return _mini_done(g, p, bool(move.mini))
	if not move.get("tap") or p.brace or p.slip > 0 or p.mini != "":
		return ""
	if p.stam < 0.08:
		p.slip = 0.9; return "slip:" + p.id
	var q := quality(g, p.team)
	var b := roundi(g.s.beat)
	if q >= 0.6 and p.get("pulled", -1) == b: q = 0.25 # one strong pull per beat; mashing only tires you
	if q >= 0.6: p.pulled = b
	var f := q * (1.25 if p.role == "keo" else 1.0) * (1.6 if p.buff > 0 and p.role == "keo" else 1.0)
	s.F[p.team] += f
	p.stam = maxf(0.0, p.stam - (0.12 if q >= 0.6 else 0.16))
	if q >= 1.0: p.points += 1; p.hits += 1
	return "perfect:" + p.id if q >= 1.0 else ("good:" + p.id if q >= 0.6 else "off:" + p.id)


static func _mini_done(g: Dictionary, p: Dictionary, ok: bool) -> String:
	if p.mini == "": return ""
	p.last = p.mini; p.mini = ""; p.next = g.time + randf_range(7.0, 14.0)
	if not ok: return "minifail:" + p.id
	p.buff = BUFF_TIME; p.points += 3
	g.s.F[p.team] += 2.5 # a jolt on the rope
	return "boost:" + p.id


static func _pick_mini(g: Dictionary, p: Dictionary) -> String:
	var mates: Array = g.players.filter(func(o): return o.team == p.team and o.id != p.id)
	var now: Array = mates.map(func(o): return o.mini)
	var recent: Array = mates.map(func(o): return o.mini if o.mini != "" else o.last)
	var free: Array = MINIS.filter(func(k): return k not in recent and k != p.last)
	if free.is_empty(): free = MINIS.filter(func(k): return k not in now and k != p.last)
	if free.is_empty(): free = MINIS.filter(func(k): return k not in now)
	return free[randi() % free.size()]


static func _resist(g: Dictionary, team: int) -> float:
	var r := 0.0
	for p in g.players:
		if p.team == team and p.brace and p.slip <= 0:
			r += 0.22 + (0.12 if p.role == "tru" else 0.0) + (0.2 if p.role == "tru" and p.buff > 0 else 0.0)
	return minf(r, 0.75)


static func _bot(g: Dictionary, p: Dictionary, dt: float, crossed: bool, ev: Array) -> void:
	var lv := _lv(g)
	if p.mini != "":
		p.mini_t -= dt
		if p.mini_t <= 0: ev.append(_mini_done(g, p, randf() < lv.mini))
		return
	if lv.rest:
		if p.stam < 0.25: p.brace = true
		elif p.brace and p.stam > 0.75: p.brace = false
	if p.brace: return
	# aim for the beat with some noise: press when the phase comes round to the bot's own offset
	if not p.has("aim"): p.aim = randf_range(-lv.noise, lv.noise)
	var ph: float = fmod(g.s.beat - p.aim + 1.0, 1.0)
	if ph < dt / PERIOD * 1.01 and randf() < 0.92:
		act(g, p, {"tap": true}); p.aim = randf_range(-lv.noise, lv.noise)


## One tick; returns events: "beat", "slip:<id>", "mini:<id>:<kind>", "boost:<id>", "minifail:<id>", "perfect:<id>"...
static func step(g: Dictionary, dt: float) -> Array:
	var s: Dictionary = g.s; var ev := []
	var before := floori(s.beat); s.beat += dt / PERIOD
	var crossed := floori(s.beat) > before
	if crossed: ev.append("beat")
	for p in g.players:
		p.slip = maxf(0.0, p.slip - dt); p.buff = maxf(0.0, p.buff - dt)
		p.stam = minf(1.0, p.stam + dt * (0.32 if p.brace else 0.07))
		if p.mini == "" and g.time >= p.next:
			p.mini = _pick_mini(g, p); p.mini_t = randf_range(3.0, 7.0) if p.bot else 15.0; p.brace = false
			ev.append("mini:%s:%s" % [p.id, p.mini])
		if p.bot: _bot(g, p, dt, crossed, ev)
		elif p.mini != "":
			p.mini_t -= dt
			if p.mini_t <= 0: ev.append(_mini_done(g, p, false)) # a card left open too long counts as lost
	var net: float = s.F[1] * (1.0 - _resist(g, 2)) - s.F[2] * (1.0 - _resist(g, 1))
	s.rope = clampf(s.rope - net * 0.55 * dt, -WIN, WIN)
	s.tension = lerpf(s.tension, clampf((s.F[1] + s.F[2]) / (g.players.size() * 1.2), 0.0, 1.0), minf(1.0, dt * 4.0))
	for t in [1, 2]: s.F[t] *= exp(-2.5 * dt)
	return ev.filter(func(e): return e != "")


static func winner(g: Dictionary) -> int:
	var r: float = g.s.rope
	if absf(r) >= WIN - 0.001: return 1 if r < 0 else 2
	if g.time >= SECONDS: return -1 if absf(r) < 0.05 else (1 if r < 0 else 2)
	return 0
