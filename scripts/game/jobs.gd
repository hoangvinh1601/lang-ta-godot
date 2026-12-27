extends RefCounted
## Village jobs and pastimes, the same rules and numbers as the web build (src/game/jobs.js):
## timed work (ploughing, transplanting, dancing), mangoes, catching fish by hand, newspapers,
## quan họ and poetry quizzes, and a house of your own (rent or build, then decorate).

const Life := preload("res://scripts/game/life.gd")


static func _wait(l: Dictionary, id: String, t: float, secs: float) -> float:
	return maxf(0.0, secs - Life.since(float(l.picked.get(id, -1e9)), t))


static func work_wait(D: Dictionary, l: Dictionary, spot: Dictionary, t: float) -> float:
	return _wait(l, spot.id, t, D.WORK[spot.kind].rest)


static func finish_work(D: Dictionary, l: Dictionary, spot: Dictionary, t: float) -> Dictionary:
	var left := work_wait(D, l, spot, t)
	if left > 0: return {"ok": false, "reason": "Nghỉ tay chút, %d giây nữa làm tiếp" % ceili(left)}
	l.xu += int(D.WORK[spot.kind].xu); l.picked[spot.id] = t
	return {"ok": true, "xu": int(D.WORK[spot.kind].xu)}


static func pick_fruit(l: Dictionary, tree: Dictionary, t: float) -> Dictionary:
	var left := _wait(l, tree.id, t, 60.0)
	if left > 0: return {"ok": false, "reason": "Hết trái chín rồi, %d giây nữa quay lại" % ceili(left)}
	Life.give(l, "trai-xoai", 2); l.picked[tree.id] = t
	return {"ok": true}


static func grab_fish(D: Dictionary, l: Dictionary, needle: float) -> Dictionary:
	if needle < D.CATCH_ZONE[0] or needle > D.CATCH_ZONE[1]: return {"ok": false, "reason": "Cá trơn tuột mất rồi!"}
	var item := "ca-loc" if needle > 0.47 and needle < 0.53 else "ca-ro"
	Life.give(l, item)
	return {"ok": true, "item": item}


static func start_route(D: Dictionary, l: Dictionary) -> Dictionary:
	if l.route and not l.route.left.is_empty(): return {"ok": false, "reason": "Còn báo chưa giao xong"}
	var ids: Array = D.HOUSES.map(func(h): return h.id); ids.shuffle()
	l.route = {"left": ids.slice(0, 3), "done": 0}; Life.give(l, "bao", 3)
	return {"ok": true}


static func deliver(l: Dictionary, house: String) -> Dictionary:
	if not l.route or not house in l.route.left or not Life.take(l, "bao"): return {"ok": false}
	l.route.left.erase(house); l.route.done += 1; l.xu += 2
	var finished: bool = l.route.left.is_empty()
	if finished: l.xu += 3; l.route = null
	return {"ok": true, "xu": 5 if finished else 2, "finished": finished}


## Sing back: the singer gives the first line, you pick the line that answers it.
static func song_quiz(D: Dictionary) -> Dictionary:
	var V: Array = D.VERSES; var i := randi() % V.size()
	var others := range(V.size()); others.erase(i); others.shuffle()
	var opts := [V[i][1], V[others[0]][1], V[others[1]][1]]; opts.shuffle()
	return {"first": V[i][0], "options": opts, "answer": opts.find(V[i][1])}


## Poetry with Ông Đồ: a verse with one word missing; pick the word.
static func poem_quiz(D: Dictionary) -> Dictionary:
	var v: Array = D.VERSES[randi() % D.VERSES.size()]; var words: PackedStringArray = v[1].split(" ")
	var k := words.size() - 1 - randi() % 2; var answer := words[k]
	var pool := []
	for x in D.VERSES:
		for w in x[1].split(" "):
			if w != answer: pool.append(w)
	pool.shuffle()
	var opts := [answer, pool[0], pool[1]]; opts.shuffle()
	words[k] = "…"
	return {"first": v[0], "second": " ".join(words), "options": opts, "answer": opts.find(answer)}


## One answer to a question.
static func answer_quiz(D: Dictionary, l: Dictionary, quiz: Dictionary, pick: int) -> Dictionary:
	if quiz.get("done", false): return {"ok": false}
	quiz.done = true
	if pick != quiz.answer: return {"ok": false}
	l.xu += int(D.QUIZ_XU)
	return {"ok": true, "xu": int(D.QUIZ_XU)}


## Your house, asked at the place where one is let ("rent") or built ("build"): "free" to take, "building", "yours" to walk
## into, or "other" when you have the other kind.
static func house_at(D: Dictionary, l: Dictionary, kind: String, t: float) -> String:
	if not l.home: return "free"
	if (l.home.kind == "rent") != (kind == "rent"): return "other"
	return "building" if build_left(D, l, t) > 0 else "yours"


static func rent_house(D: Dictionary, l: Dictionary, t: float) -> Dictionary:
	if l.home: return {"ok": false, "reason": "Bạn đã có nhà rồi"}
	if l.xu < D.RENT: return {"ok": false, "reason": "Thuê nhà cần %d xu" % D.RENT}
	l.xu -= int(D.RENT); l.home = {"kind": "rent", "at": t, "decor": {}}
	return {"ok": true}


static func build_house(D: Dictionary, l: Dictionary, t: float) -> Dictionary:
	if l.home: return {"ok": false, "reason": "Bạn đã có nhà rồi"}
	if l.xu < D.BUILD: return {"ok": false, "reason": "Xây nhà cần %d xu" % D.BUILD}
	l.xu -= int(D.BUILD); l.home = {"kind": "built", "at": t, "decor": {}}
	return {"ok": true}


static func build_left(D: Dictionary, l: Dictionary, t: float) -> float:
	var h = l.home
	return maxf(0.0, D.BUILD_SECONDS - Life.since(h.at, t)) if h and h.kind == "built" else 0.0


## What to do next, for someone who does not know: a first match, a house, something in it, then today's goals.
## at: the villager or the place it sends you to, by id ("home": your own house), when it is one place.
const GOAL_AT := {"game": "ti-lem", "fish": "fish-river", "harvest": "plot-1", "stones": "pile-0"}
static func next_step(D: Dictionary, l: Dictionary, day := "") -> Dictionary:
	var go := func(text: String, at = null) -> Dictionary: return {"text": text, "at": at}
	if not l.played and not l.home: return go.call("Đi tới Tí Lém ở sân đình để chơi Caro", "ti-lem")
	if not l.home: return go.call("Kiếm %d xu để thuê nhà, còn thiếu %d xu" % [D.RENT, D.RENT - l.xu]) if l.xu < D.RENT else go.call("Đủ xu rồi, tới thuê nhà gần giữa làng", "rent")
	if l.home.decor.is_empty(): return go.call("Về nhà bày đồ mới mua", "home") if l.bag.keys().any(func(k): return D.ITEMS[k].has("decor")) else go.call("Ra chợ Cô Lan mua đồ về bày trong nhà", "co-lan")
	for g in Life.goals(D, l, day): if g.have < g.need: return go.call("Việc hôm nay: %s (%d/%d)" % [g.text.to_lower(), g.have, g.need], GOAL_AT.get(g.kind))
	return go.call("Xong việc hôm nay rồi, mai có việc mới")


static func undecorate(l: Dictionary, slot: String) -> Dictionary:
	var item = l.home.decor.get(slot) if l.home else null
	if not item: return {"ok": false}
	l.home.decor.erase(slot); Life.give(l, item)
	return {"ok": true, "item": item}


## Put a piece of furniture from the bag into its place; whatever stood there goes back to the bag.
static func decorate(D: Dictionary, l: Dictionary, item: String) -> Dictionary:
	var slot: String = D.ITEMS.get(item, {}).get("decor", "")
	if not l.home or slot == "" or not Life.take(l, item): return {"ok": false, "reason": "Chưa có món này, mua ở chợ Cô Lan"}
	var old = l.home.decor.get(slot)
	if old: Life.give(l, old)
	l.home.decor[slot] = item
	return {"ok": true, "slot": D.DECOR_SLOTS[slot]}
