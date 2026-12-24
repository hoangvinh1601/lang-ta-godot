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
## away: who has left their place, to cheer at a game.
func tick(now: float, dt: float, pos: Vector3, reach: float, out: bool, away := []) -> void:
	t = now; var seen := 0
	for e in npcs:
		if not out: break # in a room the village is not there
		var q := Walk.npc_at(e.n, t); var act := activity(e.n); var walking := Walk.moving(e.n, t); var to_you := Vector2(pos.x - q.x, pos.z - q.y)
		e.body.position = Vector3(q.x, door.ground(q.x, q.y), q.y)
		var does: Dictionary = _doing.get(e.n.id, {}); if does and (t >= does.until or walking and (e.n.get("buffalo") or e.n.get("bicycle"))): does = {}
		var turn := atan2(to_you.x, to_you.y) - q.z if does or not walking and not act.busy and to_you.length() < 6.0 else 0.0 # at rest, they turn to you
		var whole: bool = e.n.get("paper", false) or e.n.get("fishing", false); e.body.rotation.y = q.z + (turn if whole else 0.0) # what they hold goes with them; what stands by them (a pot on its stones, a bicycle, the baskets) stays
		e.body.visible = to_you.length() < reach and not e.n.id in away # the map is large
		if not e.body.visible: e.tag_on = false; continue
		if _shades: _shades.set_instance_transform(seen, Transform3D(Basis(), e.body.position + Vector3(0, 0.07, 0))); seen += 1
		e.extras.tick(t, act.busy and not does) # what is in the hands is put down meanwhile
		var aside := sin((t - does.from) / 0.8 * PI) * 0.45 if does.get("act") == "dodge" and not e.n.get("paper", false) else 0.0; var man: Node3D = e.body.get_child(0); man.rotation.y = 0.0 if whole else turn
		var sn := sin(man.rotation.y); var cs := cos(man.rotation.y); man.position.x = aside * (0.5 * cs - sn); man.position.z = -aside * (0.5 * sn + cs) # away from you
		if e.ap:
			var want: String = _npc_move(e.n, walking, act.busy) if does.is_empty() or e.n.get("paper", false) else "jump" if does.act == "dodge" else does.act; var sp := float(e.n.move.get("speed", 1.0))
			Look.play(e.ap, want, 0.25, clampf(sp / {"run": RUN_CLIP_SPEED, "walk": 0.5, "carry": 0.56}[want], 0.7, 3.0) if walking and want in ["run", "walk", "carry"] else 1.0)
		if e.n.get("activity") is Dictionary: # a small tag: busy for how long, or free to talk
			if not e.has("tag"): e.tag = _label(e.body, 2.35, 44, 330) # no wider than the air around a person
			var far := to_you.length() > 16
			var bub = e.body.get_meta("bubble") if e.body.has_meta("bubble") else null
			e.tag_on = tags and out and not far and not (bub and bub.visible)
			var tag_text: String = ("Đang %s · %ds" % [e.n.activity.name, ceili(act.left)]) if act.busy else "%s rảnh" % e.n.name
			if e.tag_on and e.tag.text != tag_text: e.tag.text = tag_text # a new text rebuilds the label: only when it changes
	if _shades: _shades.visible_instance_count = seen
	for who in _speakers():
		if who.has_meta("bubble"):
			var b: Label3D = who.get_meta("bubble")
			if b.visible and t > float(b.get_meta("until", 0.0)): b.visible = false


# --- what somebody does for a moment because of you (moments.gd): a move of the body, or a step out of your way ---
var _doing := {}
func gesture(id: String, act: String, secs := 2.0) -> void: _doing[id] = {"act": act, "from": t, "until": t + (0.8 if act == "dodge" else secs)}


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


var _shades: MultiMesh
func _villagers() -> void:
	_shades = Clay.blobs(data.NPCS.size(), self)
	for i in data.NPCS.size():
		var n: Dictionary = data.NPCS[i]
		var body := Look.person(n.look, 3.0 * n.look.get("scale", 1.0), _paint)
		add_child(body)
		var e := {"n": n, "body": body, "ap": Look.player_of(body), "extras": Extras.new(n, body, world, _paint)}
		e.extras.seat = data.REACT.USES.bench.top
		if e.ap:
			e.ap.play("idle" if n.move.type == "still" else "walk"); e.ap.seek(randf() * 1.0, true)
		npcs.append(e)


func activity(n: Dictionary) -> Dictionary: return Walk.activity(n, t)


const SPOKEN := 26 # the light edge round what is said: wide enough to be a patch behind the words
static func _label(parent: Node3D, y: float, size := 46, width := 520) -> Label3D:
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.font = preload("res://scripts/render/style.gd").font(800); l.font_size = size; l.outline_size = 14; l.modulate = Color("#3b2412"); l.outline_modulate = Color("#fff8e1")
	l.width = width; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.position.y = y; l.pixel_size = 0.0055
	parent.add_child(l)
	return l


## After the camera has moved: a name shows only whole, clear of the window's edges, of what lies on it (the buttons, the
## map) and of the names already there; what somebody says slides back into the window instead.
func fit_words(cam: Camera3D, window: Vector2, covered: Array) -> void:
	var taken := covered.duplicate()
	for who in _speakers():
		if not who.has_meta("bubble") or not who.get_meta("bubble").visible: continue
		if who.has_meta("call"): who.position = cam.project_position(Vector2(0.0 if cam.to_local(who.get_meta("call")).x < 0.0 else window.x, window.y * 0.33), 8.0)
		slide(cam, window, who.get_meta("bubble"), covered); taken.append(_on_screen(cam, window, who.get_meta("bubble"))) # words before names
	for e in npcs:
		if not e.has("tag"): continue
		var r := _on_screen(cam, window, e.tag); e.tag.visible = e.tag_on and r.has_area() and Rect2(Vector2.ZERO, window).encloses(r) and not taken.any(func(c): return c.intersects(r))
		if e.tag.visible: taken.append(r.grow(20))


## What somebody says keeps the size of reading however near or far the camera is, and slides back into the window from its sides
## and from under what lies on it at the top (covered).
static func slide(cam: Camera3D, window: Vector2, b: Label3D, covered := []) -> void:
	var r := _on_screen(cam, window, b); if not r.has_area(): return
	var k := r.size.x / b.get_aabb().size.x # window pixels to a metre there
	var least := maxf(15.0, minf(window.y, window.x * 1.2) * 0.028); var fit := clampf(b.font_size * 0.0055 * k, least, maxf(least, window.y * 0.04)) / (b.font_size * k)
	if absf(fit / b.pixel_size - 1.0) > 0.08: b.pixel_size = fit; return # in place on the next frame, with its new size
	k *= b.pixel_size; var at := r.position - Vector2(b.offset.x, -b.offset.y) * k; var to := Vector2(clampf(at.x, 8.0, maxf(8.0, window.x - r.size.x - 8.0)), maxf(at.y, 8.0))
	for c: Rect2 in covered: if c.position.y < window.y * 0.3 and to.x + r.size.x > c.position.x and to.x < c.end.x: to.y = maxf(to.y, c.end.y + 6.0)
	var push := Vector2(to.x - at.x, at.y - to.y) / k
	if push.distance_to(b.offset) > 6.0 or (push == Vector2.ZERO and b.offset != Vector2.ZERO): b.offset = push # moving it rebuilds the words: only when it matters


## Where a line of words is in the window; empty when it is behind you.
static func _on_screen(cam: Camera3D, window: Vector2, l: Label3D) -> Rect2:
	var at := l.global_position; if cam.is_position_behind(at): return Rect2()
	var a := l.get_aabb(); var k := window.y / (2.0 * tan(deg_to_rad(cam.fov) / 2) * maxf(0.1, -cam.to_local(at).z)); var p := cam.unproject_position(at)
	return Rect2(p.x + a.position.x * k, p.y - a.end.y * k, a.size.x * k, a.size.y * k)


func _speakers() -> Array: return [me] + npcs.map(func(x): return x.body) + _voices.values()


## Show a line over a villager (by id) or over the player ("me") for some seconds.
func say(id: String, text: String, secs := 4.0) -> void:
	if id == "me": _speak(me, text, secs, 2.75)
	for e in npcs: if e.n.id == id: _speak(e.body, text, secs, 2.75)


## Words of somebody you do not see (indoors, an animal, the loudspeaker), at a place. key: whose; it has one line at a time.
var _voices := {}
## call: from out of the picture: the words stay at its edge, on that side (fit_words).
func voice(key: String, at: Vector3, text: String, secs: float, call := false) -> void:
	if not _voices.has(key): _voices[key] = Node3D.new(); add_child(_voices[key])
	_voices[key].position = at; _speak(_voices[key], text, secs, 0.0); _voices[key].set_meta("call", at if call else null)


func _speak(who: Node3D, text: String, secs: float, y: float) -> void:
	if not who.has_meta("bubble"): who.set_meta("bubble", _label(who, y)); who.get_meta("bubble").outline_size = SPOKEN
	var b: Label3D = who.get_meta("bubble"); b.text = text; b.visible = true; b.set_meta("until", t + secs)


## What each villager's body does (same as the web build's npcMove): walk, carry a pole, fish, kneel at the wheel, chat…
func _npc_move(n: Dictionary, walking: bool, busy: bool) -> String:
	if n.get("bicycle"): return "sit" if busy else "idle"
	if walking: return "carry" if n.get("carryPole") else ("push" if n.get("buffalo") else ("run" if float(n.move.get("speed", 1.0)) > 2.0 else "walk"))
	if n.get("paper"): return "sit"
	if n.get("fishing") or n.get("kite"): return "fish"
	if n.get("craft"): return ("kneel-work" if n.craft == "pottery" else "interact-right") if busy else "idle"
	if n.get("cooking"): return "interact-right" if busy else "idle"
	if n.get("singing") or n.get("shop"): return "talk"
	return "fold-arms" if n.get("look", {}).get("old") else "idle"
