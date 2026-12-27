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
const BODY := 0.45 ## a player's radius: players and the other team's items are solid
const SHOVE := {"range": 1.3, "push": 7.0, "stun": 0.6, "cooldown": 2.0} ## team play: shove an opponent, they drop what they hold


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
			"kx": 0.0, "kz": 0.0, "stun": 0.0, "cool": 0.0,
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


## inputs: {player_id: {mx, mz, place, shove}} for humans. Bots decide for themselves.
static func step(a: Dictionary, dt: float, inputs: Dictionary = {}) -> void:
	var m: Dictionary = a.match
	var hi: float = m.n + MARGIN
	for p in m.players:
		var b: Dictionary = a.bodies[p.id]
		var inp: Dictionary = Bot.input(a, p, b) if p.bot else inputs.get(p.id, {})
		var v := Vector2(inp.get("mx", 0.0), inp.get("mz", 0.0)).limit_length(1.0)
		var speed := SPEED * (0.75 if p.bot and m.config.level == 1 else 1.0)
		b.stun = maxf(0.0, b.stun - dt)
		b.cool = maxf(0.0, b.cool - dt)
		if v.length() > 0.05 and b.stun == 0.0:
			b.x += v.x * speed * dt
			b.z += v.y * speed * dt
			b.face = atan2(v.x, v.y)
		b.x += b.kx * dt
		b.z += b.kz * dt
		b.kx *= maxf(0.0, 1.0 - dt * 6.0)
		b.kz *= maxf(0.0, 1.0 - dt * 6.0)
		b.x = clampf(b.x, -MARGIN, hi)
		b.z = clampf(b.z, -MARGIN, hi)
		for it in a.items:
			if it.team != p.team:
				_push_out(b, it.x, it.z, BODY + 0.3)
		if b.carry == "":
			_pick_up(a, p, b)
		for no in [try_place(a, p.id) if inp.get("place", false) else {}, shove(a, p.id) if inp.get("shove", false) else {}]:
			if no.has("reason") and not p.bot:
				a.events.append({"type": "no", "player": p.id, "why": no.reason})
	_separate(a.bodies.values())
	var turn: int = m.turn
	# time is up: a teammate holding a piece on the board puts it down where they stand
	if m.config.turnSeconds > 0 and not m.over and m.turnTime + dt >= m.config.turnSeconds:
		for p in m.players:
			if p.team == turn and a.bodies[p.id].carry != "" and try_place(a, p.id).ok:
				a.events.append({"type": "auto-place", "player": p.id})
				return
	Match.tick_turn(m, dt)
	if m.turn != turn:
		a.events.append({"type": "timeout", "team": turn})


static func _push_out(b: Dictionary, x: float, z: float, room: float) -> void:
	var d := Vector2(b.x - x, b.z - z)
	if d.length() < room and d.length() > 1e-6:
		b.x = x + d.normalized().x * room
		b.z = z + d.normalized().y * room


## Players never stand inside each other: push overlapping pairs apart, half each.
static func _separate(list: Array) -> void:
	for i in list.size():
		for j in range(i + 1, list.size()):
			var p: Dictionary = list[i]
			var q: Dictionary = list[j]
			var d := Vector2(q.x - p.x, q.z - p.z)
			var need := BODY * 2.0 - d.length()
			if need <= 0.0:
				continue
			var u := d.normalized() if d.length() > 1e-3 else Vector2.RIGHT
			p.x -= u.x * need / 2.0
			p.z -= u.y * need / 2.0
			q.x += u.x * need / 2.0
			q.z += u.y * need / 2.0


## Shove the nearest opponent: they stagger back and drop the piece they carry (it goes back out to the grass).
static func shove(a: Dictionary, player_id: String) -> Dictionary:
	var b: Dictionary = a.bodies[player_id]
	var team: int = Match.player(a.match, player_id).team
	if b.cool > 0.0 or b.stun > 0.0:
		return {}
	var best := {}
	var bd: float = SHOVE.range
	for q in a.match.players:
		var o: Dictionary = a.bodies[q.id]
		var d := Vector2(o.x - b.x, o.z - b.z).length()
		if q.team != team and d < bd:
			bd = d
			best = q
	if best.is_empty():
		return {"reason": "no-one"}
	var foe: Dictionary = a.bodies[best.id]
	var u := Vector2(foe.x - b.x, foe.z - b.z).normalized()
	foe.kx = u.x * SHOVE.push
	foe.kz = u.y * SHOVE.push
	foe.stun = SHOVE.stun
	var dropped: bool = foe.carry != ""
	if dropped:
		foe.carry = ""
		_spawn_item(a, best.team)
	a.events.append({"type": "shove", "player": player_id, "target": best.id, "dropped": dropped})
	return {"ok": true}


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
