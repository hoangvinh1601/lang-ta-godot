extends RefCounted
## Caro rules on a flat board. Cells: 0 empty, 1 Xanh, 2 Đỏ.
## Same rules as src/core/caro.js in lang-ta-web, so online and offline agree.

const WIN := 5
const DIRS := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1)] # (dr, dc)


static func empty_board(n: int) -> Array:
	var b := []
	b.resize(n * n)
	b.fill(0)
	return b


## Returns Vector2i(count of same-team cells in this direction, 1 if the end is open).
static func _run(b: Array, n: int, i: int, dr: int, dc: int, t: int) -> Vector2i:
	var r := i / n + dr
	var c := i % n + dc
	var k := 0
	while r >= 0 and r < n and c >= 0 and c < n and b[r * n + c] == t:
		k += 1
		r += dr
		c += dc
	var open := 1 if r >= 0 and r < n and c >= 0 and c < n and b[r * n + c] == 0 else 0
	return Vector2i(k, open)


## Cells of the 5+ line through i for the team that owns i, or [] if none.
static func win_line(b: Array, n: int, i: int) -> Array:
	var t: int = b[i]
	if t == 0:
		return []
	for d in DIRS:
		var a := _run(b, n, i, d.x, d.y, t)
		var z := _run(b, n, i, -d.x, -d.y, t)
		if 1 + a.x + z.x < WIN:
			continue
		var cells := [i]
		for j in range(1, a.x + 1):
			cells.append(i + j * (d.x * n + d.y))
		for j in range(1, z.x + 1):
			cells.append(i - j * (d.x * n + d.y))
		return cells
	return []


static func _value(k: int, open: int) -> float:
	if k >= WIN: return 1e6
	if open == 0: return 0.0
	if k == 4: return 1e5 if open == 2 else 1e4
	if k == 3: return 5e3 if open == 2 else 400.0
	if k == 2: return 150.0 if open == 2 else 30.0
	return 8.0 if open == 2 else 2.0


static func _score_at(b: Array, n: int, i: int, t: int) -> float:
	var s := 0.0
	for d in DIRS:
		var a := _run(b, n, i, d.x, d.y, t)
		var z := _run(b, n, i, -d.x, -d.y, t)
		s += _value(1 + a.x + z.x, a.y + z.y)
	return s


static func _has_neighbour(b: Array, n: int, i: int) -> bool:
	var r := i / n
	var c := i % n
	for dr in range(-2, 3):
		for dc in range(-2, 3):
			var rr := r + dr
			var cc := c + dc
			if rr >= 0 and rr < n and cc >= 0 and cc < n and b[rr * n + cc] != 0:
				return true
	return false


## Best cell for team t. level 1 = dễ, 2 = khó.
static func ai_move(b: Array, n: int, t: int, level: int, rng: RandomNumberGenerator) -> int:
	var opp := 3 - t
	var best := -1
	var best_score := -1.0
	for i in n * n:
		if b[i] != 0 or not _has_neighbour(b, n, i):
			continue
		var s := _score_at(b, n, i, t) + (0.95 if level == 2 else 0.55) * _score_at(b, n, i, opp) + rng.randf() * (1.0 if level == 2 else 60.0)
		if s > best_score:
			best_score = s
			best = i
	return (n * n) / 2 if best < 0 else best
