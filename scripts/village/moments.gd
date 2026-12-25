extends Node3D
## What the village does back to you, as you see and hear it: somebody answers, plants lie flat under your feet, what you bump
## into rocks, rings run out over the water, your hat and shirt wait on the bank. Who answers to what: game/react.gd.
const React := preload("res://scripts/game/react.gd")
const Walk := preload("res://scripts/game/walk.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Folk := preload("res://scripts/village/folk.gd")
const Door := preload("res://scripts/village/door.gd")
const World := preload("res://scripts/village/world.gd")
var data: Dictionary; var react: React; var folk: Folk; var door: Door; var world: World; var prefs: Node
var _pile := MeshInstance3D.new(); var _bank := Vector3.ZERO; var _wet := false # your clothes, and the last dry place you stood
var _rings: Array[MeshInstance3D] = []; var _ages: Array = []; var _next := 0.0; var _k := 0
var _knock := Vector3.ZERO; var _far := 0.0; var _at := -9.0
var home := func() -> Dictionary: return {} # your house: {P}
var _fell := false; var _chat := 3.0; var _loa := 8.0


func _init(village: World, doors: Door, d: Dictionary, rules: React, people: Folk, paint: ShaderMaterial, p: Node) -> void:
	world = village; door = doors; data = d; react = rules; folk = people; prefs = p
	_pile.material_override = paint; _pile.visible = false; add_child(_pile); dress(people.look)
	var ring := _ring()
	for i in 5: # each its own, as each is as faint as it is old
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var o := MeshInstance3D.new(); o.mesh = ring; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visible = false; add_child(o); _rings.append(o); _ages.append([9.0, 1.0])


static func _ring() -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array()
	for i in 28:
		var a := TAU * i / 28.0; var b := TAU * (i + 1) / 28.0; var o := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
		for q in [o[0], o[1], o[0] * 0.86, o[1], o[1] * 0.86, o[0] * 0.86]: v.append(q); n.append(Vector3.UP)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m


func _sfx(kind: String, loud: float) -> void: if prefs: prefs.sfx(kind, loud)


## You have a new look: what you take off for a swim is made with it.
func dress(look: Dictionary) -> void:
	_wet = false; _pile.visible = false; _pile.mesh = Look.clothes(look); var swim := look.duplicate(); swim.swim = true; Look.wear(folk.me, swim); Look.wear(folk.me, look)


## Something happened to you, or because of you: whoever answers says so and does so. more: whose bed it is; only: this villager.
func happen(what: String, me: Dictionary, t: float, more := -1, only := "") -> void:
	for a in react.answer(what, me.x, me.z, t, more, only):
		if a.has("id"):
			folk.gesture(a.id, a.act)
			if a.say == "": continue
		var at: Vector3; var who := "Chủ nhà"
		if a.has("id"): var n: Dictionary = data.NPCS.filter(func(q): return q.id == a.id)[0]; var q := Walk.npc_pos(n, t); at = Vector3(q.x, 2.9, q.y); who = n.name
		else: var P: Dictionary = data.PROPS[a.house]; var r: float = P.get("rot", 0.0); at = Vector3(P.x + sin(r) * 2.5, 2.6, P.z + cos(r) * 2.5)
		if not _in_view(at): folk.voice("goi", at, "%s: %s" % [who, a.say], 3.0, true) # somebody behind you is heard all the same, and named
		elif a.has("id"): folk.say(a.id, a.say, 3.0)
		else: folk.voice("nha", at, a.say, 3.0, true)


func _in_view(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or door.room >= 0: return true
	var p := cam.unproject_position(at) / get_viewport().get_visible_rect().size; return not cam.is_position_behind(at) and absf(p.x - 0.5) < 0.55 and p.y < 1.0


func heard(kind: String, at: Vector3) -> void:
	var A: Dictionary = data.REACT.ANIMALS[kind]; _sfx(A.sound, 0.5)
	if A.has("say"): folk.voice("vat", at + Vector3(0, 1.5, 0), A.say, 1.6)


## One look at you, walking about (walk.gd me): what has just happened.
func live(me: Dictionary, t: float) -> void:
	for e in react.happened(me, door.earth, t):
		match e[0]:
			"swim": _sfx("splash", 0.7); splash(me.x, me.z); happen("swim", me, t)
			"wade":
				if _fell: _sfx("splash", 0.7); splash(me.x, me.z)
				happen("wade", me, t)
			"hop":
				_sfx("drop", 0.2); _fell = true; happen("hop", me, t)
				for s in data.SPOTS: if s.kind == "ride" and Vector2(s.x - 1.6 - me.x, s.z - me.z).length() < data.REACT.ANIMALS.buffalo.startle: heard("buffalo", Vector3(s.x - 1.6, 0, s.z))
			"land": _sfx("step", 0.5); _fell = false; happen("land", me, t)
			"thing":
				var T = data.REACT.THINGS.get(e[1].get("kind", "")); if T: _sfx(T.sound, 0.45); _knock = Vector3(e[1].x, e[1].z, e[1].get("r", 1.0) + 1.6); _far = T.shake; _at = t
			"near", "bump": happen(e[0], me, t, -1, e[1])
			_: happen("plot" if e[0] == "bed" and e[1] >= 0 and home.call().get("P") == data.PROPS[e[1]] else e[0], me, t, int(e[1])) # the bed of the house you live in is your own
	if react.tread(me, door.earth.y(me.x, me.z), t): _sfx("rustle", 0.35)


func splash(x: float, z: float) -> void: for k in [0.9, 1.5, 2.1]: _from(x, z, k)


func _from(x: float, z: float, wide: float) -> void: var o := _rings[_k % 5]; _ages[_k % 5] = [0.0, wide]; o.position = Vector3(x, 0.08, z); o.visible = true; _k += 1


## Each frame outdoors: your clothes on or off, the rings, the ground under your feet, the thing that still rocks. down: you stand on the ground.
func show_you(me: Dictionary, face: float, t: float, dt: float, going: bool, down: bool) -> void:
	if me.swim != _wet:
		_wet = me.swim; var l := folk.look.duplicate(); if _wet: l.swim = true
		Look.wear(folk.me, l); _pile.visible = _wet and _pile.mesh != null; if _wet: _pile.position = Vector3(_bank.x, door.ground(_bank.x, _bank.z), _bank.z)
	if not me.swim and not me.wade and me.air == null and down: _bank = Vector3(me.x - sin(face) * 0.5, 0, me.z - cos(face) * 0.5)
	if (me.swim or me.wade) and down and t > _next: _next = t + (0.32 if going else 1.1); _from(me.x, me.z, 0.8 if going else 1.1)
	for i in 5:
		if not _rings[i].visible: continue
		_ages[i][0] += dt; var f: float = _ages[i][0] / 1.2; _rings[i].visible = f < 1.0; _rings[i].scale = Vector3.ONE * (0.35 + f * 1.1) * _ages[i][1]; _rings[i].material_override.albedo_color = Color(1, 1, 1, 0.7 * maxf(0.0, 1.0 - f))
	var feet := PackedVector4Array([Vector4(me.x, me.z, door.ground(me.x, me.z), 0.55 if down and me.air == null and not me.swim else 0.0)]) # the grass you stand in gives way and stands up behind you
	for i in react.trod.size(): var q: Dictionary = react.trod[i]; feet.append(Vector4(q.x, q.z, q.y, react.flatness(i, t)))
	var n := feet.size(); feet.resize(25); world.clay.set_shader_parameter("feet", feet); world.clay.set_shader_parameter("steps", n)
	world.clay.set_shader_parameter("knock", Vector4(_knock.x, _knock.y, _knock.z, _far * maxf(0.0, 1.0 - (t - _at) / 0.7)))


## Villagers chat on their own and the loa xã makes announcements, so the village feels alive.
func chatter(me: Dictionary, t: float) -> void:
	var you := Vector2(me.x, me.z)
	if folk.talking(): _chat = maxf(_chat, t + 1.0); _loa = maxf(_loa, t + 1.0); return # one voice at a time
	if t > _chat:
		var near: Array = data.NPCS.filter(func(n): return Walk.npc_pos(n, t).distance_to(you) < 30.0); _chat = t + data.REACT.TALK.pause[0] + randf() * data.REACT.TALK.pause[1]
		if not near.is_empty(): var n: Dictionary = near.pick_random(); var line := react.chat(n, t); if line != "": folk.say(n.id, line, 3.5); return
	if t > _loa and Vector2(data.LOA.x, data.LOA.z).distance_to(you) < 45.0: folk.voice("loa", Vector3(data.LOA.x, 6.6, data.LOA.z), data.ANNOUNCEMENTS.pick_random(), 6.0); _loa = t + 22.0
