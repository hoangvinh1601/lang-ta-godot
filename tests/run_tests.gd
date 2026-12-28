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
const Life := preload("res://scripts/game/life.gd")
const Action := preload("res://scripts/games/action.gd")
const Tug := preload("res://scripts/games/tug.gd")
const Minis := preload("res://scripts/games/minis.gd")
const Avatar := preload("res://scripts/game/avatar.gd")
const Jobs := preload("res://scripts/game/jobs.gd")
const Door := preload("res://scripts/village/door.gd")
const Follow := preload("res://scripts/village/follow_cam.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Verdict := preload("res://scripts/game/verdict.gd")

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
		"test_tug_beat_beats_mashing", "test_tug_minis_random_and_distinct", "test_tug_harder_bots_win_more", "test_minis_can_be_won", "test_tug_first_match", "test_minis_show_the_way", "test_oaq_sowing_is_shown_in_time", "test_rope_gives_you_a_look", "test_a_press_that_does_nothing_says_why", "test_rope_bots_miss",
		"test_avatar_keeps_only_known_values", "test_undecorate_returns_item", "test_seeds_do_not_come_back", "test_arena_field_is_on_land",
		"test_camera_same_as_web", "test_camera_keeps_player_in_view", "test_every_look_finds_its_pieces", "test_every_square_is_drawn_once",
		"test_page_carries_its_scripts", "test_walking_is_the_same_as_on_the_web", "test_wipe_leaves_no_name_behind", "test_credits_name_what_must_be_named",
		"test_acts_same_as_web", "test_own_house_has_a_door", "test_furniture_stands_in_the_way",
		"test_the_village_answers", "test_what_you_do_becomes_a_word", "test_animals_move_by_themselves", "test_people_round_a_game", "test_about_the_yard",
		"test_every_tug_has_a_mini_game", "test_rope_lives", "test_ganh_easy_is_easy", "test_boats_are_solid", "test_ducks_make_way",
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


## Two computers at the same board: every move is one the rules allow, and the points at the end are what lies on the board.
func test_board_games_finish() -> void:
	var Turn := preload("res://scripts/game/turn_game.gd"); seed(5)
	for game in ["o-an-quan", "co-ganh"]:
		for level in [1, 2]:
			var g := Turn.create(Modes.make_config({"game": game, "level": level}), []); var n := 0
			while not g.over and n < 4000: Turn.step(g, 0.5, {"pit": 99, "from": 99}); n += 1
			check(g.over, "%s, level %d, comes to an end" % [game, level]); check(g.players.map(func(p): return p.points) == [Turn.points(game, g.s, 1), Turn.points(game, g.s, 2)], "%s: points at the end" % game)
			if game == "o-an-quan": check(g.players[0].points + g.players[1].points == 70, "ô ăn quan: 50 stones and two big ones, all counted")
	var g := Turn.create(Modes.make_config({"game": "co-ganh"}), [{"id": "me", "name": "Me", "team": 1}]); Turn.step(g, 0.1, {"from": 0, "to": 24}); check(g.move_no == 0, "a move the rules do not allow is not played")


## One size of words and buttons for the hand and the eye, whatever the window: [width, height, pixel ratio of the display] -> scale.
func test_screen_scale() -> void:
	var Fit := preload("res://scripts/ui/fit.gd")
	for c in [[1280, 720, 1.0, 1.0], [1366, 768, 1.0, 1.067], [1920, 1080, 1.25, 1.5], [2532, 1170, 3.0, 3.0], [1170, 2532, 3.0, 3.0], [844, 390, 1.0, 1.0], [2560, 1440, 1.0, 2.0]]:
		check(absf(Fit.scale(Vector2(c[0], c[1]), c[2]) - c[3]) < 0.01, "%dx%d at %s: %s" % [c[0], c[1], c[2], Fit.scale(Vector2(c[0], c[1]), c[2])])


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
	for c in W.ends:
		if c.get("s") is Dictionary and c.s.has("score"): c.s.score = {1: int(c.s.score["1"]), 2: int(c.s.score["2"])}
		if c.get("s") is Dictionary and c.s.has("b"): c.s.b = c.s.b.map(func(v): return int(v))
		_same(Verdict.of(c), c.says, "why it ended")
	var l := Life.new_life()
	_same(W.day.acts.map(func(a): return _act(D, l, a)), W.day.did, "a day in the village, act by act")
	_same({"xu": l.xu, "bag": l.bag, "friends": l.friends, "decor": l.home.decor, "home": l.home.kind}, W.day.after, "and what you have at the end of it")
	l = Life.new_life(); var last: String = W.goals.days[-1]
	_same(W.goals.days.map(func(d): return Life.goals(D, l, d).map(func(g): return g.kind)), W.goals.kinds, "the three goals of each day")
	_same(W.goals.kinds[-1].map(func(g): return Life.progress(D, l, g, 10, last).xu), W.goals.paid, "what they pay")
	_same(_pay(D), W.pay, "what pays, and how often"); _same(_home(D), W.home, "whose house it is"); _same(_next(D), W.next, "what to do next")
	for c in W.saves: _put(c.text); _same(Life.load_life(D), c.after, "a save like this: " + c.text)
	Life.Store.wipe()


func _put(text: String) -> void: var f := FileAccess.open(Life.Store.path("life"), FileAccess.WRITE); f.store_string(text); f.close()


func _pay(D: Dictionary) -> Dictionary:
	var l := Life.new_life(); var out := {}; var note := func(k: String): out[k] = l.xu
	var pile := func(id: String): Life.pick_stones(D, l, D.SPOTS.filter(func(s): return s.id == id)[0], 1000.0)
	l.bag = {"soi": 45, "da-quan": 2}; pile.call("pile-0"); note.call("the stone that completes your set"); pile.call("pile-1"); note.call("one more pile")
	var q := {"options": ["a", "b"], "answer": 1}; var r := q.duplicate()
	Jobs.answer_quiz(D, l, q, 1); note.call("a right answer"); Jobs.answer_quiz(D, l, q, 1); note.call("the same answer again")
	Jobs.answer_quiz(D, l, r, 0); Jobs.answer_quiz(D, l, r, 1); note.call("a right answer after a wrong one")
	l.daily = {"day": "d", "kinds": ["game", "talk", "gift"], "n": {"talk": 3, "gift": 1}, "paid": false}
	Life.match_done(D, l, false, "d"); note.call("a match lost, all three goals done"); Life.match_done(D, l, true, "d"); note.call("a match won")
	l.daily.n = {}
	for k in l.daily.kinds: Life.progress(D, l, k, 9, "d")
	note.call("the three goals done once more"); return out


func _next(D: Dictionary) -> Array:
	var l := Life.new_life(); var out := []; var ask := func(): out.append(Jobs.next_step(D, l, "d"))
	l.daily = {"day": "d", "kinds": ["talk", "fish", "gift"], "n": {}, "paid": false}; ask.call(); l.played = 1; ask.call(); l.xu = 20; ask.call()
	Jobs.rent_house(D, l, 0.0); ask.call(); Life.give(l, "den-dau"); ask.call(); Jobs.decorate(D, l, "den-dau"); ask.call()
	l.daily.n = {"talk": 3}; ask.call(); l.daily.n = {"talk": 3, "fish": 1, "gift": 1}; ask.call(); return out


func _home(D: Dictionary) -> Array:
	var l := Life.new_life(); var ask := func(t: float): return ["rent", "build"].map(func(k): return Jobs.house_at(D, l, k, t))
	var out := [ask.call(0.0)]; l.xu = 100; Jobs.build_house(D, l, 100.0); out.append_array([ask.call(101.0), ask.call(159.0), ask.call(161.0)])
	l.home = null; Jobs.rent_house(D, l, 200.0); out.append(ask.call(200.0)); return out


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
	if c.game == "keo-co": g.s.merge({"stops": 1, "next": 1e9}, true)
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
		"pickStones": return Life.pick_stones(D, l, spot.call(a[1]), a[2]).ok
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


## The bots of Nhảy dây miss now and then, and as often on a slow machine as on a fast one.
func test_rope_bots_miss() -> void:
	seed(4); var won := {}
	for dt in [1.0 / 60, 1.0 / 20]:
		for level in [1, 2]:
			var n := 0
			for i in 60:
				var g := Action.create("nhay-day", 2, level); g.players = g.players.slice(1)
				while not g.over: Action.step(g, dt)
				n += int(g.players.any(func(p): return g.s.out.get(p.id, false)))
			won[[dt, level]] = n
		check(won[[dt, 1]] > 50, "easy bots trip in a minute of rope at %d fps: in %d of 60 games" % [roundi(1 / dt), won[[dt, 1]]])
		check(won[[dt, 2]] > 20 and won[[dt, 2]] < 58, "hard ones less often: in %d of 60 games" % won[[dt, 2]])


## Kéo co: pulling on the beat moves the rope further than mashing, which runs you out of breath.
func _tug_human(style: String) -> float:
	var g := Action.create("keo-co", 1, 1); g.players[1].bot = false # nobody on the other side
	g.s.merge({"stops": 1, "next": 999.0}, true) # as after the mini game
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
	var idle := Action.create("keo-co", 1, 2); idle.s.merge({"stops": 1, "next": 999.0}, true)
	while not idle.over: Action.step(idle, 0.05)
	check(idle.winner == 2, "standing still loses to the bot")
	var won := 0
	for r in 5:
		var g := Action.create("keo-co", 1, 1); var me: Dictionary = g.players[0]; g.s.merge({"stops": 1, "next": 999.0}, true)
		while not g.over:
			var ph: float = fmod(g.s.beat, 1.0)
			if ph < 0.03 or ph > 0.985: Action.act(g, me, {"tap": true})
			Action.step(g, 0.05)
		if g.winner == 1: won += 1
	check(won == 5, "pulling on the beat beats easy bots (%d/5)" % won)


## The first match waits until you have caught the beat twice, and somebody 0.22 s late who makes nothing of the mini game wins it; drumming wins nothing.
func test_tug_first_match() -> void:
	var won := 0; var drummed := 0
	for r in 20:
		var g := Action.create("keo-co", 2, 1, true); var me: Dictionary = g.players[0]; var ev := []; var b := -1
		if r == 0: for k in 200: Action.step(g, 0.05)
		check(g.s.pulled == 0.0 and g.s.rope == 0.0, "the pull waits for you")
		while not g.over:
			var late: float = g.s.beat - 0.22 / Tug.beat_of(g).period
			if me.mini != "": Action.act(g, me, {"mini": false})
			elif floori(late) > b: b = floori(late); Action.act(g, me, {"tap": true})
			ev.append_array(Action.step(g, 1.0 / 60.0))
		won += int(g.winner == 1); check(g.s.stops == 1, "%d mini games in the first match" % g.s.stops)
		var d := Action.create("keo-co", 1, 1); d.s.merge({"stops": 1, "next": INF}, true); var t := 0.0
		while not d.over:
			t += 0.05; if fmod(t, 0.15) < 0.05: Action.act(d, d.players[0], {"tap": true})
			Action.step(d, 0.05)
		drummed += int(d.winner == 1)
	check(won >= 18 and drummed <= 4, "of 20: first matches won %d, won by drumming %d" % [won, drummed])


## What the showing hand does is a right move, on every table; and how much they ask goes by the level.
func test_minis_show_the_way() -> void:
	for r in 200:
		var a := Minis.create("ghep", 1 + r % 3); var w := Minis.good_swap(a.grid); check(w.size() == 2 and Minis.swap(a, w[0], w[1]) >= 3 and a.goal == 1 + r % 3 or a.done, "ghép ba: the swap shown makes a line")
		var b := Minis.create("xep"); var c := Minis.closes(b); check(c.size() == 2, "xếp gạch: nothing closes the marked row"); if c.is_empty(): continue
		for e in b.pieces[c[0]]: var at = Minis.over(b, c[0], c[1] + e); check(at != null and b.pieces[c[0]].any(func(o): return at + o == c[1] + e), "xếp gạch: a press on a free square lays the piece over it")
		check(Minis.place(b, c[0], c[1]) >= 1 and b.ok, "xếp gạch: the place shown wins")
	var k := Minis.create("nut", 1); check(k.goal == 2 and k.w > Minis.create("nut", 3).w, "thắt nút is wider at Dễ")
	for i in 100: Minis.step(k, 0.05)
	check(k.left == Minis.TIME.nut and not k.done, "the clock waits for the first touch")


## Five seconds for the longest sowing, eight while the game is new; its first steps stay slow.
func test_oaq_sowing_is_shown_in_time() -> void:
	var most := 0
	for r in 30:
		var s := Oaq.initial(); var team := 1
		for n in 60:
			var all := Oaq.legal(s, team); if all.is_empty(): break
			var steps := []; Oaq.sow(s, team, all[randi() % all.size()], steps); most = maxi(most, steps.size()); team = 3 - team
			for early in [true, false]: var T: Array = Oaq.pace(steps, early); check(T.size() == steps.size() and absf(T[0] - 0.6) < 0.001 and T.reduce(func(x, y): return x + y, 0.0) <= (8.001 if early else 5.001), "%d steps in %s" % [steps.size(), T])
	check(most > 40, "it did meet long ones: %d" % most)


func test_rope_gives_you_a_look() -> void:
	var g := Action.create("nhay-day", 1, 2); var ev := []
	for k in 80: ev.append_array(Action.step(g, 0.02))
	check(not g.s.out.has("me"), "out before the rope has come round once")
	for k in 110: ev.append_array(Action.step(g, 0.02))
	check("out:me:late" in ev, "who never jumps is out, and told it was not in time: %s" % [ev])


func test_a_press_that_does_nothing_says_why() -> void:
	var a := Arena.create(Modes.make_config({"style": "team", "teamSize": 2}), [{"id": "me", "name": "A", "team": 1}]); Arena.step(a, 0.02, {"me": {"place": true, "shove": true}})
	check(a.events.filter(func(e): return e.type == "no" and e.player == "me").map(func(e): return e.why) == ["empty-hands", "no-one"], "said %s" % [a.events])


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


## The same steps give the same camera as the web build (tools/camera-trace.mjs there writes them down). The two count with
## numbers of different length, so now and then a close call between two angles falls the other way.
func test_camera_same_as_web() -> void:
	var D := _data(); var bad := []; var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/camera_same_as_web.json"))
	for s in list:
		var c := Follow.new(D, false); c.most_hits = 1 << 30; var was := Vector2.INF; var door := Door.new(D); door.room = door.inside_of(s[0][0][0], s[0][0][1]); var yaw: float = s[1]
		for q in s[0]:
			var at := Vector2(q[0], q[1]); var v := (at - was) * 60.0 if was != Vector2.INF else Vector2.ZERO; was = at
			var p := Vector3(at.x, door.ground(at.x, at.y), at.y); var left := door.room
			if s[0][0] != q and door.step(p, Vector3(v.x, 0, v.y), 1.0 / 60.0): yaw = door.facing(door.room if door.room >= 0 else left)
			c.follow(p, yaw, 1.0 / 60.0, Vector3(v.x, 0, v.y), 9.0, door.room)
		if c.spot.distance_to(Vector3(s[2][0], s[2][1], s[2][2])) > 0.05 or c.room != int(s[4]): bad.append([s[0][0], s[0].size(), c.spot, s[2], c.off, s[3]])
	check(bad.size() <= 4, "%d of %d walks end elsewhere than on the web: %s" % [bad.size(), list.size(), bad.slice(0, 5)])


func test_camera_keeps_player_in_view() -> void:
	var D := _data(); var bad := []; var n := 0; var most := 0
	for i in D.PROPS.size():
		var P: Dictionary = D.PROPS[i]
		if P.kind != "house": continue
		var r: float = P.get("rot", 0.0)
		for q in [[0, 4.4], [2.2, 5.5], [0, -6.6], [-7.5, 0], [1.5, 3.1], [0, 0], [2.2, 1.4]]:
			var p := Vector3(P.x + q[0] * cos(r) + q[1] * sin(r), 0, P.z - q[0] * sin(r) + q[1] * cos(r)); p.y = Door.new(D).ground(p.x, p.z)
			for a in 8:
				var c := Follow.new(D, false); n += 1; var into := Door.new(D).inside_of(p.x, p.z)
				for k in 60: c.follow(p, a * PI / 4, 1.0 / 60.0, Vector3.ZERO, 9.0, into); most = maxi(most, c._hits if k else 0)
				if not c.sees(p): bad.append([i, q, a])
	check(n > 700 and bad.size() <= n / 200, "%d of %d views hide the player: %s" % [bad.size(), n, bad.slice(0, 6)])
	check(most < 2500, "one frame of the camera looks at %d things" % most)


## A square of plants is there full, light or rough by its distance: never twice, never missing.
func test_every_square_is_drawn_once() -> void:
	var w = load("res://scripts/village/world.gd").new(false); while w.build(0, 46, 100.0): pass
	var bad := []
	for level in 4: for at in [Vector2(0, 46), Vector2(-20, 5), Vector2(60, -20)]:
		w.show_near(at.x, at.y, level)
		for k in w._rough:
			var far = w._rough[k].far; var away: bool = far != null and far.node.visible
			for e in w._rough[k].near:
				if int(away) + int(e[0].node.visible) + int(e[1].node.visible) != 1: bad.append([level, at, k])
	check(w._rough.size() > 15 and w._small.size() > 40 and bad.is_empty(), "plants of a square are drawn once, full or light or rough: %s" % [bad.slice(0, 4)])
	for P in _data().PROPS: if _data().WALLED.has(P.kind): check(w.room(P).get_child_count() == 7 + int(P.has("has")), "a room has a floor, four walls, what stands in it and a mat at the door, and what is this house's own")
	w.free()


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


## The browser page carries web/guard.js, keys.js and glue.js (put there by tools/page_head.py) and never reloads while you play.
func test_page_carries_its_scripts() -> void:
	var cfg := ConfigFile.new(); check(cfg.load("res://export_presets.cfg") == OK, "presets read")
	var head: String = cfg.get_value("preset.0.options", "html/head_include")
	for f in ["guard", "keys", "glue"]:
		var lines := Array(FileAccess.get_file_as_string("res://web/%s.js" % f).split("\n")).filter(func(l): return l.strip_edges() != "" and not l.strip_edges().begins_with("//"))
		check(lines.size() > 5 and lines.all(func(l): return l in head), "%s.js is in the page head as it is in web/ (run tools/page_head.py)" % f)
	check(head.count("location.reload") == 2 and "'Mở lại ở chế độ nhẹ', function () { location.reload(); }" in head and "if (!lost && G.old && G.old()) { again = true; location.reload(); }" in head, "it opens again at the button, or when you come back and the save has changed")
	check(cfg.get_value("preset.0.options", "html/canvas_resize_policy") == 0, "the page sizes the canvas (web/glue.js), not Godot 4.3, which made it again every frame at 125%")


## Same start, same steps, same end as the web build (tools/walk-cases.mjs there writes the cases): walls, people, rope, river, slow frames.
func test_walking_is_the_same_as_on_the_web() -> void:
	var Walk := load("res://scripts/game/walk.gd"); var w = Walk.new(JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/village.json")))
	for c in JSON.parse_string(FileAccess.get_file_as_string("res://tests/walk_cases.json")):
		w.put(c.x, c.z); w.me.sprint = c.sprint; w.me.ride = c.ride; w.me.hop = c.hop; w.me.swim = c.swim; w.me.merge({"air": c.get("air"), "up": c.get("up", 0.0), "kx": c.get("kx", 0.0)}, true); var hits := 0
		for i in int(c.frames): if w.walk(c.mx, c.mz, c.dt, c.t + i * c.dt) != "": hits += 1
		check(Vector2(w.me.x - c.end.x, w.me.z - c.end.z).length() < 0.05 and w.me.swim == c.end.swim and w.me.wade == c.end.wade and w.me.on == str(c.end.on if c.end.on else "") and absf((w.me.air if w.me.air != null else 0.0) - (c.end.air if c.end.air else 0.0)) < 0.02 and hits == int(c.end.hit), "%s: ends at %.2f, %.2f, the web at %.2f, %.2f" % [c.name, w.me.x, w.me.z, c.end.x, c.end.z])


## "Xoá dữ liệu trên máy này" has to take the character too: it holds the name the player typed.
func test_wipe_leaves_no_name_behind() -> void:
	Avatar.save({"name": "Bé Na"})
	check(Avatar.load_saved().name == "Bé Na", "the character is saved")
	Life.Store.wipe()
	check(Avatar.load_saved().name == Avatar.DEFAULT.name, "the name is gone after wiping")


## CC BY asks for a credit in the game itself, and so do the engine's and the font's licences.
func test_credits_name_what_must_be_named() -> void:
	var credits: String = load("res://scripts/ui/main.gd").CREDITS
	for who in ["Tripo AI", "CC BY 4.0", "Nunito", "Godot Engine"]:
		check(who in credits, "%s is named in Ghi công" % who)


func test_seeds_do_not_come_back() -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Life.DATA)); var l := Life.new_life()
	Life.take(l, "hat-rau", 2); Life.save(l)
	check(not Life.load_life(D).bag.has("hat-rau"), "planted seeds stay planted after coming back to the village")
	Life.Store.wipe()


func test_arena_field_is_on_land() -> void:
	var View := load("res://scripts/render/arena_view.gd")
	for n in [9, 15, 19]: check(View.shore(n) > (n / 2.0 + Arena.MARGIN) * sqrt(2.0), "the corners of the field are dry on a board of %d" % n)


func test_acts_same_as_web() -> void: # the numbers: pose() of the web build's src/game/acts.js
	var D := _data(); var Acts := load("res://scripts/game/acts.gd")
	for e in [["plough", 2.0, -38.6, 8.6, -1.571, 0.0], ["plough", 5.5, -42.015, 9.603, -0.337, 0.0], ["transplant", 4.0, -45.84, 15.0, -1.571, 0.0], ["fish", 1.0, 37.5, 24.0, 1.571, 0.0], ["climb", 1.0, 27.9785, 74.6992, 0.5, 1.5], ["climb", 9.0, 27.7479, 74.5225, 0.5, 3.7653]]:
		var at: Dictionary = {"tree": D.TREES[11], "rot": 0.5} if e[0] == "climb" else D.SPOTS.filter(func(p): return p.kind == e[0])[0]
		var q: Dictionary = Acts.pose(D.ACTS[e[0]], at, e[1])
		check(Vector4(q.x, q.z, q.face, q.up).distance_to(Vector4(e[2], e[3], e[4], e[5])) < 0.002, "%s at %s: %s" % [e[0], e[1], q])


func test_own_house_has_a_door() -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/village.json")); var walk = load("res://scripts/game/walk.gd").new(D); var door := Door.new(D); var cam := Follow.new(D, false)
	var P: Dictionary = D.PROPS.filter(func(p): return p.kind == "build-plot")[0]; var n := cam.solids.size()
	P.kind = "home"; door.settle(P); walk.settle(P); cam.raise(P, D.HOME.SOLIDS)
	check(cam.solids.size() > n, "the camera does not mind the new house"); check(door.ground(P.x, P.z) > 0.3, "no floor")
	for side in [0.0, 2.2]: # in at the door, and not through the wall beside it
		walk.put(P.x + side, P.z + 6.0)
		for i in 120: walk.walk(0.0, -1.0, 1.0 / 60.0, 0.0)
		check((door.inside_of(walk.me.x, walk.me.z) >= 0) == (side == 0.0), "through the wall or shut out, %s m beside the door" % side)


func test_furniture_stands_in_the_way() -> void:
	var D := _data(); var walk = load("res://scripts/game/walk.gd").new(D); var i: int = D.PROPS.find(D.PROPS.filter(func(p): return p.get("rent", false))[0]); var P: Dictionary = D.PROPS[i]
	var deep := func() -> float: # how far towards the back wall you get, in line with the altar the house came with
		walk.put(P.x, P.z); var d := Vector2(1.4, -1.65).normalized().rotated(-P.rot); var most := 0.0
		for k in 180:
			walk.walk(d.x, d.y, 1.0 / 60.0, 0.0); var q := Vector2(walk.me.x - P.x, walk.me.z - P.z).rotated(P.rot)
			if absf(q.x - 1.4) < 0.4: most = minf(most, q.y)
		return most
	check(deep.call() > -1.1, "through the altar"); walk.furnish(i, []); check(deep.call() < -1.4, "an empty room has something in the way")
	walk.furnish(i, [{"item": "ban-tho", "x": 1.4, "z": -1.65, "turn": 0.0}]); check(deep.call() > -1.0, "through your own altar")


## One voice at a time, nobody repeats himself at once, and a bed far from everybody is minded from indoors.
func test_the_village_answers() -> void:
	var D := _data(); var React := load("res://scripts/game/react.gd"); var Walk := load("res://scripts/game/walk.gd"); var R = React.new(D); R.rand = func() -> float: return 0.0
	var lem: Dictionary = D.NPCS.filter(func(n): return n.id == "ti-lem")[0]; var p: Vector2 = Walk.npc_pos(lem, 0.0); var a: Array = R.answer("bump", p.x, p.y, 0.0, -1, "ti-lem")
	check(a.size() == 1 and a[0].id == "ti-lem" and a[0].say != "", "Tí Lém says nothing when bumped into: %s" % [a]); check(R.answer("bump", p.x, p.y, 1.0, -1, "ti-lem").is_empty(), "and says it again at once"); check(R.answer("bump", p.x, p.y, 6.0, -1, "ti-lem")[0].say != "", "and never again")
	var crowd: Array = R.answer("won", 8.0, 0.0, 20.0); check(crowd.size() > 2 and crowd.filter(func(c): return c.say != "").size() == 1, "many cheer, one speaks: %s" % [crowd])
	for on in ["near", "climb", "swim"]: for c in R.answer(on, p.x, p.y, 20.5): check(c.say == "", "two speak at once")
	for b in D.PATCHES:
		if b.kind != "bed" or b.get("of", -1) < 0 or D.NPCS.any(func(n): return Walk.npc_pos(n, 100.0).distance_to(Vector2(b.x, b.z)) <= 15.0): continue
		var fresh = React.new(D); var h: Array = fresh.answer("bed", b.x, b.z, 100.0, int(b.of)); check(h.size() == 1 and h[0].get("house") == int(b.of) and h[0].say != "", "nobody calls from indoors: %s" % [h]); break
	for r in D.REACT.ANSWERS: check(r.act == "dodge" or Look.player_of(_somebody()).has_animation(r.act), "no such move: %s" % r.act)
	var Prefs := load("res://scripts/ui/prefs.gd")
	for t in [D.REACT.THINGS, D.REACT.USES, D.REACT.ANIMALS]: for k in t: if t[k].has("sound"): check(Prefs.SFX.has(t[k].sound), "no such sound: %s" % t[k].sound)
	for k in Prefs.SFX: for f in Prefs.SFX[k]: check(FileAccess.file_exists("res://assets/audio/sfx/" + f), "no such file: %s" % f)


var _body: Node3D
func _somebody() -> Node3D:
	if _body == null: _body = Look.person({}); root.add_child(_body)
	return _body


func _go(w, R, got: Array, mx: float, mz: float, n: int, fps: float) -> void:
	for i in n:
		w.walk(mx, mz, 1.0 / fps, 0.0)
		for e in R.happened(w.me, w.earth, 0.0): if e[0] != "near": got.append(e[0])


func test_what_you_do_becomes_a_word() -> void:
	var D := _data(); var React := load("res://scripts/game/react.gd"); var w = load("res://scripts/game/walk.gd").new(D); var R = React.new(D); var got := []; var rv: Dictionary = D.RIVER
	w.put(rv.x0 - 2.0, 20.0); _go(w, R, got, 1.0, 0.0, 45, 30.0); _go(w, R, got, -1.0, 0.0, 45, 30.0); check(got == ["swim", "ashore"], "into the river and out: %s" % [got])
	var bed: Dictionary = D.PATCHES.filter(func(p): return p.kind == "bed")[0]; R = React.new(D); got.clear(); w.put(bed.x, bed.z - 3.0); _go(w, R, got, 0.0, 1.0, 120, 60.0); check(got.filter(func(e): return e in ["bed", "plot"]).size() == 1, "over a bed: %s" % [got])
	for i in 60: R.tread({"x": bed.x + i, "z": bed.z, "on": "bed"}, 0.1, i * 0.1)
	var P: Dictionary = D.REACT.PRINT; check(R.trod.size() == int(P.most) and R.flatness(R.trod.size() - 1, 7.0) == 1.0 and R.flatness(R.trod.size() - 1, 5.9 + P.stay) < 0.01, "footprints lie flat and rise again"); R.tread({"x": 0.0, "z": 0.0, "on": ""}, 0.0, 200.0); check(R.trod.is_empty(), "footprints for ever")
	for p in D.PATCHES: # nobody walks on water
		if not D.SOIL[p.kind].get("water", false): continue
		for i in 60:
			var a := i * 2.4; var k := sqrt(i / 60.0) * 0.95; var at: Vector2 = Vector2(p.x, p.z) + (Vector2(cos(a), sin(a)) * p.r * k if p.has("r") else Vector2((fmod(i * 0.618, 1.0) * 1.9 - 0.95) * p.hw, (k * 2.0 - 0.95) * p.hd)); if at.length() > D.RADIUS - 1.0: continue
			w.put(at.x, at.y); w.walk(0.0, 0.0, 0.001, 0.0); check(w.me.swim or w.me.wade or w.earth.y(w.me.x, w.me.z) > 0.1 or Vector2(w.me.x, w.me.z).distance_to(at) > 0.01, "you stand on the water at %s" % at)


func test_animals_move_by_themselves() -> void:
	var D := _data(); var R = load("res://scripts/game/react.gd").new(D); var pond: Dictionary = R.pond(); check(not pond.is_empty(), "no pond for the ducks"); if pond.is_empty(): return
	var a := {"i": 1, "x": pond.x + 1.0, "z": float(pond.z), "face": 0.0}; var you := Vector2(a.x + 1.0, a.z); var frights := 0; var out := false
	for i in 300:
		if R.duck(a, pond, you, i / 60.0, 1 / 60.0): frights += 1
		out = out or Vector2(a.x - pond.x, a.z - pond.z).length() > pond.r
	check(frights >= 1 and not out and Vector2(a.x, a.z).distance_to(you) > 2.0, "the duck: %d frights, %s" % [frights, a])
	var dog := {"x": 0.0, "z": 0.0, "face": 0.0}; var home := Vector2(1, 0); check(R.dog(dog, home, Vector2(2, 0), true, false, 20.0, 1 / 60.0), "the dog does not mind you running")
	for i in 240: R.dog(dog, home, Vector2(2 + i * 0.05, 0), true, false, 20.0 + i / 60.0, 1 / 60.0)
	check(Vector2(dog.x - 14.0, dog.z).length() < 3.5, "it stays behind: %s" % dog)
	for i in 1200: R.dog(dog, home, Vector2(14, 0), false, false, 30.0 + i / 60.0, 1 / 60.0)
	check(Vector2(dog.x - 1.0, dog.z).length() < 0.6, "it never goes home: %s" % dog)


## In every game they see it begin and end and something in between.
func test_people_round_a_game() -> void:
	var D := _data(); var Playground := load("res://scripts/game/playground.gd"); var Turn := load("res://scripts/game/turn_game.gd"); var known: Array = D.PLAYGROUND.CHEERS.map(func(r): return r.on)
	for game in ["keo-co", "nem-con", "nhay-day", "o-an-quan", "co-ganh", "caro"]:
		var got := {}
		for turn in 5:
			seed(turn + 1); var w := {}; var g: Dictionary; var s; var config := Modes.make_config({"game": game, "style": "classic", "pk": "solo", "teamSize": 2, "level": 1})
			if game == "caro": s = LocalSession.new(config, "An", turn + 1)
			else: g = Turn.create(config, []) if game in ["o-an-quan", "co-ganh"] else Action.create(game, 2, 1)
			for p in (s.g.match.players if s else g.players): p.bot = true
			for i in 6000:
				if s: s.update(0.1); g = s.state()
				elif g.has("config"): Turn.step(g, 0.1)
				else: Action.step(g, 0.05)
				for e in Playground.watch(w, g): got[e[0]] = true; check(e[0] in known and e[1] in [0, 1, 2], "%s: %s" % [game, e])
				if g.over: break
		check(got.has("start") and (got.has("won") or got.has("draw")) and got.size() > 2, "%s: they saw %s" % [game, got.keys()])
	var toss := Action.create("nem-con", 1, 1); check(not Playground.at_large(toss, "me"), "you walk off with the ball in your hand"); toss.s.turn = 1; check(Playground.at_large(toss, "me"), "you may not go while another throws")
	check(not Playground.at_large(Action.create("keo-co", 1, 1), "me"), "you let go of the rope")


func test_about_the_yard() -> void:
	var D := _data(); var Playground := load("res://scripts/game/playground.gd"); var w = load("res://scripts/game/walk.gd").new(D); var Y: Dictionary = D.PLAYGROUND
	for game in D.GREEN: for k in 8:
		var g := Vector2(D.GREEN[game][0], D.GREEN[game][1]); var s = Y.START.get(game); var at := g + (Vector2(s[0], s[1]) if s else Vector2(0, 3)); w.put(at.x, at.y); var bad := ""
		for i in 200:
			var a := k * 0.8 + i * 0.01; Playground.roam(w, sin(a), cos(a), 1 / 30.0, 1.0, game); var p := Vector2(w.me.x, w.me.z) - g
			if p.length() > Y.REACH + 0.01: bad = "too far off"
			for c in Y.STANDS[game].seats: if p.distance_to(Vector2(c[0], c[1])) < 0.5: bad = "through somebody"
		check(bad == "", "%s: %s" % [game, bad])


## Round 3: whoever is on their way waits for you, a villager never repeats a line at once, a long dress stays on in the water.
func test_round_three() -> void:
	var D := _data(); var Walk := load("res://scripts/game/walk.gd"); var w = Walk.new(D); var L := load("res://scripts/village/people_look.gd")
	for n in D.NPCS:
		if n.move.type == "still": continue
		var a: Vector2 = Walk.npc_pos(n, 3.0); var b: Vector2 = Walk.npc_pos(n, 3.0 + 3.0 / float(n.move.get("speed", 1.0))); var t := 3.0; if a.distance_to(b) < 1.0 or w.earth.y(b.x, b.y) < 0.0: continue
		w.put(b.x, b.y)
		for i in 3: w.walk(0.0, 0.0, 1 / 30.0, t)
		var from := Vector2(w.me.x, w.me.z)
		for i in 600: t += 1 / 30.0; Walk.make_way(D, Vector2(w.me.x, w.me.z), t, 1 / 30.0); w.walk(0.0, 0.0, 1 / 30.0, t)
		check(Vector2(w.me.x, w.me.z).distance_to(from) < 0.8, "%s pushed you %.1f m" % [n.id, Vector2(w.me.x, w.me.z).distance_to(from)])
	Walk._late.clear(); Walk._waits.clear()
	for n in D.NPCS:
		var R = load("res://scripts/game/react.gd").new(D); var said := []
		for i in 30: var l: String = R.chat(n, i * 6.0); if l != "": check(not l in said, "%s says it again: %s" % [n.id, l]); said.append(l)
		check(said.size() >= 5, "%s has little to say: %d" % [n.id, said.size()])
	for o in ["ao-dai", "tu-than"]: check(not "than" in L.pieces({"body": "nam", "outfit": o, "swim": true}), "a long dress comes off in the water")
	check("than" in L.pieces({"body": "nam", "outfit": "ba-ba", "swim": true}), "a man swims in his shirt")
	for r in D.PLAYGROUND.CHEERS: if r.on == "won": for l: String in r.say: check("{đội}" in l, "they do not say which side won: %s" % l)


## Whoever plays and however well, there is a mini game, told of ahead, before anybody has won.
func test_every_tug_has_a_mini_game() -> void:
	for q in [[1, true], [1, false], [2, false], [3, false]]: for late in [0.0, 0.2, 9.0]: for r in 15:
		seed(r + 1); var g := Action.create("keo-co", 1, q[0], q[1]); var me: Dictionary = g.players[0]; var b := -1; var told := 0.0; if q[1]: g.s.ready = 0
		for k in 4000:
			if g.over: break
			if me.mini != "": Action.act(g, me, {"mini": true})
			elif g.s.stops == 0 and Tug.soon(g.s) > 0: told += 0.05
			var now := roundi(g.s.beat); if now != b and g.s.beat - now >= late: b = now; Action.act(g, me, {"tap": true})
			Action.step(g, 0.05)
		check(g.over and g.s.stops > 0 and told > 1.9, "level %d, first %s, %.1f late, %d: %d mini games, told of for %.1f s" % [q[0], q[1], late, r, g.s.stops, told])


## Nhảy dây at Dễ: three lives, told each time, and landing a moment too early still counts; at Khó, and for the computer, neither.
func test_rope_lives() -> void:
	var alone := func(level: int) -> Dictionary: var g := Action.create("nhay-day", 1, level); g.players[1].bot = false; g.players[1].id = "you"; return g
	var g: Dictionary = alone.call(1); var ev := []
	for k in 108: ev.append_array(Action.step(g, 0.05))
	check(ev.filter(func(e): return e.begins_with("trip:me")) == ["trip:me:late:2", "trip:me:late:1"] and not g.s.out.has("me"), "said %s" % [ev])
	for k in 44: Action.step(g, 0.05)
	check(g.s.out.has("me"), "a fourth life")
	for level in [1, 2]:
		var h: Dictionary = alone.call(level); var done := false
		for k in 72:
			if not done and (1.0 - h.s.phase) * h.s.period <= Action.JUMP + 0.08: done = true; Action.act(h, h.players[0], {"tap": true})
			Action.step(h, 0.05)
		check(h.s.out.has("me") == (level == 2) and not h.s.trips.has("me"), "level %d, a moment early: out %s, trips %s" % [level, h.s.out, h.s.trips])


## Somebody new, who sees one capture in three, wins one match in four at least at Dễ; who sees most of them wins most.
func test_ganh_easy_is_easy() -> void:
	var wins := func(sees: float) -> float:
		var won := 0
		for i in 80:
			var g := Ganh.initial(); var t := 1
			while not Ganh.is_over(g):
				var l := Ganh.legal(g, t); if l.is_empty(): break
				Ganh.apply(g, t, Ganh.ai_move(g, t, 1) if t == 2 else Ganh.ai_move(g, t, 3) if randf() < sees else l.pick_random()); t = 3 - t
			won += int(Ganh.count(g, 1) > Ganh.count(g, 2))
		return won / 80.0
	var few: float = wins.call(0.33); var most: float = wins.call(0.7); check(few > 0.25 and most > 0.55, "won %.2f and %.2f" % [few, most])


func _river() -> Array: # [walk, river] with what floats by, as the village has it
	var world = load("res://scripts/village/world.gd").new(false); var w = load("res://scripts/game/walk.gd").new(_data()); w.river = w.River.new(world.head.drift); world.free(); return [w, w.river]


## The same as tests/drift.test.js of the web build. A swimmer comes up against every boat from all sides, and neither head nor body goes into it.
func test_boats_are_solid() -> void:
	var a := _river(); var w = a[0]; var river = a[1]; var rim := [[-2.3, 0.44], [-1.5, 0.64], [-0.3, 0.68], [0.9, 0.6], [1.9, 0.36], [2.75, 0.02]]; var R: Dictionary = w.data.RIVER; var worst := 0.0; var missed := []; var what := []
	var wide := func(z: float) -> float:
		for i in range(1, rim.size()): if z >= rim[i - 1][0] and z <= rim[i][0]: return lerpf(rim[i - 1][1], rim[i][1], inverse_lerp(rim[i - 1][0], rim[i][0], z))
		return -1.0
	for P in w.data.PROPS: if P.kind == "boat" and P.x < 45: what.append([func(): return Vector3(P.x, P.z, P.get("rot", 0.0)), func(z: float): return 0.96 * sqrt(1.0 - (z / 2.56) ** 2) if absf(z) < 2.56 else -1.0])
	for i in river.boats.size(): what.append([river.boat_at.bind(i), wide])
	for e in what: for k in 12:
		var c: Vector3 = e[0].call(); var turn := k * PI / 6; var hit := false; w.stand_at(clampf(c.x + sin(turn) * 4.0, R.x0 + 0.2, R.x1 - 0.2), c.y + cos(turn) * 4.0, true)
		for i in 220:
			var q: Vector3 = e[0].call(); river.row(1 / 60.0, Vector2(w.me.x, w.me.z), true); w.walk(q.x - w.me.x, q.y - w.me.z, 1 / 60.0, k * 3 + i / 60.0); if not w.me.swim: break
			hit = hit or w.me.hit.get("kind") == "boat"; q = e[0].call()
			for part in [[0.0, 0.3], [0.62, 0.36]]:
				var d := Vector2(w.me.x + sin(w.me.face) * part[0] - q.x, w.me.z + cos(w.me.face) * part[0] - q.y); var x := absf(d.x * cos(q.z) - d.y * sin(q.z)); var z := d.x * sin(q.z) + d.y * cos(q.z); var far := 0.0 if x < e[1].call(z) else 9.0
				for s in 57: var h: float = e[1].call(s * 0.1 - 2.8); if h >= 0.0: far = minf(far, Vector2(maxf(0.0, x - h), z - s * 0.1 + 2.8).length())
				worst = maxf(worst, part[1] - far)
		if not hit and w.me.swim: missed.append([what.find(e), k])
	check(what.size() >= 4 and worst < 0.05 and missed.is_empty(), "%d boats: %.2f m into one; never reached %s" % [what.size(), worst, missed])


## From the bank nearest the bridge you get into the river at any moment; the ducks are out of your way, in the water.
func test_ducks_make_way() -> void:
	var a := _river(); var w = a[0]; var river = a[1]; var R: Dictionary = w.data.RIVER; var bad := {}
	for k in 20: for q in [[37.0, 5.5, 1.0, 0.0], [37.0, 9.0, 1.0, 0.0], [37.0, 12.0, 1.0, 0.0], [41.6, 9.0, -1.0, 0.0], [39.7, 15.0, 0.0, -1.0]]:
		w.stand_at(q[0], q[1], true); var from := Vector2(w.me.x, w.me.z)
		for i in 120:
			var t: float = k * 1.3 + (i + 1) / 60.0; w.walk(q[2], q[3], 1 / 60.0, t); var way := Vector2(sin(w.me.face), cos(w.me.face)); var you := Vector2(w.me.x, w.me.z)
			for j in int(river.ducks.n):
				var d: Vector2 = river.shy(river.duckling(j, t), Vector3(you.x, you.y, w.me.face)); if d.x <= R.x0 + 0.4 or d.x >= R.x1 - 0.4: bad["ashore"] = d
				for ahead in [0.0, river.AHEAD]: if d.distance_to(you + way * ahead) < river.CLEAR - 0.3: bad["on you"] = [d, you]
		if Vector2(w.me.x, w.me.z).distance_to(from) < 1.9: bad["stopped"] = q
	check(bad.is_empty(), "the ducks: %s" % bad)
