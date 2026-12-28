extends RefCounted
## Cờ gánh, the same rules as the web build (src/games/co-ganh.js): a 5x5 grid of points, diagonals
## through points where row + col is even. "Gánh": landing between two enemies on a line turns both.
## "Vây": an enemy group with nowhere to move turns too. Lose every piece and you lose.

const SIZE := 5
const MAX_MOVES := 100 # 50 each, some five minutes


static func neighbours(i: int) -> Array:
	var r := i / SIZE; var c := i % SIZE; var out := []
	var dirs := [[0, 1], [1, 0], [0, -1], [-1, 0]]
	if (r + c) % 2 == 0:
		dirs += [[1, 1], [1, -1], [-1, 1], [-1, -1]]
	for d in dirs:
		var rr: int = r + d[0]; var cc: int = c + d[1]
		if rr >= 0 and rr < SIZE and cc >= 0 and cc < SIZE:
			out.append({"to": rr * SIZE + cc, "dr": d[0], "dc": d[1]})
	return out


## Side 1 sits at the bottom (row 4), side 2 at the top (row 0); 8 pieces each.
static func initial() -> Dictionary:
	var b := []; b.resize(SIZE * SIZE); b.fill(0)
	for c in SIZE:
		b[c] = 2; b[20 + c] = 1
	b[5] = 2; b[9] = 2; b[10] = 2
	b[15] = 1; b[19] = 1; b[14] = 1
	return {"b": b, "moves": 0}


static func count(g: Dictionary, t: int) -> int:
	return g.b.count(t)


static func legal(g: Dictionary, team: int) -> Array:
	var out := []
	for from in g.b.size():
		if g.b[from] == team:
			for n in neighbours(from):
				if g.b[n.to] == 0:
					out.append({"from": from, "to": n.to})
	return out


static func apply(g: Dictionary, team: int, m: Dictionary) -> int:
	var enemy := 3 - team; var to: int = m.to
	g.b[m.from] = 0; g.b[to] = team; g.moves += 1
	var turned := 0
	for n in neighbours(to):
		if n.dr < 0 or (n.dr == 0 and n.dc < 0):
			continue
		var r: int = to / SIZE - n.dr; var c: int = to % SIZE - n.dc
		if r < 0 or r >= SIZE or c < 0 or c >= SIZE:
			continue
		var b := r * SIZE + c
		if g.b[n.to] == enemy and g.b[b] == enemy:
			g.b[n.to] = team; g.b[b] = team; turned += 2
	var seen := {}
	for i in g.b.size():
		if g.b[i] != enemy or seen.has(i):
			continue
		var group := [i]; var stack := [i]; seen[i] = true; var free := false
		while not stack.is_empty():
			var p: int = stack.pop_back()
			for n in neighbours(p):
				if g.b[n.to] == 0:
					free = true
				elif g.b[n.to] == enemy and not seen.has(n.to):
					seen[n.to] = true; group.append(n.to); stack.append(n.to)
		if not free:
			for p in group:
				g.b[p] = team; turned += 1
	return turned


static func winner(g: Dictionary) -> int:
	return 2 if count(g, 1) == 0 else (1 if count(g, 2) == 0 else 0)


static func is_over(g: Dictionary) -> bool:
	return winner(g) != 0 or g.moves >= MAX_MOVES


## After the move limit with no one wiped out, more pieces wins.
static func result(g: Dictionary) -> int:
	var w := winner(g)
	if w:
		return w
	var a := count(g, 1); var b := count(g, 2)
	return 0 if a == b else (1 if a > b else 2)


static func clone(g: Dictionary) -> Dictionary:
	return {"b": g.b.duplicate(), "moves": g.moves}


static func ai_move(g: Dictionary, team: int, level := 1) -> Dictionary:
	var all := legal(g, team); var best := -1e9; var move := {}
	if level == 1 and not all.is_empty() and randf() < 0.65: return all.pick_random() # Dễ sees a capture one time in three, or somebody new never wins (2 in 100)
	for m in all:
		var h := clone(g); apply(h, team, m)
		var v := float(count(h, team) - count(h, 3 - team))
		if level == 2 and winner(h) == 0:
			var worst := 1e9
			for r in legal(h, 3 - team):
				var k := clone(h); apply(k, 3 - team, r); worst = minf(worst, count(k, team) - count(k, 3 - team))
			if worst < 1e9:
				v = worst
		v += randf() * 0.3
		if v > best:
			best = v; move = m
	return move
