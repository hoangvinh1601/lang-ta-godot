extends RefCounted
## Turn-based Caro match for any team size, as a plain Dictionary (same fields as the web version).

const Caro := preload("res://scripts/core/caro_rules.gd")
const BOT_NAMES := ["Tí Lém", "Bé Sen", "Cu Tèo", "Mít", "Bin", "Na", "Bơ", "Su"]


## humans: [{id, name, team?}]. Missing seats are filled with bots.
static func create(config: Dictionary, humans: Array = []) -> Dictionary:
	var n: int = config.boardSize
	var seats := {1: config.teamSize, 2: config.teamSize}
	var players := []
	for h in humans:
		var team: int = h.get("team", 0)
		if not seats.has(team) or seats[team] <= 0:
			team = 1 if seats[1] >= seats[2] else 2
		assert(seats[team] > 0, "Match is full")
		seats[team] -= 1
		players.append({"id": h.id, "name": h.name, "team": team, "bot": false, "points": 0})
	for team in [1, 2]:
		for k in seats[team]:
			players.append({"id": "bot%d-%d" % [team, k], "name": BOT_NAMES[(team - 1) * 4 + k], "team": team, "bot": true, "points": 0})
	var kinds := []
	kinds.resize(n * n)
	kinds.fill("")
	return {
		"config": config, "n": n, "board": Caro.empty_board(n), "kinds": kinds, "owners": kinds.duplicate(),
		"players": players, "turn": 1, "moves": 0, "turnTime": 0.0, "winner": 0, "line": [], "over": false,
	}


static func player(m: Dictionary, id: String) -> Dictionary:
	for p in m.players:
		if p.id == id:
			return p
	return {}


static func place_piece(m: Dictionary, player_id: String, cell: int, kind: String = "non-la") -> Dictionary:
	var p := player(m, player_id)
	if m.over: return {"ok": false, "reason": "over"}
	if p.is_empty(): return {"ok": false, "reason": "no-player"}
	if p.team != m.turn: return {"ok": false, "reason": "not-your-turn"}
	if cell < 0 or cell >= m.n * m.n or m.board[cell] != 0: return {"ok": false, "reason": "cell-taken"}
	m.board[cell] = p.team
	m.kinds[cell] = kind
	m.owners[cell] = p.id
	m.moves += 1
	var line := Caro.win_line(m.board, m.n, cell)
	if not line.is_empty():
		_finish(m, p, line)
	elif m.moves == m.n * m.n:
		m.over = true
	else:
		m.turn = 3 - m.turn
		m.turnTime = 0.0
	return {"ok": true, "win": not line.is_empty()}


static func _finish(m: Dictionary, placer: Dictionary, line: Array) -> void:
	m.over = true
	m.winner = placer.team
	m.line = line
	if m.config.pk == "team":
		for p in m.players:
			if p.team == placer.team:
				p.points += 3
		return
	# PK cá nhân: own pieces in the winning line, +2 for the final piece.
	for c in line:
		player(m, m.owners[c]).points += 1
	placer.points += 2


## Arena turns have a timer; when it runs out the turn passes.
static func tick_turn(m: Dictionary, dt: float) -> void:
	if m.over or m.config.turnSeconds <= 0:
		return
	m.turnTime += dt
	if m.turnTime >= m.config.turnSeconds:
		m.turn = 3 - m.turn
		m.turnTime = 0.0
