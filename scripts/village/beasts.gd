extends Node3D
## The animals that go about by themselves: Tũn's dog and the ducks on the pond (their rules: game/react.gd).
const React := preload("res://scripts/game/react.gd")
const Walk := preload("res://scripts/game/walk.gd")
const World := preload("res://scripts/village/world.gd")
const Door := preload("res://scripts/village/door.gd")
const Extras := preload("res://scripts/village/extras.gd")
var react: React; var door: Door
var dog := {"x": 0.0, "z": 0.0, "face": 0.0, "speed": 0.0}
var _master: Dictionary; var _pet: Node3D; var _ap: AnimationPlayer
var _ducks: Array = []; var _pond: Dictionary


func _init(world: World, doors: Door, data: Dictionary, rules: React, paint: ShaderMaterial) -> void:
	react = rules; door = doors; _pond = rules.pond(); _master = data.NPCS.filter(func(n): return n.get("dogChase", false))[0]
	_pet = load("res://assets/models/animals/cho.glb").instantiate(); _pet.scale = Vector3.ONE * 0.25; add_child(_pet) # Quaternius Shiba Inu (CC0), about 4 m nose to tail as made
	_ap = _pet.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ["Gallop", "Idle", "Walk"]: _ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	for mi: MeshInstance3D in _pet.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count(): mi.set_surface_override_material(k, Extras._hide(paint, "#" + (mi.mesh.surface_get_material(k) as BaseMaterial3D).albedo_color.to_html(false)))
	for d in world.head.moving.ducks: var o := world.piece(int(d.m)); o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(o); _ducks.append({"i": int(d.i), "x": d.x, "z": d.z, "face": float(d.i), "node": o})
	var at := _heel(0.0); dog.x = at.x; dog.z = at.y


## Where the dog trots: a step behind its master and to the side.
func _heel(t: float) -> Vector2: var q := Walk.npc_at(_master, t); var c := cos(q.z); var s := sin(q.z); return Vector2(q.x - 1.4 * (c + s), q.y - 1.4 * (c - s))


## you: where you are; reach: how far people and animals are drawn; race: you run; wet: nobody can run along with you. Returns who has something to say: [[kind, where], …]
func tick(t: float, dt: float, you: Vector3, reach: float, race: bool, wet: bool) -> Array:
	var out := []; var at := Vector2(you.x, you.z)
	if react.dog(dog, _heel(t), at, race, wet, t, dt): out.append(["dog", Vector3(dog.x, 0, dog.z)])
	_pet.position = Vector3(dog.x, door.ground(dog.x, dog.z), dog.z); _pet.rotation.y = dog.face; _pet.visible = Vector2(dog.x, dog.z).distance_to(at) < reach
	var want := "Gallop" if dog.speed > 2.2 else "Walk" if dog.speed > 0.2 else "Idle"; if _ap.current_animation != want: _ap.play(want, 0.25)
	var near := Vector2(_pond.x, _pond.z).distance_to(at) < reach + 5.0
	for d in _ducks:
		if near and react.duck(d, _pond, at, t, dt): out.append(["duck", Vector3(d.x, 0, d.z)])
		d.node.position = Vector3(d.x, 0.05 + sin(t * 2.0 + d.i) * 0.02, d.z); d.node.rotation.y = d.face; d.node.visible = near
	return out
