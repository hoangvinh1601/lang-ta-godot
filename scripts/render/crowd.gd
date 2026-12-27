extends Node3D
## The people round a game: villagers who have come over from their places to cheer (game/playground.gd says who, where, and at what).
const Clay := preload("res://scripts/render/clay.gd")
const Look := preload("res://scripts/village/people_look.gd")
const Extras := preload("res://scripts/village/extras.gd")
const Bubble := preload("res://scripts/render/bubble.gd")
const Modes := preload("res://scripts/core/modes.gd")
var ids: Array # who they are, the last one at the drum
var _village: Node3D; var _rows: Array; var _seats: Array; var _drum: Array; var _to: Vector2; var _fans: Array = []
var _t := 0.0; var _strokes := 0; var _next := -1.0; var _rest: Dictionary
var _words := Bubble.new(); var _from := Vector3.ZERO; var _until := 0.0; var _quiet := 0.0 # one of them shouts at a time


## village: village_view.gd; stands: {seats, drum} in metres from where this node is; to: the point they watch.
func _init(village: Node3D, who: Array, stands: Dictionary, to := Vector2.ZERO) -> void:
	name = "crowd"; _village = village; ids = who; _seats = stands.seats; _drum = stands.drum; _to = to; _rows = village.data.PLAYGROUND.CHEERS; _rest = _row("rest")
	Bubble.sheet(self).add_child(_words)


func _row(what: String) -> Dictionary:
	for r in _rows: if r.on == what: return r
	return {}


func _sfx(kind: String, loud: float) -> void: if _village.prefs: _village.prefs.sfx(kind, loud)


## One comes at a time, the drummer first and not before the game stands, so a game never stops for it.
func _come() -> void:
	var i := _seats.size() if _fans.is_empty() else _fans.size() - 1; var beats := i == _seats.size(); var at: Array = _drum if beats else _seats[i]; var team := 0 if beats else 1 if i < _seats.size() / 2 else 2
	var n: Dictionary = _village.data.NPCS.filter(func(q): return q.id == (ids[-1] if beats else ids[i]))[0]
	var c := Look.person(n.look, 3.0 * n.look.get("scale", 1.0), Clay.mat()); Clay.blob(c); c.position = Vector3(at[0], 0, at[1]); c.rotation.y = atan2(_to.x - at[0], _to.y - at[1]); add_child(c)
	var held := "trong" if beats else "" if i % 2 else "co-xanh" if team == 1 else "co-do"
	if held != "": for o in Extras.hold(held, c, _village.world): for m in [o] + o.find_children("*", "MeshInstance3D", true, false): if m is MeshInstance3D: m.material_override = Clay.mat() # the village's own clay has the village's shadows
	_fans.append({"c": c, "ap": Look.player_of(c), "i": i, "beats": beats, "team": team, "act": "", "from": 0.0, "until": 0.0, "idle": _t + 1.0 + fmod(i * 1.7, 5.0), "met": 0.0})


## Something they have seen (playground.gd watch); loud: everybody hears it, whoever spoke just now.
func cheer(what: String, team: int) -> void:
	var row := _row(what); if row.is_empty() or _fans.is_empty(): return
	_strokes = maxi(_strokes, int(row.get("drum", 0))); if row.has("sound"): _sfx(row.sound, 0.5)
	var them := _fans.filter(func(f): return not f.beats and (row.side == "all" or team == 0 or f.team == team))
	for f in them: f.act = row.act; f.from = _t + f.i % 4 * 0.09; f.until = _t + row.secs + f.i % 3 * 0.2
	if not them.is_empty() and row.has("say"): _shout(them.pick_random().c, row.say.pick_random().replace("{đội}", Modes.TEAM_NAMES.get(team, "")), what == "won")


## Where they stand, in the village.
func standing() -> Array: return _fans.filter(func(f): return f.c.visible).map(func(f): return f.c.global_position)


## You come by: who stands there has a word for you. at: where you are, in this node's own metres.
func greet(at: Vector2) -> void:
	for f in _fans:
		if f.beats or _t < f.met or Vector2(f.c.position.x, f.c.position.z).distance_to(at) > 1.9: continue
		var row := _row("visit"); f.met = _t + 14.0; f.act = row.act; f.from = _t; f.until = _t + row.secs; _shout(f.c, row.say.pick_random(), false); return


func _shout(who: Node3D, text: String, loud: bool) -> void:
	if not loud and _t < _quiet: return
	_quiet = _t + 3.2; _until = _t + 2.4; _words.tell(text); _from = who.position + Vector3(0, 2.6, 0)


## most: how many the machine can show; cam: the camera, so that their words stay inside the window, below its lines at the top and beside the result at the right (top, right: what they take).
func tick(dt: float, most: int, cam: Camera3D, top := 0.0, right := 0.0) -> void:
	var stands := _t > 0.0; _t += dt; if stands and _fans.size() < mini(most, _seats.size() + 1): _come()
	if _strokes > 0 and _t >= _next: _sfx("drum", 0.4); _strokes -= 1; _next = _t + 0.32
	for k in _fans.size():
		var f: Dictionary = _fans[k]; f.c.visible = k < most; if not f.c.visible: continue
		if f.beats: Look.play(f.ap, "drum" if _strokes > 0 or _t < _next else "idle"); continue
		if _t > f.until and _t > f.idle: f.act = _rest.act; f.from = _t; f.until = _t + _rest.secs; f.idle = _t + _rest.every + fmod(f.i * 1.3, 4.0)
		Look.play(f.ap, f.act if _t >= f.from and _t < f.until else "idle")
	_words.visible = false; if _t < _until: var w := get_viewport().get_visible_rect().size; _words.over(cam, to_global(_from), w - Vector2(right, 0), [Rect2(0, 0, w.x, top)])
