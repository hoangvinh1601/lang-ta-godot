extends SceneTree
## Headless tests. Run: godot --headless --path . -s tests/run_tests.gd
## Exit code 0 when every test passes.

const Caro := preload("res://scripts/core/caro_rules.gd")
const Modes := preload("res://scripts/core/modes.gd")
const Match := preload("res://scripts/core/match_state.gd")
const Arena := preload("res://scripts/game/arena_state.gd")
const LocalSession := preload("res://scripts/game/local_session.gd")
const Oaq := preload("res://scripts/games/oaq.gd")
const Ganh := preload("res://scripts/games/ganh.gd")
const Life := preload("res://scripts/village/life.gd")
const Action := preload("res://scripts/games/action.gd")
const Tug := preload("res://scripts/games/tug.gd")
const Minis := preload("res://scripts/games/minis.gd")
const Avatar := preload("res://scripts/ui/avatar.gd")
const Jobs := preload("res://scripts/village/jobs.gd")
const Follow := preload("res://scripts/village/follow_cam.gd")
const Look := preload("res://scripts/village/people_look.gd")

var _fails := 0
var _count := 0


func _init() -> void:
	for t in [
		"test_five_in_a_row", "test_four_is_not_win", "test_ai_wins_and_blocks", "test_config_clamps",
		"test_team_fill_with_bots", "test_turns", "test_pk_team", "test_pk_solo",
		"test_items_spawn_off_board", "test_pick_and_place", "test_turn_timeout",
		"test_bot_matches_finish", "test_classic_session_finishes",
		"test_rules_same_as_web", "test_oaq_bots_finish", "test_ganh_bots_finish", "test_ai_hard_beats_easy",
		"test_action_games_finish",
		"test_tug_beat_beats_mashing", "test_tug_minis_random_and_distinct", "test_tug_harder_bots_win_more", "test_minis_can_be_won",
		"test_avatar_keeps_only_known_values", "test_undecorate_returns_item", "test_seeds_do_not_come_back", "test_arena_field_is_on_land", "test_house_opens_when_built",
		"test_camera_same_as_web", "test_camera_keeps_player_in_view", "test_every_look_finds_its_pieces", "test_a_tree_fades_whole",
		"test_page_carries_its_scripts", "test_walking_is_the_same_as_on_the_web", "test_wipe_leaves_no_name_behind", "test_credits_name_what_must_be_named",
	]:
		_count += 1; seed(1) # each test draws the same lots every time, whatever ran before it
		call(t)
	print("%d tests, %d failed" % [_count, _fails])
	quit(1 if _fails > 0 else 0)


func check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		printerr("FAIL: ", what)


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func test_five_in_a_row() -> void:
	for d in Caro.DIRS:
		var b := Caro.empty_board(15)
		for k in 5:
			b[(7 + k * d.x) * 15 + 7 + k * d.y] = 1
		check(Caro.win_line(b, 15, 7 * 15 + 7).size() == 5, "five in direction %s" % d)


func test_four_is_not_win() -> void:
	var b := Caro.empty_board(15)
	for c in range(11, 15):
		b[3 * 15 + c] = 2
	b[4 * 15] = 2
	check(Caro.win_line(b, 15, 3 * 15 + 14).is_empty(), "no wrap-around win")


func test_ai_wins_and_blocks() -> void:
	for t in [2, 1]:
		var b := Caro.empty_board(15)
		for c in range(3, 7):
			b[5 * 15 + c] = t
		var mv := Caro.ai_move(b, 15, 2, 2, _rng(1))
		check(mv == 5 * 15 + 2 or mv == 5 * 15 + 7, "AI handles open four of team %d" % t)


func test_config_clamps() -> void:
	check(Modes.make_config({"style": "classic", "teamSize": 4}).teamSize == 1, "classic is 1v1")
	check(Modes.make_config({"style": "team", "teamSize": 9}).teamSize == 4, "max 4 per team")
	check(Modes.make_config({"style": "team", "teamSize": 1}).teamSize == 2, "min 2 per team")


func test_team_fill_with_bots() -> void:
	var m := Match.create(Modes.make_config({"style": "team", "teamSize": 3}), [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}])
	check(m.players.size() == 6, "6 players in 3v3")
	check(m.players.filter(func(p): return p.bot).size() == 4, "4 bots")
	check(m.players.filter(func(p): return p.team == 1).size() == 3, "balanced")


func test_turns() -> void:
	var m := Match.create(Modes.make_config(), [{"id": "me", "name": "Me", "team": 1}])
	check(Match.place_piece(m, "bot2-0", 0).reason == "not-your-turn", "wrong team refused")
	check(Match.place_piece(m, "me", 0).ok, "my move ok")
	check(m.turn == 2, "turn passes")
	check(Match.place_piece(m, "bot2-0", 0).reason == "cell-taken", "taken cell refused")


func _play_line(pk: String) -> Dictionary:
	var m := Match.create(Modes.make_config({"style": "team", "teamSize": 2, "pk": pk}), [{"id": "a", "name": "A", "team": 1}, {"id": "b", "name": "B", "team": 1}])
	for k in 5:
		Match.place_piece(m, "b" if k % 2 else "a", 7 * 15 + k)
		if k < 4:
			Match.place_piece(m, "bot2-0", k)
	return m


func test_pk_team() -> void:
	var m := _play_line("team")
	check(m.winner == 1, "blue wins")
	check(Match.player(m, "a").points == 3 and Match.player(m, "b").points == 3, "team shares points")


func test_pk_solo() -> void:
	var m := _play_line("solo")
	check(Match.player(m, "a").points == 5, "finisher: 3 pieces + 2")
	check(Match.player(m, "b").points == 2, "helper: 2 pieces")


func test_items_spawn_off_board() -> void:
	var a := Arena.create(Modes.make_config({"style": "team", "teamSize": 2}), [], 3)
	check(a.items.size() == 10, "5 items per team")
	for it in a.items:
		check(not (it.x > -1 and it.x < 16 and it.z > -1 and it.z < 16), "item off board")


func test_pick_and_place() -> void:
	var a := Arena.create(Modes.make_config({"style": "duel"}), [{"id": "me", "name": "Me", "team": 1}], 5)
	for p in a.match.players:
		p.bot = false # freeze the opponent
	var me: Dictionary = a.bodies.me
	var red: Dictionary = a.items.filter(func(i): return i.team == 2)[0]
	var blue: Dictionary = a.items.filter(func(i): return i.team == 1)[0]
	me.x = red.x; me.z = red.z
	Arena.step(a, 0.01)
	check(me.carry == "", "red item not picked by blue")
	me.x = blue.x; me.z = blue.z
	Arena.step(a, 0.01)
	check(me.carry == blue.kind, "blue item picked")
	me.x = -2.0; me.z = 3.0
	check(Arena.try_place(a, "me").reason == "off-board", "off board refused")
	me.x = 4.5; me.z = 6.5
	check(Arena.try_place(a, "me").ok, "placed")
	check(a.match.board[6 * 15 + 4] == 1 and a.match.kinds[6 * 15 + 4] == blue.kind, "piece recorded with item kind")
	check(a.items.filter(func(i): return i.team == 1).size() == 3, "blue item respawned")


func test_turn_timeout() -> void:
	var a := Arena.create(Modes.make_config({"style": "duel", "turnSeconds": 2}), [{"id": "me", "name": "Me", "team": 1}], 1)
	Arena.step(a, 2.1)
	check(a.match.turn == 2, "turn passes on timeout")


func test_bot_matches_finish() -> void:
	for size in [1, 2, 3, 4]:
		var a := Arena.create(Modes.make_config({"style": "duel" if size == 1 else "team", "teamSize": size, "level": 2}), [], size)
		var t := 0
		while t < 20 * 900 and not a.match.over:
			Arena.step(a, 0.05)
			t += 1
		check(a.match.over and a.match.moves >= 9, "bots-only %dv%d finishes" % [size, size])


func test_classic_session_finishes() -> void:
	var s := LocalSession.new(Modes.make_config({"level": 2}), "Me", 7)
	for i in 400:
		var st := s.state()
		if st.over:
			break
		if st.turn == 1:
			s.place(st.board.find(0))
		s.update(0.7)
	check(s.state().over and s.state().winner == 2, "classic bot beats naive scan")



## The rules here and in lang-ta-web give the same answers: scenes played and written down by its tools/rule-cases.mjs.
func test_rules_same_as_web() -> void:
	var W: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/same_as_web.json")); var D := _data()
	for c in W.caro:
		var n := int(c.n); var b := Array(c.board.split("")).map(func(x): return int(x))
		_same(range(n * n).map(func(i): return 0 if b[i] else Caro.worth(b, n, i, 1)), c.worth, "caro: what each cell is worth")
		_same(range(n * n).map(func(i): return Caro.win_line(b, n, i).size()), c.lines, "caro: lines of five")
	for c in W.arena: _same(_arena_case(c), c.after, "arena: " + c.about)
	for c in W.oaq:
		var g := Oaq.initial(); var team := 1
		for m in c.moves: Oaq.refill(g, team); Oaq.sow(g, team, {"pit": int(m.pit), "dir": int(m.dir)}); team = 3 - team
		_same({"c": g.c, "big": [g.big[0], g.big[6]], "score": [g.score[1], g.score[2]]}, c.after, "ô ăn quan")
	for c in W.ganh:
		var g := Ganh.initial(); var team := 1
		for m in c.moves: Ganh.apply(g, team, {"from": int(m.from), "to": int(m.to)}); team = 3 - team
		_same({"b": g.b}, c.after, "cờ gánh")
	for c in W.action: _same(_action_case(c), c.after, c.game)
	_same(range(11).map(func(i): return Action.throw_height(i / 10.0)), W.throws, "ném còn: how high a throw goes")
	var m := Minis.create("xep")
	for y in Minis.B:
		for x in Minis.B: m.mat[y][x] = y == 2 and x > 1
	m.pieces = [Minis.SHAPES[3], Minis.SHAPES[0], Minis.SHAPES[4]]
	_same(W.mat.tries.map(func(t): return Minis.place(m, int(t[0]), Vector2i(int(t[1][0]), int(t[1][1])))), W.mat.got, "xếp gạch"); check(m.ok == W.mat.ok, "xếp gạch is won")
	var k := Minis.create("nut"); k.zone = 0.3; var hits := []
	for i in 12: Minis.step(k, 0.05)
	hits.append(Minis.tap(k)); k.zone = 0.8
	for i in 3: hits.append(Minis.tap(k))
	_same({"hits": hits, "x": k.x, "speed": k.speed, "done": k.done, "ok": k.ok}, W.knot, "thắt nút")
	var l := Life.new_life()
	_same(W.day.acts.map(func(a): return _act(D, l, a)), W.day.did, "a day in the village, act by act")
	_same({"xu": l.xu, "bag": l.bag, "friends": l.friends, "decor": l.home.decor, "home": l.home.kind}, W.day.after, "and what you have at the end of it")
	l = Life.new_life(); var last: String = W.goals.days[-1]
	_same(W.goals.days.map(func(d): return Life.goals(D, l, d).map(func(g): return g.kind)), W.goals.kinds, "the three goals of each day")
	_same(W.goals.kinds[-1].map(func(g): return Life.progress(D, l, g, 10, last).xu), W.goals.paid, "what they pay")


func _same(got, want, what: String) -> void:
	if _differ(got, want): check(false, "%s\n  here %s\n  web  %s" % [what, JSON.stringify(got), JSON.stringify(want)])


func _differ(a, b) -> bool:
	if a is Array and b is Array: return a.size() != b.size() or range(a.size()).any(func(i): return _differ(a[i], b[i]))
	if a is Dictionary and b is Dictionary: return a.size() != b.size() or b.keys().any(func(k): return not a.has(k) or _differ(a[k], b[k]))
	if typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]: return absf(a - b) > 0.0003
	return typeof(a) != typeof(b) or a != b


func _arena_case(c: Dictionary) -> Dictionary:
	var a := Arena.create(Modes.make_config({"style": "team", "teamSize": 2}), [["a", 1], ["b", 1], ["c", 2], ["d", 2]].map(func(p): return {"id": p[0], "name": p[0], "team": p[1]}))
	a.items = []; var at := {"b": [12, 12], "c": [14, 14], "d": [14, 16]}; at.merge(c.bodies, true)
	for i in c.get("items", []): a.items.append({"id": 100 + a.items.size(), "team": int(i[0]), "kind": "non-la", "x": i[1], "z": i[2]})
	for id in at: a.bodies[id].merge({"x": float(at[id][0]), "z": float(at[id][1]), "carry": at[id][2] if at[id].size() > 2 else ""}, true)
	a.match.turnTime = float(c.get("turnTime", 0.0)); var events := []
	for k in int(c.steps):
		var inputs: Dictionary = c.get("inputs", {}).duplicate(true)
		if k > 0:
			for id in inputs: inputs[id].shove = false
		Arena.step(a, c.dt, inputs); events.append_array(a.events.map(func(e): return e.type)); a.events = []
	var bodies := {}
	for id in a.bodies: var b: Dictionary = a.bodies[id]; bodies[id] = [b.x, b.z, b.carry, b.stun]
	return {"turn": a.match.turn, "board": "".join(a.match.board.map(func(v): return str(v))), "events": events, "items": a.items.size(), "bodies": bodies}


func _action_case(c: Dictionary) -> Dictionary:
	var g := Action.create(c.game, 2, 1); var ids := ["a", "b", "c", "d"]
	for i in 4: g.players[i].id = ids[i]; g.players[i].bot = false
	if c.game == "keo-co": g.s.next = 1e9
	for k in int(c.ticks):
		for i in 4:
			if c.taps.has(ids[i]) and k % int(c.taps[ids[i]]) == int(c.taps[ids[i]]) - 1: Action.act(g, g.players[i], {"tap": true})
			if c.brace.has(ids[i]) and k == int(c.brace[ids[i]]): Action.act(g, g.players[i], {"brace": true})
		Action.step(g, 0.05)
	var out := {"over": g.over, "winner": g.winner, "points": g.players.map(func(p): return p.points)}
	if c.game == "nhay-day": out.merge({"phase": g.s.phase, "period": g.s.period, "jumps": g.s.jumps, "out": g.s.out.keys()}); return out
	var stam := {}
	for p in g.players: stam[p.id] = p.stam
	out.merge({"rope": g.s.rope, "tension": g.s.tension, "stam": stam}); return out


## One act of the day: [what, ...], as rule-cases.mjs names them.
func _act(D: Dictionary, l: Dictionary, a: Array) -> bool:
	var spot := func(id): return D.SPOTS.filter(func(s): return s.id == id)[0]
	match a[0]:
		"xu": l.xu += int(a[1]); return true
		"plant": return Life.plant(D, l, a[1], a[2], a[3]).ok
		"harvest": return Life.harvest(D, l, a[1], a[2]).ok
		"pickStones": return Life.pick_stones(l, spot.call(a[1]), a[2]).ok
		"sell": return Life.sell(D, l, a[1]).ok
		"buy": return Life.buy(D, l, a[1]).ok
		"gift": return Life.gift(D, l, a[1], a[2]).ok
		"finishWork": return Jobs.finish_work(D, l, spot.call(a[1]), a[2]).ok
		"pickFruit": return Jobs.pick_fruit(l, D.FRUIT_TREES[int(a[1])], a[2]).ok
		"grabFish": return Jobs.grab_fish(D, l, a[1]).ok
		"rentHouse": return Jobs.rent_house(D, l, a[1]).ok
		"buildHouse": return Jobs.build_house(D, l, a[1]).ok
		"decorate": return Jobs.decorate(D, l, a[1]).ok
		"undecorate": return Jobs.undecorate(l, a[1]).ok
	return false


func test_ai_hard_beats_easy() -> void:
	var won := 0; var rng := _rng(4)
	for g in 20:
		var b := Caro.empty_board(15); var t := g % 2 + 1
		for k in 225:
			var m := Caro.ai_move(b, 15, t, 2 if t == 1 else 1, rng); b[m] = t
			if not Caro.win_line(b, 15, m).is_empty():
				if t == 1: won += 1
				break
			t = 3 - t
	check(won >= 16, "Khó wins %d of 20 against Dễ" % won)



func test_oaq_bots_finish() -> void:
	var g := Oaq.initial(); var turn := 1; var moves := 0
	while not Oaq.is_over(g) and moves < 400:
		if not Oaq.refill(g, turn):
			break
		Oaq.sow(g, turn, Oaq.ai_move(g, turn, 2)); turn = 3 - turn; moves += 1
	Oaq.finish(g)
	check(g.score[1] + g.score[2] == 70 and moves < 400, "oaq ends with every stone counted: %s" % [g.score])



func test_ganh_bots_finish() -> void:
	var g := Ganh.initial(); var turn := 1
	while not Ganh.is_over(g):
		var m := Ganh.ai_move(g, turn, 1)
		if m.is_empty():
			break
		Ganh.apply(g, turn, m); turn = 3 - turn
	check(Ganh.count(g, 1) + Ganh.count(g, 2) == 16, "ganh keeps 16 pieces on the board")


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/village.json"))



## Bots on both sides: every real-time game ends, and the còn ring sits where 0.55 power goes through.
func test_action_games_finish() -> void:
	check(absf(Action.throw_height(0.55) - Action.H) < 0.55, "a 0.55 throw goes through the ring")
	for game in ["keo-co", "nem-con", "nhay-day"]:
		var g := Action.create(game, 2, 1); g.players[0].bot = true
		var n := 0
		while not g.over and n < 4000:
			Action.step(g, 0.05); n += 1
		check(g.over, "%s finishes (%d steps)" % [game, n])


## Kéo co: pulling on the beat moves the rope further than mashing, which runs you out of breath.
func _tug_human(style: String) -> float:
	var g := Action.create("keo-co", 1, 1); g.players[1].bot = false # nobody on the other side
	g.s.next = 999.0
	var me: Dictionary = g.players[0]; var t := 0.0
	while t < 12.0:
		var ph: float = fmod(g.s.beat, 1.0)
		if style == "beat" and (ph < 0.03 or ph > 0.985): Action.act(g, me, {"tap": true})
		if style == "mash" and fmod(t, 0.15) < 0.05: Action.act(g, me, {"tap": true})
		Action.step(g, 0.05); t += 0.05
	return -g.s.rope


func test_tug_beat_beats_mashing() -> void:
	var beat := _tug_human("beat"); var mash := _tug_human("mash")
	check(beat > mash, "on the beat %.2f m beats mashing %.2f m" % [beat, mash])


## Mini games come at random times for everyone at once; teammates never get the same kind;
## while they are on, nobody can pull and the rope does not move.
func test_tug_minis_random_and_distinct() -> void:
	var seen := {}; var starts := {}
	for r in 6:
		var g := Action.create("keo-co", 3, 2); g.players[0].bot = true
		var roles: Array = g.players.filter(func(p): return p.team == 1).map(func(p): return p.role)
		check(roles == ["keo", "tru", "ho"], "team roles %s" % [roles])
		while not g.over:
			var rope: float = g.s.rope
			var ev := Action.step(g, 0.05)
			if Tug.paused(g) and not "freeze" in ev:
				check(absf(g.s.rope - rope) < 0.0001, "the rope holds still during mini games")
				check(Action.act(g, g.players[1], {"tap": true}) == "", "nobody can pull during mini games")
			if "freeze" in ev:
				starts[snappedf(g.s.pulled, 0.5)] = true
				for t in [1, 2]:
					var kinds: Array = g.players.filter(func(p): return p.team == t).map(func(p): return p.mini)
					check(kinds.size() == 3 and kinds[0] != kinds[1] and kinds[1] != kinds[2] and kinds[0] != kinds[2], "teammates have different mini games %s" % [kinds])
					for k in kinds: seen[k] = true
	check(seen.size() == 3, "all three kinds turn up: %s" % [seen.keys()])
	check(starts.size() > 4, "pauses come at different times: %s" % [starts.keys()])


func test_tug_harder_bots_win_more() -> void:
	var idle := Action.create("keo-co", 1, 2); idle.s.next = 999.0
	while not idle.over: Action.step(idle, 0.05)
	check(idle.winner == 2, "standing still loses to the bot")
	var won := 0
	for r in 5:
		var g := Action.create("keo-co", 1, 1); var me: Dictionary = g.players[0]; g.s.next = 999.0
		while not g.over:
			var ph: float = fmod(g.s.beat, 1.0)
			if ph < 0.03 or ph > 0.985: Action.act(g, me, {"tap": true})
			Action.step(g, 0.05)
		if g.winner == 1: won += 1
	check(won == 5, "pulling on the beat beats easy bots (%d/5)" % won)


func test_minis_can_be_won() -> void:
	for k in 300: check(Minis.has_move(Minis._fresh3()), "a new table of ghép ba has a swap to make") # the rules deal one again whenever the table runs out
	for r in 40:
		var m := Minis.create("ghep"); var made := true
		while made and not m.done:
			made = false
			for i in Minis.N3 * Minis.N3:
				for d in [Vector2i.RIGHT, Vector2i.DOWN]:
					var c := Vector2i(i % Minis.N3, i / Minis.N3); var to: Vector2i = c + d
					if to.x < Minis.N3 and to.y < Minis.N3 and Minis.swap(m, c, to) > 0: made = true
		check(m.ok, "ghép ba won by trying swaps")
	for r in 20: # a player who looks for the move that closes a line, else drops a piece anywhere
		var b := Minis.create("xep"); var n := 0
		while not b.done and n < 40:
			n += 1; var best := []
			for i in b.pieces.size():
				for y in Minis.B:
					for x in Minis.B:
						if not Minis.fits(b, b.pieces[i], Vector2i(x, y)): continue
						var c := {"mat": b.mat.duplicate(true), "pieces": b.pieces.duplicate(true), "score": 0, "goal": 1, "done": false, "ok": false}
						var lines := Minis.place(c, i, Vector2i(x, y))
						if best.is_empty() or lines > best[3]: best = [i, x, y, lines]
			if best.is_empty(): break
			Minis.place(b, best[0], Vector2i(best[1], best[2]))
		check(b.ok, "xếp gạch can close a line")
	var n := Minis.create("nut")
	while not n.done:
		if n.x > n.zone + 0.02 and n.x < n.zone + n.w - 0.02: Minis.tap(n)
		Minis.step(n, 0.02)
	check(n.ok, "thắt nút won by tapping in the band")


## A broken or old save never breaks the character: JSON floats, unknown values and long names are cleaned.
func test_avatar_keeps_only_known_values() -> void:
	var a := Avatar.normalize({"variant": 3.0, "eyes": "lasers", "blush": false, "skin": 16777216, "shirt": 3080429.0, "name": "Một cái tên rất là dài quá đi mất"})
	check(a.variant == 3 and a.eyes == "tron" and a.blush == false, "values kept or reset: %s" % [a])
	check(a.skin == Avatar.DEFAULT.skin and a.shirt == 3080429 and a.name.length() == 16, "colours and name cleaned")
	check(Avatar.normalize(null) == Avatar.DEFAULT, "nothing saved gives the default look")


func test_undecorate_returns_item() -> void:
	var l := {"bag": {}, "home": {"kind": "rent", "decor": {"giua": "ban-ghe"}}}
	check(Jobs.undecorate(l, "giua").ok and l.bag.get("ban-ghe") == 1 and not l.home.decor.has("giua"), "Cất puts the table back in the bag")
	check(not Jobs.undecorate(l, "giua").ok, "nothing to put away twice")


## The same place and angle give the same camera as the web build (80 spots worked out by its camera.js: by buildings, then with a tree in the way).
func test_camera_same_as_web() -> void:
	var D := _data(); var bad := []
	for s in JSON.parse_string(FileAccess.get_file_as_string("res://tests/camera_same_as_web.json")):
		var c := Follow.new(D); c.follow(Vector3(s[0], s[1], s[2]), s[3], 0.016, int(s[4]))
		var ids := c.veils.keys(); ids.sort()
		if c.spot.distance_to(Vector3(s[5], s[6], s[7])) > 0.02 or ids != s[8].map(func(i): return int(i)): bad.append([s, c.spot, ids]); continue
		var thin: Array = c.thin.keys(); thin.sort(); var flat := []
		for i in thin: flat.append_array([float(i), c.thin[i]])
		if flat.size() != s[9].size() or range(flat.size()).any(func(i): return absf(flat[i] - s[9][i]) > 0.01): bad.append([s, flat])
	check(bad.is_empty(), "camera as on the web: %s" % [bad])


## Round every house, a stride from each wall and in the doorway, at eight angles: the player is in plain view.
func test_camera_keeps_player_in_view() -> void:
	var D := _data(); var bad := []; var n := 0; var c := Follow.new(D)
	for i in D.PROPS.size():
		var P: Dictionary = D.PROPS[i]
		if P.kind != "house": continue
		var r: float = P.get("rot", 0.0)
		for q in [[0, 4.4, -1], [4.6, 0, -1], [0, -4.0, -1], [-4.6, 0, -1], [1.5, 3.1, -1], [0, 0, i], [2.2, 1.4, i]]:
			var p := Vector3(P.x + q[0] * cos(r) + q[1] * sin(r), 0.35 if absf(q[1]) < 3.4 else 0.0, P.z - q[0] * sin(r) + q[1] * cos(r))
			for a in 8:
				c.d = -1.0; c.veils.clear(); c.thin.clear(); c.follow(p, a * PI / 4, 0.1, q[2]); n += 1
				if not c.sees(p, q[2]): bad.append([i, q, a])
	check(n > 900 and bad.is_empty(), "%d of %d views hide the player: %s" % [bad.size(), n, bad.slice(0, 6)])


## The player's picture of 23 December: a palm between the camera and the player had a piece of its trunk cut out and its
## leaves left solid. A tree in the way goes as one thing: all of its pieces leave the merged mesh and are drawn as glass.
func test_a_tree_fades_whole() -> void:
	var D := _data(); var c := Follow.new(D); var palm := -1
	for i in D.CAMERA.TREES.size():
		if D.CAMERA.TREES[i].kind == "palm" and Vector2(D.CAMERA.TREES[i].x + 17.4, D.CAMERA.TREES[i].z - 21.6).length() < 0.2: palm = i
	c.follow(Vector3(-16.9, 0, 19.7), deg_to_rad(178), 0.1)
	check(palm >= 0 and c.thin.get(palm, 0.0) > 0.5 and absf(c.d - Follow.VIEW_D) < 0.01, "the palm by the garden fades, the camera keeps its distance: %s" % [c.thin])
	var veil = load("res://scripts/village/veil.gd").new(); veil.setup(0.8)
	var tree := Node3D.new(); var green := StandardMaterial3D.new()
	for k in 2: var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); m.material_override = green; tree.add_child(m)
	veil.see_through(tree, 7)
	for m in tree.get_children(): veil.part(7, m.mesh, [m.material_override], Transform3D.IDENTITY)
	veil.show_trees({7: 0.75}, Vector3.ZERO)
	var left_out: Array = veil.leaf(green).get_shader_parameter("thin"); var glass: Array = veil._lone[7].get_children()
	check(left_out.has(7.0) and glass.size() == 2, "trunk and crown leave the merged mesh together and are both drawn as glass")
	check(glass.all(func(g): return absf(g.get_surface_override_material(0).next_pass.get_shader_parameter("gone") - 0.75) < 0.01), "one number fades all of it")
	check(not veil.LEAF.contains("FRAGCOORD") and veil.LEAF.count("discard") == 1, "no part of a tree is ever cut out by its place on the screen")
	veil.show_trees({}, Vector3.ZERO); check(veil._lone.is_empty() and not veil.leaf(green).get_shader_parameter("thin").has(7.0), "and it is back when it is out of the way")
	tree.free(); veil.free()


func test_every_look_finds_its_pieces() -> void:
	var have := {}; var scene: Node = load("res://assets/models/rig/chibi.glb").instantiate()
	for m in scene.find_children("*", "MeshInstance3D", true, false): have[str(m.name)] = true
	scene.free()
	var missing := {}; var looks: Array = _data().NPCS.map(func(x): return x.look)
	for k in Avatar.OPTIONS:
		for v in Avatar.OPTIONS[k]:
			for body in ["nam", "nu"]:
				for outfit in Avatar.OPTIONS.outfit: var l := {"body": body, "outfit": outfit[0]}; l[k] = v[0]; looks.append(l)
	looks.append({"outfit": "ba-lo", "shirt": 0xeb4b3d, "hat": "none", "variant": "bot-2".hash()}) # the bots of the yard games pick any number
	for l in looks:
		check(Look.colours(l).has("skin"), "colours for %s" % [l])
		for piece in Look.pieces(l):
			if not have.has(piece): missing[piece] = true
	check(looks.size() > 200 and missing.is_empty(), "pieces missing from the model: %s" % [missing.keys()])


## The browser page carries web/guard.js, keys.js and glue.js (put there by tools/page_head.py) and never reloads by itself.
func test_page_carries_its_scripts() -> void:
	var cfg := ConfigFile.new(); check(cfg.load("res://export_presets.cfg") == OK, "presets read")
	var head: String = cfg.get_value("preset.0.options", "html/head_include")
	for f in ["guard", "keys", "glue"]:
		var lines := Array(FileAccess.get_file_as_string("res://web/%s.js" % f).split("\n")).filter(func(l): return l.strip_edges() != "" and not l.strip_edges().begins_with("//"))
		check(lines.size() > 5 and lines.all(func(l): return l in head), "%s.js is in the page head as it is in web/ (run tools/page_head.py)" % f)
	check(head.count("location.reload") == 1 and "b.onclick = function () { location.reload(); };" in head, "the only reload is the button's")
	check(cfg.get_value("preset.0.options", "html/canvas_resize_policy") == 0, "the page sizes the canvas (web/glue.js), not Godot 4.3, which made it again every frame at 125%")


## Same start, same steps, same end as the web build (tools/walk-cases.mjs there writes the cases): walls, people, rope, river, slow frames.
func test_walking_is_the_same_as_on_the_web() -> void:
	var Walk := load("res://scripts/game/walk.gd"); var w = Walk.new(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/village.json")))
	for c in JSON.parse_string(FileAccess.get_file_as_string("res://tests/walk_cases.json")):
		w.put(c.x, c.z); w.me.sprint = c.sprint; w.me.ride = c.ride; var hits := 0
		for i in int(c.frames): if w.walk(c.mx, c.mz, c.dt, c.t + i * c.dt) != "": hits += 1
		check(Vector2(w.me.x - c.end.x, w.me.z - c.end.z).length() < 0.05 and w.me.swim == c.end.swim and w.me.wade == c.end.wade and hits == int(c.end.hit), "%s: ends at %.2f, %.2f, the web at %.2f, %.2f" % [c.name, w.me.x, w.me.z, c.end.x, c.end.z])


## "Xoá dữ liệu trên máy này" has to take the character too: it holds the name the player typed.
func test_wipe_leaves_no_name_behind() -> void:
	Avatar.save({"name": "Bé Na"})
	check(Avatar.load_saved().name == "Bé Na", "the character is saved")
	var prefs: Node = load("res://scripts/ui/prefs.gd").new()
	prefs.wipe(); prefs.free()
	check(Avatar.load_saved().name == Avatar.DEFAULT.name, "the name is gone after wiping")


## CC BY asks for a credit in the game itself, and so do the engine's and the font's licences.
func test_credits_name_what_must_be_named() -> void:
	var credits: String = load("res://scripts/ui/main.gd").CREDITS
	for who in ["Tripo AI", "CC BY 4.0", "Polygon World", "Nunito", "Godot Engine"]:
		check(who in credits, "%s is named in Ghi công" % who)


func test_seeds_do_not_come_back() -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Life.DATA)); var l := Life.new_life()
	Life.take(l, "hat-rau", 2); Life.save(l)
	check(not Life.load_life(D).bag.has("hat-rau"), "planted seeds stay planted after coming back to the village")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Life.FILE))


func test_house_opens_when_built() -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Life.DATA)); var l := Life.new_life(); l.xu = 100
	Jobs.build_house(D, l, 1000.0)
	check(not Jobs.can_enter(D, l, "build", 1001.0), "no walking in while it is being built")
	check(Jobs.can_enter(D, l, "build", 1001.0 + D.BUILD_SECONDS), "walk in once it stands")
	check(not Jobs.can_enter(D, l, "rent", 9999.0), "the house for rent is not yours")


func test_arena_field_is_on_land() -> void:
	var View := load("res://scripts/render/arena_view.gd")
	for n in [9, 15, 19]: check(View.shore(n) > (n / 2.0 + Arena.MARGIN) * sqrt(2.0), "the corners of the field are dry on a board of %d" % n)
