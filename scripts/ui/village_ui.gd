extends Control
## The village HUD: xu, the action button (F), bag and market, today's goals, talking to villagers.
## Same rules as the web build's village screen, on the shared life save (scripts/game/life.gd).

const Life := preload("res://scripts/game/life.gd")
const Style := preload("res://scripts/render/style.gd")
const Keys := preload("res://scripts/render/keys.gd")
const Popup_ := preload("res://scripts/ui/popup.gd")
const Todo := preload("res://scripts/village/todo.gd")
const Modes := preload("res://scripts/core/modes.gd")
const Jobs := preload("res://scripts/game/jobs.gd")

signal play_game(game: String)

var view: Node3D
var prefs: Node
var life := {}
var xu := Style.chip()
var next := Style.chip("", 17) ## what to do next, under the buttons at the top
var act: Button  ## for the place you are at (F)
var talk_btn: Button ## for the villager you are near, while your hands are free (Enter; F too when there is nothing else to do)
var buttons := VBoxContainer.new() ## those two, one over the other
var panel: Popup_
var list: VBoxContainer
var _npc := {}
var _opened := Vector3.ZERO # where you stood when the panel opened
var _target := {}
var _tick := 0.0
var _due := false # pressed in the middle of a jump: it is done when you have landed
var _doing := "" # what the button says while your body is at it (village_view.gd start_act)
var _soon := {}  # what was begun and has yet to happen, by the village's own time: name -> [seconds left, what]; one thing under each name
var _needle: Control # catching fish by hand: swings while that panel is open
var _things: Array # what you can use wherever it stands: the bell, the swing, beds, boats, wells (REACT.USES)
var _race: Button
var _told := {} # how often you have talked with them
var played := "" # how a game you come back from ended: "won" or "lost"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	_things = view.data.PROPS.filter(func(q): return view.data.REACT.USES.has(q.kind))
	buttons.add_theme_constant_override("separation", 10); buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE; Style.pin(buttons, self, Control.PRESET_BOTTOM_RIGHT, 20)
	act = Style.button("", do_act); act.add_theme_stylebox_override("normal", Style._box(Color("#bfe8a8"))); talk_btn = Style.button("", func(): talk(_npc), true)
	for b in [act, talk_btn]: b.visible = false; b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; b.custom_minimum_size.y = 58; buttons.add_child(b)
	var moves := HBoxContainer.new(); moves.alignment = BoxContainer.ALIGNMENT_END; moves.add_theme_constant_override("separation", 10); moves.mouse_filter = Control.MOUSE_FILTER_IGNORE; buttons.add_child(moves) # run and jump, under the two
	_race = Keys.tell(Style.button("", func(): view.race = _race.button_pressed), "Chạy\n(Shift)"); _race.toggle_mode = true; moves.add_child(_race)
	var jump: Button = Keys.tell(Style.button("", func(): pass), "Nhảy\n(phím cách)"); jump.button_down.connect(view.hop); moves.add_child(jump)
	for b in [_race, jump]: b.custom_minimum_size = Vector2(84, 58); b.add_theme_font_size_override("font_size", 17); b.add_theme_constant_override("line_spacing", -4)
	panel = Popup_.new(560); panel.visible = false; add_child(panel); list = panel.box; panel.z_index = 6
	resized.connect(_fit); _fit(); refresh()
	view.act_dropped.connect(func(): view.folk.say("me", "Bỏ dở rồi, quay lại làm tiếp nha.", 2.5))


func _fit() -> void: for b in [act, talk_btn]: b.custom_minimum_size.x = minf(280.0, size.x - 200) # beside the stick, on a phone held upright too


## The buttons that belong to village life, for the row at the top.
func fill(bar: Container) -> void:
	bar.add_child(Style.button("Túi đồ", func(): bag(_npc))); bar.add_child(Style.button("Việc làng", jobs)); bar.add_child(xu)


## What is saved on this device, read again: a game may have paid xu, or everything was wiped.
func refresh() -> void:
	view.race = false; if _race: _race.set_pressed_no_signal(false)
	life = Life.load_life(view.data); xu.text = "%d xu" % life.xu; panel.visible = false; _soon.clear(); _tick = 0.0
	_send(); Life.save(life)
	if played != "": var how := played; played = ""; after("won", 0.6, func(): view.moments.react.quiet = 0.0; view.moments.happen(how, view.walk.me, view.t))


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
	if not e.pressed or e.echo: return
	if e.physical_keycode == KEY_SPACE: view.hop()
	elif e.physical_keycode in [KEY_F, KEY_ENTER]: # F does what the place is for, Enter talks; each does the other when that is all there is
		if act.visible and (e.physical_keycode == KEY_F or not talk_btn.visible): do_act()
		elif talk_btn.visible: talk(_npc)
	elif e.physical_keycode == KEY_ESCAPE: panel.visible = false


## The nearest thing to do here, villagers aside: a job, a tree, the swing, a house on your paper round.
func _near() -> Dictionary:
	if view.seated != "": return {"stand": true}
	var D: Dictionary = view.data; var p: Vector3 = view.pos; var sp: Dictionary = view.near_spot()
	var t := {} if sp.is_empty() else {"spot": sp}; var d := 99.0 if sp.is_empty() else Vector2(sp.x - p.x, sp.z - p.z).length()
	if view.riding: return {"dismount": true} # on the buffalo's back there is one thing to do: get off
	if not view.home.is_empty() and view.door.room >= 0 and D.PROPS[view.door.room] == view.home.P: return {"home": true}
	for q in _things:
		var e := Vector2(q.x - p.x, q.z - p.z).length(); if e < D.REACT.USES[q.kind].range and e < d: t = {"use": q}; d = e
	if life.route:
		for h in D.HOUSES:
			var e := Vector2(h.x - p.x, h.z - p.z).length()
			if h.id in life.route.left and e < D.DOOR_RANGE and e < d: t = {"house": h}; d = e
	if t.is_empty() and not view.walk.me.swim and not view.walk.me.wade: # any tree big enough; some have fruit
		var tree: Dictionary = view.door.earth.tree_near(p.x, p.z); if not tree.is_empty(): t = {"tree": tree}
	return t


## The mangoes on it, or {}.
func _fruit(tree: Dictionary) -> Dictionary:
	for f in view.data.FRUIT_TREES: if f.x == tree.x and f.z == tree.z: return f
	return {}


func _process(dt: float) -> void:
	for name in _soon.keys():
		_soon[name][0] -= dt
		if _soon[name][0] <= 0.0: var what: Callable = _soon[name][1]; _soon.erase(name); what.call()
	_npc = view.near_npc(); if panel.visible and view.pos.distance_to(_opened) > 3.0: panel.visible = false # you walked off: no buying or giving from afar
	talk_btn.visible = not _npc.is_empty() and view.act.is_empty()
	if talk_btn.visible: talk_btn.text = Keys.words("%s  (%s)" % [_talk_label(_npc), "Enter" if act.visible else "F"])
	if not view.act.is_empty():
		act.visible = true; act.text = Keys.words("Tụt xuống  (F)") if view.act.at.has("tree") else "%s… %ds" % [_doing, ceili(view.act.seconds - view.act.t)]; return
	if is_instance_valid(_needle) and panel.visible: _swing = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0); _needle.queue_redraw()
	_target = _near()
	act.visible = not _target.is_empty()
	if act.visible:
		act.text = Keys.words(_label(_target))
	if _due and view.walk.me.air == null: _due = false; do_act()
	_tick -= dt
	if _tick <= 0.0: # the garden and pebble piles change with the clock
		_tick = 1.0; _send()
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


## The line that says what to do next, and a gem over every place you are sent to: there, and on your paper round.
func _send() -> void:
	var D: Dictionary = view.data; var step := Jobs.next_step(D, life); next.text = step.text; var out := []
	if life.route: for h in D.HOUSES: if h.id in life.route.left: out.append({"x": h.x, "z": h.z, "y": 7.0})
	for n in D.NPCS: if n.id == step.at: out.append({"who": n, "y": 2.75, "size": 0.7})
	for s in D.SPOTS: if s.id == step.at: out.append({"x": s.x, "z": s.z, "y": 3.4})
	if step.at == "home" and not view.home.is_empty(): out.append({"x": view.home.P.x, "z": view.home.P.z, "y": 7.0})
	view.places.send(out)


func _talk_label(n: Dictionary) -> String:
	var a: Dictionary = view.folk.activity(n)
	if a.busy: return "Đợi %s · %ds" % [n.name, ceili(a.left)]
	return "Chơi %s với %s" % [Modes.GAMES[n.game].name, n.name] if n.get("game") else "Nói chuyện với %s" % n.name


func _label(t: Dictionary) -> String:
	var D: Dictionary = view.data
	if t.has("tree"):
		var f := _fruit(t.tree); var w: float = 0.0 if f.is_empty() else Jobs._wait(life, f.id, Life.now(), 60.0)
		return "Leo cây  (F)" if f.is_empty() else "Leo cây · xoài chín sau %ds  (F)" % ceili(w) if w > 0 else "Leo cây hái xoài  (F)"
	if t.has("house"):
		return "Giao báo  (F)"
	if t.has("stand"): return "Đứng dậy  (F)"
	if t.has("home"): return "Trang trí nhà  (F)"
	if t.has("dismount"): return "Xuống trâu  (F)"
	if t.has("use"): return "%s  (F)" % D.REACT.USES[t.use.kind].label
	var sp: Dictionary = t.spot; var now := Life.now()
	match sp.kind:
		"plot":
			var st := Life.plot_state(view.data, life, sp.id, now)
			return {"empty": "Trồng rau", "growing": "Rau đang lớn · %ds" % ceili(st.get("left", 0)), "ripe": "Thu hoạch"}[st.stage] + "  (F)"
		"fish": return "Câu cá  (F)"
		"pile", "big":
			var w := Life.stone_wait(life, sp, now)
			return ("Đã nhặt hòn này" if w == INF else "Sỏi mọc lại sau %ds" % ceili(w)) if w > 0 else ("Nhặt đá quan  (F)" if sp.kind == "big" else "Nhặt sỏi  (F)")
		"plough", "transplant", "dance":
			var w := Jobs.work_wait(D, life, sp, now)
			return "Nghỉ tay · %ds" % ceili(w) if w > 0 else "%s · %d xu  (F)" % [D.WORK[sp.kind].name, D.WORK[sp.kind].xu]
		"ride": return "Cưỡi trâu  (F)"
		"paper": return ("Còn báo chưa giao" if life.route else "Nhận báo đi giao") + "  (F)"
		"catch": return "Bắt cá bằng tay  (F)"
		"rent", "build":
			match Jobs.house_at(D, life, sp.kind, now):
				"yours": return "Nhà của bạn  (F)"
				"building": return "Nhà đang xây · %ds" % ceili(Jobs.build_left(D, life, now))
				"other": return "Bạn đã có nhà"
			return ("Thuê nhà · %d xu" % D.RENT if sp.kind == "rent" else "Xây nhà · %d xu" % D.BUILD) + "  (F)"
	return str(D.SPOT_NAME.get(sp.kind, sp.kind))


func do_act() -> void:
	if not view.act.is_empty():
		if view.act.at.has("tree"): view.let_go()
		return
	if _target.is_empty(): return
	if view.walk.me.air != null: _due = true; return
	var D: Dictionary = view.data
	if _target.has("stand"):
		view.sit(""); return
	if _target.has("home"):
		home_panel(); return
	if _target.has("dismount"):
		view.set_riding(false); view.folk.say("me", "Cảm ơn trâu nhé.", 2); return
	if _target.has("use"):
		var P: Dictionary = _target.use; var U: Dictionary = D.REACT.USES[P.kind]
		if U.has("say"): view.folk.say("me", U.say, 2)
		if P.kind == "bell": view.ring(P)
		elif U.has("sound"): prefs.sfx(U.sound, 0.6)
		if U.has("act"): _do(U.act, {"x": view.pos.x, "z": view.pos.z, "rot": atan2(P.x - view.pos.x, P.z - view.pos.z)}, "Đang làm")
		if U.has("sit"): view.sit(U.sit, P, U)
		return
	if _target.has("tree"):
		var tree: Dictionary = _target.tree
		view.start_act("climb", {"tree": tree, "x": tree.x, "z": tree.z, "rot": atan2(tree.x - view.pos.x, tree.z - view.pos.z)}, func():
			var f := _fruit(tree)
			if f.is_empty(): view.folk.say("me", "Trên này thấy cả làng luôn!" if tree.kind == "dua" else "Ngồi trên này mát ghê!", 3); return
			var r := Jobs.pick_fruit(life, f, Life.now()); view.folk.say("me", "Hái được 2 trái xoài chín!" if r.ok else r.reason, 3); _save())
		return
	if _target.has("house"):
		var r := Jobs.deliver(life, _target.house.id)
		if r.ok:
			view.folk.say("me", "Giao xong cả vòng! +5 xu" if r.finished else "Giao báo xong nhà này, +2 xu", 3); prefs.sfx("page", 0.5)
		_send(); _save(); return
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
			_send()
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
	_told[n.id] = _told.get(n.id, -1) + 1; view.folk.say(n.id, lines[_told[n.id] % lines.size()], 5) # one after the other
	if n.get("game"):
		after("talk", 1.2, func(): play_game.emit(n.game))
	if n.get("shop"):
		bag(n)


# --- panels --------------------------------------------------------------------------------------
func _open(title: String) -> void:
	_opened = view.pos; panel.clear(); list.add_child(Style.label(title, 24)); panel.visible = true


func _row(text: String, button := "", on := Callable()) -> void:
	var r := HBoxContainer.new(); r.add_child(Style.label(text))
	if button != "": r.add_child(Style.button(button, on))
	list.add_child(r)


func _close_button() -> void:
	panel.foot.add_child(Style.button("Đóng", func(): panel.visible = false, true))


## The bag, opened beside someone (or no one). Walk off and it closes, as every panel here.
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
		list.add_child(Style.label("Chợ của Cô Lan", 22))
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
		_line("%s%s" % ["✓ " if g.have >= g.need else "", g.text], "%d/%d · %d xu" % [g.have, g.need, view.data.GOAL_XU])
	_row("Xong cả ba được thêm %d xu. Mai có việc mới." % view.data.GOAL_XU)
	list.add_child(Style.label("Việc làng", 24))
	for row in Todo.list(view.data): _line(row[0], row[1])
	_close_button()


func _line(what: String, more: String) -> void: list.add_child(Style.label(what, 19)); var l := Style.label(more, 17); l.modulate.a = 0.75; list.add_child(l)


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
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; buttons.append(b); list.add_child(b)
	_close_button()


## Catching fish by hand: stop the needle in the green part, which is where the rules say a fish is caught.
var _swing := 0.0
func catch_panel() -> void:
	_open("Bắt cá bằng tay"); _row("Cá lượn qua lượn lại. Bấm Chụp! khi kim nằm ở vùng xanh, đúng giữa là cá lóc.")
	_needle = Control.new(); _needle.custom_minimum_size = Vector2(200, 40); _needle.draw.connect(func(): Style.swing(_needle, _swing, view.data.CATCH_ZONE)); list.add_child(_needle)
	var grab := Style.button("Chụp!", func():
		var r := Jobs.grab_fish(view.data, life, _swing)
		view.folk.say("me", ("Chụp được %s!" % view.data.ITEMS[r.item].name.to_lower()) if r.ok else r.reason, 3); prefs.sfx("drop", 0.5)
		if r.ok: goal("fish")
		_save(); panel.visible = false, true)
	grab.custom_minimum_size.y = 64; list.add_child(grab)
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
