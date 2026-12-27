extends RefCounted
## Quick mini games that pop up during kéo co (same rules as the web build, src/game/minis.js).
## How much they ask goes by the level (EASE); the clock runs from your first touch (m.go).
## ghep: swap two neighbouring village goods to line up three of a kind.
## xep:  drop the given pieces on the 6x6 mat to fill a whole row or column.
## nut:  tie the rope knot: press while the sliding mark is inside the green band.

const TIME := {"ghep": 12.0, "xep": 12.0, "nut": 10.0}
const NAME := {"ghep": "Ghép ba", "xep": "Xếp gạch", "nut": "Thắt nút"}
const HOW := {"ghep": "Bấm hai món cạnh nhau để đổi chỗ: đủ ba món giống nhau thành hàng.", "xep": "Lấp kín hàng viền vàng: bấm một mảnh, rồi bấm chỗ trống.", "nut": "Bấm khi vạch trắng nằm trong dải xanh."}
const EASE := {1: {"ghep": 1, "xep": 1, "nut": 2, "speed": 0.42, "w": 0.3, "misses": 1000}, 2: {"ghep": 2, "xep": 1, "nut": 3, "speed": 0.55, "w": 0.24, "misses": 4}, 3: {"ghep": 3, "xep": 1, "nut": 3, "speed": 0.7, "w": 0.2, "misses": 3}}
const N3 := 5
const KINDS := 5
const SHAPES := [[Vector2i(0, 0), Vector2i(1, 0)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)],
	[Vector2i(0, 0), Vector2i(0, 1)], [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)], [Vector2i(0, 0)]]
const B := 6


static func create(kind: String, level := 3) -> Dictionary:
	var E: Dictionary = EASE[level]; var m := {"kind": kind, "left": TIME[kind], "goal": E[kind], "score": 0, "done": false, "ok": false, "go": false}
	match kind:
		"ghep": m.grid = _fresh3()
		"xep": _fresh_mat(m)
		"nut": m.merge({"x": 0.0, "dir": 1.0, "speed": E.speed, "zone": randf_range(0.15, 0.65), "w": E.w, "miss": 0, "misses": E.misses})
	return m


# --- ghép ba -----------------------------------------------------------------
## A new table: no line yet, and always a swap that makes one (about one table in a few hundred has none).
static func _fresh3() -> Array:
	var g := []
	for y in N3:
		var row := []
		for x in N3:
			var k := randi() % KINDS
			while (x >= 2 and row[x - 1] == k and row[x - 2] == k) or (y >= 2 and g[y - 1][x] == k and g[y - 2][x] == k):
				k = randi() % KINDS
			row.append(k)
		g.append(row)
	return g if has_move(g) else _fresh3()


static func _runs(g: Array) -> Array:
	var hit := {}
	for y in N3:
		for x in N3 - 2:
			if g[y][x] >= 0 and g[y][x] == g[y][x + 1] and g[y][x] == g[y][x + 2]:
				for i in 3: hit[Vector2i(x + i, y)] = true
	for x in N3:
		for y in N3 - 2:
			if g[y][x] >= 0 and g[y][x] == g[y + 1][x] and g[y][x] == g[y + 2][x]:
				for i in 3: hit[Vector2i(x, y + i)] = true
	return hit.keys()


## Swap a and b (neighbours). Returns how many cells cleared; a swap that makes no line is undone.
static func swap(m: Dictionary, a: Vector2i, b: Vector2i) -> int:
	if m.done or absi(a.x - b.x) + absi(a.y - b.y) != 1: return 0
	var g: Array = m.grid
	var t: int = g[a.y][a.x]; g[a.y][a.x] = g[b.y][b.x]; g[b.y][b.x] = t
	var cleared := 0; var first := true
	while true:
		var hit := _runs(g)
		if hit.is_empty(): break
		if first: m.score += 1; first = false
		cleared += hit.size()
		for c in hit: g[c.y][c.x] = -1
		for x in N3: # drop down and refill from the top
			var col := []
			for y in range(N3 - 1, -1, -1):
				if g[y][x] >= 0: col.append(g[y][x])
			for y in range(N3 - 1, -1, -1):
				var i := N3 - 1 - y
				g[y][x] = col[i] if i < col.size() else randi() % KINDS
	if cleared == 0:
		g[b.y][b.x] = g[a.y][a.x]; g[a.y][a.x] = t
	elif not has_move(g):
		m.grid = _fresh3()
	_check(m)
	return cleared


static func has_move(g: Array) -> bool: return not good_swap(g).is_empty()


## Two neighbours whose swap makes a line, or [].
static func good_swap(g: Array) -> Array:
	for y in N3:
		for x in N3:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b: Vector2i = Vector2i(x, y) + d
				if b.x >= N3 or b.y >= N3: continue
				var c := g.duplicate(true); var t: int = c[y][x]; c[y][x] = c[b.y][b.x]; c[b.y][b.x] = t
				if not _runs(c).is_empty(): return [Vector2i(x, y), b]
	return []


# --- xếp gạch ----------------------------------------------------------------
static func _fresh_mat(m: Dictionary) -> void:
	var mat := []
	for y in B:
		var r := []
		for x in B: r.append(randf() < 0.35)
		mat.append(r)
	# one row that the offered pieces can close: leave a gap shaped like one horizontal piece
	var row := randi() % B; var shape: Array = [SHAPES[0], SHAPES[1]][randi() % 2]
	var at := randi() % (B - shape.size() + 1)
	for x in B: mat[row][x] = true
	for c in shape: mat[row][at + c.x] = false
	var pieces := [shape]
	while pieces.size() < 3: pieces.append(SHAPES[randi() % SHAPES.size()])
	pieces.shuffle()
	m.merge({"mat": mat, "pieces": pieces, "row": row})


static func fits(m: Dictionary, piece: Array, at: Vector2i) -> bool:
	for c in piece:
		var p: Vector2i = at + c
		if p.x < 0 or p.y < 0 or p.x >= B or p.y >= B or m.mat[p.y][p.x]: return false
	return true


static func _any_fits(m: Dictionary) -> bool:
	for pc in m.pieces:
		for y in B:
			for x in B:
				if fits(m, pc, Vector2i(x, y)): return true
	return false


## Where piece i would lie for a press on a square: over that square, on the marked row if it can, else as near its middle as it goes. Null: nowhere.
static func over(m: Dictionary, i: int, c: Vector2i) -> Variant:
	if i < 0 or i >= m.pieces.size(): return null
	var pc: Array = m.pieces[i]; var best = null; var rank := -INF; var mid := Vector2.ZERO
	for e in pc: mid += Vector2(e) / pc.size()
	for e in pc:
		var at: Vector2i = c - e; if not fits(m, pc, at): continue
		var r := pc.filter(func(o): return at.y + o.y == m.row).size() * 10.0 - mid.distance_to(Vector2(e)); if r > rank: rank = r; best = at
	return best


## A piece that closes the marked row, and where: [piece, place], or [].
static func closes(m: Dictionary) -> Array:
	for i in m.pieces.size(): for y in B: for x in B:
		var at := Vector2i(x, y); if fits(m, m.pieces[i], at) and range(B).all(func(k): return m.mat[m.row][k] or m.pieces[i].has(Vector2i(k, m.row) - at)): return [i, at]
	return []


## Place piece i with its first cell at `at`. Returns lines cleared, or -1 if it does not fit.
static func place(m: Dictionary, i: int, at: Vector2i) -> int:
	if m.done or i < 0 or i >= m.pieces.size() or not fits(m, m.pieces[i], at): return -1
	for c in m.pieces[i]: m.mat[at.y + c.y][at.x + c.x] = true
	m.pieces.remove_at(i)
	var rows := []; var cols := []
	for k in B:
		if m.mat[k].all(func(v): return v): rows.append(k)
		if range(B).all(func(y): return m.mat[y][k]): cols.append(k)
	for r in rows:
		for x in B: m.mat[r][x] = false
	for c in cols:
		for y in B: m.mat[y][c] = false
	m.score += rows.size() + cols.size()
	if m.score < m.goal and (m.pieces.is_empty() or not _any_fits(m)): # never stuck: fresh small pieces
		m.pieces = [SHAPES[4].duplicate(), SHAPES[0].duplicate(), SHAPES[2].duplicate()]
	_check(m)
	return rows.size() + cols.size()


# --- thắt nút ----------------------------------------------------------------
static func tap(m: Dictionary) -> bool:
	if m.done: return false
	var hit: bool = m.x >= m.zone and m.x <= m.zone + m.w
	m.go = true
	if hit:
		m.score += 1; m.speed *= 1.15; m.zone = randf_range(0.1, 0.9 - m.w)
	else:
		m.miss += 1
		if m.miss >= m.misses: m.done = true
	_check(m)
	return hit


static func step(m: Dictionary, dt: float) -> void:
	if m.done: return
	if m.go: m.left -= dt
	if m.kind == "nut":
		m.x += m.dir * m.speed * dt
		if m.x > 1.0 or m.x < 0.0: m.dir *= -1.0; m.x = clampf(m.x, 0.0, 1.0)
	if m.left <= 0: m.done = true
	_check(m)


static func _check(m: Dictionary) -> void:
	if m.score >= m.goal: m.done = true; m.ok = true
