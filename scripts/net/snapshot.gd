extends RefCounted
## The one state shape every renderer draws from, local or online.
## Same fields as snapshot() in lang-ta-web/src/net/protocol.js (the server sends this as JSON).


static func of(a: Dictionary) -> Dictionary:
	var m: Dictionary = a.match
	var players := []
	for p in m.players:
		var b: Dictionary = a.bodies.get(p.id, {})
		players.append({
			"id": p.id, "name": p.name, "team": p.team, "bot": p.bot, "points": p.points,
			"x": b.get("x", 0.0), "z": b.get("z", 0.0), "face": b.get("face", 0.0), "carry": b.get("carry", ""),
		})
	var items := []
	for it in a.items:
		items.append([it.id, it.team, it.kind, it.x, it.z])
	return {
		"n": m.n, "turn": m.turn, "winner": m.winner, "over": m.over, "line": m.line,
		"turnLeft": maxf(0.0, m.config.turnSeconds - m.turnTime) if m.config.turnSeconds > 0 else 0.0,
		"board": m.board, "kinds": m.kinds, "players": players, "items": items,
	}
