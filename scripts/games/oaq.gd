extends RefCounted
## Ô ăn quan, the same rules as the web build (src/games/o-an-quan.js).
## 12 squares in a ring: 0 and 6 are the quan squares, 1-5 belong to side 1, 7-11 to side 2.
## A quan square holds one big stone worth 10 plus any small stones (1 each).

const PITS := {1: [1, 2, 3, 4, 5], 2: [7, 8, 9, 10, 11]}
const N := 12


static func initial() -> Dictionary:
	return {"c": [0, 5, 5, 5, 5, 5, 0, 5, 5, 5, 5, 5], "big": {0: 1, 6: 1}, "score": {1: 0, 2: 0}}


static func is_quan(i: int) -> bool:
	return i % 6 == 0


static func _empty(g: Dictionary, i: int) -> bool:
	return g.c[i] == 0 and g.big.get(i, 0) == 0


static func clone(g: Dictionary) -> Dictionary:
	return {"c": g.c.duplicate(), "big": g.big.duplicate(), "score": g.score.duplicate()}


static func is_over(g: Dictionary) -> bool:
	return _empty(g, 0) and _empty(g, 6)


static func legal(g: Dictionary, team: int) -> Array:
	var out := []
	for pit in PITS[team]:
		if g.c[pit] > 0:
			out.append({"pit": pit, "dir": 1}); out.append({"pit": pit, "dir": -1})
	return out


## Sow from pit in dir; keep picking up while the next square has stones; capture across one empty
## square, chaining while empty and full alternate. log gets every step so the screen can replay it.
static func sow(g: Dictionary, team: int, m: Dictionary, log = null) -> int:
	var i: int = m.pit; var dir: int = m.dir; var hand: int = g.c[i]; var gain := 0
	g.c[i] = 0
	if log != null: log.append({"k": "pick", "i": i, "hand": hand, "s": clone(g)})
	for _guard in 300:
		while hand > 0:
			i = (i + dir + N) % N; g.c[i] += 1; hand -= 1
			if log != null: log.append({"k": "drop", "i": i, "hand": hand, "s": clone(g)})
		var nx := (i + dir + N) % N
		if not _empty(g, nx):
			if is_quan(nx):
				if log != null: log.append({"k": "end", "i": nx, "hand": 0, "why": "quan", "s": clone(g)})
				break
			i = nx; hand = g.c[i]; g.c[i] = 0
			if log != null: log.append({"k": "pick", "i": i, "hand": hand, "s": clone(g)})
			continue
		while true:
			var t := (nx + dir + N) % N
			if _empty(g, t):
				break
			var v: int = g.c[t] + (10 if g.big.get(t, 0) else 0)
			g.c[t] = 0; g.big[t] = 0; g.score[team] += v; gain += v
			if log != null: log.append({"k": "eat", "i": t, "hand": 0, "v": v, "s": clone(g)})
			nx = (t + dir + N) % N
			if not _empty(g, nx):
				break
		if gain == 0 and log != null: log.append({"k": "end", "i": nx, "hand": 0, "why": "empty", "s": clone(g)})
		break
	return gain


## A side with an empty row spreads 5 from its score (borrowing if short). False ends the game.
static func refill(g: Dictionary, team: int) -> bool:
	for i in PITS[team]:
		if g.c[i] > 0:
			return true
	var own: int = mini(5, g.score[team]); var need := 5 - own; var other := 3 - team
	if g.score[other] < need:
		return false
	g.score[team] -= own; g.score[other] -= need
	for i in PITS[team]:
		g.c[i] = 1
	return true


## Each side keeps the stones left on its row. Returns the winner, 0 for a draw.
static func finish(g: Dictionary) -> int:
	for t in [1, 2]:
		for i in PITS[t]:
			g.score[t] += g.c[i]; g.c[i] = 0
	return 0 if g.score[1] == g.score[2] else (1 if g.score[1] > g.score[2] else 2)


const LUCK := {1: 30.0, 2: 0.5} # how much of the choice is chance: at 30 a beginner wins about every other game although going first is a drawback here
static func ai_move(g: Dictionary, team: int, level := 1) -> Dictionary:
	return _search(g, team, 3 if level == 2 else 1, level).move


static func _search(s: Dictionary, t: int, depth: int, level: int) -> Dictionary:
	var best := -1e9; var move := {}
	for m in legal(s, t):
		var h := clone(s); var v := float(sow(h, t, m))
		if depth > 1 and not is_over(h) and refill(h, 3 - t):
			v -= 0.9 * _search(h, 3 - t, depth - 1, level).v
		v += randf() * LUCK.get(level, LUCK[1])
		if v > best:
			best = v; move = m
	return {"v": best if not move.is_empty() else 0.0, "move": move}


## How many seconds each step of a sowing is shown: slow at first so it can be followed, then quicker and quicker so that the
## longest one is over in 5 seconds, or 8 while the game is new (early).
static func pace(steps: Array, early := false) -> Array:
	var T := range(steps.size()).map(func(i): return {"pick": 0.95 if i else 0.6, "drop": 0.4 if early else 0.28, "eat": 1.3, "end": 1.0}[steps[i].k]); var gain := 0.05
	while true:
		var all := range(T.size()).map(func(i): return T[i] / (1.0 + gain * i))
		if all.reduce(func(a, b): return a + b, 0.0) <= (8.0 if early else 5.0): return all
		gain += 0.05
	return T
