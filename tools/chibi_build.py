# Sculpt the villagers: one skeleton, one set of moves, and separate closed pieces (head, hair, faces, clothes, hats)
# that the game puts together and colours for each look. Nothing is painted on a picture: every piece is a solid shape
# with its own colour slot (the material's name), so there are no seams to tear and no shirt pixels to miss.
# Shapes are signed-distance fields -> marching cubes -> decimated -> put back exactly on the shape, with the shape's
# own normals, so few faces still shade smoothly.
# Usage: python tools/chibi_build.py tools/clips/clips.glb assets/models/rig/chibi.glb   (pip: bpy numpy scikit-image; about 45 s),
# then copy chibi.glb to the web build's assets/models/rig/ too. clips.glb: a skeleton with the motion-capture clips rig_ual.py made.
import sys, json, struct, math
import numpy as np
import bpy, bmesh
from skimage.measure import marching_cubes
src, dst = sys.argv[-2], sys.argv[-1]
V = lambda *a: np.array(a, float)

# ---------- skeleton: height 1 without a hat, y up, faces +z, its left is +x ----------
HIP, KNEE, ANKLE, LEG = 0.275, 0.15, 0.045, 0.066
ARM, SH, ELB, WRI, TIP = 0.500, 0.105, 0.205, 0.292, 0.355
JOINT = {'hips': V(0, HIP, 0), 'spine': V(0, 0.325, 0), 'chest': V(0, 0.385, 0), 'chest2': V(0, 0.45, 0), 'neck': V(0, 0.525, 0), 'head': V(0, 0.565, 0)}
for s, k in (('L', 1), ('R', -1)):
    JOINT.update({f'shoulder.{s}': V(k * 0.03, ARM + 0.01, 0), f'upperarm.{s}': V(k * SH, ARM, 0), f'forearm.{s}': V(k * ELB, ARM, 0), f'hand.{s}': V(k * WRI, ARM, 0),
                  f'thigh.{s}': V(k * LEG, HIP, 0), f'shin.{s}': V(k * LEG, KNEE, 0), f'foot.{s}': V(k * LEG, ANKLE, 0), f'toe.{s}': V(k * LEG, 0.015, 0.055)})
BONES = list(JOINT); BI = {b: i for i, b in enumerate(BONES)}

# ---------- distance fields (points P: n x 3) ----------
def ell(P, c, r):
    q = (P - c) / r; k0 = np.linalg.norm(q, axis=1); k1 = np.linalg.norm(q / r, axis=1)
    return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -min(r))
def cone(P, a, b, r1, r2, sq=(1, 1, 1)):  # capsule whose radius goes r1 -> r2; sq squashes the cross-section
    s = V(*sq); p, a, b = P / s, V(*a) / s, V(*b) / s; ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return (np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (r1 + (r2 - r1) * t)) * min(s)
def box(P, c, h, r):
    q = np.abs(P - c) - (V(*h) - r); return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
def smin(a, b, k): h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k / 4
def smax(a, b, k): return -smin(-a, -b, k)
def many(k, *d):
    o = d[0]
    for x in d[1:]: o = smin(o, x, k)
    return o
def lobe(P, z0, prof, dep, pw=2.4):  # upright body: half-width and half-depth given by height, superellipse cross-section
    y = P[:, 1]; hs = [p[0] for p in prof]; w = np.interp(y, hs, [p[1] for p in prof]); d = np.interp(y, hs, [p[2] for p in prof])
    n = (np.abs(P[:, 0]) / w) ** pw + (np.abs(P[:, 2] - z0) / d) ** pw
    return (n ** (1 / pw) - 1) * np.minimum(w, d) * dep
mir = lambda P: np.column_stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]])

# ---------- the pieces ----------
def head(P):
    M = mir(P)
    d = ell(P, V(0, 0.775, 0), V(0.212, 0.200, 0.192))
    d = smin(d, ell(M, V(0.075, 0.690, 0.045), V(0.118, 0.098, 0.122)), 0.09)                       # soft cheeks
    d = smin(d, ell(P, V(0, 0.742, 0.193), V(0.019, 0.015, 0.018)), 0.016)                          # button nose
    ear = smax(ell(M, V(0.212, 0.745, -0.012), V(0.034, 0.050, 0.028)), -ell(M, V(0.236, 0.747, 0.018), V(0.017, 0.030, 0.020)), 0.012)
    d = smin(d, ear, 0.014)
    return smin(d, cone(P, (0, 0.50, -0.005), (0, 0.62, -0.005), 0.050, 0.054), 0.02)
def hands(P): return smax(arms(P), 0.250 - np.abs(P[:, 0]), 0.004)  # under long sleeves only the hand exists: a bent elbow has nothing to push through the cloth
def arms(P):  # bare arm and mitten hand with a thumb
    M = mir(P)
    a = cone(M, (0.07, ARM, 0), (WRI, ARM, 0), 0.040, 0.031)
    palm = ell(M, V(0.323, ARM, 0.002), V(0.043, 0.026, 0.036))
    thumb = cone(M, (0.312, ARM + 0.004, 0.024), (0.334, ARM + 0.008, 0.052), 0.015, 0.012)
    return many(0.018, a, palm, thumb)
def legs(P):
    M = mir(P)
    l = cone(M, (LEG, HIP, 0), (LEG, ANKLE, -0.004), 0.050, 0.036)
    foot = smax(cone(M, (LEG, 0.030, -0.012), (LEG + 0.004, 0.026, 0.066), 0.033, 0.034, (1.08, 1, 1)), 0.012 - P[:, 1], 0.012)
    return smin(l, foot, 0.022)
def feet(P, top): return smax(legs(P), P[:, 1] - top, 0.004)
def bust(P):  # chest seen through an open neckline or a vest
    d = smax(smax(lobe(P, 0, [(0.27, 0.100, 0.076), (0.40, 0.094, 0.072), (0.50, 0.098, 0.064), (0.56, 0.055, 0.046)], 0.8), P[:, 1] - 0.535, 0.03), 0.25 - P[:, 1], 0.02)
    return smin(d, cone(mir(P), (0.0, ARM + 0.004, 0), (0.10, ARM, 0), 0.042, 0.042), 0.03)

TORSO = [(0.23, 0.140, 0.112), (0.30, 0.130, 0.106), (0.38, 0.120, 0.098), (0.46, 0.120, 0.088), (0.52, 0.112, 0.074), (0.56, 0.075, 0.06)]
def shirt(P, hem, cuff, r0=0.056, r1=0.060, prof=TORSO, neck=0.060, vneck=0.0, k=0.045):
    M = mir(P)
    body = smax(lobe(P, 0, prof, 0.8), P[:, 1] - 0.545, 0.03)
    slv = cone(M, (0.055, ARM + 0.004, 0), (cuff + 0.05, ARM, 0), r0, r1 + (r1 - r0) * 0.3)
    d = smin(body, slv, k)
    d = smax(d, M[:, 0] - cuff, 0.012)
    d = smax(d, -cone(M, (cuff - 0.03, ARM, 0), (cuff + 0.1, ARM, 0), r1 - 0.014, r1 - 0.008), 0.008)   # a hollow cuff
    d = smax(d, hem - P[:, 1], 0.012)
    inner = lobe(P, 0, [(h, w - 0.014, t - 0.014) for h, w, t in prof], 0.8)
    d = smax(d, -smax(inner, P[:, 1] - hem - 0.03, 0.01), 0.008)                                        # a hollow hem
    d = smax(d, -ell(P, V(0, 0.565, 0.012), V(neck + 0.012, 0.052, neck + 0.012)), 0.014)                # the neckline
    if vneck: d = smax(d, -cone(P, (0, 0.56, 0.07), (0, 0.54 - vneck, 0.115), 0.040, 0.004), 0.010)
    return d
def baba(P): 
    d = shirt(P, 0.232, 0.272)
    slit = box(mir(P), V(0.15, 0.205, 0), (0.05, 0.043, 0.006), 0.004)
    return smax(d, -slit, 0.006)
def collar(P, r=0.062, y0=0.522, y1=0.552, t=0.009):  # a small standing collar ring
    rr = np.hypot(P[:, 0], P[:, 2] - 0.002); return smax(np.abs(rr - r) - t, np.abs(P[:, 1] - (y0 + y1) / 2) - (y1 - y0) / 2, 0.008)
SLIM = [(0.05, 0.168, 0.136), (0.16, 0.154, 0.124), (0.27, 0.134, 0.108), (0.345, 0.110, 0.088), (0.42, 0.114, 0.088), (0.50, 0.112, 0.074), (0.56, 0.075, 0.058)]
def aodai(P):  # fitted to the waist, then two long panels open at both sides
    M = mir(P); d = shirt(P, 0.075, 0.288, 0.047, 0.044, SLIM, 0.046)
    inner = lobe(P, 0, [(h, w - 0.012, t - 0.012) for h, w, t in SLIM], 0.8)
    d = smax(d, -smax(inner, P[:, 1] - 0.27, 0.01), 0.006)
    ang = np.arctan2(np.abs(P[:, 2]), M[:, 0]); r = np.hypot(P[:, 0], P[:, 2])
    slit = smax(r * np.sin(np.clip(ang, 0, 1.5)) - (0.012 + np.clip(0.30 - P[:, 1], 0, 1) * 0.10), P[:, 1] - 0.30, 0.02)
    return smax(d, -smax(slit, 0.03 - M[:, 0], 0.01), 0.010)
def tuthan(P):  # open coat over a yếm: long flaps, the front parted
    M = mir(P); d = shirt(P, 0.105, 0.280, 0.054, 0.062, [(0.05, 0.176, 0.146), (0.16, 0.164, 0.136), (0.27, 0.144, 0.118), (0.345, 0.116, 0.094), (0.42, 0.120, 0.092), (0.50, 0.116, 0.078), (0.56, 0.08, 0.062)], 0.052)
    inner = lobe(P, 0, [(0.05, 0.162, 0.132), (0.16, 0.150, 0.122), (0.27, 0.130, 0.104), (0.345, 0.103, 0.081), (0.42, 0.106, 0.079), (0.50, 0.103, 0.066), (0.56, 0.066, 0.05)], 0.8)
    d = smax(d, -inner, 0.006)
    gap = np.interp(P[:, 1], [0.1, 0.33, 0.42, 0.56], [0.085, 0.040, 0.048, 0.060])
    return smax(d, -smax(M[:, 0] - gap, -P[:, 2], 0.02), 0.008)
def middle(d, P, w): return smax(d, np.abs(P[:, 0]) - w, 0.01)  # under an open coat only the middle is there
def yem(P): return smax(smax(smax(bust(P) - 0.010, 0.030 - P[:, 2], 0.01), P[:, 1] - 0.505 + 0.6 * np.abs(P[:, 0]) ** 1.2, 0.012), 0.300 - P[:, 1], 0.014)
def sash(P):  # belt with two hanging ends
    M = mir(P); ring = smax(lobe(P, 0, [(0.30, 0.124, 0.101), (0.36, 0.122, 0.100)], 0.8), np.abs(P[:, 1] - 0.333) - 0.020, 0.012)
    knot = ell(P, V(0, 0.333, 0.104), V(0.024, 0.021, 0.016)); ends = cone(M, (0.008, 0.325, 0.108), (0.030, 0.205, 0.128), 0.011, 0.017, (1, 1, 0.55))
    return many(0.01, ring, knot, ends)
def skirt(P): return smax(smax(lobe(P, 0, [(0.05, 0.140, 0.112), (0.20, 0.118, 0.092), (0.34, 0.090, 0.070)], 0.8), 0.062 - P[:, 1], 0.014), P[:, 1] - 0.345, 0.02)
def vest(P):  # the chest grown by a finger's width, open at the neck and the arms
    M = mir(P); d = smax(lobe(P, 0, [(0.23, 0.132, 0.106), (0.30, 0.126, 0.100), (0.40, 0.114, 0.092), (0.50, 0.122, 0.084), (0.56, 0.074, 0.064)], 0.8), P[:, 1] - 0.549, 0.02)
    d = smax(d, 0.222 - P[:, 1], 0.014)
    d = smax(d, -smax(lobe(P, 0, [(0.20, 0.116, 0.090), (0.30, 0.112, 0.086)], 0.8), P[:, 1] - 0.25, 0.01), 0.008)
    d = smax(d, -cone(M, (0.128, ARM + 0.006, 0), (0.24, ARM + 0.006, 0), 0.054, 0.058), 0.010)
    return smax(d, -ell(P, V(0, 0.565, 0.018), V(0.062, 0.078, 0.090)), 0.012)
def pants(P, hem, r0, r1, waist=0.250):  # ends just inside the hem of the shirt: nothing further up to push through it when a leg swings
    M = mir(P); leg = cone(M, (LEG * 0.95, HIP - 0.005, 0), (LEG + 0.004, hem - 0.03, 0), r0, r1)
    hip = smax(lobe(P, 0, [(0.2, 0.102, 0.076), (0.27, 0.100, 0.073), (0.33, 0.086, 0.066)], 0.8), P[:, 1] - waist, 0.02)
    hip = smax(hip, 0.205 - P[:, 1], 0.05)
    d = smin(leg, hip, 0.03); d = smax(d, hem - P[:, 1], 0.012)
    return smax(d, -cone(M, (LEG + 0.004, hem + 0.012, 0), (LEG + 0.004, hem - 0.08, 0), r1 - 0.012, r1 - 0.006), 0.008)
def cuffs(P, hem, r):  # the rolled-up edge of the trousers
    M = mir(P); q = np.hypot(np.hypot(M[:, 0] - LEG - 0.004, P[:, 2]) - r, 0.75 * (P[:, 1] - hem)); return q - 0.0115
def sandal(P):
    M = mir(P); c = LEG + 0.003
    sole = smax(cone(M, (c, 0.012, -0.016), (c + 0.002, 0.012, 0.070), 0.042, 0.043), np.abs(P[:, 1] - 0.010) - 0.010, 0.006)
    foot = lambda g: cone(M, (LEG, 0.030, -0.012), (LEG + 0.004, 0.026, 0.066), 0.033 + g, 0.034 + g, (1.08, 1, 1))
    strap = smax(smax(foot(0.007), np.abs(M[:, 2] - 0.045) - 0.013, 0.006), 0.012 - P[:, 1], 0.004)
    back = smax(smax(foot(0.007), np.abs(P[:, 2] + 0.018) - 0.008, 0.005), 0.012 - P[:, 1], 0.004)
    return many(0.006, sole, strap, back)
def neckerchief(P):  # the pupil's red scarf
    M = mir(P); r = np.hypot(np.hypot(P[:, 0] / 1.05, P[:, 2] - 0.004) - 0.066, 1.1 * (P[:, 1] - 0.532 - 0.10 * -np.clip(P[:, 2], 0, 1))) - 0.015
    return many(0.01, r, ell(P, V(0, 0.508, 0.088), V(0.017, 0.016, 0.013)), cone(M, (0.004, 0.50, 0.092), (0.030, 0.425, 0.108), 0.009, 0.019, (1, 1, 0.5)))

SKULL = lambda P, g=0.0: ell(P, V(0, 0.787, -0.012), V(0.226 + g, 0.212 + g, 0.212 + g))
def scalp(P, g=0.0, nape=0.655, open_=(0.168, 0.150, 0.735)):  # hair hugging the skull, open for the face and the ears
    M = mir(P); d = SKULL(P, g)
    w, h, y0 = open_
    front = smax((np.sqrt((P[:, 0] / w) ** 2 + (np.minimum(P[:, 1] - y0, 0.0) / 0.5 + np.maximum(P[:, 1] - y0, 0.0) / h) ** 2) - 1) * h, 0.02 - P[:, 2], 0.03)
    d = smax(d, -front, 0.020)
    d = smax(d, nape - P[:, 1] - 0.10 * np.clip(P[:, 2] + 0.05, 0, 1), 0.030)
    a = np.arctan2(P[:, 0], 0.03 - P[:, 2]); d = d + 0.0035 * np.cos(9 * a) * np.clip((0.97 - P[:, 1]) / 0.12, 0, 1) # combed locks from the crown down
    return smax(d, -ell(M, V(0.225, 0.735, 0.012), V(0.050, 0.060, 0.045)), 0.015)
def fringe(P, locks, k=0.012): return many(k, *[cone(P, a, b, r1, r2, (1, 1, 0.8)) for a, b, r1, r2 in locks])
TOP = (0.02, 0.955, 0.10)
def hair_short(P):  # tóc ngắn: a tousled boy's cut, swept to one side
    d = scalp(P, 0.0, 0.675)
    f = fringe(P, [((0.06, 0.945, 0.115), (-0.045, 0.868, 0.196), 0.045, 0.012), ((0.03, 0.95, 0.12), (-0.110, 0.862, 0.172), 0.050, 0.012), ((0.00, 0.95, 0.09), (-0.172, 0.835, 0.108), 0.052, 0.013),
                   ((0.07, 0.945, 0.115), (0.040, 0.872, 0.197), 0.044, 0.011), ((0.08, 0.94, 0.11), (0.110, 0.862, 0.172), 0.046, 0.012), ((0.08, 0.93, 0.07), (0.176, 0.832, 0.100), 0.050, 0.013)])
    tuft = fringe(P, [((0.0, 0.965, -0.03), (0.050, 1.030, -0.005), 0.045, 0.010), ((-0.02, 0.965, -0.05), (-0.035, 1.022, -0.035), 0.042, 0.010)], 0.02)
    side = cone(mir(P), (0.196, 0.82, 0.055), (0.198, 0.722, 0.060), 0.022, 0.007)
    return many(0.022, d, f, tuft, side)
def bangs(P):  # girls' fringe parted in soft locks
    M = mir(P)
    return fringe(M, [((0.02, 0.95, 0.105), (0.022, 0.868, 0.198), 0.050, 0.015), ((0.05, 0.95, 0.10), (0.082, 0.862, 0.184), 0.050, 0.014), ((0.08, 0.94, 0.08), (0.142, 0.848, 0.146), 0.050, 0.013), ((0.11, 0.92, 0.05), (0.192, 0.790, 0.082), 0.048, 0.012)])
def locks_side(P): return cone(mir(P), (0.200, 0.82, 0.050), (0.204, 0.668, 0.070), 0.024, 0.008)
def hair_bun(P):  # búi tóc: gathered in a bun on the nape
    return many(0.02, scalp(P, 0.0, 0.67), bangs(P), locks_side(P), ell(P, V(0, 0.705, -0.232), V(0.082, 0.072, 0.062)))
def braids(P):
    M = mir(P); pts = [(0.232, 0.690, 0.020, 0.036), (0.246, 0.640, 0.045, 0.038), (0.236, 0.590, 0.070, 0.036), (0.222, 0.543, 0.088, 0.033)]
    return many(0.010, *[ell(M, V(x, y, z), V(r, r * 0.86, r)) for x, y, z, r in pts], cone(M, (0.214, 0.500, 0.096), (0.208, 0.455, 0.100), 0.024, 0.010))
def hair_braids(P): return many(0.02, scalp(P, 0.0, 0.67), bangs(P), braids(P))
def ties(P):
    M = mir(P); return ell(M, V(0.217, 0.515, 0.094), V(0.031, 0.014, 0.031))
def hair_long(P):  # tóc dài: down the back
    back = smax(lobe(P, -0.100, [(0.36, 0.105, 0.030), (0.45, 0.145, 0.045), (0.60, 0.195, 0.085), (0.75, 0.215, 0.12)], 0.8, 2.6), P[:, 1] - 0.76, 0.06)
    back = smax(back, 0.385 - P[:, 1] + 0.25 * np.abs(P[:, 0]), 0.03)
    back = smax(back, P[:, 2] + 0.045 - 0.02, 0.03)
    return many(0.03, scalp(P, 0.0, 0.62), bangs(P), locks_side(P), back)
def hair_crew(P):  # đầu đinh: close-cropped
    return scalp(P, 0.0, 0.700, (0.172, 0.150, 0.735)) + 0.004
def beard(P):
    M = mir(P); mo = cone(M, (0.010, 0.710, 0.198), (0.062, 0.690, 0.186), 0.011, 0.005)
    return smin(mo, cone(P, (0, 0.640, 0.150), (0, 0.545, 0.165), 0.032, 0.007, (1, 1, 0.8)), 0.004)
def coi(P):  # nón cối: pith helmet
    dome = smax(ell(P, V(0, 0.875, -0.01), V(0.256, 0.200, 0.262)), 0.872 - P[:, 1], 0.010)
    rr = np.hypot(P[:, 0], P[:, 2] + 0.01); y = 0.872 - 0.10 * np.clip(rr - 0.24, 0, 1)
    brim = smax(rr - 0.335, np.abs(P[:, 1] - y) - 0.010, 0.012)
    return smax(smin(dome, brim, 0.02), -ell(P, V(0, 0.862, -0.01), V(0.238, 0.172, 0.240)), 0.006)
def khan(P):  # khăn rằn / khăn vấn: a scarf rolled twice round the head, the second turn on the first, so that no more than the crown of the hair looks out
    turn = lambda y, r, w: np.hypot(np.hypot(P[:, 0] / 1.03, P[:, 2] + 0.012) - r, (P[:, 1] - y - 0.15 * (P[:, 2] + 0.012)) * 0.85) - w
    ring = smin(turn(0.888, 0.206, 0.036), turn(0.936, 0.158, 0.040), 0.014)
    return smin(ring, many(0.01, cone(P, (0.10, 0.862, -0.215), (0.150, 0.775, -0.225), 0.022, 0.030, (1, 1, 0.5)), ell(P, V(0.09, 0.870, -0.212), V(0.032, 0.026, 0.026))), 0.012)

# ---------- meshing ----------
def grad(f, P, e=1e-4):
    return np.column_stack([(f(P + V(*d)) - f(P - V(*d))) / (2 * e) for d in ((e, 0, 0), (0, e, 0), (0, 0, e))])
def unit(n): return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
def denser(v, t, below, step=0.05): # no edge longer than step where the cloth bends over the hips and knees: a flat stretch would cut the corner there and let the trousers out
    me = bpy.data.meshes.new('m'); me.from_pydata(v.tolist(), [], t.tolist()); bm = bmesh.new(); bm.from_mesh(me)
    for _ in range(3):
        long = [e for e in bm.edges if e.calc_length() > step and min(q.co.y for q in e.verts) < below]
        if not long: break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1); bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.verts.index_update(); v = np.array([q.co for q in bm.verts], float); t = np.array([[q.index for q in g.verts] for g in bm.faces]); bm.free(); bpy.data.meshes.remove(me)
    return v, t
def sculpt(f, lo, hi, faces, h=0.005, below=None):
    lo, hi = V(*lo) - h * V(0.37, 0.41, 0.29), V(*hi); n = np.ceil((hi - lo) / h).astype(int) + 1
    ax = [lo[i] + h * np.arange(n[i]) for i in range(3)]; G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
    D = np.concatenate([f(c) for c in np.array_split(G, max(1, len(G) // 400000))]).reshape(n)
    if min(D[0].min(), D[-1].min(), D[:, 0].min(), D[:, -1].min(), D[:, :, 0].min(), D[:, :, -1].min()) <= 0: raise SystemExit(f'{f}: the shape touches its box')
    v0, t0, _, _ = marching_cubes(D, 0.0, spacing=(h, h, h)); v0 += lo; size = np.ptp(v0, axis=0)
    for goal in range(faces, faces + 60, 6): # until the decimated shape is a clean closed skin: every edge shared by exactly two faces
        me = bpy.data.meshes.new('m'); me.from_pydata(v0.tolist(), [], t0[:, ::-1].tolist()); o = bpy.data.objects.new('m', me); bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.objects.active = o; o.select_set(True)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.dissolve_degenerate(bm, dist=h * 0.08, edges=bm.edges); bm.to_mesh(me); bm.free()
        m = o.modifiers.new('d', 'DECIMATE'); m.ratio = min(1, goal / len(me.polygons)); m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier='d')
        v = np.array([p.co for p in o.data.vertices], float); t = np.array([p.vertices[:] for p in o.data.polygons]); bpy.data.objects.remove(o)
        for _ in range(4): # drop loose fins (a face hanging by one edge)
            E = np.sort(np.stack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]], 1), 2); _, inv, c = np.unique(E.reshape(-1, 2), axis=0, return_inverse=True, return_counts=True); t = t[(c[inv.reshape(-1, 3)] == 1).sum(1) < 2]
        if (np.unique(np.sort(np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0, return_counts=True)[1] == 2).all(): break
    else: raise SystemExit('no clean closed skin found')
    if np.abs(np.ptp(v, axis=0) - size).max() > 3 * h: raise SystemExit(f'decimation ate part of the shape: {np.ptp(v, axis=0)} instead of {size}')
    if below: v, t = denser(v, t, below)
    for _ in range(3): # back onto the shape, then its own normals
        g = grad(f, v); v -= np.clip(f(v), -h, h)[:, None] * g / np.maximum((g * g).sum(1), 0.3)[:, None]
    c = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (c * grad(f, v[t].mean(1))).sum() < 0: t = t[:, ::-1]
    return v, unit(grad(f, v, 0.002)), t
def lathe(prof, seg, centre=(0, 0, 0), tilt=0.0):  # closed profile (r, y) turned about the y axis, hard-edged between bands
    vs, ns, ts = [], [], []
    a = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        nr, ny = y0 - y1, r1 - r0; L = math.hypot(nr, ny) or 1; b = len(vs) and sum(map(len, vs))
        for r, y in ((r0, y0), (r1, y1)):
            vs.append(np.column_stack([np.sin(a) * r, np.full(seg, y), np.cos(a) * r])); ns.append(np.column_stack([np.sin(a) * nr / L, np.full(seg, ny / L), np.cos(a) * nr / L]))
        for i in range(seg):
            j = (i + 1) % seg; q = (b + i, b + j, b + seg + j, b + seg + i)
            if r0 > 1e-6: ts.append((q[0], q[1], q[2])) if r1 > 1e-6 else ts.append((q[0], q[1], q[3]))
            if r1 > 1e-6: ts.append((q[0], q[2], q[3])) if r0 > 1e-6 else ts.append((q[0], q[2], q[3]))
    v, n, t = np.vstack(vs), np.vstack(ns), np.array(ts)
    w = (np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * n[t[:, 0]]).sum(1) < 0; t[w] = t[w][:, ::-1]
    c, s = math.cos(tilt), math.sin(tilt); R = np.array([[1, 0, 0], [0, c, -s], [0, s, c]]); v = v @ R.T; n = n @ R.T
    return v + V(*centre), n, t
def decal(tri2d, lift):  # a flat drawing laid on the face: (points xy, triangles)
    xy, t = tri2d; P = np.column_stack([xy, np.full(len(xy), 0.30)])
    for _ in range(60): P[:, 2] -= np.maximum(head(P), 0) * 0.9 # march in to the skin
    n = unit(grad(head, P, 0.004)); P = P + n * lift; t = np.array(t)
    c = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]]); t[c[:, 2] < 0] = t[c[:, 2] < 0][:, ::-1]; t = t[np.linalg.norm(c, axis=1) > 1e-9]
    return P, n, t
def disc(cx, cy, rx, ry, seg=20, rings=2, rot=0.0, cut=None):
    pts = [(0, 0)]; tr = []
    for k in range(1, rings + 1):
        for i in range(seg): a = 2 * math.pi * i / seg; pts.append((math.cos(a) * k / rings, math.sin(a) * k / rings))
    for i in range(seg):
        j = (i + 1) % seg; tr.append((0, 1 + i, 1 + j))
        for k in range(1, rings): a, b = 1 + (k - 1) * seg, 1 + k * seg; tr += [(a + i, b + i, b + j), (a + i, b + j, a + j)]
    p = np.array(pts) * (rx, ry)
    if cut is not None: p[:, 1] = np.minimum(p[:, 1], cut)
    c, s = math.cos(rot), math.sin(rot); return p @ np.array([[c, s], [-s, c]]) + (cx, cy), tr
def stroke(pts, w0, w1=None):  # a tapering brush line
    p = np.array(pts, float); n = len(p); d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1, keepdims=True); q = np.column_stack([-d[:, 1], d[:, 0]])
    w = np.array([w0 * (0.35 + 0.65 * math.sin(math.pi * (i + 0.5) / n)) if w1 is None else w0 + (w1 - w0) * i / (n - 1) for i in range(n)])[:, None]
    return np.vstack([p + q * w, p - q * w]), [t for i in range(n - 1) for t in ((i, i + 1, n + i + 1), (i, n + i + 1, n + i))]
def flip(s): p, t = s; return p * (-1, 1), t
def both(*shapes): return [x for s in shapes for x in (s, flip(s))]
arc = lambda cx, cy, rx, ry, a0, a1, n=9: [(cx + rx * math.cos(math.radians(a)), cy + ry * math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]

# ---------- skin weights: one rule by place, so clothes and body always bend together ----------
def ramp(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def weights(P, rule):
    n = len(P); W = np.zeros((n, len(BONES))); x, y = np.abs(P[:, 0]), P[:, 1]; L = P[:, 0] >= 0
    if rule == 'head': W[:, BI['head']] = 1; return W
    def side(name, w): W[:, BI[name + '.L']] += np.where(L, w, 0); W[:, BI[name + '.R']] += np.where(L, 0, w)
    up = ramp(y, 0.545, 0.60)                                   # neck into head
    if rule in ('neck', 'braid', 'mane'):
        if rule == 'neck': W[:, BI['head']] = ramp(y, 0.56, 0.61); W[:, BI['neck']] = (1 - ramp(y, 0.56, 0.61)) * ramp(y, 0.50, 0.54); W[:, BI['chest2']] = 1 - W.sum(1)
        else:
            k = ramp(y, 0.40, 0.62) if rule == 'mane' else ramp(y, 0.42, 0.60) * 0.5 + 0.5
            W[:, BI['head']] = k; W[:, BI['chest2']] = 1 - k
        return W
    arm = ramp(x, SH - 0.045, SH + 0.045) * ramp(y, ARM - 0.115, ARM - 0.055) if rule != 'leg' else np.zeros(n)
    e = ramp(x, ELB - 0.028, ELB + 0.028); h = ramp(x, WRI - 0.018, WRI + 0.012)
    side('upperarm', arm * (1 - e)); side('forearm', arm * e * (1 - h)); side('hand', arm * e * h)
    rest = 1 - arm; leg = 1 - ramp(y, HIP - 0.065, HIP + 0.025)
    # the left and right leg part softly at the middle: wide under a hem, narrow between the trouser legs. Layers worn over
    # each other share these numbers, so what is covered at rest stays covered when the legs move
    half = 0.070 if rule == 'panel' else 0.010 + 0.035 * ramp(y, 0.195, 0.240); lr = ramp(P[:, 0], -half, half)
    k = 1 - ramp(y, KNEE - 0.030, KNEE + 0.030); f = 1 - ramp(y, ANKLE - 0.012, ANKLE + 0.018); toe = ramp(P[:, 2], 0.040, 0.066) * f
    if rule == 'panel': toe = f = f * 0; k = k * (0.95 - 0.60 * ramp(P[:, 2], -0.03, 0.05)) # the back panel follows the calf, the front one hangs
    for s, w in (('L', lr), ('R', 1 - lr)):
        q = rest * leg * w; W[:, BI['thigh.' + s]] += q * (1 - k); W[:, BI['shin.' + s]] += q * k * (1 - f); W[:, BI['foot.' + s]] += q * k * f * (1 - toe); W[:, BI['toe.' + s]] += q * k * f * toe
    core = rest * (1 - leg); a, b, c, d = ramp(y, 0.300, 0.350), ramp(y, 0.355, 0.415), ramp(y, 0.42, 0.48), ramp(y, 0.52, 0.56)
    W[:, BI['hips']] += core * (1 - a); W[:, BI['spine']] += core * a * (1 - b); W[:, BI['chest']] += core * b * (1 - c); W[:, BI['chest2']] += core * c * (1 - d); W[:, BI['neck']] += core * d
    return W

PIECES = []  # (piece, colour slot, weights rule, (v, n, t))
def add(piece, slot, rule, mesh): PIECES.append((piece, slot, rule, mesh)); print(f'{piece:12s} {slot:10s} {len(mesh[2]):5d} faces')
bpy.ops.wm.read_factory_settings(use_empty=True)
add('dau', 'skin', 'neck', sculpt(head, (-0.29, 0.43, -0.25), (0.29, 1.01, 0.26), 760))
add('tay', 'skin', 'body', sculpt(hands, (-0.40, 0.42, -0.07), (0.40, 0.58, 0.10), 280, 0.004))
add('canh-tay', 'skin', 'body', sculpt(arms, (-0.40, 0.42, -0.07), (0.40, 0.58, 0.10), 460, 0.004))
# feet belong to the trousers: skin stops a little way up inside the hem, so no knee can show through the cloth
for trousers, hem, rule, faces in (('quan-xan', 0.118, 'leg', 250), ('quan-dai', 0.050, 'leg', 200), ('quan-ao-dai', 0.050, 'panel', 200), ('vay', 0.062, 'panel', 230), ('quan-dui', 0.180, 'leg', 300)):
    add(trousers, 'skin', 'leg' if hem > 0.07 else rule, sculpt(lambda P: feet(P, hem + 0.032), (-0.14, -0.02, -0.09), (0.14, 0.34, 0.13), faces, 0.004))
# chest and bare arms in one; under the vest only its edges are there
add('than', 'skin', 'body', sculpt(lambda P: smax(smin(bust(P), arms(P), 0.03), -(vest(P) + 0.006), 0.004), (-0.40, 0.20, -0.12), (0.40, 0.60, 0.12), 640, 0.004))
add('nguc', 'skin', 'body', sculpt(lambda P: smax(middle(bust(P), P, 0.064), 0.38 - P[:, 1], 0.01), (-0.17, 0.20, -0.12), (0.17, 0.60, 0.12), 160))
add('dep', 'shoe', 'leg', sculpt(sandal, (-0.14, -0.02, -0.09), (0.14, 0.10, 0.14), 340, 0.003))
B0, B1 = (-0.36, 0.02, -0.18), (0.36, 0.60, 0.18)
add('ao-ba-ba', 'shirt', 'body', sculpt(baba, B0, B1, 1000, below=0.32))
add('ao-ba-ba', 'trim', 'body', sculpt(collar, (-0.09, 0.50, -0.09), (0.09, 0.57, 0.09), 120, 0.003))
add('ao-dai', 'shirt', 'panel', sculpt(aodai, B0, B1, 1100, 0.004, below=0.32))
add('ao-dai', 'trim', 'body', sculpt(lambda P: collar(P, 0.057, 0.520, 0.568, 0.008), (-0.09, 0.50, -0.09), (0.09, 0.59, 0.09), 140, 0.003))
add('ao-tu-than', 'shirt', 'panel', sculpt(tuthan, B0, B1, 1100, 0.004, below=0.32))
add('ao-tu-than', 'yem', 'body', sculpt(lambda P: middle(yem(P), P, 0.078), (-0.15, 0.22, -0.03), (0.15, 0.58, 0.13), 260))
add('ao-tu-than', 'sash', 'body', sculpt(sash, (-0.16, 0.16, -0.14), (0.16, 0.38, 0.17), 260, 0.004))
add('ao-hoc-tro', 'shirt', 'body', sculpt(lambda P: shirt(P, 0.232, 0.190, 0.056, 0.064), B0, B1, 900, below=0.32))
add('ao-hoc-tro', 'red', 'body', sculpt(neckerchief, (-0.12, 0.39, -0.12), (0.12, 0.58, 0.15), 260, 0.004))
add('ao-ba-lo', 'shirt', 'body', sculpt(vest, (-0.18, 0.18, -0.14), (0.18, 0.60, 0.14), 760, 0.004, below=0.32))
add('quan-xan', 'pants', 'leg', sculpt(lambda P: pants(P, 0.118, 0.060, 0.060), (-0.18, 0.02, -0.13), (0.18, 0.36, 0.13), 460))
add('quan-xan', 'pantsTrim', 'leg', sculpt(lambda P: cuffs(P, 0.121, 0.0545), (-0.18, 0.08, -0.11), (0.18, 0.16, 0.11), 200, 0.004))
add('quan-dai', 'pants', 'leg', sculpt(lambda P: pants(P, 0.050, 0.060, 0.062), (-0.18, 0.0, -0.13), (0.18, 0.36, 0.13), 480))
add('quan-ao-dai', 'pants', 'panel', sculpt(lambda P: pants(P, 0.050, 0.047, 0.052, 0.272), (-0.18, 0.0, -0.13), (0.18, 0.36, 0.13), 480))
add('quan-dui', 'pants', 'leg', sculpt(lambda P: pants(P, 0.180, 0.060, 0.068), (-0.18, 0.02, -0.13), (0.18, 0.36, 0.13), 400))
add('vay', 'pants', 'panel', sculpt(skirt, (-0.18, 0.02, -0.15), (0.18, 0.38, 0.15), 560))
H0, H1 = (-0.30, 0.34, -0.34), (0.30, 1.08, 0.28)
add('toc-ngan', 'hair', 'head', sculpt(hair_short, H0, H1, 1000, 0.004)); add('toc-bui', 'hair', 'head', sculpt(hair_bun, H0, H1, 1000, 0.004))
add('toc-bim', 'hair', 'braid', sculpt(hair_braids, H0, H1, 1250, 0.004)); add('toc-bim', 'red', 'braid', sculpt(ties, (-0.27, 0.48, 0.04), (0.27, 0.55, 0.15), 96, 0.004))
add('toc-dai', 'hair', 'mane', sculpt(hair_long, H0, H1, 1050, 0.004)); add('toc-dinh', 'hair', 'head', sculpt(hair_crew, H0, H1, 600, 0.004))
add('rau', 'beard', 'head', sculpt(beard, (-0.10, 0.51, 0.10), (0.10, 0.74, 0.24), 160, 0.003))
# hats: nón lá and nón quai thao turned on a lathe in bands of two straw tones; nón cối and khăn sculpted
def straw(piece, prof, seg, centre, tilt, under): # prof: the outer line from the tip to the brim; under: the line back inside
    for slot, pick in (('straw', 0), ('strawTrim', 1)):
        for i, (a, b) in enumerate(zip(prof, prof[1:])):
            if i % 2 == pick: add(piece, slot, 'head', lathe([a, b], seg, centre, tilt))
    add(piece, 'strawIn', 'head', lathe(under, seg, centre, tilt))
R, HT = 0.375, 0.285
def nonla():
    ks = [0.0]
    for i in range(1, 7): ks += [i / 6 - 0.018, i / 6]
    out = [(0.0, HT)] + [(R * k, HT * (1 - k) + 0.010 * math.sin(math.pi * k)) for k in ks[1:]]
    return out, [out[-1], (R - 0.012, -0.010), (0.0, HT - 0.022)]
o, u = nonla(); straw('non-la', o, 28, (0, 0.892, -0.012), -0.12, u)
qt = [(0.0, 0.118), (0.150, 0.118), (0.178, 0.108), (0.192, 0.062), (0.210, 0.052), (0.27, 0.046), (0.285, 0.046), (0.37, 0.052), (0.39, 0.056)]
straw('non-quai-thao', qt, 28, (0, 0.918, -0.012), -0.10, [(0.39, 0.056), (0.392, 0.018), (0.376, 0.018), (0.372, 0.034), (0.200, 0.028), (0.176, 0.094), (0.0, 0.100)])
def ribbons(P): return cone(mir(P), (0.232, 0.915, 0.035), (0.226, 0.60, 0.075), 0.012, 0.018, (1, 1, 0.4))
add('non-quai-thao', 'red', 'braid', sculpt(ribbons, (-0.27, 0.56, 0.0), (0.27, 0.94, 0.11), 120, 0.004))
add('non-coi', 'coi', 'head', sculpt(coi, (-0.36, 0.83, -0.37), (0.36, 1.10, 0.36), 600)); add('khan', 'scarf', 'head', sculpt(khan, (-0.27, 0.72, -0.31), (0.27, 1.04, 0.26), 600))
# faces
EX, EY = 0.084, 0.768
def face(piece, slot, shapes, lift):
    vs, ns, ts, b = [], [], [], 0
    for s in shapes: v, n, t = decal(s, lift); vs.append(v); ns.append(n); ts.append(t + b); b += len(v)
    add(piece, slot, 'head', (np.vstack(vs), np.vstack(ns), np.vstack(ts)))
shine = [disc(k * EX + 0.012, EY + 0.019, 0.0115, 0.0135, 12, 1) for k in (-1, 1)] + [disc(k * EX - 0.011, EY - 0.021, 0.0055, 0.0060, 10, 1) for k in (-1, 1)]
eye = both(disc(EX, EY, 0.0335, 0.0430)); iris = both(disc(EX, EY - 0.012, 0.0235, 0.0250, 18, 1))
face('mat-tron', 'ink', eye, 0.0015); face('mat-tron', 'iris', iris, 0.0028); face('mat-tron', 'white', shine, 0.0041)
face('mat-mi', 'ink', eye + both(stroke([(EX + 0.024, EY + 0.028), (EX + 0.040, EY + 0.040), (EX + 0.050, EY + 0.056)], 0.0060, 0.0012), stroke([(EX + 0.030, EY + 0.016), (EX + 0.046, EY + 0.024), (EX + 0.058, EY + 0.036)], 0.0055, 0.0012)), 0.0015)
face('mat-mi', 'iris', iris, 0.0028); face('mat-mi', 'white', shine, 0.0041)
face('mat-cuoi', 'ink', both(stroke(arc(EX, EY - 0.016, 0.036, 0.034, 168, 12, 11), 0.0078)), 0.0015)
face('mat-dai', 'ink', both(disc(EX, EY, 0.0400, 0.0290, rot=0.10), stroke([(EX + 0.020, EY + 0.022), (EX + 0.040, EY + 0.018), (EX + 0.054, EY + 0.026)], 0.0060, 0.0012)), 0.0015)
face('mat-dai', 'iris', both(disc(EX, EY - 0.007, 0.0230, 0.0170, 18, 1)), 0.0028); face('mat-dai', 'white', [disc(k * EX + 0.012, EY + 0.011, 0.0100, 0.0095, 12, 1) for k in (-1, 1)], 0.0041)
BY = 0.838
face('may-cong', 'brow', both(stroke(arc(EX + 0.002, BY - 0.020, 0.038, 0.022, 150, 30, 8), 0.0066)), 0.0015)
face('may-thang', 'brow', both(stroke([(EX - 0.032, BY - 0.002), (EX, BY + 0.001), (EX + 0.034, BY - 0.001)], 0.0066)), 0.0015)
face('may-rau', 'brow', both(stroke(arc(EX + 0.002, BY - 0.022, 0.042, 0.024, 156, 24, 8), 0.0115)), 0.0015)
MY = 0.690
face('mieng-cuoi', 'lips', [stroke(arc(0, MY + 0.018, 0.040, 0.030, 200, 340, 11), 0.0052)], 0.0015)
face('mieng-chum', 'lips', [disc(0, MY - 0.002, 0.0150, 0.0120, 14, 1)], 0.0015)
face('mieng-mim', 'lips', [stroke([(-0.026, MY - 0.002), (0, MY - 0.004), (0.026, MY - 0.002)], 0.0050)], 0.0015)
face('mieng-ha', 'mouth', [disc(0, MY + 0.010, 0.0400, 0.0400, 24, 2, cut=0.004)], 0.0015); face('mieng-ha', 'tongue', [disc(0, MY - 0.017, 0.0200, 0.0100, 14, 1)], 0.0028)
face('mieng-ha', 'white', [(np.array([(-0.030, MY + 0.0135), (0.030, MY + 0.0135), (0.026, MY + 0.006), (-0.026, MY + 0.006)]), [(0, 1, 2), (0, 2, 3)])], 0.0028)
face('ma-hong', 'blush', both(disc(0.132, 0.708, 0.0300, 0.0205)), 0.0010)
# trims laid on the shirts: placket, buttons, pockets
def laid(f, xy, t, lift):
    P = np.column_stack([xy, np.full(len(xy), 0.20)])
    for _ in range(80): P[:, 2] -= np.maximum(f(P), 0) * 0.8
    n = unit(grad(f, P, 0.004)); return P + n * lift, n, np.array(t)
def strip(f, x0, x1, y0, y1, nx, ny):
    xs, ys = np.linspace(x0, x1, nx), np.linspace(y0, y1, ny); xy = np.array([(x, y) for y in ys for x in xs])
    return laid(f, xy, [q for j in range(ny - 1) for i in range(nx - 1) for a in [j * nx + i] for q in ((a, a + 1, a + nx + 1), (a, a + nx + 1, a + nx))], 0.0028)
def join(ms):
    b = np.cumsum([0] + [len(m[0]) for m in ms]); return np.vstack([m[0] for m in ms]), np.vstack([m[1] for m in ms]), np.vstack([m[2] + k for m, k in zip(ms, b)])
def buttons(f, ys, x=0.0, r=0.0085):
    out = []
    for y in ys:
        P, n, _ = laid(f, np.array([(x, y)]), [(0, 0, 0)], 0.001); c, n = P[0], n[0]
        u = np.cross(n, V(0, 1, 0)); u /= np.linalg.norm(u); w = np.cross(n, u); a = np.linspace(0, 2 * np.pi, 8, endpoint=False)
        ring = [c + (u * math.cos(k) + w * math.sin(k)) * r for k in a]; mid = [c + (u * math.cos(k) + w * math.sin(k)) * r * 0.6 + n * r * 0.55 for k in a]
        v = np.array(ring + mid + [c + n * r * 0.7, c - n * 0.002]); t = []
        for i in range(8): j = (i + 1) % 8; t += [(i, j, 8 + j), (i, 8 + j, 8 + i), (8 + i, 8 + j, 16), (j, i, 17)]
        t = np.array(t); q = np.cross(v[t[0][1]] - v[t[0][0]], v[t[0][2]] - v[t[0][0]])
        if q @ (v[t[0]].mean(0) - c) < 0: t = t[:, ::-1]
        out.append((v, unit(v - (c - n * r * 0.4)), t))
    return join(out)
add('ao-ba-ba', 'trim', 'body', strip(baba, -0.0075, 0.0075, 0.246, 0.500, 2, 9))
add('ao-ba-ba', 'button', 'body', buttons(baba, (0.275, 0.325, 0.375, 0.425, 0.475)))
add('ao-ba-ba', 'trim', 'body', join([strip(baba, k * 0.066 - 0.028, k * 0.066 + 0.028, 0.312, 0.320, 5, 2) for k in (-1, 1)]))
white_shirt = lambda P: shirt(P, 0.232, 0.190, 0.056, 0.064)
add('ao-hoc-tro', 'trim', 'body', strip(white_shirt, -0.0060, 0.0060, 0.246, 0.490, 2, 9)); add('ao-hoc-tro', 'button', 'body', buttons(white_shirt, (0.275, 0.330, 0.385)))

# ---------- write the glb: the old file's clips on the new skeleton ----------
raw = open(src, 'rb').read(); jl = struct.unpack('<I', raw[12:16])[0]; J = json.loads(raw[20:20 + jl]); B = raw[28 + jl:]
def acc(i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; n = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']]
    return np.frombuffer(B, 'f4', a['count'] * n, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, n)
sk = J['skins'][0]; node = {J['nodes'][i]['name']: i for i in sk['joints']}
world = {J['nodes'][i]['name']: np.linalg.inv(m.reshape(4, 4).T) for i, m in zip(sk['joints'], acc(sk['inverseBindMatrices']))}
parent = {J['nodes'][c]['name']: J['nodes'][i]['name'] for i in sk['joints'] for c in J['nodes'][i].get('children', [])}
new = {}
for b in BONES: m = world[b].copy(); m[:3, :3] /= np.linalg.norm(m[:3, :3], axis=0); m[:3, 3] = JOINT[b]; new[b] = m
local = {b: np.linalg.inv(new[parent[b]]) @ new[b] if b in parent else new[b] for b in BONES}
out = {'asset': {'version': '2.0', 'generator': 'lang-ta chibi_build.py'}, 'scene': 0, 'scenes': [{'nodes': []}], 'nodes': [], 'meshes': [], 'materials': [], 'accessors': [], 'bufferViews': [], 'animations': [], 'skins': []}
buf = bytearray()
def put(arr, kind, comp, target=None, norm=False, mm=False):
    while len(buf) % 4: buf.append(0)
    v = {'buffer': 0, 'byteOffset': len(buf), 'byteLength': arr.nbytes}
    if target: v['target'] = target
    buf.extend(arr.tobytes()); out['bufferViews'].append(v)
    a = {'bufferView': len(out['bufferViews']) - 1, 'componentType': comp, 'count': len(arr), 'type': kind}
    if norm: a['normalized'] = True
    if mm: a['min'] = np.atleast_1d(arr.min(0)).tolist(); a['max'] = np.atleast_1d(arr.max(0)).tolist()
    out['accessors'].append(a); return len(out['accessors']) - 1
def quat(m):
    w = math.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    if w > 1e-4: return [float((m[2, 1] - m[1, 2]) / (4 * w)), float((m[0, 2] - m[2, 0]) / (4 * w)), float((m[1, 0] - m[0, 1]) / (4 * w)), w]
    k = int(np.argmax(np.diag(m)[:3])); q = [0.0] * 4; i, j = (k + 1) % 3, (k + 2) % 3; s = math.sqrt(max(0, 1 + m[k, k] - m[i, i] - m[j, j])) * 2
    q[k] = s / 4; q[i] = float((m[i, k] + m[k, i]) / s); q[j] = float((m[j, k] + m[k, j]) / s); q[3] = float((m[j, i] - m[i, j]) / s); return q
for b in BONES: out['nodes'].append({'name': b, 'translation': [round(float(x), 6) for x in local[b][:3, 3]], 'rotation': quat(local[b])})
for c, p in parent.items(): out['nodes'][BI[p]].setdefault('children', []).append(BI[c])
out['skins'].append({'joints': list(range(len(BONES))), 'inverseBindMatrices': put(np.array([np.linalg.inv(new[b]).T.ravel() for b in BONES], 'f4'), 'MAT4', 5126), 'skeleton': BI['hips']})
rig = len(out['nodes']); out['nodes'].append({'name': 'rig', 'children': [BI['hips']]}); out['scenes'][0]['nodes'] = [rig]
mats = {}
for piece in dict.fromkeys(p[0] for p in PIECES):
    prims = []
    for slot in dict.fromkeys(p[1] for p in PIECES if p[0] == piece):
        ms = [(m, weights(m[0], rule)) for pc, s, rule, m in PIECES if pc == piece and s == slot]
        W = np.vstack([w for _, w in ms]); v, n, t = join([m for m, _ in ms])
        top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w /= w.sum(1, keepdims=True); q = np.round(w * 255).astype(int); q[:, 0] += 255 - q.sum(1); top[q == 0] = 0
        if slot not in mats: mats[slot] = len(out['materials']); out['materials'].append({'name': slot, 'pbrMetallicRoughness': {'baseColorFactor': [0.8, 0.8, 0.8, 1], 'metallicFactor': 0, 'roughnessFactor': 0.9}})
        prims.append({'attributes': {'POSITION': put(v.astype('f4'), 'VEC3', 5126, 34962, mm=True), 'NORMAL': put(n.astype('f4'), 'VEC3', 5126, 34962), 'JOINTS_0': put(top.astype('u1'), 'VEC4', 5121, 34962), 'WEIGHTS_0': put(q.astype('u1'), 'VEC4', 5121, 34962, True)},
                      'indices': put(t.astype('u2').ravel(), 'SCALAR', 5123, 34963), 'material': mats[slot]})
    out['meshes'].append({'name': piece, 'primitives': prims}); out['nodes'].append({'name': piece, 'mesh': len(out['meshes']) - 1, 'skin': 0}); out['nodes'][rig]['children'].append(len(out['nodes']) - 1)
times = {}
CALM = {'walk': 0.78, 'run': 0.84, 'sprint': 0.88, 'carry': 0.80, **{n: 0.7 for n in ('idle', 'talk', 'interact-right', 'fold-arms', 'yes', 'eat', 'fish', 'water')}} # and a narrower stance
FLYING = ('swim', 'climb', 'sit')
def swing(r, q, k): # turn k of the way from the rest pose r to q
    q = q / np.linalg.norm(q); d = r @ q; q = q if d >= 0 else -q; t = math.acos(min(1, abs(d)))
    return q if t < 1e-4 else (math.sin((1 - k) * t) * r + math.sin(k * t) * q) / math.sin(t)
k = JOINT['hips'][1] / world['hips'][1, 3]; hip0 = world['hips'][:3, 3]
def fk(vals, f, b): # world matrix of a bone at frame f of a clip
    m = np.eye(4); q = vals.get((b, 'rotation')); q = quat(local[b]) if q is None else q[1][min(f, len(q[1]) - 1)]; x, y, z, w = q / np.linalg.norm(q)
    m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    t = vals.get((b, 'translation')); m[:3, 3] = local[b][:3, 3] if t is None else t[1][min(f, len(t[1]) - 1)]
    return fk(vals, f, parent[b]) @ m if b in parent else m
for a in J['animations']:
    vals = {}
    for c in a['channels']:
        b = J['nodes'][c['target']['node']].get('name'); path = c['target']['path']; s = a['samplers'][c['sampler']]
        if b not in BI or not (path == 'rotation' or path == 'translation' and b == 'hips'): continue # only the hips travel; lengths come from the new skeleton
        ti, val = acc(s['input']), acc(s['output'])
        if path == 'translation': val = (JOINT['hips'] + (val - hip0) * k).astype('f4') # the hips' own frame is the world's: they have no parent bone
        elif b[:5] in ('thigh', 'shin.', 'foot.') and a['name'] in CALM: # these legs are longer than the old ones: the same ground with a calmer swing
            r = np.array(quat(local[b])); r /= np.linalg.norm(r); val = np.array([swing(r, q, CALM[a['name']]) for q in val], 'f4')
        if path == 'rotation' and np.abs(val - val[0]).max() < 1e-4: ti, val = ti[:1], val[:1]
        vals[b, path] = [ti, val]
    if a['name'] not in FLYING: # the lower foot always stands on the ground: nobody sinks or floats
        ht = vals['hips', 'translation']
        low = np.array([min(fk(vals, f, b)[1, 3] - JOINT[b][1] for b in ('foot.L', 'foot.R', 'toe.L', 'toe.R')) for f in range(len(ht[1]))])
        if a['name'] in ('run', 'sprint', 'jump'): low = np.minimum(low, 0) # both feet may leave the ground, neither goes under
        ht[1] = (ht[1] - np.outer(low, (0, 1, 0))).astype('f4')
    ch, sm = [], []
    for (b, path), (ti, val) in vals.items():
        key = ti.tobytes()
        if key not in times: times[key] = put(ti, 'SCALAR', 5126, mm=True)
        q = np.round(val * 32767).astype('i2') if path == 'rotation' else val
        sm.append({'input': times[key], 'output': put(q, 'VEC4', 5122, norm=True) if path == 'rotation' else put(q, 'VEC3', 5126), 'interpolation': 'LINEAR'})
        ch.append({'sampler': len(sm) - 1, 'target': {'node': BI[b], 'path': path}})
    out['animations'].append({'name': a['name'], 'channels': ch, 'samplers': sm})
while len(buf) % 4: buf.append(0)
out['buffers'] = [{'byteLength': len(buf)}]; js = json.dumps(out, separators=(',', ':')).encode(); js += b' ' * (-len(js) % 4)
open(dst, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(buf)) + struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(buf), 0x004E4942) + bytes(buf))
print('done', dst, 28 + len(js) + len(buf), 'bytes')
