extends RefCounted
## Village life, the same rules and numbers as the web build (src/game/life.js, src/game/daily.js):
## xu, a bag of items, garden plots, fishing, pebbles, the market, gifts, three goals a day.
## D is the exported data (ITEMS, CROPS, SHOP, SPOTS, OAQ_SET, GOALS); l is one player's save.

const DATA := "res://assets/data/village.json"
const Store := preload("res://scripts/game/store.gd")
const PILE_REGROW := 30.0
const FISH := [["ca-ro", 0.4], ["ca-tre", 0.25], ["ca-loc", 0.12]]


static func new_life() -> Dictionary:
	return {"xu": 10, "bag": {"hat-rau": 2}, "plots": {}, "friends": {}, "picked": {}, "home": null, "route": null, "played": 0} # played: matches to the end


static func load_life(D: Dictionary) -> Dictionary: return normalize(D, Store.read("life"))
static func save(l: Dictionary) -> void: Store.write("life", l)


const HOME := {"rent": "rent", "built": "built", "build": "built"} # "build": how the plot itself is called, taken for a house on it
## Whatever was saved, by this version, an older one or by hand, comes out as a life the rules can go on with.
static func normalize(D: Dictionary, l) -> Dictionary:
	var out := new_life()
	if not l is Dictionary: return out
	var d = _goals_kept(D, l.get("daily"))
	if d: out.daily = d
	if Store.number(l.get("xu")) and l.xu >= 0: out.xu = Store.whole(floorf(l.xu))
	out.bag = {} # the two first seeds are for a new life, not for every visit
	var bag := Store.entries(l.get("bag")); var plots := Store.entries(l.get("plots")); var picked := Store.entries(l.get("picked")); var friends := Store.entries(l.get("friends"))
	for k in bag: if D.ITEMS.has(k) and Store.whole(bag[k]): out.bag[k] = Store.whole(bag[k])
	for k in plots:
		var p := Store.entries(plots[k])
		if D.CROPS.has(p.get("seed")) and Store.number(p.get("at")) and D.SPOTS.any(func(s): return s.id == k): out.plots[k] = {"seed": p.seed, "at": float(p.at)}
	for k in friends: if Store.whole(friends[k]): out.friends[k] = Store.whole(friends[k])
	for k in picked: if Store.number(picked[k]): out.picked[k] = float(picked[k])
	out.played = Store.whole(l.get("played"))
	var h := Store.entries(l.get("home")); var decor := Store.entries(h.get("decor"))
	if HOME.has(h.get("kind")) and Store.number(h.get("at")):
		out.home = {"kind": HOME[h.kind], "at": float(h.at), "decor": {}}
		for slot in decor: if D.ITEMS.get(decor[slot], {}).get("decor", "") == slot: out.home.decor[slot] = decor[slot]
	# a paper round: only houses that still stand, and a paper in the bag for each of them
	var r := Store.entries(l.get("route")); var left: Array = D.HOUSES.map(func(x): return x.id).filter(func(id): return r.get("left") is Array and id in r.left).slice(0, 3)
	out.bag.erase("bao")
	if not left.is_empty(): out.route = {"left": left, "done": Store.whole(r.get("done"))}; out.bag.bao = left.size()
	return out


static func now() -> float:
	return Time.get_unix_time_from_system()


static func take(l: Dictionary, item: String, n := 1) -> bool:
	if int(l.bag.get(item, 0)) < n: return false
	l.bag[item] = int(l.bag[item]) - n
	if l.bag[item] == 0: l.bag.erase(item)
	return true


static func give(l: Dictionary, item: String, n := 1) -> void:
	l.bag[item] = int(l.bag.get(item, 0)) + n


static func has_oaq_set(D: Dictionary, l: Dictionary) -> bool:
	for k in D.OAQ_SET:
		if int(l.bag.get(k, 0)) < int(D.OAQ_SET[k]): return false
	return true


static func buy(D: Dictionary, l: Dictionary, item: String) -> Dictionary:
	if not item in D.SHOP or l.xu < D.ITEMS[item].price: return {"ok": false, "reason": "Không đủ xu"}
	l.xu -= int(D.ITEMS[item].price); give(l, item)
	return {"ok": true}


static func sell(D: Dictionary, l: Dictionary, item: String) -> Dictionary:
	if D.ITEMS.get(item, {}).get("keep", false): return {"ok": false, "reason": "Món này giữ lại để chơi"}
	if not take(l, item): return {"ok": false, "reason": "Không có món này"}
	l.xu += int(D.ITEMS[item].price)
	return {"ok": true}


## Seconds from `at` till now on the wall clock. If that clock was turned back since, nobody can say: long enough.
static func since(at: float, now: float) -> float: return INF if now < at else now - at


static func stone_wait(l: Dictionary, spot: Dictionary, t: float) -> float:
	if not l.picked.has(spot.id): return 0.0
	return INF if spot.kind == "big" else maxf(0.0, PILE_REGROW - since(float(l.picked[spot.id]), t))


static func pick_stones(D: Dictionary, l: Dictionary, spot: Dictionary, t: float) -> Dictionary:
	var w := stone_wait(l, spot, t)
	if w == INF: return {"ok": false, "reason": "Hòn đá này nhặt rồi"}
	if w > 0: return {"ok": false, "reason": "Đống sỏi này hết rồi, %d giây nữa quay lại nhé" % ceili(w)}
	var item := "da-quan" if spot.kind == "big" else "soi"; var n := 1 if spot.kind == "big" else 5
	var had := has_oaq_set(D, l); give(l, item, n); l.picked[spot.id] = t
	var full := not had and has_oaq_set(D, l)
	if full: l.xu += int(D.SET_XU) # the stone that completes your own set
	return {"ok": true, "item": item, "n": n, "set": full}


static func plot_state(D: Dictionary, l: Dictionary, id: String, t: float) -> Dictionary:
	if not l.plots.has(id): return {"stage": "empty"}
	var p: Dictionary = l.plots[id]; var left: float = D.CROPS[p.seed].seconds - since(p.at, t)
	return {"stage": "growing", "left": left, "seed": p.seed} if left > 0 else {"stage": "ripe", "seed": p.seed}


## The seed in your bag that goes into the ground next, "" when there is none.
static func next_seed(D: Dictionary, l: Dictionary) -> String:
	for k in D.CROPS: if l.bag.has(k): return k
	return ""


static func plant(D: Dictionary, l: Dictionary, id: String, seed: String, t: float) -> Dictionary:
	if plot_state(D, l, id, t).stage != "empty": return {"ok": false, "reason": "Ô đất đang có cây"}
	if not D.CROPS.has(seed) or not take(l, seed): return {"ok": false, "reason": "Chưa có hạt giống, mua ở chợ nhé"}
	l.plots[id] = {"seed": seed, "at": t}
	return {"ok": true}


static func harvest(D: Dictionary, l: Dictionary, id: String, t: float) -> Dictionary:
	var st := plot_state(D, l, id, t)
	if st.stage != "ripe": return {"ok": false, "reason": ("Còn %d giây nữa mới thu hoạch được" % ceili(st.left)) if st.stage == "growing" else "Ô đất trống"}
	var crop: String = D.CROPS[st.seed].grows
	give(l, crop, 2); l.plots.erase(id)
	return {"ok": true, "item": crop, "n": 2}


static func fish(l: Dictionary, r := -1.0) -> Dictionary:
	if r < 0: r = randf()
	for f in FISH:
		if r < f[1]:
			give(l, f[0]); return {"ok": true, "item": f[0]}
		r -= f[1]
	return {"ok": false, "reason": "Cá sẩy mất rồi!"}


## Every third gift to the same villager brings 5 xu back.
static func gift(D: Dictionary, l: Dictionary, npc: String, item: String) -> Dictionary:
	if D.ITEMS.get(item, {}).get("keep", false): return {"ok": false, "reason": "Món này giữ lại để chơi"}
	if not take(l, item): return {"ok": false, "reason": "Không có món này"}
	l.friends[npc] = int(l.friends.get(npc, 0)) + 1
	var back: bool = l.friends[npc] % 3 == 0
	if back: l.xu += 5
	return {"ok": true, "back": back}


# --- three goals a day: 5 xu each, 5 more for all three -------------------------------------------
static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%d-%d-%d" % [d.year, d.month, d.day]


static func _pick(D: Dictionary, day: String) -> Array:
	var kinds: Array = D.GOALS.keys(); var h := 0; var out := []
	for c in day: h = (h * 31 + c.unicode_at(0)) % 4294967296
	while out.size() < 3:
		var k: String = kinds[h % kinds.size()]
		if not k in out: out.append(k)
		h = int(fposmod(float(h) * 1103515245.0 + 12345.0, 4294967296.0)) # as the web build's doubles round it
	return out


static func goals(D: Dictionary, l: Dictionary, day := "") -> Array:
	if day == "": day = today()
	if not l.has("daily") or l.daily.get("day") != day:
		l.daily = {"day": day, "kinds": _pick(D, day), "n": {}, "paid": false}
	var out := []
	for k in l.daily.kinds:
		var need: int = D.GOALS[k][1]
		out.append({"kind": k, "text": D.GOALS[k][0], "need": need, "have": mini(int(l.daily.n.get(k, 0)), need)})
	return out


static func progress(D: Dictionary, l: Dictionary, kind: String, by := 1, day := "") -> Dictionary:
	var gs := goals(D, l, day); var g := {}
	for x in gs:
		if x.kind == kind: g = x
	if g.is_empty() or g.have >= g.need: return {"xu": 0}
	l.daily.n[kind] = int(l.daily.n.get(kind, 0)) + by
	if l.daily.n[kind] < g.need: return {"xu": 0}
	var xu := int(D.GOAL_XU); var line: String = "Xong việc hôm nay: %s. +%d xu" % [g.text.to_lower(), D.GOAL_XU]
	var all := true
	for x in goals(D, l, day):
		if x.have < x.need: all = false
	if all and not l.daily.paid:
		l.daily.paid = true; xu += int(D.GOAL_XU); line += ", thêm %d xu vì xong cả ba!" % D.GOAL_XU
	l.xu += xu
	return {"xu": xu, "line": line}


## The goals as they were saved: a day, three known kinds, how far each got. Anything else: today's are picked anew.
static func _goals_kept(D: Dictionary, d) -> Variant:
	if not d is Dictionary or not d.get("day") is String or not d.get("kinds") is Array: return null
	var kinds := []; var n := {}; var had := Store.entries(d.get("n"))
	for k in d.kinds: if D.GOALS.has(k) and not k in kinds: kinds.append(k)
	for k in D.GOALS: if Store.whole(had.get(k)): n[k] = Store.whole(had[k])
	return {"day": d.day, "kinds": kinds, "n": n, "paid": is_same(d.get("paid"), true)} if kinds.size() == 3 else null


## A match played to its end: a win pays, and it counts for today's goals. Returns what progress() says of the goal.
static func match_done(D: Dictionary, l: Dictionary, won: bool, day := "") -> Dictionary:
	l.played += 1
	if won: l.xu += int(D.WIN_XU)
	return progress(D, l, "game", 1, day)
