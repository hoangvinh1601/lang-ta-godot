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


## How many stones of team t follow cell i in one direction.
static func _run(b: Array, n: int, i: int, dr: int, dc: int, t: int) -> int:
	var r := i / n + dr
	var c := i % n + dc
	var k := 0
	while r >= 0 and r < n and c >= 0 and c < n and b[r * n + c] == t:
		k += 1
		r += dr
		c += dc
	return k


## Cells of the 5+ line through i for the team that owns i, or [] if none.
static func win_line(b: Array, n: int, i: int) -> Array:
	var t: int = b[i]
	if t == 0:
		return []
	for d in DIRS:
		var a := _run(b, n, i, d.x, d.y, t)
		var z := _run(b, n, i, -d.x, -d.y, t)
		if 1 + a + z < WIN:
			continue
		var cells := [i]
		for j in range(1, a + 1):
			cells.append(i + j * (d.x * n + d.y))
		for j in range(1, z + 1):
			cells.append(i - j * (d.x * n + d.y))
		return cells
	return []


## What cell i is worth to team t: every row of five cells through it that only one side has stones in, by how many.
const OWN := [7.0, 35.0, 800.0, 15000.0, 800000.0]
const THEIRS := [0.0, 15.0, 400.0, 1800.0, 100000.0]
static func worth(b: Array, n: int, i: int, t: int) -> float:
	var r := i / n
	var c := i % n
	var s := 0.0
	for d in DIRS:
		for k in range(-4, 1):
			var r0: int = r + k * d.x
			var c0: int = c + k * d.y
			var c4: int = c0 + 4 * d.y
			if r0 < 0 or r0 + 4 * d.x >= n or c0 < 0 or c0 >= n or c4 < 0 or c4 >= n:
				continue
			var own := 0
			var theirs := 0
			for j in 5:
				var v: int = b[(r0 + j * d.x) * n + c0 + j * d.y]
				if v == t: own += 1
				elif v: theirs += 1
			if theirs == 0: s += OWN[own]
			elif own == 0: s += THEIRS[theirs]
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


## Best cell for team t. Level 2 (khó) always takes the best cell; level 1 (dễ) overlooks it three times in ten.
static func ai_move(b: Array, n: int, t: int, level: int, rng: RandomNumberGenerator) -> int:
	var list := []
	for i in n * n:
		if b[i] == 0 and _has_neighbour(b, n, i):
			list.append([worth(b, n, i, t) + rng.randf(), i])
	if list.is_empty():
		return (n * n) / 2
	list.sort_custom(func(x, y): return x[0] > y[0])
	var slip := rng.randi_range(1, 3) if level == 1 and rng.randf() < 0.3 else 0
	return list[mini(slip, list.size() - 1)][1]
