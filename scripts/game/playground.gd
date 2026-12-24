extends RefCounted
## The yard while a game is on: who stands round it and cheers, and where you may walk when the game leaves you free. The games'
## own rules know nothing of this: it only reads what they show (a snapshot), so it can never spoil a match, here or online.
## The tables are village.json's PLAYGROUND, from the web build's src/game/yard.js.
const Walk := preload("res://scripts/game/walk.gd")
const Action := preload("res://scripts/games/action.gd")


## What the people round the yard have just seen, from one snapshot to the next: [[what, team it was good for (0: nobody's)], …].
## w: what they saw before, kept by the caller.
static func watch(w: Dictionary, s: Dictionary) -> Array:
	var S: Dictionary = s.get("s", {}) if s.get("s") is Dictionary else {}; var was := w.duplicate(true); var out := []; w.over = s.over; var game: String = s.get("game", "")
	match game:
		"keo-co":
			if S.pause <= 0.0 or not w.has("beat"): w.beat = floori(S.beat)
			w.rope = int(S.rope); w.slip = s.players.filter(func(p): return p.get("slip", 0.0) > 0.0).map(func(p): return int(p.team))
		"nem-con": w.landed = S.throws.size() - (1 if not S.ball.is_empty() and S.ball.t < 1.1 else 0)
		"nhay-day": w.out = s.players.filter(func(p): return S.out.has(p.id)).size(); w.jumps = int(S.jumps)
		"o-an-quan": w.score = [0, int(S.score[1]), int(S.score[2])]
		"co-ganh": w.score = [0, S.b.count(1), S.b.count(2)]
	if s.get("board"): w.stones = len(s.board) - s.board.count("0" if s.board is String else 0)
	if not was.has("over"): return [["start", 0]]
	if s.over: return [] if was.over else [["won", int(s.winner)] if s.winner else ["draw", 0]]
	if w.get("slip", []).size() > was.get("slip", []).size(): out.append(["slip", 3 - w.slip[-1]])
	if w.has("rope") and w.rope != was.rope and absi(w.rope) > absi(was.rope): out.append(["gain", 1 if w.rope < 0 else 2])
	if w.has("beat") and w.beat > was.beat and w.beat % 4 == 0: out.append(["beat", 1 if w.beat % 8 else 2])
	if w.has("landed") and w.landed > was.landed: var b: Dictionary = S.throws[w.landed - 1]; out.append(["hit" if b.hit else "miss", int(b.team)])
	if w.has("out"):
		if w.out > was.out: out.append(["out", 0])
		elif w.jumps > was.jumps and w.jumps % 5 == 0: out.append(["round", 0])
	if w.has("score"): for team in [1, 2]: if w.score[team] - was.score[team] >= (1 if game == "co-ganh" else 5): out.append(["gain", team])
	if w.has("stones") and w.stones > was.get("stones", 0) and w.stones % 4 == 0: out.append(["round", 0])
	return out


## Is your body your own just now? Never while the game needs it: your hands on the rope, your throw, your jump.
static func at_large(g: Dictionary, me: String) -> bool:
	if g.over: return true
	match g.game:
		"nem-con": return Action.current(g).id != me
		"nhay-day": return g.s.out.has(me)
		"o-an-quan", "co-ganh": return true # you may get up from the table: nobody plays for you meanwhile
	return false


## One step about the yard: the village's own walking, kept near the game and out of what stands in it.
static func roam(w: Walk, mx: float, mz: float, dt: float, t: float, game: String) -> void:
	w.walk(mx, mz, dt, t); var Y: Dictionary = w.data.PLAYGROUND; var g := Vector2(w.data.GREEN[game][0], w.data.GREEN[game][1]); var p := Vector2(w.me.x, w.me.z) - g
	for c in Y.INWAY[game]: p = _off(p, Vector2(c[0], c[1]), c[2] + 0.3)
	for c in Y.STANDS[game].seats + [Y.STANDS[game].drum]: p = _off(p, Vector2(c[0], c[1]), Walk.BODY * 2.0) # as clear of each other as in the village
	p = p.limit_length(Y.REACH) + g; w.me.x = p.x; w.me.z = p.y


## The people's places round a Caro field of n squares; the table has them for 15.
static func round_field(d: Dictionary, n: int) -> Dictionary:
	var S: Dictionary = d.PLAYGROUND.STANDS.caro; var to := func(c: Array) -> Array: return [c[0] if c[0] < 7.5 else c[0] + n - 15.0, c[1] * n / 15.0]
	return {"seats": S.seats.map(to), "drum": to.call(S.drum)}


static func _off(p: Vector2, c: Vector2, r: float) -> Vector2: var d := p - c; return p if d.length() >= r else c + (d.normalized() if d.length() > 1e-3 else Vector2.RIGHT) * r
