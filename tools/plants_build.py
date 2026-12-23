# Grow the village's plants: one family of clean, smooth low-poly shapes for both builds. No pictures, no outlines, one
# matte material: every colour is in the vertices, so hundreds of plants draw in a few calls.
# Sizes are made for the camera (about 6 m up behind you): what is tall carries its leaves above it or is a thin stem,
# what is low stays below it. Usage: python3 tools/plants_build.py <web repo>/assets/models/cay/cay.glb   (pip: numpy scikit-image),
# then its tools/export-world.mjs, which puts the plants into world.bin for this build.
import sys, json, struct, math
import numpy as np
from skimage.measure import marching_cubes
TAU = math.tau
V = lambda *a: np.array(a, float)
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)
def hexc(h): # '#rrggbb' -> linear light, as glTF wants
    c = np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)

LOW = 0 # 1: the light version of a plant, for further off: fewer sides, whole leaves, fewer single sprigs. 2: the rough one, for far away
class Mesh:
    def __init__(s): s.p, s.n, s.c, s.i = [], [], [], []
    def add(s, p, n, c, i, sway=0.0): # sway: how far the wind moves each point (0 still .. 1); it travels as the colour's alpha
        b = sum(len(x) for x in s.p); p = np.asarray(p, float); c = np.asarray(c, float)
        if c.shape[-1] == 3: c = np.concatenate([np.broadcast_to(c, p.shape), np.broadcast_to(np.asarray(sway, float).reshape(-1, 1), (len(p), 1))], 1)
        s.p.append(p); s.n.append(np.asarray(n, float)); s.c.append(c); s.i.append(np.asarray(i, int).reshape(-1, 3) + b)
    def put(s, o, at=(0, 0, 0), turn=0.0, k=1.0): # another plant inside this one
        p, n, c, i = o.arrays(); co, si = math.cos(turn), math.sin(turn); R = np.array([[co, 0, si], [0, 1, 0], [-si, 0, co]])
        s.add(p @ R.T * k + V(*at), n @ R.T, c, i)
    def arrays(s): return np.vstack(s.p), np.vstack(s.n), np.vstack(s.c), np.vstack(s.i)

# ---- building blocks ----
def tube(m, path, rad, col, sides=8, cap=True): # col: one colour, or one per ring
    path = np.asarray(path, float)
    if LOW and len(path) > (4, 4, 2)[LOW]: keep = np.unique(np.linspace(0, len(path) - 1, (4, 4, 3)[LOW]).round().astype(int)); path, rad = path[keep], np.asarray(rad)[keep]; col = np.asarray(col)[keep] if np.ndim(col) == 2 else col
    if LOW: sides, cap = min(sides, 5 if LOW == 1 else 3), False
    k = len(path); T = np.gradient(path, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    ref = V(0, 0, 1) if abs(T[0][2]) < 0.9 else V(1, 0, 0); P, N, C = [], [], []
    col = np.broadcast_to(np.asarray(col, float), (k, 3))
    for j in range(k):
        a = unit(np.cross(T[j], ref)); b = np.cross(a, T[j]); ang = np.arange(sides) * TAU / sides
        d = np.cos(ang)[:, None] * a + np.sin(ang)[:, None] * b
        P.append(path[j] + d * rad[j]); N.append(d); C.append(np.repeat(col[j][None], sides, 0))
    I = [[(j * sides + q, (j + 1) * sides + q, j * sides + (q + 1) % sides), (j * sides + (q + 1) % sides, (j + 1) * sides + q, (j + 1) * sides + (q + 1) % sides)] for j in range(k - 1) for q in range(sides)]
    I = np.array(I).reshape(-1, 3)
    P, N, C = np.vstack(P), np.vstack(N), np.vstack(C)
    a, b, c = P[I[0]]; # face outwards
    if np.dot(np.cross(b - a, c - a), N[I[0][0]]) < 0: I = I[:, ::-1]
    m.add(P, N, C, I)
    if cap and rad[-1] > 0.02:
        r = P[-sides:]; ctr = path[-1]; I = [(sides, q, (q + 1) % sides) for q in range(sides)]; q = np.vstack([r, ctr])
        if np.dot(np.cross(q[0] - ctr, q[1] - ctr), T[-1]) < 0: I = [t[::-1] for t in I]
        m.add(q, np.repeat(T[-1][None], sides + 1, 0), col[-1], I)

def sheet(m, grid, col, up=0.55, under=None): # a leaf: grid rows x cols of points, seen from both sides, shaded softly
    G = np.asarray(grid, float); r, c = G.shape[:2]
    du = np.gradient(G, axis=0); dv = np.gradient(G, axis=1); N = np.cross(dv, du); N /= np.maximum(np.linalg.norm(N, axis=2), 1e-9)[..., None]
    if (N[..., 1]).sum() < 0: N = -N; flip = True
    else: flip = False
    P = G.reshape(-1, 3); Nt = N.reshape(-1, 3); C = np.broadcast_to(np.asarray(col, float), G.shape).reshape(-1, 3)
    soft = Nt * (1 - up) + V(0, 1, 0) * up; soft /= np.linalg.norm(soft, axis=1)[:, None]
    I = []
    for i in range(r - 1):
        for j in range(c - 1):
            a, b, d, e = i * c + j, i * c + j + 1, (i + 1) * c + j, (i + 1) * c + j + 1
            for t in ((a, d, b), (b, d, e)):
                if np.linalg.norm(np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])) > 1e-7: I.append(t)
    I = np.array(I); f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); wrong = np.einsum('ij,ij->i', f, Nt[I[:, 0]]) < 0
    I[wrong] = I[wrong][:, ::-1]
    sw = np.repeat(np.linspace(0, 1, r) ** 1.5, c) * min(1, np.linalg.norm(G[-1, 0] - G[0, 0])) * .8
    m.add(P, soft, C, I, sw)
    low = -Nt * 0.35 + V(0, 1, 0) * 0.45; low /= np.linalg.norm(low, axis=1)[:, None]
    m.add(P, low, C * 0.62 if under is None else under, I[:, ::-1], sw)

def arc(at, yaw, rise, length, droop, n): # a stem that leaves at an angle and bends down with its own weight
    P = [V(*at)]; a = rise; s = length / (n - 1); h = V(math.cos(yaw), 0, math.sin(yaw))
    for j in range(n - 1): P.append(P[-1] + (h * math.cos(a) + V(0, 1, 0) * math.sin(a)) * s); a -= droop / (n - 1)
    return np.array(P), V(-math.sin(yaw), 0, math.cos(yaw))

def crown(field, lo, hi, step, col, m, dark=0.5): # a smooth closed body from a distance field, shaded darker where it folds
    step *= (1, 1.75, 2.9)[LOW]
    lo, hi = V(*lo), V(*hi); n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * step for i in range(3)]; X = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    P, I, _, _ = marching_cubes(field(X).reshape(n), 0.0, spacing=(step,) * 3); P = P + lo
    e = 1e-3; g = lambda Q: np.stack([field(Q + d) - field(Q - d) for d in np.eye(3) * e], 1) / (2 * e)
    for _ in range(3): # exactly onto the shape
        G = g(P); P = P - G * (field(P) / np.maximum((G * G).sum(1), 1e-6))[:, None]
    N = g(P); N /= np.maximum(np.linalg.norm(N, axis=1), 1e-9)[:, None]
    # tiny faces out: join vertices closer than a third of a step
    key = np.round(P / (step * 0.45)).astype(int); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    P, N = P[first], N[first]; I = inv[I]; I = I[(I[:, 0] != I[:, 1]) & (I[:, 1] != I[:, 2]) & (I[:, 0] != I[:, 2])]
    f = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]); wrong = np.einsum('ij,ij->i', f, N[I[:, 0]]) < 0; I[wrong] = I[wrong][:, ::-1]
    fold = np.clip(field(P + N * step * 1.6) / (step * 1.6), 0, 1); y = (P[:, 1] - P[:, 1].min()) / np.ptp(P[:, 1])
    lo_c, mid, hi_c = (hexc(c) for c in col); t = np.clip(0.15 + 0.6 * y + 0.35 * (N[:, 1] * 0.5 + 0.5) - 0.1, 0, 1)
    C = np.where((t < 0.5)[:, None], mix(lo_c, mid, (t * 2)[:, None]), mix(mid, hi_c, (t * 2 - 1)[:, None])) * (dark + (1 - dark) * fold)[:, None]
    m.add(P, N, C, I, .22 * y if dark < .7 else 0); return P, N, C
def lobes(L, k): # smooth union of ellipsoids (centre, radii)
    def f(P):
        o = None
        for c, r in L:
            q = (P - c) / r; k0 = np.linalg.norm(q, axis=1); k1 = np.linalg.norm(q / r, axis=1); d = np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -min(r))
            if o is None: o = d
            else: h = np.maximum(k - np.abs(o - d), 0) / k; o = np.minimum(o, d) - h * h * k / 4
        return o
    return f
def sprigs(m, P, N, C, count, size, rng, gain=1.25, face=0.55): # single leaves standing off a crown: a leafy edge, not a balloon
    if LOW == 2: return
    if LOW: count, size = int(count * .3), size * 1.5
    pick = rng.choice(len(P), min(count, len(P)), replace=False)
    for q in pick:
        n = N[q]; t = unit(np.cross(n, rng.normal(size=3))); s = np.cross(n, t); d = unit(t * 1.0 + n * face); L = size * rng.uniform(0.75, 1.25)
        a = P[q] - n * size * 0.15; G = [[a, a, a], [a + d * L * 0.45 - s * L * 0.26, a + d * L * 0.5 + n * L * 0.06, a + d * L * 0.45 + s * L * 0.26], [a + d * L] * 3]
        G = np.array(G); I = np.array([(0, 3, 4), (0, 4, 5), (3, 6, 4), (4, 6, 5)]); p = G.reshape(-1, 3); c = np.clip(C[q] * gain, 0, 1)
        nn = np.repeat(unit(n + V(0, 0.4, 0))[None], 9, 0); m.add(p, nn, c, I, .3); m.add(p, nn, c * 0.8, I[:, ::-1], .3)

# ---- the plants ----
def dua(seed, h=7.6, lean=0.9): # coconut palm: a slim ringed trunk that leans, a crown well above the camera
    r = np.random.default_rng(seed); m = Mesh(); n = 13; t = np.linspace(0, 1, n)
    path = np.stack([lean * t ** 1.8, h * t, 0.12 * np.sin(t * 5)], 1); rad = 0.16 + 0.15 * np.exp(-t * 9) - 0.05 * t
    a, b = hexc('#9c7550'), hexc('#b78d62'); tube(m, path, rad * np.where(np.arange(n) % 2, 1.0, 1.10), [mix(a, b, j % 2) * (0.8 + 0.25 * t[j]) for j in range(n)], 8)
    top = path[-1]; k = 13
    for i in range(k):
        young = i >= k - 3; yaw = i * 2.399 + r.uniform(-.1, .1); L = r.uniform(2.5, 2.9) * (0.75 if young else 1)
        frond(m, top + V(0, 0.05, 0), yaw, (1.05 if young else r.uniform(0.35, 0.7)), L, 1.55 if young else r.uniform(1.5, 2.0), 0.86, 13, '#4f9a35', '#9fce4c' if young else '#7fbf45')
    for i in range(5): ball(m, top + V(math.cos(i * 1.26) * 0.24, -0.2 - 0.05 * (i % 2), math.sin(i * 1.26) * 0.24), 0.15, '#7d9b3c' if i % 2 else '#b0893f')
    return m
def frond(m, at, yaw, rise, L, droop, wide, pairs, c0, c1): # a rib with narrow leaflets hanging off both sides
    if LOW == 2: # a bent strip
        P, S = arc(at, yaw, rise, L, droop, 4); P = P[[0, 2, 3]]; w = wide * np.array([.2, .55, .12]); c = [mix(hexc(c0), hexc(c1), u) * .95 for u in (.1, .6, 1)]
        return sheet(m, [[P[j] - S * w[j], P[j] + S * w[j]] for j in range(3)], [[c[j]] * 2 for j in range(3)], .7)
    if LOW: # one folded blade
        P, S = arc(at, yaw, rise, L, droop, 5); s = np.linspace(0, 1, 5); w = wide * .62 * np.array([.35, 1, 1, .7, 0]); c = [mix(hexc(c0), hexc(c1), .2 + .7 * u) * .92 for u in s]
        return sheet(m, [[P[j] - S * w[j] - V(0, w[j] * .5, 0), P[j], P[j] + S * w[j] - V(0, w[j] * .5, 0)] for j in range(5)], [[c[j]] * 3 for j in range(5)], .6)
    P, S = arc(at, yaw, rise, L, droop, 8); a, b = hexc(c0), hexc(c1); s = np.linspace(0, 1, 8)
    rib = mix(hexc('#b9b04e'), b, 0.4); n0 = len(m.p); tube(m, P, 0.03 * (1 - s) + 0.008, rib, 3, False)
    at_ = lambda u: np.array([np.interp(u, s, P[:, i]) for i in range(3)])
    for j in range(pairs):
        u = 0.10 + 0.9 * j / (pairs - 1); p = at_(u); d = unit(at_(min(1, u + .02)) - at_(max(0, u - .05))); w = wide * (0.45 + 0.75 * math.sin(min(1, u * 1.15 + 0.12) * math.pi)) if u < 0.97 else wide * 0.5
        for q in (-1, 1):
            out = unit(S * q * (1.0 - 0.45 * u) + d * (0.55 + 0.6 * u) + V(0, -0.34, 0)); e = p + out * w; hw = L * 0.9 / pairs * 0.60
            c = mix(a, b, 0.2 + 0.8 * u); mid = p + out * w * 0.45 + V(0, 0.03, 0)
            G = [[p - d * hw * 0.35, p + d * hw * 0.35], [mid - d * hw * 0.62, mid + d * hw * 0.62], [e, e]]
            sheet(m, G, [[c * 0.75, c * 0.75], [c, c], [c * 1.12, c * 1.12]], 0.6)
    for q in range(n0, len(m.p)): m.c[q][:, 3] = np.clip(np.linalg.norm(m.p[q] - at, axis=1) / L, 0, 1) ** 1.6 * .9
def ball(m, c, r, col, squash=1.0, seg=8): # a small smooth fruit
    if LOW == 2: return
    if LOW: seg = 5
    P, N = [], []
    for i in range(5):
        a = i * math.pi / 4
        for j in range(seg): d = V(math.sin(a) * math.cos(j * TAU / seg), math.cos(a), math.sin(a) * math.sin(j * TAU / seg)); P.append(V(*c) + d * r * V(1, squash, 1)); N.append(d)
    I = [t for i in range(4) for j in range(seg) for t in ((i * seg + j, i * seg + (j + 1) % seg, (i + 1) * seg + j), (i * seg + (j + 1) % seg, (i + 1) * seg + (j + 1) % seg, (i + 1) * seg + j))]
    I = [t for t in I if len({tuple(np.round(P[q], 5)) for q in t}) == 3]; k = hexc(col); N = np.array(N); m.add(P, N, k * (0.72 + 0.28 * (N[:, 1:2] * 0.5 + 0.5)), I)
def cau(seed, h=4.3): # areca palm: a slim straight trunk, green-grey with pale rings, a green neck, a crown low enough to be seen
    r = np.random.default_rng(seed); m = Mesh(); n = 9; bark, old, ring = hexc('#8fa35c'), hexc('#a58f66'), hexc('#ece3bd'); at_ = lambda u: V(0.10 * math.sin(u * 2.2), h * u, 0); R = lambda u: (0.125 - 0.03 * u) * (1 + .5 * math.exp(-u * 14))
    if LOW == 2: tube(m, [at_(0), at_(.5), at_(1)], [R(0), R(.5), R(1)], [old, bark, bark], 3)
    else:
        for j in range(n): # a length of trunk, then a raised pale ring
            a, b = j / n, (j + .86) / n; c = mix(old, bark, min(1, a * 1.6)); tube(m, [at_(a), at_(b)], [R(a), R(b)], [c, c * 1.06], 7, False); tube(m, [at_(b), at_((j + 1) / n)], [R(b) * 1.16] * 2, ring, 7, True)
    top = at_(1); tube(m, [top, top + V(0, .35, 0), top + V(0, .85, 0)], [0.11, 0.14, 0.07], [hexc('#6fa83e'), hexc('#8cc04a'), hexc('#8cc04a')], 8)
    for i in range(8): frond(m, top + V(0, 0.8, 0), i * 2.399, 0.85 if i < 5 else 1.2, r.uniform(1.45, 1.7), 2.0, 0.62, 10, '#4c9a3a', '#86c44a')
    for i in range(9): ball(m, top + V(math.cos(i) * 0.24, -0.02 - 0.09 * (i % 3), math.sin(i) * 0.24), 0.09, '#ef8f35', 1.25, 6)
    return m
def banana_leaf(m, at, yaw, rise, L, droop, W, r, young=False):
    n = (7, 4, 3)[LOW]; n0 = len(m.p); P, S = arc(at, yaw, rise, L, droop, n); s = np.linspace(0, 1, n); a, b, rib = (hexc(c) for c in (('#8fc63f', '#b9dd5c', '#dbe98f') if young else ('#4c9f38', '#86c944', '#cfe37e')))
    stalk = 0.16 if LOW < 2 else -.2; w = np.where(s < stalk, 0.02, W * np.sin(np.clip((s - stalk) / (1 - stalk), 0, 1) ** 0.62 * math.pi) ** 0.62); w[-1] = 0
    T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]; U = np.cross(S, T); U *= np.where(U[:, 1:2] < 0, -1, 1)
    fold = 0.34; G, C = [], []
    for j in range(n):
        row, cr = [], []
        for q, k in ((-1, 1.0), (1, 1.0)) if LOW == 2 else ((-1, 1.0), (0, 0), (1, 1.0)) if LOW else ((-1, 1.0), (-1, 0.5), (0, 0), (1, 0.5), (1, 1.0)):
            tear = 1.0 if k < 1 or j % 3 or young or r.random() < 0.35 else r.uniform(0.5, 0.75) # the wind splits the blade here and there
            x = q * k * w[j] * tear; row.append(P[j] + S * x + U[j] * (abs(x) * fold * (1 - 1.5 * k * s[j])) - U[j] * 0.0)
            cr.append(mix(a, b, 0.15 + 0.55 * s[j] + 0.3 * k) * (0.82 if k == 0.5 and j % 2 else 1.0))
        G.append(row); C.append(cr)
    sheet(m, G, C, 0.5, np.array(C).reshape(-1, 3) * 0.75)
    if not LOW: tube(m, (P + U * 0.012)[::2 if n % 2 else 1], (0.034 * (1 - s) + 0.006)[::2 if n % 2 else 1], rib, 3, False)
    for q in range(n0, len(m.p)): m.c[q][:, 3] = np.clip(np.linalg.norm(m.p[q] - at, axis=1) / L, 0, 1) ** 1.6 * .8
def chuoi_stem(seed, h, fruit=False, leaves=8):
    r = np.random.default_rng(seed); m = Mesh(); n = 7; t = np.linspace(0, 1, n); lean = r.uniform(-.12, .12); path = np.stack([lean * t ** 2, h * t, 0.05 * t], 1)
    tube(m, path, (0.20 - 0.09 * t) * h / 2.1 ** 0.5 / 1.25, [mix(hexc('#8a7a45'), hexc('#a9bf58'), t[j] * 1.5) for j in range(n)], 9)
    top = path[-1] - V(0, 0.12, 0); k = h / 2.1
    for i in range(leaves): lvl = i / leaves; banana_leaf(m, top + V(0, 0.10 * lvl, 0), i * 2.399 + r.uniform(-.15, .15), 0.50 + 0.75 * lvl, (1.75 + r.uniform(-.1, .25)) * k ** .7, 1.75 - 0.35 * lvl, 0.36 * k ** .5, r)
    banana_leaf(m, top + V(0, 0.1, 0), r.uniform(0, 6), 1.42, 1.25 * k, 0.25, 0.13, r, True)
    if fruit: # a bunch in tiers, and the purple flower below it
        P, S = arc(top + V(0, 0.05, 0), 0.4, 0.6, 1.15, 2.6, 7); tube(m, P, [0.045] * 7, hexc('#9cae4e'), 6, False)
        for q in range(2):
            c = P[4] * (1 - q / 2) + P[6] * (q / 2)
            for i in range(7): a = i * TAU / 7 + q; d = V(math.cos(a), 0, math.sin(a)); tube(m, [c + d * 0.05, c + d * 0.14 + V(0, .02, 0), c + d * 0.17 + V(0, .13, 0)], [0.034, 0.042, 0.012], [hexc('#c9d04a'), hexc('#e3cf3e'), hexc('#8a8a35')], 4, False)
        e = P[-1]; ball(m, e + V(0, -0.2, 0), 0.105, '#8e2f52', 1.7)
    return m
def chuoi(seed): # a clump: a grown plant with fruit, a middling one, a young shoot
    if LOW: m = Mesh(); m.put(chuoi_stem(seed, 2.15, leaves=7 if LOW == 1 else 6)); m.put(chuoi_stem(seed + 1, 1.65, leaves=5 if LOW == 1 else 4), (0.62, 0, 0.30), 1.3); return m
    m = Mesh(); m.put(chuoi_stem(seed, 2.15, True)); m.put(chuoi_stem(seed + 1, 1.65, leaves=7), (0.62, 0, 0.30), 1.3); m.put(chuoi_stem(seed + 2, 0.8, leaves=5), (-0.45, 0, 0.42), 2.6); return m
def tre(seed, culms=10, far=False): # a bamboo clump: stems rise together and arch outwards, leaves in light sprays
    r = np.random.default_rng(seed); m = Mesh(); n = 5 if far else 8; rough = LOW == 2; culms = 6 if rough else culms
    for i in range(culms):
        a = i * 2.399; d = 0.10 + 0.42 * math.sqrt(i / culms); h = r.uniform(6.6, 8.4) * (0.86 if i % 4 == 3 else 1); out = V(math.cos(a), 0, math.sin(a)); bend = r.uniform(0.7, 1.7); t = np.linspace(0, 1, n)
        path = out * d + np.outer(t, V(0, h, 0)) + np.outer(t ** 2.6, out * bend) - np.outer(t ** 4, V(0, 0.35 * bend, 0)); c0, c1, node = hexc('#7fa83a'), hexc('#a9cc4c'), hexc('#dbe39a')
        rad = (0.1 if rough else 0.075) * (1 - 0.72 * t); tube(m, path, rad, [mix(c0, c1, t[j]) for j in range(n)], 3 if far else 5, False)
        if not far:
            for j in range(1, n - 1): e = unit(path[j + 1] - path[j - 1]) * 0.035; tube(m, [path[j] - e, path[j] + e], [rad[j] * 1.28] * 2, node, 5, False)
        for q in range(2 if rough else 3 if far else 7):
            u = 0.40 + 0.60 * (q + r.uniform(.1, .5)) / (1.4 if rough else 2.3 if far else 6.2); u = min(u, 1); p = np.array([np.interp(u, t, path[:, x]) for x in range(3)]); yaw = a + r.uniform(-1.9, 1.9)
            for e in range(2 if rough else 3 if far else 4):
                L = (2.0 if rough else 1.35 if far else 0.92) * r.uniform(.8, 1.2); P, S = arc(p, yaw + (e - (1 if far else 1.5)) * (0.8 if far else 0.7), 0.45, L, 1.7, 3); w = L * (0.17 if far else 0.115)
                c = mix(hexc('#5f9c33'), hexc('#a4cf4d'), r.uniform(0.1, 1) * (0.35 + 0.65 * u)); sheet(m, [[P[0], P[0]], [P[1] - S * w, P[1] + S * w], [P[2], P[2]]], [[c * .8] * 2, [c] * 2, [c * 1.1] * 2], 0.65)
    return m
GREEN = ('#3f7f33', '#62a93c', '#a5d455')
def tree(seed, trunk, R, squash, green=GREEN, fruit=None, limbs=4, k=0.30, step=0.36, leaves=190, roots=0, tr=0.2): # a round-headed tree: trunk, limbs, a crown of soft lobes
    r = np.random.default_rng(seed); m = Mesh(); bark, light = hexc('#7d5a3c'), hexc('#a07a52'); t = np.linspace(0, 1, 6); H = trunk + R * squash
    tube(m, np.stack([0.10 * np.sin(t * 3), t * (trunk + R * 0.3), 0.06 * np.cos(t * 4)], 1), tr * (1 - 0.35 * t) + tr * 0.8 * np.exp(-t * 10), [mix(bark, light, x) for x in t], 9, False)
    L = [(V(0, H, 0), V(R * .70, R * squash * .72, R * .70)), (V(R * .10, H + R * squash * .52, -R * .06), V(.52, .52 * squash ** .5, .52) * R)] # a round heart and a cap,
    low, high = limbs + 2, 3
    for i in range(low + high): # a ring of cushions below and three above: clear round masses, never one lump
        up = i >= low; a = (i - low) * TAU / high + .5 + seed if up else i * TAU / low + seed; d = V(math.cos(a), 0, math.sin(a)); rr = R * r.uniform(.40, .47) * (.95 if up else 1)
        L.append((d * R * (.50 if up else .66) + V(0, H + R * squash * ((.34 if up else -.26) + r.uniform(-.06, .06)), 0), V(rr, rr * .84, rr)))
        if i < limbs and LOW < 2: tube(m, [V(0, trunk * 0.72, 0), d * R * 0.28 + V(0, trunk * 0.98, 0), d * R * 0.55 + V(0, H - R * .1, 0)], [tr * 0.55, tr * 0.4, tr * 0.2], [bark, light, light], 6, False)
    P, N, C = crown(lobes(L, R * k * 0.5), (-R * 1.45, H - R * squash * 1.5, -R * 1.45), (R * 1.45, H + R * squash * 1.6, R * 1.45), step, green, m)
    sprigs(m, P, N, C, leaves, 0.34 * (R / 1.7) ** 0.5, r)
    if fruit:
        low = np.argsort(np.where(N[:, 1] < 0.35, 0, 9) + r.random(len(P)))[:9]
        for q in low: ball(m, P[q] + N[q] * 0.05 - V(0, .1, 0), 0.13, fruit, 1.2, 7)
    for i in range(roots if LOW < 2 else 0): # a banyan's hanging roots
        a = i * TAU / roots; d = V(math.cos(a), 0, math.sin(a)) * (0.9 + 0.55 * (i % 3)); tube(m, [d * 1.35 + V(0, trunk + 1.0, 0), d * 1.12 + V(0, trunk * .5, 0), d], [0.05, 0.07, 0.11], [light, light, bark], 5, False)
    return m
def bush(seed, R=0.8, flower=None, tall=0.85, leaves=80, green=GREEN):
    r = np.random.default_rng(seed); m = Mesh(); L = [(V(0, R * tall * .55, 0), V(R * .72, R * tall * .62, R * .72))] + [(V(math.cos(i * 2.1 + seed) * R * .5, R * tall * r.uniform(.4, .75), math.sin(i * 2.1 + seed) * R * .5), V(1, .9, 1) * R * r.uniform(.4, .5)) for i in range(5)]
    f = lobes(L, R * .22); P, N, C = crown(lambda P: np.maximum(f(P), 0.02 - P[:, 1]), (-R * 1.4, -0.1, -R * 1.4), (R * 1.4, R * tall * 1.9, R * 1.4), R * 0.27, green, m)
    up = P[:, 1] > R * .25; sprigs(m, P[up], N[up], C[up], leaves, R * .30, r)
    if flower: blooms(m, P[up], N[up], r, 9, flower, R * .15)
    return m
def blooms(m, P, N, r, count, col, size): # five round petals and a yellow heart
    good = np.flatnonzero(N[:, 1] > -0.1); 
    if LOW == 2: return
    for q in r.choice(good, min(count, len(good)), replace=False):
        n = unit(N[q] + V(0, .25, 0)); t = unit(np.cross(n, V(.3, 1, .2))); s = np.cross(n, t); c = P[q] + n * size * .55; p = [c]; k = hexc(col)
        for i in range(15): a = i * TAU / 15; rr = size * (0.52 if i % 3 == 0 else 1.0); p.append(c + (t * math.cos(a) + s * math.sin(a)) * rr + n * (size * .22 if i % 3 else 0))
        I = [(0, 1 + i, 1 + (i + 1) % 15) for i in range(15)]; I = I if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), n) > 0 else [x[::-1] for x in I]
        m.add(p, np.repeat(n[None], 16, 0), [k * .7] + [k] * 15, I); m.add([c + n * size * .3 + d * size * .26 for d in (t, unit(-t + s * 1.7), unit(-t - s * 1.7))], np.repeat(n[None], 3, 0), hexc('#ffd84a'), [(0, 1, 2) if np.dot(np.cross(unit(-t + s * 1.7) - t, unit(-t - s * 1.7) - t), n) > 0 else (0, 2, 1)])
def hedge(seed, L=3.1, flower='#ec4a3c'): # hàng rào dâm bụt: a clipped length of hibiscus hedge, laid end to end along x
    r = np.random.default_rng(seed); m = Mesh(); h, d = 0.92, 0.32
    if LOW == 2: # a long soft box
        ring = [(-d, 0), (-d, h * .8), (-d * .5, h), (d * .5, h), (d, h * .8), (d, 0)]; P = [V(x, y, z) for x in (-L / 2, L / 2) for z, y in ring]; N = [unit(V(0, y - h * .35, z * 1.6)) for x in (0, 1) for z, y in ring]; C = [mix(hexc(GREEN[0]) * .8, hexc(GREEN[2]), min(1, y / h * .85)) for x in (0, 1) for z, y in ring]
        m.add(P, N, C, [t for q in range(5) for t in ((q, q + 1, q + 7), (q, q + 7, q + 6))] + [(0, 4, 1), (1, 4, 2), (2, 4, 3), (0, 5, 4), (6, 7, 10), (7, 8, 10), (8, 9, 10), (6, 10, 11)]); return m
    def f(P):
        q = np.abs(P - V(0, h / 2, 0)) - V(L / 2 + .02 - .2, h / 2 - .2, d - .2); b = np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - .2
        return np.maximum(b - 0.02 * np.sin(P[:, 0] * TAU / L * 4 + seed) * np.sin(P[:, 1] * 6 + 1) - 0.012 * np.sin(P[:, 2] * 9 + P[:, 0] * TAU / L * 5), 0.02 - P[:, 1])
    P, N, C = crown(f, (-L / 2 - .2, -.1, -.6), (L / 2 + .2, h + .3, .6), 0.31, GREEN, m); up = P[:, 1] > .2; sprigs(m, P[up], N[up], C[up], 62, .22, r); blooms(m, P[up], N[up], r, 3 if LOW else 6, flower, .125); return m
def grass(seed, n=9, h=0.42, col=('#6fae3c', '#b4d95c')):
    r = np.random.default_rng(seed); m = Mesh(); a, b = hexc(col[0]), hexc(col[1])
    for i in range(n):
        P, S = arc((math.cos(i * 2.4) * .05, 0, math.sin(i * 2.4) * .05), i * 2.399, r.uniform(1.05, 1.45), h * r.uniform(.7, 1.15), 1.1, 3); w = .022; sheet(m, [[P[0] - S * w, P[0] + S * w], [P[1] - S * w, P[1] + S * w], [P[2], P[2]]], [[a] * 2, [mix(a, b, .5)] * 2, [b] * 2], .85)
    return m
def flower(seed, col): # a little clump of field flowers
    r = np.random.default_rng(seed); m = grass(seed, 5, .26)
    for i in range(3):
        a = i * 2.1; top = V(math.cos(a) * .12, r.uniform(.26, .4), math.sin(a) * .12); tube(m, [V(0, 0, 0), top], [.009, .008], hexc('#7fb344'), 3, False); blooms(m, np.array([top]), np.array([[0, 1, 0]]), r, 1, col, .075)
    return m
def mon(seed): # khoai môn: heart-shaped leaves on long stalks
    r = np.random.default_rng(seed); m = Mesh()
    for i in range(7):
        yaw = i * 2.399; h = r.uniform(.45, .85); P, S = arc((0, 0, 0), yaw, 1.25, h, .7, 5); tube(m, P, np.linspace(.03, .016, 5), hexc('#8fb552'), 5, False)
        c = P[-1]; f = V(math.cos(yaw), 0, math.sin(yaw)); L = r.uniform(.42, .58); a, b = hexc('#3f9440'), hexc('#7cc453'); rows = []; cs = []
        for x, w in ((-.30, .20), (-.12, .34), (.15, .36), (.45, .24), (.80, .0)):
            o = c + f * L * x + V(0, -.42 * L * max(x, 0) ** 1.4 - .1 * L, 0); rows.append([o - S * w * L * 1.15 + V(0, .10 * L, 0), o - S * w * L * .5, o + V(0, .03, 0), o + S * w * L * .5, o + S * w * L * 1.15 + V(0, .10 * L, 0)]); cs.append([a, mix(a, b, .6), hexc('#c7e58a'), mix(a, b, .6), a])
        sheet(m, rows, cs, .55)
    return m
def rau(seed, col=('#4f9c3a', '#a6d85c')): # a head of greens for the garden rows
    r = np.random.default_rng(seed); m = Mesh(); a, b = hexc(col[0]), hexc(col[1])
    for i in range(9):
        P, S = arc((0, .03, 0), i * 2.399, .45 + .09 * i, .30 - .012 * i, .5, 3); w = .10; c = mix(a, b, i / 8); sheet(m, [[P[0] - S * .02, P[0] + S * .02], [P[1] - S * w, P[1] + S * w], [P[2] - S * w * .55 + V(0, .02, 0), P[2] + S * w * .55 + V(0, .02, 0)]], [[c * .7] * 2, [c] * 2, [mix(c, b, .5)] * 2], .7)
    return m
def lua(seed, ripe): # a tuft of rice
    r = np.random.default_rng(seed); m = grass(seed, 8, .62, ('#a8a63c', '#e6c44c') if ripe else ('#5fae3c', '#a9df5c'))
    return m
def da(seed, R=.8): # a boulder: soft worn planes, mossy on top
    r = np.random.default_rng(seed); m = Mesh(); D = np.array([[math.cos(i * 1.05 + r.uniform(-.3, .3)), r.uniform(-.1, .5), math.sin(i * 1.05 + r.uniform(-.3, .3))] for i in range(6)] + [[.1, 1, .1], [.7, .8, -.3], [-.6, .7, .5]]); D /= np.linalg.norm(D, axis=1)[:, None]; D[:, 1] *= .8; w = r.uniform(.70, .88, 9) * R
    def f(P): d = np.stack([(P * V(1, 1.25, 1)) @ D[i] - w[i] for i in range(9)] + [np.linalg.norm(P * V(1, 1.25, 1), axis=1) - R], 1) * 34 / R; return np.log(np.exp(np.clip(d, -60, 60)).sum(1)) * R / 34
    g = lambda P: np.maximum(f(P - V(0, R * .42, 0)), .0 - P[:, 1]); P, N, C = crown(g, (-R * 1.2, -.1, -R * 1.2), (R * 1.2, R * 1.6, R * 1.2), R * .24, ('#8d8478', '#b3aa9b', '#d3cbb9'), m, .75); return m
def sen(seed): # lotus: round pads on the water, two flowers
    r = np.random.default_rng(seed); m = Mesh()
    for i in range(5):
        a = i * 2.2; c = V(math.cos(a) * .55 * (i > 0), .03, math.sin(a) * .55 * (i > 0)); R = r.uniform(.26, .4); p = [c] + [c + V(math.cos(q * TAU / 12 + a), .03 / R, math.sin(q * TAU / 12 + a)) * R for q in range(12)]; I = [(0, 1 + (q + 1) % 12, 1 + q) for q in range(11)]
        m.add(p, np.repeat(V(0, 1, 0)[None], 13, 0), [hexc('#8ecb58')] + [hexc('#4fa548')] * 12, I)
    for i in range(2):
        c = V(.3 - .7 * i, .12 + .2 * i, .25); tube(m, [c * V(1, 0, 1), c], [.015] * 2, hexc('#6fa844'), 4, False)
        for q in range(10): P, S = arc(c, q * 2.399, .5 + .08 * q, .2, -.9, 3); w = .06; sheet(m, [[P[0], P[0]], [P[1] - S * w, P[1] + S * w], [P[2], P[2]]], [[hexc('#fff0f3')] * 2, [hexc('#ffb3c8')] * 2, [hexc('#f2709a')] * 2], .5)
    return m

MANGO = ('#2f7437', '#4f9a3e', '#8cc650'); DEEP = ('#35703a', '#559447', '#8fc258')
PLANTS = {
    'dua-1': lambda: dua(1), 'dua-2': lambda: dua(5, 8.6, 1.6), 'cau-1': lambda: cau(2), 'cau-2': lambda: cau(8, 3.8),
    'chuoi-1': lambda: chuoi(3), 'chuoi-2': lambda: chuoi(21), 'tre-1': lambda: tre(4), 'tre-2': lambda: tre(14, 9), 'tre-xa': lambda: tre(4, 8, True),
    'xoai': lambda: tree(1, 3.6, 1.75, .85, MANGO, '#f3a92f'), 'cay-tron': lambda: tree(6, 2.6, 1.7, .95), 'da': lambda: tree(3, 5.6, 4.6, .55, DEEP, None, 6, .28, .85, 420, 9, .85),
    'bui-1': lambda: bush(1), 'bui-2': lambda: bush(5, .72, '#f2708f'), 'bui-3': lambda: bush(9, .62, '#ffd84a', .8), 'rao-dam-but': lambda: hedge(2), 'rao-xanh': lambda: hedge(7, flower='#f7a8c0'),
    'co-1': lambda: grass(1), 'co-2': lambda: grass(4, 12, .3), 'hoa-vang': lambda: flower(1, '#ffd23f'), 'hoa-hong': lambda: flower(2, '#f58fb0'), 'hoa-trang': lambda: flower(3, '#fffaf0'),
    'mon': lambda: mon(1), 'rau-1': lambda: rau(1), 'rau-2': lambda: rau(2, ('#6b3f78', '#a9cf5c')), 'lua-chin': lambda: lua(1, True), 'lua-non': lambda: lua(2, False),
    'da-1': lambda: da(1), 'da-2': lambda: da(6, .6), 'da-3': lambda: da(11, 1.0), 'sen': lambda: sen(1),
}

for _n in ['dua-1', 'dua-2', 'cau-1', 'cau-2', 'chuoi-1', 'chuoi-2', 'tre-xa', 'xoai', 'cay-tron', 'da', 'bui-1', 'bui-2', 'bui-3', 'rao-dam-but', 'rao-xanh']:
    def light(f=PLANTS[_n], k=1):
        global LOW
        LOW = k; m = f(); LOW = 0; return m
    if _n != 'tre-xa': PLANTS[_n + '~'] = light
    PLANTS[_n + '~~'] = lambda light=light: light(k=2)

def write(path, names): # one GLB, one material, one mesh a plant
    bin_, views, acc, meshes, nodes = b'', [], [], [], []
    def push(a, kind, comp, target, **kw):
        nonlocal bin_
        raw = a.tobytes(); views.append({'buffer': 0, 'byteOffset': len(bin_), 'byteLength': len(raw), 'target': target, **({'byteStride': kw.pop('stride')} if 'stride' in kw else {})}); bin_ += raw + b'\0' * (-len(raw) % 4)
        acc.append({'bufferView': len(views) - 1, 'componentType': comp, 'count': kw.pop('count', len(a)), 'type': kind, **kw}); return len(acc) - 1
    for name in names:
        p, n, c, i = PLANTS[name]().arrays(); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        # one vertex where two are the same
        key = np.round(np.hstack([p * 2000, n * 60, c * 500])).astype(np.int64); _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); order = np.argsort(first); rank = np.empty_like(order); rank[order] = np.arange(len(order))
        p, n, c, i = p[first[order]], n[first[order]], np.clip(c[first[order]], 0, 1), rank[inv.ravel()][i]
        P = p.astype('<f4'); nb = np.zeros((len(n), 4), 'i1'); nb[:, :3] = np.round(n * 127); cb = np.round(c * 255).astype('u1')
        a = {'POSITION': push(P, 'VEC3', 5126, 34962, min=P.min(0).tolist(), max=P.max(0).tolist()), 'NORMAL': push(nb, 'VEC3', 5120, 34962, normalized=True, stride=4), 'COLOR_0': push(cb, 'VEC4', 5121, 34962, normalized=True)}
        meshes.append({'name': name, 'primitives': [{'attributes': a, 'indices': push(i.astype('<u2').ravel(), 'SCALAR', 5123, 34963), 'material': 0}]}); nodes.append({'name': name, 'mesh': len(meshes) - 1})
        lo, hi = p.min(0), p.max(0); print(f'{name:12s} {len(i):5d} tris  {len(p):5d} verts  size {hi[0]-lo[0]:.1f} x {hi[1]-lo[1]:.1f} x {hi[2]-lo[2]:.1f}  low {lo[1]:.2f}')
    j = json.dumps({'asset': {'version': '2.0', 'generator': 'plants_build.py'}, 'scene': 0, 'scenes': [{'nodes': list(range(len(nodes)))}], 'nodes': nodes, 'meshes': meshes, 'materials': [{'name': 'cay', 'pbrMetallicRoughness': {'metallicFactor': 0, 'roughnessFactor': 0.9}}], 'accessors': acc, 'bufferViews': views, 'buffers': [{'byteLength': len(bin_)}], 'extensionsUsed': []}, separators=(',', ':')).replace(',"extensionsUsed":[]', '').encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(bin_)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(bin_), 0x004E4942) + bin_); print(path, (28 + len(j) + len(bin_)) // 1024, 'KB')
if __name__ == '__main__': write(sys.argv[1], sys.argv[2:] or list(PLANTS))
