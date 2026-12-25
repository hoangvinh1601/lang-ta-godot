extends RefCounted
## Ô ăn quan and Cờ gánh played turn by turn, the same as the web build (src/game/turn-game.js): who is to move, the computer's
## pause to think, the last move for the screen to show, and the end.
## g = {game, config, s: the board (oaq.gd, ganh.gd), turn, over, winner, players, move_no, last: {team, move, before}, wait, events}

const Match := preload("res://scripts/core/match_state.gd")
const RULES := {"o-an-quan": preload("res://scripts/games/oaq.gd"), "co-ganh": preload("res://scripts/games/ganh.gd")}
const BOT_DELAY := 0.8


static func create(config: Dictionary, humans: Array) -> Dictionary:
	return {"game": config.game, "config": config, "s": RULES[config.game].initial(), "turn": 1, "over": false, "winner": 0,
		"players": Match.create(config, humans).players, "move_no": 0, "last": {}, "wait": 0.0, "events": []}


## The move on the board s, by the rules of the game; log gets every step of a sowing.
static func play(game: String, s: Dictionary, team: int, move: Dictionary, log = null) -> void:
	if game == "o-an-quan": RULES[game].sow(s, team, move, log)
	else: RULES[game].apply(s, team, move)


## want: the move of the player whose turn it is, if there is one. A move the rules do not allow is not played.
static func step(g: Dictionary, dt: float, want: Dictionary = {}) -> void:
	if g.over: return
	var R = RULES[g.game]
	if g.game == "o-an-quan": # an empty row is sown again first
		var row := str(g.s.c)
		if not R.refill(g.s, g.turn): _end(g); return
		if str(g.s.c) != row: g.events.append({"type": "refill", "team": g.turn})
	var move := want
	if g.players[g.turn - 1].bot:
		g.wait += dt
		if g.wait < BOT_DELAY: return
		g.wait = 0.0; move = R.ai_move(g.s, g.turn, g.config.level)
	if not R.legal(g.s, g.turn).has(move): return
	g.last = {"team": g.turn, "move": move, "before": R.clone(g.s)}; g.move_no += 1
	play(g.game, g.s, g.turn, move); g.turn = 3 - g.turn
	if R.is_over(g.s): _end(g)


## Everybody's points are what is on the board at the end: stones taken, or pieces left.
static func _end(g: Dictionary) -> void:
	g.over = true
	g.winner = RULES[g.game].finish(g.s) if g.game == "o-an-quan" else RULES[g.game].result(g.s)
	for p in g.players: p.points = points(g.game, g.s, p.team)


static func points(game: String, s: Dictionary, team: int) -> int:
	return s.score[team] if game == "o-an-quan" else RULES[game].count(s, team)
