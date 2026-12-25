extends RefCounted
## Kéo co v3, the same rules as the web build (src/game/tug.js).
## Pull on the "Dô ta" beat for full strength; off the beat is weak and tiring. Hold "Ghì" to dig in:
## you stop pulling, get your breath back and soak up the other side's pull. Run out of breath and you slip.
## Mini games come at random times, for everyone at once: both teams stop and hold the rope still
## (nobody has the hands to pull and play), each player gets a random kind (never the same as a
## teammate's), and when all are done or time is up the winners give their team a jolt and their
## role's boost for a few seconds. Team roles: kéo (pulls harder), trụ (digs in harder), hô (wider beat).

const WIN := 3.0            # metres the red ribbon must cross
const SECONDS := 45.0       # pulling time; the mini game pauses don't count
const PERIOD := 1.1         # seconds per "Dô ta"
const MINIS := ["ghep", "xep", "nut"]
const MINI_TIME := 13.0     # longest a pause lasts
const ROLES := ["keo", "tru", "ho", "keo"]
const ROLE_NAME := {"keo": "Người kéo", "tru": "Người trụ", "ho": "Người hô"}
const BOOST := {"keo": "Sức kéo x1.6", "tru": "Trụ chắc hơn", "ho": "Nhịp rộng hơn"}
const BUFF_TIME := 6.0
# against who presses 0.2 of a beat off and wins 3 mini games of 10, Dễ loses 6 games of 10; Khó loses 2 of 3 to a perfect hand
const LEVELS := {1: {"noise": 0.3, "mini": 0.3, "rest": false}, 2: {"noise": 0.16, "mini": 0.5, "rest": true}, 3: {"noise": 0.08, "mini": 0.7, "rest": true}}


static func setup(g: Dictionary) -> void:
	g.s = {"rope": 0.0, "beat": 0.25, "F": {1: 0.0, 2: 0.0}, "tension": 0.0, "pause": 0.0, "next": randf_range(7.0, 12.0), "pulled": 0.0}
	for t in [1, 2]:
		var mates: Array = g.players.filter(func(p): return p.team == t)
		for i in mates.size():
			var p: Dictionary = mates[i]
			p.merge({"stam": 1.0, "brace": false, "slip": 0.0, "buff": 0.0, "role": ROLES[i % 4] if mates.size() > 1 else "keo",
				"mini": "", "mini_t": 0.0, "last": "", "won": false, "hits": 0}, true)


static func paused(g: Dictionary) -> bool:
	return g.s.pause > 0.0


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
	if move.has("mini"):
		return _mini_done(g, p, bool(move.mini))
	if paused(g): return "" # everyone is holding still for the mini games
	if move.has("brace"):
		p.brace = bool(move.brace); return ""
	if not move.get("tap") or p.brace or p.slip > 0:
		return ""
	if p.stam < 0.08:
		p.slip = 0.9; return "slip:" + p.id
	var q := quality(g, p.team)
	var b := roundi(s.beat)
	if q >= 0.6 and p.get("pulled", -1) == b: q = 0.25 # one strong pull per beat; mashing only tires you
	if q >= 0.6: p.pulled = b
	var f := q * (1.25 if p.role == "keo" else 1.0) * (1.6 if p.buff > 0 and p.role == "keo" else 1.0)
	s.F[p.team] += f
	p.stam = maxf(0.0, p.stam - (0.12 if q >= 0.6 else 0.16))
	if q >= 1.0: p.points += 1; p.hits += 1
	return "perfect:" + p.id if q >= 1.0 else ("good:" + p.id if q >= 0.6 else "off:" + p.id)


static func _mini_done(g: Dictionary, p: Dictionary, ok: bool) -> String:
	if p.mini == "": return ""
	p.last = p.mini; p.mini = ""; p.won = ok
	if ok: p.points += 3
	return ("won:" if ok else "minifail:") + p.id


## Everyone stops: each team's members get different kinds, picked at random.
static func _start_minis(g: Dictionary, ev: Array) -> void:
	g.s.pause = MINI_TIME; g.s.F = {1: 0.0, 2: 0.0}
	for t in [1, 2]:
		var kinds: Array = MINIS.duplicate(); kinds.shuffle()
		var mates: Array = g.players.filter(func(o): return o.team == t)
		for i in mates.size():
			var p: Dictionary = mates[i]
			p.mini = kinds[i] if i < kinds.size() else MINIS[randi() % MINIS.size()]
			p.mini_t = randf_range(3.0, 8.0) if p.bot else MINI_TIME; p.brace = false; p.won = false; p.slip = 0.0
			ev.append("mini:%s:%s" % [p.id, p.mini])
	ev.append("freeze")


static func _end_minis(g: Dictionary, ev: Array) -> void:
	g.s.pause = 0.0; g.s.next = g.s.pulled + randf_range(10.0, 16.0)
	for p in g.players:
		if p.mini != "": _mini_done(g, p, false)
		if p.won:
			p.won = false; p.buff = BUFF_TIME; g.s.F[p.team] += 2.5 # a jolt on the rope as the pull starts again
			ev.append("boost:" + p.id)
	ev.append("resume")


static func _resist(g: Dictionary, team: int) -> float:
	var r := 0.0
	for p in g.players:
		if p.team == team and p.brace and p.slip <= 0:
			r += 0.22 + (0.12 if p.role == "tru" else 0.0) + (0.2 if p.role == "tru" and p.buff > 0 else 0.0)
	return minf(r, 0.75)


static func _bot(g: Dictionary, p: Dictionary, dt: float, ev: Array) -> void:
	var lv := _lv(g)
	if paused(g):
		if p.mini != "":
			p.mini_t -= dt
			if p.mini_t <= 0: ev.append(_mini_done(g, p, randf() < lv.mini))
		return
	if lv.rest:
		if p.stam < 0.25: p.brace = true
		elif p.brace and p.stam > 0.75: p.brace = false
	if p.brace: return
	if not p.has("aim"): p.aim = randf_range(-lv.noise, lv.noise)
	var ph: float = fmod(g.s.beat - p.aim + 1.0, 1.0)
	if ph < dt / PERIOD * 1.01 and randf() < 0.92:
		act(g, p, {"tap": true}); p.aim = randf_range(-lv.noise, lv.noise)


## One tick; returns events: "beat", "freeze", "resume", "mini:<id>:<kind>", "won:<id>", "boost:<id>", "slip:<id>"...
static func step(g: Dictionary, dt: float) -> Array:
	var s: Dictionary = g.s; var ev := []
	if paused(g):
		s.pause -= dt
		for p in g.players:
			p.stam = minf(1.0, p.stam + dt * 0.2) # a breather while the hands are busy
			if p.bot: _bot(g, p, dt, ev)
			elif p.mini != "":
				p.mini_t -= dt
				if p.mini_t <= 0: ev.append(_mini_done(g, p, false))
		if s.pause <= 0 or g.players.all(func(p): return p.mini == ""): _end_minis(g, ev)
		s.tension = lerpf(s.tension, 0.15, minf(1.0, dt * 3.0)) # held still, the rope stays just taut
		return ev.filter(func(e): return e != "")
	s.pulled += dt
	if s.pulled >= s.next and s.pulled < SECONDS - 3.0:
		_start_minis(g, ev); return ev
	var before := floori(s.beat); s.beat += dt / PERIOD
	if floori(s.beat) > before: ev.append("beat")
	for p in g.players:
		p.slip = maxf(0.0, p.slip - dt); p.buff = maxf(0.0, p.buff - dt)
		p.stam = minf(1.0, p.stam + dt * (0.32 if p.brace else 0.07))
		if p.bot: _bot(g, p, dt, ev)
	var net: float = s.F[1] * (1.0 - _resist(g, 2)) - s.F[2] * (1.0 - _resist(g, 1))
	s.rope = clampf(s.rope - net * 0.55 * dt, -WIN, WIN)
	s.tension = lerpf(s.tension, clampf((s.F[1] + s.F[2]) / (g.players.size() * 1.2), 0.0, 1.0), minf(1.0, dt * 4.0))
	for t in [1, 2]: s.F[t] *= exp(-2.5 * dt)
	return ev.filter(func(e): return e != "")


## Pulling time left (the pauses don't count).
static func left(g: Dictionary) -> float:
	return maxf(0.0, SECONDS - g.s.pulled)


static func winner(g: Dictionary) -> int:
	var r: float = g.s.rope
	if absf(r) >= WIN - 0.001: return 1 if r < 0 else 2
	if g.s.pulled >= SECONDS: return -1 if absf(r) < 0.05 else (1 if r < 0 else 2)
	return 0
