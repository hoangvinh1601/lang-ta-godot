extends RefCounted
## What you do with your body at a place: where it stands and how it turns, second by second (the same sums as the web
## build's src/game/acts.js; the numbers, ACTS, come with village.json).

## at: the place {x, z, rot}, rot being where you face; t: seconds since the start. Returns {x, z, face, up}.
static func pose(A: Dictionary, at: Dictionary, t: float) -> Dictionary:
	var s := sin(at.rot); var c := cos(at.rot); var f := [float(A.get("out", 0.0)), 0.0, 0.0]; var up := 0.0
	if A.has("loop"): f = furrow(A, t * A.speed)
	elif A.has("speed"): f[0] += A.speed * t
	if A.has("up"): up = A.up * minf(1.0, minf(t / 1.1, maxf(0.0, (A.seconds - t) / 0.9)))
	return {"x": at.x + s * f[0] + c * f[1], "z": at.z + c * f[0] - s * f[1], "face": at.rot + f[2], "up": up}


## How fast it takes you along just now, for the camera, in m/s.
static func pace(A: Dictionary, at: Dictionary, t: float) -> Vector3:
	var a := pose(A, at, t); var b := pose(A, at, t + 0.2); return Vector3(b.x - a.x, b.up - a.up, b.z - a.z) * 5.0


## A place d metres along the furrows: straight, a half circle to the left, straight back, and round again.
static func furrow(A: Dictionary, d: float) -> Array:
	var length: float = A.loop[0]; var r: float = A.loop[1]; var half := length + PI * r; var k := fmod(d, 2.0 * half)
	var back := k >= half; var e := k - half if back else k; var a := maxf(0.0, e - length) / r
	var along := e if e < length else length + sin(a) * r; var side := 0.0 if e < length else r - cos(a) * r
	return [A.out + length - along, 2.0 * r - side, PI + a] if back else [A.out + along, side, a]
