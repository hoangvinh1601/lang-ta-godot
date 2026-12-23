extends RefCounted
## Arena bot: fetch an own-colour item, walk to the AI's chosen cell, place.

const Caro := preload("res://scripts/core/caro_rules.gd")


static func input(a: Dictionary, p: Dictionary, b: Dictionary) -> Dictionary:
	var m: Dictionary = a.match
	if m.over:
		return {}
	# team play: shove an opponent who is carrying a piece close by (hard bots more often)
	if m.config.teamSize > 1 and b.cool == 0.0:
		for q in m.players:
			var o: Dictionary = a.bodies[q.id]
			if q.team != p.team and o.carry != "" and Vector2(o.x - b.x, o.z - b.z).length() < 1.2 and a.rng.randf() < (0.08 if m.config.level == 2 else 0.03):
				return {"shove": true}
	if b.carry == "":
		var best := {}
		var bd := INF
		for it in a.items:
			if it.team != p.team:
				continue
			var d := Vector2(it.x - b.x, it.z - b.z).length()
			if d < bd:
				bd = d
				best = it
		return {} if best.is_empty() else _toward(b, best.x, best.z)
	if m.turn != p.team:
		return {}
	if a.plan[p.team] < 0 or m.board[a.plan[p.team]] != 0:
		a.plan[p.team] = Caro.ai_move(m.board, m.n, p.team, m.config.level, a.rng)
	var cell: int = a.plan[p.team]
	var tx: float = cell % m.n + 0.5
	var tz: float = cell / m.n + 0.5
	if Vector2(tx - b.x, tz - b.z).length() < 0.3:
		return {"place": true}
	return _toward(b, tx, tz)


static func _toward(b: Dictionary, x: float, z: float) -> Dictionary:
	return {"mx": x - b.x, "mz": z - b.z}
