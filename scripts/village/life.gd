extends RefCounted
## Village life, the same rules and numbers as the web build (src/game/life.js, src/game/daily.js):
## xu, a bag of items, garden plots, fishing, pebbles, the market, gifts, three goals a day.
## D is the exported data (ITEMS, CROPS, SHOP, SPOTS, OAQ_SET, GOALS); l is one player's save.

const DATA := "res://assets/data/village.json"
const FILE := "user://life.json"
const PILE_REGROW := 30.0
const FISH := [["ca-ro", 0.4], ["ca-tre", 0.25], ["ca-loc", 0.12]]


static func new_life() -> Dictionary:
	return {"xu": 10, "bag": {"hat-rau": 2}, "plots": {}, "friends": {}, "picked": {}}


static func load_life(D: Dictionary) -> Dictionary:
	var l := new_life()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	if not saved is Dictionary:
		return l
	if saved.get("xu") is float and saved.xu >= 0: l.xu = int(saved.xu)
	l.bag = {} # the two first seeds are for a new life, not for every visit
	for k in saved.get("bag", {}):
		if D.ITEMS.has(k) and int(saved.bag[k]) > 0: l.bag[k] = int(saved.bag[k])
	for k in saved.get("plots", {}):
		var p = saved.plots[k]
		if p is Dictionary and D.CROPS.has(p.get("seed", "")): l.plots[k] = {"seed": p.seed, "at": float(p.at)}
	for k in ["friends", "picked"]:
		if saved.get(k) is Dictionary: l[k] = saved[k]
	for k in ["daily", "home", "route"]:
		if saved.get(k) is Dictionary: l[k] = saved[k]
	return l


static func save(l: Dictionary) -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(l))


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


static func stone_wait(l: Dictionary, spot: Dictionary, t: float) -> float:
	if not l.picked.has(spot.id): return 0.0
	return INF if spot.kind == "big" else maxf(0.0, PILE_REGROW - (t - float(l.picked[spot.id])))


static func pick_stones(l: Dictionary, spot: Dictionary, t: float) -> Dictionary:
	var w := stone_wait(l, spot, t)
	if w == INF: return {"ok": false, "reason": "Hòn đá này nhặt rồi"}
	if w > 0: return {"ok": false, "reason": "Đống sỏi này hết rồi, %d giây nữa quay lại nhé" % ceili(w)}
	var item := "da-quan" if spot.kind == "big" else "soi"; var n := 1 if spot.kind == "big" else 5
	give(l, item, n); l.picked[spot.id] = t
	return {"ok": true, "item": item, "n": n}


static func plot_state(D: Dictionary, l: Dictionary, id: String, t: float) -> Dictionary:
	if not l.plots.has(id): return {"stage": "empty"}
	var p: Dictionary = l.plots[id]; var left: float = D.CROPS[p.seed].seconds - (t - p.at)
	return {"stage": "growing", "left": left, "seed": p.seed} if left > 0 else {"stage": "ripe", "seed": p.seed}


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
	var xu := 5; var line: String = "Xong việc hôm nay: %s. +5 xu" % g.text.to_lower()
	var all := true
	for x in goals(D, l, day):
		if x.have < x.need: all = false
	if all and not l.daily.paid:
		l.daily.paid = true; xu += 5; line += ", thêm 5 xu vì xong cả ba!"
	l.xu += xu
	return {"xu": xu, "line": line}


## A finished game counts for today's goals; a win pays 5 xu.
static func game_done(won: bool) -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA)); var l := load_life(D)
	if won: l.xu += 5
	progress(D, l, "game"); save(l)
