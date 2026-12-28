extends RefCounted
## Folk games in real time, the same rules as the web build (src/game/action-game.js):
## Kéo co (tap to pull), Ném còn (pick the power, throw through the ring), Nhảy dây (tap to jump).
## g = {"game", "level", "players": [{id, team, bot, points}], "s", "time", "over", "winner", "wait"}

const Tug := preload("res://scripts/games/tug.gd")
const SECONDS := 60.0 # Nhảy dây; Kéo co keeps its own time (tug.gd), Ném còn ends with the last throw
const JUMP := 0.55 # seconds in the air, for the rules and for the picture
const LIVES := 3 # Nhảy dây at Dễ, for people: trips until you are out
const SOFT := 0.12 # and how many seconds after landing the rope still lets you off
const THROWS := 3
const D := 7.0 # the còn pole is 7 m away
const H := 6.0 # and the ring 6 m up
const FLIGHT := 1.1 # seconds to the ring; the throw counts when it gets there, not when it leaves the hand
const HIT := 0.9 # the paper inside the ring is big: powers 0.47-0.62 go through


static func create(game: String, per_side: int, level: int, first := false) -> Dictionary: # first: your first match of this game, the easy one (kéo co)
	var players := []
	for t in [1, 2]:
		for i in per_side:
			var me: bool = t == 1 and i == 0
			players.append({"id": "me" if me else "bot-%d-%d" % [t, i], "team": t, "bot": not me, "points": 0})
	var s := {}
	match game:
		"keo-co": s = {"rope": 0.0}
		"nem-con": s = {"turn": 0, "throws": [], "ball": {}}
		"nhay-day": s = {"phase": -0.7, "period": 2.0, "jumps": 0, "air": {}, "out": {}, "tried": {}, "went": {}, "trips": {}} # a calm start, and the first sweep is only to watch
	var g := {"game": game, "level": level, "first": first, "players": players, "s": s, "time": 0.0, "over": false, "winner": 0, "wait": 0.0}
	if game == "keo-co": Tug.setup(g)
	return g


static func current(g: Dictionary) -> Dictionary:
	var t1: Array = g.players.filter(func(p): return p.team == 1); var t2: Array = g.players.filter(func(p): return p.team == 2)
	var k: int = g.s.turn % g.players.size()
	return (t2 if k % 2 else t1)[(k / 2) % t1.size()]


static func throw_height(power: float) -> float:
	var v := 6.0 + power * 10.0; var a := 1.0; var t := D / (v * cos(a))
	return 1.5 + v * sin(a) * t - 4.9 * t * t


## A player's input: {"tap": true} pulls or jumps, {"power": 0..1} throws; kéo co also takes {"brace"} and {"mini"}.
static func act(g: Dictionary, p: Dictionary, move: Dictionary) -> String:
	var s: Dictionary = g.s
	match g.game:
		"keo-co":
			return Tug.act(g, p, move)
		"nem-con":
			if not s.ball.is_empty() or p.id != current(g).id or not move.has("power"):
				return ""
			var power := clampf(move.power, 0, 1); var y := throw_height(power)
			s.ball = {"player": p.id, "power": power, "y": y, "hit": absf(y - H) < HIT, "t": 0.0}
		"nhay-day":
			if move.get("tap") and not s.out.get(p.id, false) and not float(s.air.get(p.id, 0.0)) > 0:
				s.air[p.id] = JUMP; s.went[p.id] = s.phase
	return ""


## Nhảy dây: a press now clears the rope the next time it comes round.
static func jump_now(g: Dictionary) -> bool: return g.s.phase > 0.0 and (floorf(g.s.phase) + 1.0 - g.s.phase) * g.s.period < JUMP - 0.03


static func _bot(g: Dictionary, p: Dictionary, dt: float) -> void:
	var s: Dictionary = g.s
	match g.game:
		"nem-con":
			if p.id != current(g).id or not s.ball.is_empty(): return
			g.wait += dt
			if g.wait < 1.0: return
			g.wait = 0.0
			var noise := 0.1 if g.level == 2 else 0.2
			act(g, p, {"power": 0.55 + (randf() - 0.5) * 2 * noise})
		"nhay-day":
			if s.out.get(p.id, false) or fmod(s.phase, 1.0) < 0.8 or s.tried.get(p.id, -1) == s.jumps: return
			s.tried[p.id] = s.jumps # one go at each sweep: tried again every frame, nobody ever missed
			if randf() < (0.985 if g.level == 2 else 0.95): act(g, p, {"tap": true})


## Advance the game; returns events like "out:<id>:early", "trip:<id>:late:<lives left>", "throw:<id>:high".
static func step(g: Dictionary, dt: float) -> Array:
	var ev := []
	if g.over: return ev
	g.time += dt
	if g.game == "keo-co":
		ev = Tug.step(g, dt)
	else:
		for p in g.players:
			if p.bot: _bot(g, p, dt)
	var s: Dictionary = g.s; var w := 0
	match g.game:
		"keo-co":
			w = Tug.winner(g) # also ends on time: 45 s of pulling, mini game pauses not counted
		"nem-con":
			if not s.ball.is_empty():
				var b: Dictionary = s.ball; var air: bool = b.t < FLIGHT; b.t += dt
				if air and b.t >= FLIGHT:
					var p: Dictionary = g.players.filter(func(q): return q.id == b.player)[0]; s.throws.append({"team": p.team, "hit": b.hit}); ev.append("throw:%s:%s" % [p.id, "hit" if b.hit else "high" if b.y > H else "low"])
					if b.hit: p.points += 1
				if s.ball.t > 1.6: s.ball = {}; s.turn += 1
			if s.turn >= g.players.size() * THROWS and s.ball.is_empty():
				var h1: int = s.throws.filter(func(x): return x.team == 1 and x.hit).size(); var h2: int = s.throws.filter(func(x): return x.team == 2 and x.hit).size()
				w = -1 if h1 == h2 else (1 if h1 > h2 else 2)
		"nhay-day":
			s.phase += dt / s.period
			for id in s.air.keys(): s.air[id] -= dt
			if floori(s.phase) > s.jumps:
				s.jumps += 1; s.period = maxf(1.1, s.period * 0.985) # speeds up gently, never faster than 1.1 s
				for p in g.players:
					if s.out.get(p.id, false): continue
					var easy: bool = int(g.level) == 1 and not p.bot; var trips: int = s.trips.get(p.id, 0) + 1; var when := "early" if s.phase - s.went.get(p.id, -9.0) < 0.7 else "late"
					if float(s.air.get(p.id, 0.0)) > (-SOFT if easy else 0.0): p.points += 1
					elif easy and trips < LIVES: s.trips[p.id] = trips; ev.append("trip:%s:%s:%d" % [p.id, when, LIVES - trips])
					else: s.out[p.id] = true; ev.append("out:%s:%s" % [p.id, when])
			var alive := func(t): return g.players.any(func(p): return p.team == t and not s.out.get(p.id, false))
			if not alive.call(1) or not alive.call(2): w = 1 if alive.call(1) else (2 if alive.call(2) else -1)
	if w != 0:
		g.over = true; g.winner = maxi(w, 0)
	elif g.game == "nhay-day" and g.time >= SECONDS:
		var left := func(t): return g.players.filter(func(p): return p.team == t and not s.out.get(p.id, false)).size()
		g.over = true; g.winner = 0 if left.call(1) == left.call(2) else (1 if left.call(1) > left.call(2) else 2)
	return ev
