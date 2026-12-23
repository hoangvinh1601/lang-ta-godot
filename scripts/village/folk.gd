extends Node3D
## The villagers: who they are, where their day takes them, what they say. And your own body, which the view moves.
const Avatar := preload("res://scripts/game/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Clay := preload("res://scripts/render/clay.gd")
const World := preload("res://scripts/village/world.gd")
const Walk := preload("res://scripts/game/walk.gd")
const Door := preload("res://scripts/village/door.gd")
const Extras := preload("res://scripts/village/extras.gd")
const RUN_CLIP_SPEED := 2.0 # metres a second the run clip covers at 1x
var npcs: Array = []
var me: Node3D
var look := {}
var t := 0.0
var tags := true ## words over busy villagers: not while the title is up
var world: World; var door: Door; var data: Dictionary; var _paint: ShaderMaterial


func _init(village: World, doors: Door, d: Dictionary, paint: ShaderMaterial) -> void: world = village; door = doors; data = d; _paint = paint; dress(Avatar.load_saved()); _villagers()


## now: the village's clock; out: you are outdoors, so the villagers are there to be seen.
func tick(now: float, dt: float, pos: Vector3, reach: float, out: bool) -> void:
	t = now
	for e in npcs:
		if not out: break # in a room the village is not there
		var at := Walk.npc_pos(e.n, t); var q := Vector3(at.x, 0, at.y)
		var dq: Vector3 = q - e.body.position
		var walking := dq.length() > 0.001
		if walking:
			e.body.rotation.y = atan2(dq.x, dq.z)
		elif e.n.move.type == "still" and e.n.move.has("face"):
			e.body.rotation.y = e.n.move.face
		e.body.position = Vector3(q.x, door.ground(q.x, q.z), q.z)
		var act := activity(e.n); e.body.visible = Vector2(q.x - pos.x, q.z - pos.z).length() < reach # the map is large
		if e.has("dog"): e.dog.visible = e.body.visible
		if not e.body.visible: continue
		e.extras.tick(t, act.busy)
		if e.has("dog"): # runs a step behind and to the side of Tũn, galloping while he runs
			var dp: Vector3 = e.body.position + e.body.basis * Vector3(-1.2, 0, -1.2)
			var dd: Vector3 = dp - e.dog.position
			if dd.length() > 0.01: e.dog.rotation.y = lerp_angle(e.dog.rotation.y, atan2(dd.x, dd.z), minf(1.0, dt * 8))
			e.dog.position = Vector3(dp.x, door.ground(dp.x, dp.z), dp.z)
			var dw := "Gallop" if walking else "Idle"
			if e.dog_ap.current_animation != dw: e.dog_ap.play(dw, 0.25)
		if e.ap:
			var want := _npc_move(e.n, walking, act.busy)
			if e.ap.current_animation != want and e.ap.has_animation(want): e.ap.play(want, 0.25)
			var sp := float(e.n.move.get("speed", 1.0))
			e.ap.speed_scale = clampf(sp / {"run": RUN_CLIP_SPEED, "walk": 0.5, "carry": 0.56}[want], 0.7, 3.0) if walking and want in ["run", "walk", "carry"] else 1.0
		if e.n.get("activity") is Dictionary: # a small tag: busy for how long, or free to talk
			if not e.has("tag"): e.tag = _label(e.body, 2.35, 44, 330) # no wider than the air around a person
			var far: bool = Vector2(q.x - pos.x, q.z - pos.z).length() > 16
			var bub = e.body.get_meta("bubble") if e.body.has_meta("bubble") else null
			e.tag_on = tags and out and not far and not (bub and bub.visible)
			var tag_text: String = ("Đang %s · %ds" % [e.n.activity.name, ceili(act.left)]) if act.busy else "%s rảnh" % e.n.name
			if e.tag_on and e.tag.text != tag_text: e.tag.text = tag_text # a new text rebuilds the label: only when it changes
	for who in [me] + npcs.map(func(x): return x.body):
		if who.has_meta("bubble"):
			var b: Label3D = who.get_meta("bubble")
			if b.visible and t > float(b.get_meta("until", 0.0)): b.visible = false


## Where these villagers are, by their ids.
func standing(ids: Array) -> Array: return npcs.filter(func(e): return e.n.id in ids).map(func(e): return e.body.position)


## You, in the look made in the creator (Nhân vật).
func dress(now: Dictionary) -> void:
	if me: me.queue_free()
	look = now; me = _you()


func _you() -> Node3D:
	var body := Look.person(look, 3.0, _paint); var mark := Node3D.new(); mark.name = "mark"; body.add_child(mark); Clay.blob(mark) # what lies on the ground under you
	var ring := TorusMesh.new(); ring.inner_radius = 0.66; ring.outer_radius = 0.74; ring.rings = 32; ring.ring_segments = 6 # which one is you
	var o := world.group([[world.shape(ring, "#ffd54a"), Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), Vector3(0, 0.05, 0))]]); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.name = "ring"; mark.add_child(o)
	return body


func _villagers() -> void:
	for i in data.NPCS.size():
		var n: Dictionary = data.NPCS[i]
		var body := Look.person(n.look, 3.0 * n.look.get("scale", 1.0), _paint)
		add_child(body); Clay.blob(body)
		var e := {"n": n, "body": body, "ap": Look.player_of(body), "last": Vector3.ZERO, "extras": Extras.new(n, body, world, _paint)}
		if e.ap:
			e.ap.play("idle" if n.move.type == "still" else "walk"); e.ap.seek(randf() * 1.0, true)
		if n.get("dogChase", false): # Tũn's dog: Quaternius Shiba Inu (CC0) with real walk, gallop and idle cycles
			var d: Node3D = load("res://assets/models/animals/cho.glb").instantiate()
			d.scale = Vector3.ONE * 0.25; add_child(d) # the model is about 4 m nose to tail
			e.dog = d; e.dog_ap = d.find_children("*", "AnimationPlayer", true, false)[0]
			for a in ["Gallop", "Idle", "Walk"]: e.dog_ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			for mi: MeshInstance3D in d.find_children("*", "MeshInstance3D", true, false):
				for k in mi.mesh.get_surface_count(): mi.set_surface_override_material(k, Extras._hide(_paint, "#" + (mi.mesh.surface_get_material(k) as BaseMaterial3D).albedo_color.to_html(false)))
		npcs.append(e)


func activity(n: Dictionary) -> Dictionary: return Walk.activity(n, t)


func _label(parent: Node3D, y: float, size := 46, width := 520) -> Label3D:
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.font = preload("res://scripts/render/style.gd").font(800); l.font_size = size; l.outline_size = 14; l.modulate = Color("#3b2412"); l.outline_modulate = Color("#fff8e1")
	l.width = width; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.position.y = y; l.pixel_size = 0.0055
	parent.add_child(l)
	return l


## After the camera has moved: a name shows only whole, clear of the window's edges, of what lies on it (the buttons, the
## map) and of the names already there; what somebody says slides back into the window instead.
func fit_words(cam: Camera3D, window: Vector2, covered: Array) -> void:
	var taken := covered.duplicate()
	for e in npcs:
		if not e.has("tag"): continue
		var r := _on_screen(cam, window, e.tag); e.tag.visible = e.tag_on and r.has_area() and Rect2(Vector2.ZERO, window).encloses(r) and not taken.any(func(c): return c.intersects(r))
		if e.tag.visible: taken.append(r.grow(20))
	for who in [me] + npcs.map(func(x): return x.body):
		if not who.has_meta("bubble") or not who.get_meta("bubble").visible: continue
		var b: Label3D = who.get_meta("bubble"); var r := _on_screen(cam, window, b); if not r.has_area(): continue
		var x := r.position.x - b.offset.x * b.pixel_size * r.size.x / b.get_aabb().size.x; var to := clampf(x, 8.0, maxf(8.0, window.x - r.size.x - 8.0))
		var push := (to - x) * b.get_aabb().size.x / r.size.x / b.pixel_size
		if absf(push - b.offset.x) > 6.0 or (push == 0.0 and b.offset.x != 0.0): b.offset.x = push # moving it rebuilds the words: only when it matters


## Where a line of words is in the window; empty when it is behind you.
func _on_screen(cam: Camera3D, window: Vector2, l: Label3D) -> Rect2:
	var at := l.global_position; if cam.is_position_behind(at): return Rect2()
	var a := l.get_aabb(); var k := window.y / (2.0 * tan(deg_to_rad(cam.fov) / 2) * maxf(0.1, -cam.to_local(at).z)); var p := cam.unproject_position(at)
	return Rect2(p.x + a.position.x * k, p.y - a.end.y * k, a.size.x * k, a.size.y * k)


## Show a line over a villager (by id) or over the player ("me") for some seconds.
func say(id: String, text: String, secs := 4.0) -> void:
	var who: Node3D = me if id == "me" else null
	for e in npcs:
		if e.n.id == id: who = e.body
	if who == null:
		return
	if not who.has_meta("bubble"):
		who.set_meta("bubble", _label(who, 2.75))
	var b: Label3D = who.get_meta("bubble"); b.text = text; b.visible = true
	b.set_meta("until", t + secs)


## What each villager's body does (same as the web build's npcMove): walk, carry a pole, fish, kneel at the wheel, chat…
func _npc_move(n: Dictionary, walking: bool, busy: bool) -> String:
	if n.get("bicycle"): return "sit"
	if walking: return "carry" if n.get("carryPole") else ("push" if n.get("buffalo") else ("run" if float(n.move.get("speed", 1.0)) > 2.0 else "walk"))
	if n.get("paper"): return "sit"
	if n.get("fishing") or n.get("kite"): return "fish"
	if n.get("craft"): return ("kneel-work" if n.craft == "pottery" else "interact-right") if busy else "idle"
	if n.get("cooking"): return "interact-right" if busy else "idle"
	if n.get("singing") or n.get("shop"): return "talk"
	return "fold-arms" if n.get("look", {}).get("old") else "idle"
