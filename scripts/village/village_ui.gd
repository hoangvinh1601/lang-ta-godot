extends Control
## The village HUD: xu, the action button (E), bag and market, today's goals, talking to villagers.
## Same rules as the web build's village screen, on the shared life save (scripts/game/life.gd).

const Life := preload("res://scripts/game/life.gd")
const Style := preload("res://scripts/ui/style.gd")
const Jobs := preload("res://scripts/game/jobs.gd")

signal play_game(game: String)

var view: Node3D
var prefs: Node
var life := {}
var xu: Label
var act: Button
var panel: PanelContainer
var list: VBoxContainer
var _target := {}
var _tick := 0.0
var _doing := "" # what the button says while your body is at it (village_view.gd start_act)
var _soon := {}  # what was begun and has yet to happen, by the village's own time: name -> [seconds left, what]; one thing under each name
var _needle: ProgressBar # catching fish by hand: swings while that panel is open
var _beds: Array


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	life = Life.load_life(view.data)
	_beds = view.data.PROPS.filter(func(q): return q.kind in ["chong", "bench"]).map(func(q): return {"p": q})
	var bar := HBoxContainer.new(); bar.set_anchors_preset(Control.PRESET_TOP_RIGHT); bar.position = Vector2(-470, 12); add_child(bar)
	bar.add_child(Style.button("Túi đồ", func(): bag(_target.get("npc", {}).get("n", {})))); bar.add_child(Style.button("Việc làng", jobs))
	xu = Style.chip(); bar.add_child(xu)
	act = Style.button("", do_act, true); act.visible = false
	act.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); act.position = Vector2(-300, -176); act.custom_minimum_size = Vector2(260, 64); act.grow_horizontal = Control.GROW_DIRECTION_BEGIN; add_child(act)
	panel = PanelContainer.new(); panel.visible = false; panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 0); panel.position = Vector2(-210, -250); add_child(panel)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(400, 440); panel.add_child(sc)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(list)
	view.act_dropped.connect(func(): view.folk.say("me", "Bỏ dở rồi, quay lại làm tiếp nha.", 2.5)); _save()
	if life.route: view.places.mark_houses(life.route.left)


## Leave the village and what you were at is not done.
func _exit_tree() -> void:
	if is_instance_valid(view): view.stop_act()


func _save() -> void:
	Life.save(life)
	if xu.text != "%d xu" % life.xu and xu.text != "":
		prefs.sfx("coin", 0.6)
	xu.text = "%d xu" % life.xu


func goal(kind: String, by := 1) -> void:
	var r := Life.progress(view.data, life, kind, by)
	if r.xu: after("goal", 1.5, func(): view.folk.say("me", r.line, 4.0)); _save()


func after(name: String, secs: float, what: Callable) -> void: _soon[name] = [secs, what]


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E and act.visible:
		do_act()


func _near() -> Dictionary:
	var t: Dictionary = view.near(); var D: Dictionary = view.data; var p: Vector3 = view.pos
	var d := 99.0 if t.is_empty() else (Vector2(t.npc.body.position.x - p.x, t.npc.body.position.z - p.z).length() if t.has("npc") else Vector2(t.spot.x - p.x, t.spot.z - p.z).length())
	for tree in D.FRUIT_TREES:
		var e := Vector2(tree.x - p.x, tree.z - p.z).length()
		if e < D.CLIMB_RANGE and e < d: t = {"tree": tree}; d = e
	if view.seated != "":
		return {"stand": true}
	if view.riding: return {"dismount": true} # on the buffalo's back there is one thing to do: get off
	if not view.home.is_empty() and view.door.room >= 0 and D.PROPS[view.door.room] == view.home.P: return {"home": true}
	for b in view.places.bells: # the pagoda bell, the swing, the bamboo beds
		if Vector2(b.p.x - p.x, b.p.z - p.z).length() < 2.6 and d > 1.0: t = {"bell": b}; d = 1.0
	for sw in view.places.swings:
		if Vector2(sw.p.x - p.x, sw.p.z - p.z).length() < 2.0 and d > 1.0: t = {"swing": sw}; d = 1.0
	for q in _beds:
		var e := Vector2(q.p.x - p.x, q.p.z - p.z).length()
		if e < 1.9 and e < d: t = {"bed": q}; d = e
	if life.route:
		for h in D.HOUSES:
			var e := Vector2(h.x - p.x, h.z - p.z).length()
			if h.id in life.route.left and e < D.DOOR_RANGE and e < d: t = {"house": h}; d = e
	return t


func _process(dt: float) -> void:
	for name in _soon.keys():
		_soon[name][0] -= dt
		if _soon[name][0] <= 0.0: var what: Callable = _soon[name][1]; _soon.erase(name); what.call()
	if not view.act.is_empty():
		act.visible = true; act.text = "%s… %ds" % [_doing, ceili(view.act.seconds - view.act.t)]; return
	if is_instance_valid(_needle): _needle.value = pingpong(Time.get_ticks_msec() / 900.0, 1.0)
	_target = _near()
	act.visible = not _target.is_empty()
	if act.visible:
		act.text = _label(_target)
	_tick -= dt
	if _tick <= 0.0: # the garden and pebble piles change with the clock
		_tick = 1.0
		var now := Life.now()
		view.places.set_home({"building": "building", "yours": "built"}.get(Jobs.house_at(view.data, life, "build", now), "none"))
		_settle(now)
		for sp in view.data.SPOTS:
			if sp.kind == "plot":
				var st := Life.plot_state(view.data, life, sp.id, now)
				var k: float = 0.0 if st.stage == "empty" else (1.0 if st.stage == "ripe" else 1.0 - st.left / view.data.CROPS[st.seed].seconds)
				view.places.show_plot(sp.id, st.get("seed", ""), k)
			elif sp.kind in ["pile", "big"] and view.places.pile_nodes.has(sp.id):
				view.places.pile_nodes[sp.id].visible = Life.stone_wait(life, sp, now) == 0.0


func _label(t: Dictionary) -> String:
	var D: Dictionary = view.data
	if t.has("tree"):
		var w: float = Jobs._wait(life, t.tree.id, Life.now(), 60.0)
		return "Xoài chín lại sau %ds" % ceili(w) if w > 0 else "Leo cây hái xoài  (E)"
	if t.has("house"):
		return "Giao báo  (E)"
	if t.has("stand"): return "Đứng dậy  (E)"
	if t.has("home"): return "Trang trí nhà  (E)"
	if t.has("dismount"): return "Xuống trâu  (E)"
	if t.has("bell"): return "Đánh chuông  (E)"
	if t.has("swing"): return "Đánh đu  (E)"
	if t.has("bed"): return "Ngồi nghỉ trên chõng  (E)"
	if t.has("npc"):
		var n: Dictionary = t.npc.n
		return ("Đợi %s" if view.folk.activity(n).busy else "Nói chuyện với %s") % n.name + "  (E)"
	var sp: Dictionary = t.spot; var now := Life.now()
	match sp.kind:
		"plot":
			var st := Life.plot_state(view.data, life, sp.id, now)
			return {"empty": "Trồng rau", "growing": "Rau đang lớn · %ds" % ceili(st.get("left", 0)), "ripe": "Thu hoạch"}[st.stage] + "  (E)"
		"fish": return "Câu cá  (E)"
		"pile", "big":
			var w := Life.stone_wait(life, sp, now)
			return ("Đã nhặt hòn này" if w == INF else "Sỏi mọc lại sau %ds" % ceili(w)) if w > 0 else ("Nhặt đá quan  (E)" if sp.kind == "big" else "Nhặt sỏi  (E)")
		"plough", "transplant", "dance":
			var w := Jobs.work_wait(D, life, sp, now)
			return "Nghỉ tay · %ds" % ceili(w) if w > 0 else "%s · %d xu  (E)" % [D.WORK[sp.kind].name, D.WORK[sp.kind].xu]
		"ride": return "Cưỡi trâu  (E)"
		"paper": return ("Còn báo chưa giao" if life.route else "Nhận báo đi giao") + "  (E)"
		"catch": return "Bắt cá bằng tay  (E)"
		"rent", "build":
			match Jobs.house_at(D, life, sp.kind, now):
				"yours": return "Nhà của bạn  (E)"
				"building": return "Nhà đang xây · %ds" % ceili(Jobs.build_left(D, life, now))
				"other": return "Bạn đã có nhà"
			return ("Thuê nhà · %d xu" % D.RENT if sp.kind == "rent" else "Xây nhà · %d xu" % D.BUILD) + "  (E)"
	return str(D.SPOT_NAME.get(sp.kind, sp.kind))


func do_act() -> void:
	if _target.is_empty() or not view.act.is_empty():
		return
	var D: Dictionary = view.data
	if _target.has("npc"):
		talk(_target.npc.n); return
	if _target.has("stand"):
		view.sit("", {}); return
	if _target.has("home"):
		home_panel(); return
	if _target.has("dismount"):
		view.set_riding(false); view.folk.say("me", "Cảm ơn trâu nhé.", 2); return
	if _target.has("bell"):
		view.ring(_target.bell); view.folk.say("me", "Boong… boong…", 2); return
	if _target.has("swing"):
		view.sit("swing", _target.swing); view.folk.say("me", "Đu cao nào!", 2); return
	if _target.has("bed"):
		view.sit("bed", _target.bed); return
	if _target.has("tree"):
		var tree: Dictionary = _target.tree; if Jobs._wait(life, tree.id, Life.now(), 60.0) > 0: return
		_do("climb", {"x": tree.x, "z": tree.z, "rot": atan2(tree.x - view.pos.x, tree.z - view.pos.z)}, "Đang leo", func():
			var r := Jobs.pick_fruit(life, tree, Life.now()); view.folk.say("me", "Hái được 2 trái xoài chín!" if r.ok else r.reason, 3))
		return
	if _target.has("house"):
		var r := Jobs.deliver(life, _target.house.id)
		if r.ok:
			view.folk.say("me", "Giao xong cả vòng! +5 xu" if r.finished else "Giao báo xong nhà này, +2 xu", 3); prefs.sfx("page", 0.5)
		view.places.mark_houses(life.route.left if life.route else []); _save(); return
	var sp: Dictionary = _target.spot; var now := Life.now(); var beside := {"x": view.pos.x, "z": view.pos.z, "rot": atan2(sp.x - view.pos.x, sp.z - view.pos.z)}
	match sp.kind:
		"plot":
			var st := Life.plot_state(view.data, life, sp.id, now)
			if st.stage == "ripe":
				var r := Life.harvest(view.data, life, sp.id, now)
				if r.ok: _do("harvest", beside, "Đang hái"); view.folk.say("me", "Thu được %d %s!" % [r.n, view.data.ITEMS[r.item].name.to_lower()], 3); goal("harvest")
			elif st.stage == "empty":
				var seed := Life.next_seed(D, life); var r := Life.plant(D, life, sp.id, seed, now)
				if r.ok: _do("plot", beside, "Đang gieo")
				view.folk.say("me", "Đã gieo %s, đợi rau lớn nhé." % view.data.ITEMS[seed].name.to_lower() if r.ok else r.reason, 3)
			_save(); _tick = 0.0
		"fish":
			view.folk.say("me", "Thả câu…", 2.5); prefs.sfx("drop", 0.4)
			_do("fish", sp, "Đang câu", func():
				var r := Life.fish(life)
				view.folk.say("me", ("Câu được %s!" % D.ITEMS[r.item].name.to_lower()) if r.ok else r.reason, 3)
				if r.ok: goal("fish"))
		"pile", "big":
			var r := Life.pick_stones(D, life, sp, now)
			view.folk.say("me", ("Nhặt được %d %s!" % [r.n, view.data.ITEMS[r.item].name.to_lower()]) if r.ok else r.reason, 3)
			if r.ok: _do("pile", beside, "Đang nhặt")
			if r.ok and r.item == "soi": goal("stones", r.n)
			if r.get("set"): after("set", 3.2, func(): view.folk.say("me", "Có bộ sỏi riêng rồi, được thưởng %d xu!" % D.SET_XU, 3))
			_save(); _tick = 0.0
		"plough", "transplant", "dance":
			if Jobs.work_wait(D, life, sp, now) > 0:
				view.folk.say("me", "Nghỉ tay chút đã.", 2); return
			_do(sp.kind, sp, D.WORK[sp.kind].doing, func():
				var r := Jobs.finish_work(D, life, sp, Life.now()); view.folk.say("me", ("Xong! Được %d xu." % r.xu) if r.ok else r.reason, 3), float(D.WORK[sp.kind].seconds))
		"ride":
			view.set_riding(true); view.folk.say("me", "Lên trâu nào!", 2)
		"paper":
			var r := Jobs.start_route(D, life)
			view.folk.say("me", "Nhận 3 tờ báo, giao tới mấy nhà có biển nhé!" if r.ok else r.reason, 3)
			if r.ok: view.places.mark_houses(life.route.left)
			_save()
		"catch":
			catch_panel()
		"rent", "build":
			var at := Jobs.house_at(D, life, sp.kind, now)
			if at == "yours": view.folk.say("me", "Nhà mình đây rồi, đi qua cửa vào trong thôi!", 3); return
			if at != "free": view.folk.say("me", _label(_target), 2.5); return
			var r := Jobs.rent_house(D, life, now) if sp.kind == "rent" else Jobs.build_house(D, life, now)
			view.folk.say("me", ("Thuê được nhà rồi!" if sp.kind == "rent" else "Thợ bắt đầu xây nhà cho bạn, 60 giây nữa xong.") if r.ok else r.reason, 3); _save()


## Your body does it (acts.gd); when it is done, done pays. Walking off leaves it undone.
func _do(kind: String, at: Dictionary, doing: String, done := Callable(), seconds := -1.0) -> void:
	_doing = doing; view.start_act(kind, at, (func(): done.call(); _save()) if done.is_valid() else done, seconds)


## Your house, once you have one, is the room behind its door.
func _settle(now: float) -> void:
	if not life.home or not view.home.is_empty(): return
	var rent: bool = life.home.kind == "rent"; if Jobs.house_at(view.data, life, "rent" if rent else "build", now) != "yours": return
	for P in view.data.PROPS:
		if P.get("rent", false) if rent else P.kind == "build-plot": view.set_home(P, life.home.decor); return


func _placed() -> void: _save(); view.set_home(view.home.P, life.home.decor)


## Busy villagers finish their work first; game players invite you; Cô Lan opens her stall.
func talk(n: Dictionary) -> void:
	var a: Dictionary = view.folk.activity(n)
	if a.busy:
		view.folk.say(n.id, "%s (còn %d giây)" % [n.get("wait", "Đợi chút nha"), ceili(a.left)], 3); return
	goal("talk")
	if n.get("singing"):
		quiz(Jobs.song_quiz(view.data), "Hát đối với %s" % n.name, "%s hát: “{first}”. Bạn đối lại câu nào?" % n.name); return
	if n.id == "ong-do":
		quiz(Jobs.poem_quiz(view.data), "Làm thơ với Ông Đồ", "Ông Đồ đọc câu đầu, bạn điền chữ còn thiếu ở câu sau:"); return
	var lines: Array = n.get("lines", ["Chào cháu!"])
	view.folk.say(n.id, lines[randi() % lines.size()], 5)
	if n.get("game"):
		after("talk", 1.2, func(): play_game.emit(n.game))
	if n.get("shop"):
		bag(n)


# --- panels --------------------------------------------------------------------------------------
func _open(title: String) -> void:
	for c in list.get_children(): c.queue_free()
	var h := Label.new(); h.text = title; h.add_theme_font_size_override("font_size", 24); list.add_child(h)
	panel.visible = true


func _row(text: String, button := "", on := Callable()) -> void:
	var r := HBoxContainer.new(); var l := Label.new(); l.text = text; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; r.add_child(l)
	if button != "": r.add_child(Style.button(button, on))
	list.add_child(r)


func _close_button() -> void:
	list.add_child(Style.button("Đóng", func(): panel.visible = false, true))


## The bag, opened beside someone (or no one): it stays with them, wherever you walk meanwhile.
func bag(near := {}) -> void:
	var D: Dictionary = view.data
	var market: bool = near.get("shop", false); var friend: Dictionary = near if not near.is_empty() and not market and not view.folk.activity(near).busy else {}
	_open("Túi đồ · %d xu" % life.xu)
	if life.bag.is_empty(): _row("Túi đang trống.")
	for k in life.bag:
		var it: Dictionary = D.ITEMS[k]
		if market and not it.get("keep", false): _row("%s × %d" % [it.name, life.bag[k]], "Bán %d xu" % it.price, func(): Life.sell(D, life, k); _save(); bag(near))
		elif not friend.is_empty() and not it.get("keep", false): _row("%s × %d" % [it.name, life.bag[k]], "Tặng %s" % friend.name, func():
			var r := Life.gift(D, life, friend.id, k)
			if r.ok: goal("gift"); view.folk.say(friend.id, "Cảm ơn cháu nhiều! Cho cháu 5 xu mua bánh nè." if r.back else "Ôi quý quá, cảm ơn cháu nha!", 3.5)
			_save(); bag(near))
		else: _row("%s × %d" % [it.name, life.bag[k]])
	if market:
		var h := Label.new(); h.text = "Chợ của Cô Lan"; list.add_child(h)
		for k in D.SHOP:
			_row(D.ITEMS[k].name, "Mua %d xu" % D.ITEMS[k].price, func():
				var r := Life.buy(D, life, k)
				if not r.ok: view.folk.say("me", r.reason, 2)
				_save(); bag(near))
	else:
		_row("Lại gần Cô Lan ở chợ để mua bán, lại gần dân làng để tặng quà.")
	_close_button()


func jobs() -> void:
	_open("Việc hôm nay")
	for g in Life.goals(view.data, life):
		_row("%s%s · %d/%d" % ["✓ " if g.have >= g.need else "", g.text, g.have, g.need])
	_row("Xong cả ba được thêm %d xu. Mai có việc mới." % view.data.GOAL_XU)
	var h := Label.new(); h.text = "Việc làng"; h.add_theme_font_size_override("font_size", 22); list.add_child(h)
	for row in [["Nói chuyện với dân làng", "Lại gần ai đó rồi bấm E. Người đang bận phải đợi xong việc."],
			["Chơi Caro, Ô ăn quan, Cờ gánh", "Tí Lém ở sân đình, Bà Năm dưới gốc đa, Ông Tư ở sân đình."],
			["Nhặt sỏi, đá quan", "Các đống sỏi có vòng vàng gần Bà Năm và bờ sông. Đủ bộ riêng được thưởng %d xu." % view.data.SET_XU],
			["Trồng rau, thu hoạch", "Vườn rau cạnh nhà Bà Ba. Hạt giống mua ở chợ Cô Lan."],
			["Câu cá", "Bến câu bên sông và bờ ao chùa."],
			["Bán, mua, tặng quà", "Túi đồ: bán và mua ở chợ Cô Lan, tặng quà cho người đang đứng gần."]]:
		_row("%s: %s" % row)
	_close_button()


func quiz(q: Dictionary, title: String, intro: String) -> void:
	prefs.sfx("page", 0.5); _open(title)
	_row(intro.replace("{first}", q.first))
	if q.has("second"): _row("%s\n%s" % [q.first, q.second])
	var buttons := []
	for i in q.options.size():
		var b := Style.button(q.options[i], func():
			if q.get("done"): return
			var r := Jobs.answer_quiz(view.data, life, q, i); _save()
			for k in buttons.size(): buttons[k].modulate = Color("#8fe08f") if k == q.answer else Color("#ffb0a8")
			_row("Hay quá! Được %d xu." % r.xu if r.ok else "Chưa đúng rồi, câu đúng tô xanh. Thử lần khác nha!"))
		buttons.append(b); list.add_child(b)
	_close_button()


## Catching fish by hand: stop the needle in the middle.
func catch_panel() -> void:
	_open("Bắt cá bằng tay"); _row("Bấm Bắt khi kim ở giữa vùng xanh. Giữa thật chuẩn thì được cá lóc!")
	_needle = ProgressBar.new(); _needle.max_value = 1.0; _needle.step = 0.0; _needle.show_percentage = false; _needle.custom_minimum_size = Vector2(360, 26); list.add_child(_needle)
	list.add_child(Style.button("Bắt!", func():
		var r := Jobs.grab_fish(view.data, life, _needle.value)
		view.folk.say("me", ("Bắt được %s!" % view.data.ITEMS[r.item].name.to_lower()) if r.ok else r.reason, 3)
		if r.ok: goal("fish"); prefs.sfx("drop", 0.5)
		_save(); panel.visible = false, true))
	_close_button()


## Your house: what stands where, and furniture from the bag to put in.
func home_panel() -> void:
	var D: Dictionary = view.data; var h: Dictionary = life.home
	_open("Nhà của bạn (%s)" % ("thuê" if h.kind == "rent" else "tự xây"))
	prefs.sfx("door", 0.5)
	for slot in D.DECOR_SLOTS:
		var item = h.decor.get(slot); var sl: String = slot
		_row("%s: %s" % [D.DECOR_SLOTS[slot], D.ITEMS[item].name if item else "trống"], "Cất" if item else "", func(): Jobs.undecorate(life, sl); _placed(); home_panel())
	var any := false
	for k in life.bag:
		if D.ITEMS[k].has("decor"):
			any = true
			_row(D.ITEMS[k].name, "Bày vào nhà", func(): var r := Jobs.decorate(D, life, k); view.folk.say("me", "Đã bày ở %s." % r.slot if r.ok else r.reason, 2); _placed(); home_panel())
	if not any: _row("Mua bàn ghế, chõng tre, tranh Đông Hồ ở chợ Cô Lan để bày vào nhà.")
	_close_button()
