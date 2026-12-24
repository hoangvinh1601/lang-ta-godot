extends RefCounted
## What the ground is, once: planks, banks, water, beds and paddies (PATCHES, SOIL) and the floors you stand on (FLOORS), all
## from village.json, the web build's src/game/village.js. You walk, wade, swim, trample and hear by it, so there is no water you can walk on.
var data: Dictionary
var _stands: Array # everything with a floor


func _init(village: Dictionary) -> void: data = village; _stands = (data.PROPS + data.SPOTS).filter(func(p): return data.FLOORS.has(p.kind))


## A place in a thing's own frame: x along its front, y out of its door.
static func own(P: Dictionary, x: float, z: float) -> Vector2:
	var c := cos(P.get("rot", 0.0)); var s := sin(P.get("rot", 0.0)); return Vector2((x - P.x) * c - (z - P.z) * s, (x - P.x) * s + (z - P.z) * c)


## Height of the floor there: houses, steps, the bridge, the stage, the piers; NAN when you stand on the ground itself.
func floor_at(x: float, z: float) -> float: var f := floor_of(x, z); return NAN if f.is_empty() else f[1]


## The same with what it belongs to: [kind, height], or [].
func floor_of(x: float, z: float) -> Array:
	for P in _stands:
		if absf(x - P.x) > 9.0 or absf(z - P.z) > 9.0: continue
		var q := own(P, x, z)
		for f in data.FLOORS[P.kind]:
			if q.x < f[0] or q.x > f[1] or q.y < f[2] or q.y > f[3]: continue
			return [P.kind, f[4] if f.size() < 6 else lerpf(f[4], f[5], (q.x - f[0]) / (f[1] - f[0]) if f[6] == "x" else (q.y - f[2]) / (f[3] - f[2]))]
	return []


func _patch(x: float, z: float) -> Dictionary:
	for p: Dictionary in data.PATCHES:
		if p.has("r"):
			if Vector2(x - p.x, z - p.z).length() < p.r: return p
			continue
		var m: float = p.hw + p.hd
		if absf(x - p.x) > m or absf(z - p.z) > m: continue
		var q := own(p, x, z) if p.get("rot") else Vector2(x - p.x, z - p.z)
		if absf(q.x) < p.hw and absf(q.y) < p.hd: return p
	return {}


## The patch your feet are on, or {}: not when a floor carries you over it. swim: you are in the water already, so what stands
## over it does not carry you: you go under the bridge, not up on it.
func soil(x: float, z: float, swim := false) -> Dictionary: return _patch(x, z) if swim or floor_of(x, z).is_empty() else {}


## How high your feet are, everywhere; lower down when you dive under a floor.
func y(x: float, z: float, swim := false) -> float:
	var f := floor_at(x, z)
	if not is_nan(f) and not swim: return f
	var p := _patch(x, z); return (0.0 if p.is_empty() else float(p.get("y", data.SOIL[p.kind].y))) - (0.0 if is_nan(f) else 0.75)


## Your own house stands: from now on it has a floor like the others.
func settle(P: Dictionary) -> void: _stands.append(P)


## The middle of a tree's trunk at a height (TREES).
static func trunk(tree: Dictionary, up: float) -> Vector2:
	var L: Array = tree.lean; var i := 1
	while i < L.size() - 1 and L[i][0] * tree.k < up: i += 1
	var a: Array = L[i - 1]; var b: Array = L[i]; var f := clampf((up / tree.k - a[0]) / (b[0] - a[0]), 0.0, 1.0); var d: Vector2 = Vector2(lerpf(a[1], b[1], f), lerpf(a[2], b[2], f)) * tree.k
	return Vector2(tree.x + d.x * cos(tree.rot) + d.y * sin(tree.rot), tree.z - d.x * sin(tree.rot) + d.y * cos(tree.rot))


## The tree you could climb from here, or {}.
func tree_near(x: float, z: float) -> Dictionary:
	for t: Dictionary in data.TREES:
		if Vector2(t.x - x, t.z - z).length() < t.r + 1.7: return t
	return {}
