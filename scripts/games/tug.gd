extends RefCounted
## Kéo co v4, the same rules as the web build (src/game/tug.js). Every match has the beat and at least one mini game, told of a few seconds ahead (SOON).
##   the first match (g.first)  Dễ, and it starts once you have caught the beat twice
##   Dễ                         the beat, slower and wider, and one mini game
##   Vừa, Khó                   also breath and "Ghì" (has_breath), and mini games at random times
## Pull on the beat for full strength. Each beat takes one press: a press off the beat is weak and that beat is gone, so drumming
## on the button never beats listening. Hold "Ghì" to dig in: you stop pulling, get your breath back and soak up the other
## side's pull. Run out of breath and you slip.
## The first mini game comes at the latest when the ribbon is half way, and nobody wins before it. They come for everyone at once: both teams stop and hold the rope still (nobody has the hands to pull and play), each
## player gets a random kind (never the same as a teammate's), and when all are done or time is up the winners give their team
## a jolt and their role's boost for a few seconds. Team roles: kéo (pulls harder), trụ (digs in harder), hô (wider beat).

const WIN := 3.0            # metres the red ribbon must cross
const SECONDS := 45.0       # pulling time; the mini game pauses don't count
const MINIS := ["ghep", "xep", "nut"]
const MINI_TIME := 13.0     # longest a pause lasts, from your first touch
const SOON := 3.0           # seconds ahead that a mini game is told of
const ROLES := ["keo", "tru", "ho", "keo"]
const ROLE_NAME := {"keo": "Người kéo", "tru": "Người trụ", "ho": "Người hô"}
const BOOST := {"keo": "Sức kéo x1.6", "tru": "Trụ chắc hơn", "ho": "Nhịp rộng hơn"}
const BUFF_TIME := 6.0
# out of 100: somebody new (0.22 s off) wins every first match, 55 at Dễ, 10 at Vừa; somebody good (0.05 s off) wins 95 at Vừa, 55 at Khó; drumming on the button wins none
const BEAT := {1: {"period": 1.3, "best": 0.08, "good": 0.2}, 2: {"period": 1.1, "best": 0.06, "good": 0.15}, 3: {"period": 1.1, "best": 0.06, "good": 0.12}} # how near the beat, in parts of it
const LEVELS := {0: {"noise": 0.48, "mini": 0.0, "rest": false}, 1: {"noise": 0.24, "mini": 0.3, "rest": false}, 2: {"noise": 0.16, "mini": 0.5, "rest": true}, 3: {"noise": 0.08, "mini": 0.7, "rest": true}} # 0: the first match


static func has_breath(g: Dictionary) -> bool: return not g.first and int(g.level) > 1
static func beat_of(g: Dictionary) -> Dictionary: return BEAT.get(1 if g.first else int(g.level), BEAT[2])


## ready: beats still to come before the pull starts, or in the first match beats you have still to catch; pause: seconds left of a
## mini game stop (0 = pulling); pulled: pulling time so far; next: when the next stop comes, stops: how many there were
static func setup(g: Dictionary) -> void:
	g.s = {"rope": 0.0, "beat": 0.25, "F": {1: 0.0, 2: 0.0}, "tension": 0.0, "ready": 2 if g.first else 3, "pause": 0.0, "pulled": 0.0, "stops": 0,
		"next": 10.0 if g.first else randf_range(13.0, 18.0) if int(g.level) == 1 else randf_range(7.0, 12.0)}
	for t in [1, 2]:
		var mates: Array = g.players.filter(func(p): return p.team == t)
		for i in mates.size():
			var p: Dictionary = mates[i]
			p.merge({"stam": 1.0, "brace": false, "slip": 0.0, "buff": 0.0, "role": ROLES[i % 4] if mates.size() > 1 else "keo",
				"mini": "", "mini_t": 0.0, "go": false, "last": "", "won": false, "pulled": -1, "aim": 0.0, "at": 0.0}, true)


static func paused(g: Dictionary) -> bool:
	return g.s.pause > 0.0


## Seconds until the mini game, once it is near; else 0.
static func soon(s: Dictionary) -> int: return maxi(1, ceili(s.next - s.pulled)) if s.pause <= 0.0 and s.next - s.pulled <= SOON and s.next < SECONDS - 3.0 else 0


static func _lv(g: Dictionary) -> Dictionary:
	return LEVELS.get(0 if g.first else int(g.level), LEVELS[2])


static func _team_buff(g: Dictionary, team: int, role: String) -> bool:
	return g.players.any(func(p): return p.team == team and p.role == role and p.buff > 0)


## How close the press was to the beat: 1 perfect, 0.6 good, 0.2 off.
static func quality(g: Dictionary, team: int) -> float:
	var ph: float = fposmod(g.s.beat, 1.0); var d := minf(ph, 1.0 - ph); var B := beat_of(g)
	return 1.0 if d < B.best else 0.6 if d < B.good + (0.08 if _team_buff(g, team, "ho") else 0.0) else 0.2


## Moves: {"tap": true} pull, {"brace": bool} dig in or let go, {"go": true} your first touch of a mini game, {"mini": bool} it is won or
## lost. For a pull: "perfect", "good", "off", "twice" (a second press in the same beat) or "slip"; p.at says how far before or after the beat it was.
static func act(g: Dictionary, p: Dictionary, move: Dictionary) -> String:
	var s: Dictionary = g.s
	if move.has("go"): p.go = p.go or p.mini != ""; return ""
	if move.has("mini"): return _mini_done(g, p, bool(move.mini))
	if paused(g): return "" # everyone is holding still for the mini games
	if move.has("brace"): p.brace = bool(move.brace) and has_breath(g); return ""
	if not move.get("tap") or p.brace or p.slip > 0: return ""
	var tires := has_breath(g)
	if tires and p.stam < 0.08: p.slip = 0.9; return "slip"
	var q := quality(g, p.team); var b := floori(s.beat + 0.5); p.at = s.beat - b
	if p.pulled == b:
		if tires: p.stam = maxf(0.0, p.stam - 0.1)
		return "twice"
	p.pulled = b; var how := "perfect" if q >= 1.0 else "good" if q >= 0.6 else "off"
	if s.ready > 0: # still finding the beat
		if g.first and q >= 0.6 and not p.bot: s.ready -= 1
		return how
	s.F[p.team] += q * (1.25 if p.role == "keo" else 1.0) * (1.6 if p.buff > 0 and p.role == "keo" else 1.0)
	if tires: p.stam = maxf(0.0, p.stam - (0.12 if q >= 0.6 else 0.16))
	if q >= 0.6: p.points += 1 # every press in the green
	return how


static func _mini_done(g: Dictionary, p: Dictionary, ok: bool) -> String:
	if p.mini == "": return ""
	p.last = p.mini; p.mini = ""; p.won = ok
	if ok: p.points += 3
	return ("won:" if ok else "minifail:") + p.id


## Everyone stops: each team's members get different kinds, picked at random.
static func _start_minis(g: Dictionary, ev: Array) -> void:
	g.s.pause = MINI_TIME; g.s.stops += 1; g.s.F = {1: 0.0, 2: 0.0}
	for t in [1, 2]:
		var kinds: Array = MINIS.duplicate(); kinds.shuffle()
		var mates: Array = g.players.filter(func(o): return o.team == t)
		for i in mates.size():
			var p: Dictionary = mates[i]
			p.mini = kinds[i] if i < kinds.size() else MINIS[randi() % MINIS.size()]
			p.mini_t = randf_range(3.0, 8.0) if p.bot else MINI_TIME; p.go = p.bot; p.brace = false; p.won = false; p.slip = 0.0
			ev.append("mini:%s:%s" % [p.id, p.mini])
	ev.append("freeze")


static func _end_minis(g: Dictionary, ev: Array) -> void:
	g.s.pause = 0.0; g.s.next = INF if g.first or int(g.level) == 1 else g.s.pulled + randf_range(10.0, 16.0)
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
	if p.brace or g.s.ready > 0: return
	var ph: float = fposmod(g.s.beat - p.aim, 1.0)
	if ph < dt / beat_of(g).period * 1.01 and randf() < 0.92:
		act(g, p, {"tap": true}); p.aim = randf_range(-lv.noise, lv.noise)


## One tick; returns events: "beat", "freeze", "resume", "mini:<id>:<kind>", "won:<id>", "boost:<id>", "slip:<id>"...
static func step(g: Dictionary, dt: float) -> Array:
	var s: Dictionary = g.s; var ev := []
	if paused(g): # the clock starts with your first touch: read the card as long as you like
		var playing: Array = g.players.filter(func(p): return not p.bot and p.mini != "")
		if playing.all(func(p): return p.go): s.pause -= dt
		for p in g.players:
			if playing.is_empty() and p.bot: p.mini_t = minf(p.mini_t, 0.8) # nor do you wait for the computer
			p.stam = minf(1.0, p.stam + dt * 0.2) # a breather while the hands are busy
			if p.bot: _bot(g, p, dt, ev)
			elif p.mini != "" and p.go:
				p.mini_t -= dt
				if p.mini_t <= 0: ev.append(_mini_done(g, p, false))
		if s.pause <= 0 or g.players.all(func(p): return p.mini == ""): _end_minis(g, ev)
		s.tension = lerpf(s.tension, 0.15, minf(1.0, dt * 3.0)) # held still, the rope stays just taut
		return ev.filter(func(e): return e != "")
	var before := floori(s.beat)
	if s.ready > 0: # nobody pulls yet
		s.beat += dt / beat_of(g).period
		if floori(s.beat) > before:
			ev.append("beat")
			if not g.first: s.ready -= 1
		for p in g.players: if p.bot: _bot(g, p, dt, ev)
		return ev
	s.pulled += dt
	if s.pulled >= s.next and s.pulled < SECONDS - 3.0:
		_start_minis(g, ev); return ev
	s.beat += dt / beat_of(g).period
	if floori(s.beat) > before: ev.append("beat")
	for p in g.players:
		p.slip = maxf(0.0, p.slip - dt); p.buff = maxf(0.0, p.buff - dt)
		p.stam = minf(1.0, p.stam + dt * (0.32 if p.brace else 0.07))
		if p.bot: _bot(g, p, dt, ev)
	var net: float = s.F[1] * (1.0 - _resist(g, 2)) - s.F[2] * (1.0 - _resist(g, 1))
	var far := WIN if s.stops else WIN - 0.3; s.rope = clampf(s.rope - net * 0.55 * dt, -far, far)
	if not s.stops and absf(s.rope) > WIN / 2.0: s.next = minf(s.next, s.pulled + SOON)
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
