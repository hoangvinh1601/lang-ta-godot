extends RefCounted
## Đối kháng arena: the board lies on the ground, items are scattered around it.
## Players walk, pick up an item of their colour, stand on a cell and place it.
## Mirrors src/game/arena.js in lang-ta-web.

const Match := preload("res://scripts/core/match_state.gd")
const Modes := preload("res://scripts/core/modes.gd")
const Bot := preload("res://scripts/game/bot_brain.gd")

const MARGIN := 5.0 ## grass ring around the board where items spawn
const SPEED := 4.0 ## cells per second
const PICK_RANGE := 0.7


static func create(config: Dictionary, humans: Array, seed_value: int = 1) -> Dictionary:
	var m := Match.create(config, humans)
	var n: int = m.n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var a := {"match": m, "rng": rng, "bodies": {}, "items": [], "nextItem": 1, "plan": {1: -1, 2: -1}, "events": []}
	var side := {1: 0, 2: 0}
	for p in m.players:
		var k: int = side[p.team]
		side[p.team] += 1
		a.bodies[p.id] = {
			"x": n / 2.0 + (k - (config.teamSize - 1) / 2.0) * 1.5,
			"z": n + 2.0 if p.team == 1 else -2.0,
			"carry": "", "face": PI if p.team == 1 else 0.0,
		}
	for team in [1, 2]:
		for k in config.teamSize * 2 + 1:
			_spawn_item(a, team)
	return a


static func _spawn_item(a: Dictionary, team: int) -> void:
	var n: float = a.match.n
	var lo := -MARGIN + 0.5
	var span := n + 2.0 * MARGIN - 1.0
	var x := 0.0
	var z := 0.0
	while true:
		x = lo + a.rng.randf() * span
		z = lo + a.rng.randf() * span
		if not (x > -1 and x < n + 1 and z > -1 and z < n + 1):
			break
	var kind: String = Modes.ITEMS[a.rng.randi_range(0, Modes.ITEMS.size() - 1)].id
	a.items.append({"id": a.nextItem, "team": team, "kind": kind, "x": x, "z": z})
	a.nextItem += 1


## inputs: {player_id: {mx, mz, place}} for humans. Bots decide for themselves.
static func step(a: Dictionary, dt: float, inputs: Dictionary = {}) -> void:
	var m: Dictionary = a.match
	var hi: float = m.n + MARGIN
	for p in m.players:
		var b: Dictionary = a.bodies[p.id]
		var inp: Dictionary = Bot.input(a, p, b) if p.bot else inputs.get(p.id, {})
		var v := Vector2(inp.get("mx", 0.0), inp.get("mz", 0.0))
		if v.length() > 1.0:
			v = v.normalized()
		var speed := SPEED * (0.75 if p.bot and m.config.level == 1 else 1.0)
		if v.length() > 0.05:
			b.x += v.x * speed * dt
			b.z += v.y * speed * dt
			b.face = atan2(v.x, v.y)
		b.x = clampf(b.x, -MARGIN, hi)
		b.z = clampf(b.z, -MARGIN, hi)
		if b.carry == "":
			_pick_up(a, p, b)
		if inp.get("place", false):
			try_place(a, p.id)
	var turn: int = m.turn
	Match.tick_turn(m, dt)
	if m.turn != turn:
		a.events.append({"type": "timeout", "team": turn})


static func _pick_up(a: Dictionary, p: Dictionary, b: Dictionary) -> void:
	for i in a.items.size():
		var it: Dictionary = a.items[i]
		if it.team == p.team and Vector2(it.x - b.x, it.z - b.z).length() < PICK_RANGE:
			b.carry = it.kind
			a.items.remove_at(i)
			a.events.append({"type": "pick", "player": p.id})
			return


static func cell_at(a: Dictionary, b: Dictionary) -> int:
	var n: int = a.match.n
	var cx := floori(b.x)
	var cz := floori(b.z)
	return cz * n + cx if cx >= 0 and cx < n and cz >= 0 and cz < n else -1


static func try_place(a: Dictionary, player_id: String) -> Dictionary:
	var b: Dictionary = a.bodies.get(player_id, {})
	if b.is_empty() or b.carry == "":
		return {"ok": false, "reason": "empty-hands"}
	var cell := cell_at(a, b)
	if cell < 0:
		return {"ok": false, "reason": "off-board"}
	var res := Match.place_piece(a.match, player_id, cell, b.carry)
	if not res.ok:
		return res
	b.carry = ""
	_spawn_item(a, Match.player(a.match, player_id).team)
	a.events.append({"type": "place", "player": player_id, "cell": cell, "win": res.win})
	return res
