extends Node3D
## The villagers: who they are, where their day takes them, what they say. And your own body, which the view moves.
const Avatar := preload("res://scripts/ui/avatar.gd")
const Look := preload("res://scripts/village/people_look.gd")
const World := preload("res://scripts/village/world.gd")
const Door := preload("res://scripts/village/door.gd")
const Extras := preload("res://scripts/village/extras.gd")
const RUN_CLIP_SPEED := 2.0 # metres a second the run clip covers at 1x
var npcs: Array = []
var me: Node3D
var t := 0.0
var world: World; var door: Door; var data: Dictionary; var _paint: ShaderMaterial


func _init(village: World, doors: Door, d: Dictionary, paint: ShaderMaterial) -> void: world = village; door = doors; data = d; _paint = paint; me = _you(); _villagers()


## now: the village's clock; out: you are outdoors, so the villagers are there to be seen.
func tick(now: float, dt: float, pos: Vector3, reach: float, out: bool) -> void:
	t = now
	for e in npcs:
		if not out: break # in a room the village is not there
		var q := _npc_at(e.n)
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
			if not e.has("tag"): e.tag = _label(e.body, 2.35, 44)
			var far: bool = Vector2(q.x - pos.x, q.z - pos.z).length() > 16
			var bub = e.body.get_meta("bubble") if e.body.has_meta("bubble") else null
			e.tag.visible = not far and not (bub and bub.visible)
			var tag_text: String = ("Đang %s · %ds" % [e.n.activity.name, ceili(act.left)]) if act.busy else "%s rảnh, lại nói chuyện" % e.n.name
			if e.tag.visible and e.tag.text != tag_text: e.tag.text = tag_text # a new text rebuilds the label: only when it changes
	for who in [me] + npcs.map(func(x): return x.body):
		if who.has_meta("bubble"):
			var b: Label3D = who.get_meta("bubble")
			if b.visible and t > float(b.get_meta("until", 0.0)): b.visible = false


## A soft round shade under everybody, so nobody seems to float (the PC build's sun does it there).
var _blob_mat := StandardMaterial3D.new()
func _blob(body: Node3D) -> void:
	if world.full: return
	if _blob_mat.albedo_texture == null:
		var g := GradientTexture2D.new(); g.width = 64; g.height = 64; g.fill = GradientTexture2D.FILL_RADIAL; g.fill_from = Vector2(0.5, 0.5); g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new(); g.gradient.offsets = [0.0, 0.45, 1.0]; g.gradient.colors = [Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)]
		_blob_mat.albedo_texture = g; _blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.albedo_color = Color(0.13, 0.16, 0.05, 0.42)
	var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1.25, 1.25); m.mesh = q; m.material_override = _blob_mat
	m.position.y = 0.07; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; body.add_child(m)


## You, in the look made in the creator (Nhân vật).
func _you() -> Node3D:
	var body := Look.person(Avatar.load_saved(), 3.0, _paint); _blob(body)
	var ring := TorusMesh.new(); ring.inner_radius = 0.66; ring.outer_radius = 0.74; ring.rings = 32; ring.ring_segments = 6 # which one is you
	var o := world.group([[world.shape(ring, "#ffd54a"), Transform3D(Basis.from_scale(Vector3(1, 0.4, 1)), Vector3(0, 0.05, 0))]]); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.name = "ring"; body.add_child(o)
	return body


func _villagers() -> void:
	for i in data.NPCS.size():
		var n: Dictionary = data.NPCS[i]
		var body := Look.person(n.look, 3.0 * n.look.get("scale", 1.0), _paint)
		add_child(body); _blob(body)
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


## Busy villagers finish their work first (the web build's activity()): busy for a while, then free.
func activity(n: Dictionary) -> Dictionary:
	var a = n.get("activity")
	if not a is Dictionary:
		return {"busy": false, "left": 0.0}
	var c := fmod(t + float(a.get("offset", 0)), float(a.busy + a.free))
	return {"busy": true, "left": a.busy - c} if c < a.busy else {"busy": false, "left": 0.0}


## Moving villagers only move while busy; on their break they stop where they are (as on the web).
func _work_time(n: Dictionary) -> float:
	var a = n.get("activity")
	if not a is Dictionary:
		return t
	var cyc: float = a.busy + a.free; var k := t + float(a.get("offset", 0)); var c := floorf(k / cyc)
	return c * a.busy + minf(k - c * cyc, a.busy)


func _npc_at(n: Dictionary) -> Vector3:
	var m: Dictionary = n.move; var w := _work_time(n)
	match m.type:
		"line":
			var len := Vector2(m.bx - m.ax, m.bz - m.az).length()
			var k := fmod(w * m.speed, len * 2.0); var u := k / len if k < len else 2.0 - k / len
			return Vector3(lerp(float(m.ax), float(m.bx), u), 0, lerp(float(m.az), float(m.bz), u))
		"loop":
			var a: float = w * m.speed / m.r
			return Vector3(m.cx + cos(a) * m.r, 0, m.cz + sin(a) * m.r)
	return Vector3(m.x, 0, m.z)


func _label(parent: Node3D, y: float, size := 46) -> Label3D:
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true
	l.font = preload("res://scripts/ui/style.gd").font(800); l.font_size = size; l.outline_size = 14; l.modulate = Color("#3b2412"); l.outline_modulate = Color("#fff8e1")
	l.width = 520; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.position.y = y; l.pixel_size = 0.0055
	parent.add_child(l)
	return l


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
