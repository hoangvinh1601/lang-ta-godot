extends RefCounted
## Plays a match on this device with bots. Same interface as OnlineSession:
## config(), online(), update(dt), state(), events(), move(mx, mz), place(cell = -1), shove(), close(), me.

const Modes := preload("res://scripts/core/modes.gd")
const Match := preload("res://scripts/core/match_state.gd")
const Caro := preload("res://scripts/core/caro_rules.gd")
const Arena := preload("res://scripts/game/arena_state.gd")
const Snapshot := preload("res://scripts/net/snapshot.gd")

const BOT_DELAY := 0.6 ## seconds a classic bot "thinks"

var me := "me"
var g: Dictionary
var _input := {}
var _bot_wait := 0.0


func _init(rules: Dictionary, player_name: String, seed_value: int = Time.get_ticks_usec()) -> void:
	var humans := [{"id": me, "name": player_name, "team": 1}]
	if Modes.STYLES[rules.style].arena:
		g = Arena.create(rules, humans, seed_value)
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		g = {"match": Match.create(rules, humans), "rng": rng, "items": [], "bodies": {}, "events": []}


func config() -> Dictionary:
	return g.match.config


func online() -> bool:
	return false


func update(dt: float) -> void:
	dt = minf(dt, 0.1)
	if Modes.STYLES[g.match.config.style].arena:
		Arena.step(g, dt, {me: _input})
	else:
		if _input.has("cell"):
			_place_classic(me, _input.cell)
		_classic_bot(dt)
	_input = {"mx": _input.get("mx", 0.0), "mz": _input.get("mz", 0.0)}


func _classic_bot(dt: float) -> void:
	var m: Dictionary = g.match
	if m.over:
		return
	for p in m.players:
		if p.bot and p.team == m.turn:
			_bot_wait += dt
			if _bot_wait >= BOT_DELAY:
				_bot_wait = 0.0
				_place_classic(p.id, Caro.ai_move(m.board, m.n, p.team, m.config.level, g.rng))
			return
	_bot_wait = 0.0


func _place_classic(id: String, cell: int) -> void:
	var kind: String = Modes.ITEMS[g.rng.randi_range(0, Modes.ITEMS.size() - 1)].id
	var r := Match.place_piece(g.match, id, cell, kind)
	if r.ok:
		g.events.append({"type": "place", "player": id, "cell": cell, "win": r.win})


func state() -> Dictionary:
	return Snapshot.of(g)


func events() -> Array:
	var e: Array = g.events
	g.events = []
	return e


func move(mx: float, mz: float) -> void:
	_input.mx = mx
	_input.mz = mz


func place(cell: int = -1) -> void:
	if cell < 0:
		_input.place = true
	else:
		_input.cell = cell


func shove() -> void:
	_input.shove = true


func close() -> void:
	pass
