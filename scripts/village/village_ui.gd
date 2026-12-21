extends Control
## The village HUD: xu, the action button (E), bag and market, today's goals, talking to villagers.
## Same rules as the web build's village screen, on the shared life save (scripts/village/life.gd).

const Life := preload("res://scripts/village/life.gd")
const Style := preload("res://scripts/ui/style.gd")

signal play_game(game: String)

var view: Node3D
var prefs: Node
var life := {}
var xu: Label
var act: Button
var panel: PanelContainer
var list: VBoxContainer
var _target := {}
var _fishing := false
var _tick := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	life = Life.load_life(view.data)
	var bar := HBoxContainer.new(); bar.set_anchors_preset(Control.PRESET_TOP_RIGHT); bar.position = Vector2(-470, 12); add_child(bar)
	bar.add_child(Style.button("Túi đồ", bag)); bar.add_child(Style.button("Việc làng", jobs))
	xu = Style.chip(); bar.add_child(xu)
	act = Style.button("", do_act, true); act.visible = false
	act.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); act.position = Vector2(-300, -110); act.custom_minimum_size = Vector2(260, 64); add_child(act)
	panel = PanelContainer.new(); panel.visible = false; panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 0); panel.position = Vector2(-210, -250); add_child(panel)
	var sc := ScrollContainer.new(); sc.custom_minimum_size = Vector2(400, 440); panel.add_child(sc)
	list = VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sc.add_child(list)
	_save()


func _save() -> void:
	Life.save(life)
	if xu.text != "%d xu" % life.xu and xu.text != "":
		prefs.sfx("coin", 0.6)
	xu.text = "%d xu" % life.xu


func goal(kind: String, by := 1) -> void:
	var r := Life.progress(view.data, life, kind, by)
	if r.xu:
		get_tree().create_timer(1.5).timeout.connect(func(): view.say("me", r.line, 4.0))
		_save()


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E and act.visible:
		do_act()


func _process(dt: float) -> void:
	_target = view.near()
	act.visible = not _target.is_empty() and not _fishing
	if act.visible:
		act.text = _label(_target)
	_tick -= dt
	if _tick <= 0.0: # the garden and pebble piles change with the clock
		_tick = 1.0
		var now := Life.now()
		for sp in view.data.SPOTS:
			if sp.kind == "plot":
				var st := Life.plot_state(view.data, life, sp.id, now)
				var k: float = 0.0 if st.stage == "empty" else (1.0 if st.stage == "ripe" else 1.0 - st.left / view.data.CROPS[st.seed].seconds)
				view.show_plot(sp.id, st.get("seed", ""), k)
			elif sp.kind in ["pile", "big"] and view.pile_nodes.has(sp.id):
				view.pile_nodes[sp.id].visible = Life.stone_wait(life, sp, now) == 0.0


func _label(t: Dictionary) -> String:
	if t.has("npc"):
		var n: Dictionary = t.npc.n
		return ("Đợi %s" if view.activity(n).busy else "Nói chuyện với %s") % n.name + "  (E)"
	var sp: Dictionary = t.spot; var now := Life.now()
	match sp.kind:
		"plot":
			var st := Life.plot_state(view.data, life, sp.id, now)
			return {"empty": "Trồng rau", "growing": "Rau đang lớn · %ds" % ceili(st.get("left", 0)), "ripe": "Thu hoạch"}[st.stage] + "  (E)"
		"fish": return "Câu cá  (E)"
		"pile", "big":
			var w := Life.stone_wait(life, sp, now)
			return ("Đã nhặt hòn này" if w == INF else "Sỏi mọc lại sau %ds" % ceili(w)) if w > 0 else ("Nhặt đá quan  (E)" if sp.kind == "big" else "Nhặt sỏi  (E)")
	return "%s · sắp có" % view.data.SPOT_NAME.get(sp.kind, sp.kind)


func do_act() -> void:
	if _target.is_empty():
		return
	if _target.has("npc"):
		talk(_target.npc.n); return
	var sp: Dictionary = _target.spot; var now := Life.now()
	match sp.kind:
		"plot":
			var st := Life.plot_state(view.data, life, sp.id, now)
			if st.stage == "ripe":
				var r := Life.harvest(view.data, life, sp.id, now)
				if r.ok: view.say("me", "Thu được %d %s!" % [r.n, view.data.ITEMS[r.item].name.to_lower()], 3); goal("harvest")
			elif st.stage == "empty":
				var seed := "hat-bi" if life.bag.has("hat-bi") else "hat-rau"
				var r := Life.plant(view.data, life, sp.id, seed, now)
				view.say("me", "Đã gieo %s, đợi rau lớn nhé." % view.data.ITEMS[seed].name.to_lower() if r.ok else r.reason, 3)
			_save(); _tick = 0.0
		"fish":
			_fishing = true; view.say("me", "Thả câu…", 2.5); prefs.sfx("drop", 0.4)
			get_tree().create_timer(2.5).timeout.connect(func():
				_fishing = false; var r := Life.fish(life)
				view.say("me", ("Câu được %s!" % view.data.ITEMS[r.item].name.to_lower()) if r.ok else r.reason, 3)
				if r.ok: goal("fish")
				_save())
		"pile", "big":
			var had := Life.has_oaq_set(view.data, life); var r := Life.pick_stones(life, sp, now)
			view.say("me", ("Nhặt được %d %s!" % [r.n, view.data.ITEMS[r.item].name.to_lower()]) if r.ok else r.reason, 3)
			if r.ok and r.item == "soi": goal("stones", r.n)
			if r.ok and not had and Life.has_oaq_set(view.data, life):
				life.xu += 10; get_tree().create_timer(3.2).timeout.connect(func(): view.say("me", "Có bộ sỏi riêng rồi, được thưởng 10 xu!", 3))
			_save(); _tick = 0.0
		_:
			view.say("me", "Việc này sắp có trên bản Godot, bản web đã chơi được.", 3)


## Busy villagers finish their work first; game players invite you; Cô Lan opens her stall.
func talk(n: Dictionary) -> void:
	var a: Dictionary = view.activity(n)
	if a.busy:
		view.say(n.id, "%s (còn %d giây)" % [n.get("wait", "Đợi chút nha"), ceili(a.left)], 3); return
	goal("talk")
	var lines: Array = n.get("lines", ["Chào cháu!"])
	view.say(n.id, lines[randi() % lines.size()], 5)
	if n.get("game"):
		var g: String = n.game
		get_tree().create_timer(1.2).timeout.connect(func(): play_game.emit(g))
	if n.get("shop"):
		bag()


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


func bag() -> void:
	var D: Dictionary = view.data; var near: Dictionary = _target.get("npc", {}).get("n", {})
	var market: bool = near.get("shop", false); var friend: Dictionary = near if not near.is_empty() and not market and not view.activity(near).busy else {}
	_open("Túi đồ · %d xu" % life.xu)
	if life.bag.is_empty(): _row("Túi đang trống.")
	for k in life.bag:
		var it: Dictionary = D.ITEMS[k]
		if market and not it.get("keep", false): _row("%s × %d" % [it.name, life.bag[k]], "Bán %d xu" % it.price, func(): Life.sell(D, life, k); _save(); bag())
		elif not friend.is_empty() and not it.get("keep", false): _row("%s × %d" % [it.name, life.bag[k]], "Tặng %s" % friend.name, func():
			var r := Life.gift(D, life, friend.id, k)
			if r.ok: goal("gift"); view.say(friend.id, "Cảm ơn cháu nhiều! Cho cháu 5 xu mua bánh nè." if r.back else "Ôi quý quá, cảm ơn cháu nha!", 3.5)
			_save(); bag())
		else: _row("%s × %d" % [it.name, life.bag[k]])
	if market:
		var h := Label.new(); h.text = "Chợ của Cô Lan"; list.add_child(h)
		for k in D.SHOP:
			if D.ITEMS[k].has("decor"): continue # house decor comes with houses on this build
			_row(D.ITEMS[k].name, "Mua %d xu" % D.ITEMS[k].price, func():
				var r := Life.buy(D, life, k)
				if not r.ok: view.say("me", r.reason, 2)
				_save(); bag())
	else:
		_row("Lại gần Cô Lan ở chợ để mua bán, lại gần dân làng để tặng quà.")
	_close_button()


func jobs() -> void:
	_open("Việc hôm nay")
	for g in Life.goals(view.data, life):
		_row("%s%s · %d/%d" % ["✓ " if g.have >= g.need else "", g.text, g.have, g.need])
	_row("Xong cả ba được thêm 5 xu. Mai có việc mới.")
	var h := Label.new(); h.text = "Việc làng"; h.add_theme_font_size_override("font_size", 22); list.add_child(h)
	for row in [["Nói chuyện với dân làng", "Lại gần ai đó rồi bấm E. Người đang bận phải đợi xong việc."],
			["Chơi Caro, Ô ăn quan, Cờ gánh", "Tí Lém ở sân đình, Bà Năm dưới gốc đa, Ông Tư ở sân đình."],
			["Nhặt sỏi, đá quan", "Các đống sỏi có vòng vàng gần Bà Năm và bờ sông. Đủ bộ riêng được thưởng 10 xu."],
			["Trồng rau, thu hoạch", "Vườn rau cạnh nhà Bà Ba. Hạt giống mua ở chợ Cô Lan."],
			["Câu cá", "Bến câu bên sông và bờ ao chùa."],
			["Bán, mua, tặng quà", "Túi đồ: bán và mua ở chợ Cô Lan, tặng quà cho người đang đứng gần."]]:
		_row("%s: %s" % row)
	_close_button()
