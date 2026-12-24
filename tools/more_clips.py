# Adds the moves that no motion library had, keyed by hand, to a rigged .glb: cheering, clapping, scolding, beating a drum, climbing.
# Run on both files, so that chibi_build.py makes the same villagers again (only numpy is needed; run again after a change):
#   python tools/more_clips.py tools/clips/clips.glb assets/models/rig/chibi.glb      then copy chibi.glb to the web build
import sys, json, struct, math
import numpy as np

def quat(axis, deg): a = math.radians(deg) / 2; q = np.zeros(4); q[axis] = math.sin(a); q[3] = math.cos(a); return q
def mul(a, b): ax, ay, az, aw = a; bx, by, bz, bw = b; return np.array([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz])
inv = lambda q: q * [-1, -1, -1, 1]
def from_matrix(m):
    w = math.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    if w > 1e-4: return np.array([(m[2, 1] - m[1, 2]) / (4 * w), (m[0, 2] - m[2, 0]) / (4 * w), (m[1, 0] - m[0, 1]) / (4 * w), w])
    i = int(np.argmax(np.diag(m))); j, k = (i + 1) % 3, (i + 2) % 3; q = np.zeros(4); q[i] = math.sqrt(max(0, 1 + m[i, i] - m[j, j] - m[k, k])) / 2; q[j] = (m[j, i] + m[i, j]) / (4 * q[i]); q[k] = (m[k, i] + m[i, k]) / (4 * q[i]); q[3] = (m[k, j] - m[j, k]) / (4 * q[i]); return q

def swing(side, to): to = to / np.linalg.norm(to); c = np.cross([side, 0, 0], to); q = np.array([*c, 1 + side * to[0]]); return q / np.linalg.norm(q)  # from straight out sideways to where the arrow points

# A pose. Body bones: a turn in degrees about the body's own axes (x: its left, y: up, z: ahead). Arms: the way each part
# points, as an arrow (left arm; the right one mirrors it). 'up': how far the hips rise, in body heights.
def arms(upper, fore, upper_r=None, fore_r=None):
    m = lambda v: (-v[0], v[1], v[2], 1); w = lambda v: (*v, 1)
    return {'upperarm.L': w(upper), 'forearm.L': w(fore), 'upperarm.R': m(upper_r or upper), 'forearm.R': m(fore_r or fore)}
def legs(bend): return {'thigh.L': (-bend, 0, 3), 'thigh.R': (-bend, 0, -3), 'shin.L': (bend * 1.7, 0, 0), 'shin.R': (bend * 1.7, 0, 0), 'foot.L': (-bend * 0.7, 0, 0), 'foot.R': (-bend * 0.7, 0, 0)}
def cheer(k, tilt): u = (0.62 + 0.25 * k, 0.8 - 0.35 * k, 0.15); return {**arms(u, (0.35 + 0.2 * k, 0.95, 0.1)), **legs(26 * k), 'spine': (4 * k, 0, tilt), 'head': (-10, 0, -tilt), 'up': 0.075 - 0.105 * k}
def clap(k): return {**arms((0.42 - 0.24 * k, -0.5, 0.78), (0.42 - 1.0 * k, 0.55, 0.75)), **legs(6 * k), 'spine': (3 * k, 0, 0), 'head': (-4 + 5 * k, 0, 0), 'up': -0.008 * k}
def scold(w, n): return {**arms((0.85, -0.5, -0.15), (-0.5, -0.65, 0.45), (0.45, -0.05, 0.9), (0.28 * w - 0.1, 0.95, 0.3)), 'spine': (9 + 3 * n, 0, 0), 'head': (4 * n, -5 * w, 0), **legs(3)}
def drum(k): up, dn = (0.05, 0.75, 0.65), (-0.1, -0.45, 0.9); mix = lambda t: tuple(a + (b - a) * t for a, b in zip(up, dn)); return {**arms((0.4, -0.65, 0.6), mix(k), None, mix(1 - k)), 'spine': (5, 6 - 12 * k, 0), 'head': (3, 0, 0), **legs(8)}
def climb(k):  # hugging a trunk: one arm reaches up while the knee on that side draws up under it
    hi, lo = ((0.35, 0.72, 0.6), (-0.3, 0.45, 0.84)), ((0.5, -0.05, 0.86), (-0.42, 0.1, 0.9)); mix = lambda t: [tuple(a + (b - a) * t for a, b in zip(u, v)) for u, v in zip(lo, hi)]; (lu, lf), (ru, rf) = mix(k), mix(1 - k)
    leg = lambda s, t: {f'thigh.{s}': (-48 - 34 * t, 0, 24 if s == 'L' else -24), f'shin.{s}': (62 + 26 * t, 0, 0), f'foot.{s}': (-18, 0, 0)}
    return {**arms(lu, lf, ru, rf), **leg('L', k), **leg('R', 1 - k), 'spine': (5, 0, 5 - 10 * k), 'head': (-12, 0, 0)}
CLIPS = {
    'climb': (0.9, [climb(0), climb(1)]),
    'cheer': (0.8, [cheer(1, -5), cheer(0, 0), cheer(1, 5), cheer(0, 0)]),
    'clap': (0.46, [clap(0), clap(1)]),
    'scold': (1.1, [scold(-1, 0), scold(1, 1), scold(-1, 0), scold(1, 1)]),
    'drum': (0.7, [drum(0), drum(1)]),
}

def add(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); data = bytearray(b[28 + n:28 + n + struct.unpack('<I', b[20 + n:24 + n])[0]])
    def read(i):
        A = j['accessors'][i]; V = j['bufferViews'][A['bufferView']]; w = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[A['type']]; at = V.get('byteOffset', 0) + A.get('byteOffset', 0); return np.frombuffer(bytes(data[at:at + A['count'] * w * 4]), np.float32).reshape(-1, w)
    def write(a, kind):
        a = np.asarray(a, np.float32)
        while len(data) % 4: data.append(0)
        j['bufferViews'].append({'buffer': 0, 'byteOffset': len(data), 'byteLength': a.nbytes}); data.extend(a.tobytes()); A = {'bufferView': len(j['bufferViews']) - 1, 'componentType': 5126, 'count': len(a), 'type': kind}
        if kind == 'SCALAR': A.update(min=[float(a.min())], max=[float(a.max())])
        j['accessors'].append(A); return len(j['accessors']) - 1
    skin = j['skins'][0]; bones = skin['joints']; name = {i: j['nodes'][i]['name'] for i in bones}; parent = {c: i for i in bones for c in j['nodes'][i].get('children', [])}
    binds = read(skin['inverseBindMatrices']); rest = {}; tall = None
    for i, m in zip(bones, binds): M = np.linalg.inv(m.reshape(4, 4).T.astype(float)); rest[i] = (from_matrix(M[:3, :3] / np.linalg.norm(M[:3, :3], axis=0)), M[:3, 3])
    hips = next(i for i in bones if name[i] == 'hips'); height = rest[next(i for i in bones if name[i] == 'head')][1][1] / 0.565
    old = {a['name']: a for a in j['animations']}; j['animations'] = [a for a in j['animations'] if a['name'] not in CLIPS]
    for clip, (secs, keys) in CLIPS.items():
        steps = 4 * len(keys); T = write(np.arange(steps + 1)[:, None] * secs / steps, 'SCALAR'); turns = {i: [] for i in bones}; lift = []
        for f in range(steps + 1):
            a, b2 = keys[(f // 4) % len(keys)], keys[(f // 4 + 1) % len(keys)]; k = (1 - math.cos(math.pi * (f % 4) / 4)) / 2; world = {}
            for i in bones:
                p, r = parent.get(i), rest[i][0]; e = [np.array(q.get(name[i], (0, 0, 0)), float) for q in (a, b2)]; e = e[0] * (1 - k) + e[1] * k
                if len(e) == 4: world[i] = mul(swing(1 if name[i][-1] == 'L' else -1, e[:3]), r)
                else: world[i] = mul(mul(mul(world[p], inv(rest[p][0])) if p in world else np.array([0, 0, 0, 1.0]), mul(quat(0, e[0]), mul(quat(1, e[1]), quat(2, e[2])))), r)
                q = mul(inv(world[p]), world[i]) if p in world else world[i]
                if turns[i] and np.dot(turns[i][-1], q) < 0: q = -q
                turns[i].append(q / np.linalg.norm(q))
            lift.append(rest[hips][1] + [0, (a.get('up', 0) * (1 - k) + b2.get('up', 0) * k) * height, 0])
        S, C = [], []
        for i in bones: S.append({'input': T, 'interpolation': 'LINEAR', 'output': write(turns[i], 'VEC4')}); C.append({'sampler': len(S) - 1, 'target': {'node': i, 'path': 'rotation'}})
        S.append({'input': T, 'interpolation': 'LINEAR', 'output': write(lift, 'VEC3')}); C.append({'sampler': len(S) - 1, 'target': {'node': hips, 'path': 'translation'}})
        j['animations'].append({'name': clip, 'samplers': S, 'channels': C})
    # what the replaced moves used is left out of the file again
    used = {}
    for m in j.get('meshes', []):
        for p in m['primitives']:
            for k in p['attributes']: used.setdefault(p['attributes'][k], []).append((p['attributes'], k))
            if 'indices' in p: used.setdefault(p['indices'], []).append((p, 'indices'))
    used.setdefault(skin['inverseBindMatrices'], []).append((skin, 'inverseBindMatrices'))
    for a in j['animations']:
        for s in a['samplers']:
            for k in ('input', 'output'): used.setdefault(s[k], []).append((s, k))
    acc, views, out = [], [], bytearray()
    for i in sorted(used):
        A = dict(j['accessors'][i]); V = dict(j['bufferViews'][A['bufferView']]); size = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}[A['componentType']] * {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[A['type']]; at = V.get('byteOffset', 0) + A.pop('byteOffset', 0)
        assert not V.get('byteStride') or V['byteStride'] == size
        while len(out) % 4: out.append(0)
        V.update(byteOffset=len(out), byteLength=A['count'] * size); out.extend(data[at:at + A['count'] * size]); views.append(V); A['bufferView'] = len(views) - 1; acc.append(A)
        for d, k in used[i]: d[k] = len(acc) - 1
    j['accessors'], j['bufferViews'] = acc, views
    while len(out) % 4: out.append(0)
    j['buffers'] = [{'byteLength': len(out)}]; head = json.dumps(j, separators=(',', ':')).encode(); head += b' ' * (-len(head) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(head) + len(out)) + struct.pack('<I4s', len(head), b'JSON') + head + struct.pack('<I4s', len(out), b'BIN\0') + bytes(out)); print(path, len(b), '->', 28 + len(head) + len(out), sorted(a['name'] for a in j['animations']))
for f in sys.argv[1:]: add(f)
