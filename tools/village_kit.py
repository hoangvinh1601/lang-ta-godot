# Làng Ta village kit: houses you can walk into, the đình, market stalls, gate, well, bamboo bed, swing, bell,
# haystack, fence, school, kiln, stage, shrine. Built in Blender from code (no sign-in, no paid tools), textured with
# Poly Haven (CC0) photos softened to a bright cartoon look, UVs laid out in metres so every texture has the same scale.
# Run: python kit.py <out dir>. Blender axes: z up, the front of every model faces -y (glTF +z, the game's front).
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix
OUT = sys.argv[-1]; TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tex2')
os.makedirs(OUT, exist_ok=True)
MATS = {}

def mat(name, tex=None, col=(1, 1, 1), rough=0.9):
    key = name
    if key in MATS: return MATS[key]
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = rough
    if tex and os.path.exists(os.path.join(TEX, tex + '.jpg')): # both builds paint by the material's name, so the kit also builds without its old pictures
        t = m.node_tree.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(os.path.join(TEX, tex + '.jpg'), check_existing=True)
        m.node_tree.links.new(t.outputs['Color'], b.inputs['Base Color'])
    else:
        b.inputs['Base Color'].default_value = (*col, 1)
    MATS[key] = m; return m

def new_obj(name, parts):
    """parts: list of (bmesh builder fn, material, uv metres). Each builder adds geometry to a bmesh."""
    me = bpy.data.meshes.new(name); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new(); uv = bm.loops.layers.uv.new('UVMap'); slots = []; chunky_faces = set()
    for build, m, s in parts:
        if m not in slots: slots.append(m)
        before = set(bm.faces)
        build(bm)
        new = [f for f in bm.faces if f not in before]
        vs = {v for f in new for v in f.verts}
        if vs:
            lo = Vector([min(v.co[i] for v in vs) for i in range(3)]); hi = Vector([max(v.co[i] for v in vs) for i in range(3)])
            if min(hi - lo) > 0.25: chunky_faces.update(new)
        for f in bm.faces:
            if f in before: continue
            f.material_index = slots.index(m)
            n = f.normal.normalized()  # project on the face's own plane: the same scale on walls, floors and roof slopes
            ua = Vector((1, 0, 0)) if abs(n.z) > 0.9 else Vector((0, 0, 1)).cross(n).normalized()
            va = n.cross(ua).normalized()
            for l in f.loops:
                p = l.vert.co
                l[uv].uv = (p.dot(ua) / s, p.dot(va) / s)
    bm.normal_update(); bm.faces.index_update(); chunky = {f.index for f in chunky_faces}
    # toy / clay look: round the square corners of every chunky piece, so each catches a highlight like a painted
    # wooden toy. Thin bars, cords and round posts stay as they are: they would only add faces the eye never sees.
    hard = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 1.3 and all(f.index in chunky for f in e.link_faces)]
    if hard: bmesh.ops.bevel(bm, geom=hard, offset=BEVEL, offset_type='OFFSET', segments=1, profile=0.5, affect='EDGES', clamp_overlap=True)
    for f in bm.faces: f.smooth = True
    bm.normal_update(); bm.to_mesh(me); bm.free()
    for m in slots: me.materials.append(m)
    wn = ob.modifiers.new('wn', 'WEIGHTED_NORMAL'); wn.keep_sharp = True; wn.weight = 100; wn.mode = 'FACE_AREA' # big faces stay flat, the rounded edges shade smooth
    return ob
BEVEL = 0.045 # metres: a soft rounded edge, about a finger's width on a house

def cube(c, size, rot=0.0):
    def b(bm):
        r = bmesh.ops.create_cube(bm, size=1.0)['verts']
        M = Matrix.Translation(Vector(c)) @ Matrix.Rotation(rot, 4, 'Z') @ Matrix.Diagonal((*size, 1))
        bmesh.ops.transform(bm, matrix=M, verts=r)
    return b

def cyl(c, r, h, seg=8, r2=None, axis='Z', rot=0.0):
    def b(bm):
        out = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)['verts']
        R = Matrix.Identity(4) if axis == 'Z' else Matrix.Rotation(math.pi / 2, 4, 'Y' if axis == 'X' else 'X')
        bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(c)) @ Matrix.Rotation(rot, 4, 'Z') @ R, verts=out)
    return b

def poly(pts):  # one face from points (closed outline)
    def b(bm):
        vs = [bm.verts.new(p) for p in pts]; bm.faces.new(vs)
    return b

def sheet(low, high, t):  # one roof slope, both halves cut alike: points along its lower and upper edge, left to right, thickened along the slope's normal by t. One piece, so no seam shows; the underside is a copy of the top, so it never comes out through it
    def b(bm):
        n = (Vector(low[1]) - Vector(low[0])).cross(Vector(high[0]) - Vector(low[0])).normalized() * t; edge = [*low, *reversed(high)]; m = len(edge)
        top = [bm.verts.new(p) for p in edge]; bot = [bm.verts.new(Vector(p) - n) for p in edge]
        for i in range(len(low) - 1):
            for k in ((i, i + 1, m - 2 - i), (i, m - 2 - i, m - 1 - i)) if 2 * i < len(low) - 1 else ((i, i + 1, m - 1 - i), (i + 1, m - 2 - i, m - 1 - i)): bm.faces.new([top[q] for q in k]); bm.faces.new([bot[q] for q in reversed(k)])
        for i in range(m): bm.faces.new([top[i], bot[i], bot[(i + 1) % m], top[(i + 1) % m]])
    return b
def slab(quad, t): return sheet(quad[:2], [quad[3], quad[2]], t)

def gable_roof(w, d, y_eave, rise, over, thick, curl=0.0):
    """Two sloped slabs meeting at a ridge along x. curl lifts the four corners (đầu đao on the đình)."""
    x0, x1 = -w / 2 - over, w / 2 + over; z_r = y_eave + rise
    yf, yb = -d / 2 - over, d / 2 + over
    eave = [(x0, curl), (x0 + (x1 - x0) * 0.2, 0), (x1 - (x1 - x0) * 0.2, 0), (x1, curl)] if curl else [(x0, 0), (x1, 0)]  # the middle of a curled eave stays low, the corners rise
    front = [(x, yf, y_eave + up) for x, up in eave]; back = [(x, yb, y_eave + up) for x, up in reversed(eave)]; ridge = [(x, 0, z_r) for x, _ in eave]
    return [sheet(front, ridge, thick), sheet(back, ridge[::-1], thick)]

def under_roof(w, d, y_eave, rise, over, thick, curl=0.0, ends_only=False):
    """What closes a building between its walls and gable_roof(...): the ends, up along both slopes, and a strip on the long walls.
    Asked for with the same numbers as the roof, so there is no gap to see the dark through."""
    deep = d / 2 + over; u = max(0.0, 1 - over / (0.4 * (w / 2 + over))) if curl else 0.0  # how far along the curl the end walls stand: the roof over them has risen by u, less only near the ridge
    at = lambda y, u: y_eave + rise * (1 - abs(y) / deep) + curl * min(u, abs(y) / deep) - thick * 0.6  # the roof over the wall, a little into its underside
    out = []
    for sx in (-1, 1):
        x = sx * w / 2; bend = [u * deep] if 0 < u * deep < d / 2 else []
        pts = [(x, -d / 2, y_eave), (x, d / 2, y_eave)] + [(x, y, at(y, u)) for y in [d / 2, *bend, 0, *[-b for b in bend], -d / 2]]
        out += [poly(pts), poly(pts[::-1])]
    top = at(d / 2, 0.0)
    if not ends_only: out += [cube((0, sy * (d / 2 - 0.1), (y_eave + top) / 2), (w - 0.02, 0.18, top - y_eave)) for sy in (-1, 1)]
    return out

def walls(w, d, h, t, z0, door=1.6, door_h=2.2, windows=(), back_window=False):
    """Four walls with a door in the front (-y) and window holes (x centres) on the front; returns cube builders."""
    p = []; hw, hd = w / 2, d / 2
    p.append(cube((0, hd - t / 2, z0 + h / 2), (w, t, h)))                     # back
    for sx in (-1, 1): p.append(cube((sx * (hw - t / 2), 0, z0 + h / 2), (t, d - 2 * t, h)))  # sides
    # front: pieces around the door and windows
    holes = sorted([(-door / 2, door / 2, 0, door_h)] + [(x - 0.45, x + 0.45, 1.0, 1.9) for x in windows])
    x = -hw
    for a, b2, lo, hi in holes:
        if a > x: p.append(cube(((x + a) / 2, -hd + t / 2, z0 + h / 2), (a - x, t, h)))
        if lo > 0: p.append(cube(((a + b2) / 2, -hd + t / 2, z0 + lo / 2), (b2 - a, t, lo)))
        p.append(cube(((a + b2) / 2, -hd + t / 2, z0 + (hi + h) / 2), (b2 - a, t, h - hi)))
        x = b2
    p.append(cube(((x + hw) / 2, -hd + t / 2, z0 + h / 2), (hw - x, t, h)))
    return p

def window_glow(xs, hd, z0, top=1.9, low=1.0):  # a warm lit pane behind each window, seen from outside only
    return [(poly([(x - 0.45, -hd + 0.14, z0 + low), (x + 0.45, -hd + 0.14, z0 + low), (x + 0.45, -hd + 0.14, z0 + top), (x - 0.45, -hd + 0.14, z0 + top)]), GLOW, 1.0) for x in xs]

def lantern(x, y, z_hook, drop=0.45):  # đèn lồng: a red paper lantern on a cord, gold caps top and bottom
    zc = z_hook - drop - 0.2
    return [(cyl((x, y, z_hook - drop / 2), 0.012, drop, 4), DARK, 1.0), (cyl((x, y, zc), 0.2, 0.36, 10), LANTERN, 1.0),
            (cyl((x, y, zc + 0.2), 0.1, 0.05, 8), GOLD, 1.0), (cyl((x, y, zc - 0.2), 0.1, 0.05, 8), GOLD, 1.0), (cyl((x, y, zc - 0.3), 0.015, 0.15, 4), LANTERN, 1.0)]

def flower_pot(x, y, z, k=0):  # chậu hoa: a clay pot, a round green bush, a few bright flowers
    return [(cyl((x, y, z + 0.2), 0.24, 0.4, 10, 0.18), JAR, 1.0), (cyl((x, y, z + 0.5), 0.28, 0.2, 10, 0.34), LEAF, 1.0), (cyl((x, y, z + 0.72), 0.34, 0.26, 10, 0.12), LEAF, 1.0)] + \
           [(cyl((x + 0.17 * math.cos(a), y + 0.17 * math.sin(a), z + 0.82), 0.1, 0.1, 6), FRUIT[(k + j) % 3], 1.0) for j, a in enumerate((0.3, 2.4, 4.4))]

def window_bars(xs, hd, z0, wood):  # wooden bars (song cửa) in each window
    p = []
    for x in xs:
        for k in range(5): p.append(cube((x - 0.36 + k * 0.18, -hd + 0.1, z0 + 1.45), (0.05, 0.06, 0.9)))
        p.append(cube((x, -hd + 0.05, z0 + 0.98), (1.0, 0.16, 0.06)))
    return [(b, wood, 1.0) for b in p]

def export(name, objs, extra=None):
    for o in bpy.context.scene.objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + '.gltf'), export_format='GLTF_SEPARATE', use_selection=True,
                              export_image_format='NONE', export_apply=True) # the games paint by material name: no pictures
    for o in objs: bpy.data.objects.remove(o, do_unlink=True)
    print('built', name)

def clear():
    for o in list(bpy.context.scene.objects): bpy.data.objects.remove(o, do_unlink=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
WALL = mat('vach-voi', 'vach-voi'); MUD = mat('vach-dat', 'vach-dat'); TILE = mat('ngoi', 'ngoi'); THATCH = mat('tranh', 'tranh')
WOOD = mat('go', 'go'); PLANK = mat('van', 'van'); BAMBOO = mat('tre', 'tre'); FLOOR = mat('gach', 'gach'); BRICK = mat('gach-the', 'gach-the')
DIRT = mat('dat', 'dat'); RED = mat('son-do', None, (0.75, 0.13, 0.08), 0.6); GOLD = mat('vang', None, (0.95, 0.72, 0.2), 0.4)
CLOTH = [mat('vai-%d' % i, None, c, 0.95) for i, c in enumerate([(0.9, 0.3, 0.25), (0.2, 0.55, 0.85), (0.95, 0.75, 0.2), (0.35, 0.65, 0.3)])]
GLOW = mat('den-cua', None, (1.0, 0.78, 0.42), 0.6); LANTERN = mat('den-long', None, (0.95, 0.25, 0.12), 0.5)  # lit windows, red lanterns: the game makes them glow
DARK = mat('toi', None, (0.18, 0.12, 0.08), 0.9); JAR = mat('sanh', None, (0.55, 0.3, 0.18), 0.5)
FRUIT = [mat('qua-%d' % i, None, c, 0.6) for i, c in enumerate([(0.95, 0.55, 0.1), (0.85, 0.15, 0.1), (0.95, 0.85, 0.2), (0.4, 0.7, 0.2)])]
LEAF = mat('la', None, (0.3, 0.62, 0.22), 0.9)

# --- houses -------------------------------------------------------------------------------------------------------
W, D, H, T, Z0 = 6.0, 4.4, 2.6, 0.2, 0.35  # walls (outside), wall height, thickness, plinth top

def house(name, thatch):
    wall = MUD if thatch else WALL; roof_m = THATCH if thatch else TILE
    body = [(cube((0, 0, Z0 / 2), (W + 1.0, D + 2.4, Z0)), FLOOR, 1.2)]  # nền: plinth with the porch (hiên) in front
    body += [(cube((0, -D / 2 - 1.1 - 0.35, 0.09), (2.2, 0.6, 0.18)), BRICK, 1.0)]  # a step up to the porch
    body += [(b, wall, 2.5) for b in walls(W, D, H, T, Z0, windows=(-1.9, 1.9))]
    body += window_bars((-1.9, 1.9), D / 2, Z0, WOOD) + window_glow((-1.9, 1.9), D / 2, Z0)
    for x in (-1.6, 1.6): body += lantern(x, -D / 2 - 1.0, Z0 + 2.77)
    body += flower_pot(-W / 2 - 0.05, -D / 2 - 1.6, Z0, 0) + flower_pot(W / 2 - 0.4, -D / 2 - 1.55, Z0, 1)
    for x in (-W / 2 - 0.2, -1.0, 1.0, W / 2 + 0.2):  # porch posts
        body.append((cyl((x, -D / 2 - 1.0, Z0 + 1.45), 0.12, 2.9 if not thatch else 2.7, 8), BAMBOO if thatch else WOOD, 1.0))
    body.append((cube((0, -D / 2 - 1.0, Z0 + 2.85), (W + 0.8, 0.16, 0.16)), BAMBOO if thatch else WOOD, 1.0))  # beam under the eave
    # doors: two leaves swung open inwards, a frame
    for sx in (-1, 1):
        body.append((cube((sx * 0.8, -D / 2 + 0.6, Z0 + 1.1), (0.06, 0.75, 2.2), 0), PLANK, 1.0))
    body.append((cube((0, -D / 2 + 0.05, Z0 + 2.25), (1.9, 0.26, 0.12)), WOOD, 1.0))
    # inside: a phản (wooden bed-table), the family altar with incense and fruit, a chest, a water jar by the door outside
    body.append((cube((-1.5, 0.9, Z0 + 0.45), (2.0, 1.3, 0.12)), PLANK, 1.0))
    for x in (-2.35, -0.65):
        for y in (0.35, 1.45): body.append((cube((x, y, Z0 + 0.2), (0.12, 0.12, 0.4)), WOOD, 1.0))
    body.append((cube((1.4, D / 2 - 0.55, Z0 + 0.5), (1.6, 0.55, 1.0)), WOOD, 1.0))      # altar (bàn thờ)
    body.append((cube((1.4, D / 2 - 0.55, Z0 + 1.02), (1.7, 0.6, 0.05)), RED, 1.0))
    body.append((cyl((1.4, D / 2 - 0.5, Z0 + 1.14), 0.12, 0.18, 8), GOLD, 1.0))            # bát hương
    for k, x in enumerate((0.9, 1.9)): body.append((cyl((x, D / 2 - 0.5, Z0 + 1.12), 0.1, 0.12, 6), FRUIT[k], 1.0))
    wy = D / 2 - T  # over the altar on the back wall: a red lacquer board with a gold rim and the round sign of long life
    body.append((cube((1.4, wy - 0.05, Z0 + 1.75), (1.1, 0.05, 0.8)), GOLD, 1.0)); body.append((cube((1.4, wy - 0.075, Z0 + 1.75), (0.96, 0.05, 0.66)), RED, 1.0))
    for r, k, m in ((0.25, 0.105, GOLD), (0.19, 0.11, RED), (0.12, 0.115, GOLD), (0.06, 0.12, RED)): body.append((cyl((1.4, wy - k, Z0 + 1.75), r, 0.02, 16, axis='Y'), m, 1.0))
    for sx in (-1, 1): body.append((cube((1.4 + sx * 0.36, wy - 0.105, Z0 + 1.75), (0.05, 0.02, 0.4)), GOLD, 1.0))
    body.append((cube((2.2, -0.2, Z0 + 0.35), (0.9, 0.5, 0.7)), WOOD, 1.0))               # rương (chest)
    body.append((cyl((2.4, -D / 2 - 0.9, Z0 + 0.4), 0.32, 0.8, 10, 0.22), JAR, 1.0))       # chum nước
    roof = gable_roof(W, D, Z0 + H, 1.9, 0.9 if not thatch else 1.1, 0.12 if not thatch else 0.35)
    # the porch roof continues the front slope down over the posts
    roof_parts = [(b, roof_m, 2.0) for b in roof]
    ridge = [(cyl((0, 0, Z0 + H + 1.95), 0.12, W + 2.0, 6, axis='X'), roof_m if thatch else TILE, 1.0)]
    porch = slab([(-W / 2 - 0.9, -D / 2 - 1.5, Z0 + 2.55), (W / 2 + 0.9, -D / 2 - 1.5, Z0 + 2.55), (W / 2 + 0.9, -D / 2 - 0.4, Z0 + H + 0.2), (-W / 2 - 0.9, -D / 2 - 0.4, Z0 + H + 0.2)], 0.1 if not thatch else 0.25)
    b = new_obj(name, body); r = new_obj('roof', roof_parts + ridge + [(porch, roof_m, 2.0)] + [(g, wall, 2.5) for g in under_roof(W, D, Z0 + H, 1.9, 0.9 if not thatch else 1.1, 0.12 if not thatch else 0.35)]); r.parent = b  # the gable ends lift away with the roof
    export(name, [b, r])

house('nha-ngoi', False)
house('nha-tranh', True)

# --- đình (communal hall): red columns, a wide curled tile roof, steps and a yard edge ------------------------------
def dinh():
    w, d = 11.0, 7.0
    p = [(cube((0, 0, 0.35), (w + 2, d + 2, 0.7)), BRICK, 1.2), (cube((0, 0, 0.71), (w + 1.6, d + 1.6, 0.04)), FLOOR, 1.2)]
    for k in range(3): p.append((cube((0, -d / 2 - 1.2 - k * 0.35, 0.58 - k * 0.22), (4.0, 0.36, 0.24)), BRICK, 1.0))
    p += [(b, WALL, 2.5) for b in walls(w, d, 3.2, 0.25, 0.73, door=3.2, door_h=2.8, windows=(-3.6, 3.6))]
    for x in [-w / 2 - 0.3 + i * (w + 0.6) / 5 for i in range(6)]:
        p.append((cyl((x, -d / 2 - 0.8, 2.3), 0.2, 3.2, 10), RED, 1.0))
    p.append((cube((0, -d / 2 - 0.8, 3.95), (w + 1.2, 0.3, 0.3)), RED, 1.0))
    p += window_glow((-3.6, 3.6), d / 2, 0.73)
    for x in (-3.3, -1.1, 1.1, 3.3): p += lantern(x, -d / 2 - 0.8, 3.8, 0.55)
    for sx in (-1, 1): p += flower_pot(sx * 2.6, -d / 2 - 1.5, 0.0, 1 + sx)  # potted kumquats by the steps, as at Tết
    p.append((cube((0, -d / 2 - 0.05, 3.55), (3.0, 0.12, 0.7)), RED, 1.0))  # board over the door (bức hoành)
    p.append((cube((0, -d / 2 - 0.12, 3.55), (2.6, 0.04, 0.5)), GOLD, 1.0))
    # inside: the altar at the back under its board, with incense, fruit and two red lanterns; mats to sit on; the drum in the corner
    p += [(cube((0, 2.55, 1.28), (3.4, 0.9, 1.1)), WOOD, 1.0), (cube((0, 2.55, 1.86), (3.6, 1.0, 0.07)), RED, 1.0), (cyl((0, 2.55, 2.04), 0.2, 0.3, 10, 0.26), GOLD, 1.0)]
    for k, x in enumerate((-1.1, -0.6, 0.6, 1.1)): p.append((cyl((x, 2.5, 1.99), 0.14, 0.2, 8, 0.1), FRUIT[k], 1.0))
    p += [(cube((0, 3.22, 3.0), (3.0, 0.06, 0.7)), RED, 1.0), (cube((0, 3.18, 3.0), (2.6, 0.04, 0.45)), GOLD, 1.0)]
    for sx in (-1, 1):
        p += lantern(sx * 2.3, 2.6, 3.5, 0.5)
        p += [(cube((sx * 1.5, -0.4, 0.745), (1.7, 2.6, 0.03)), BAMBOO, 1.0), (cube((sx * 1.5, -0.4, 0.75), (1.45, 2.35, 0.035)), CLOTH[2], 1.0)]
    p.append((cyl((3.9, 2.0, 1.55), 0.55, 0.8, 14, axis='X'), RED, 1.0))
    for x in (3.48, 4.32): p.append((cyl((x, 2.0, 1.55), 0.48, 0.06, 14, axis='X'), CLOTH[2], 1.0))
    for x in (3.6, 4.2):
        for y in (1.5, 2.5): p.append((cube((x, y, 1.05), (0.1, 0.1, 0.65)), WOOD, 1.0))
    body = new_obj('dinh', p)
    roof = [(b, TILE, 2.0) for b in gable_roof(w, d, 3.93, 2.4, 1.6, 0.18, curl=0.7)]
    roof.append((cyl((0, 0, 6.38), 0.2, w + 3.0, 8, axis='X'), TILE, 1.0))
    for sx in (-1, 1):  # dragons' tails at each end of the ridge, as a simple curl
        roof.append((cyl((sx * (w / 2 + 1.5), 0, 6.65), 0.16, 0.7, 6, 0.06), GOLD, 1.0))
    roof += [(g, WALL, 2.5) for g in under_roof(w, d, 3.93, 2.4, 1.6, 0.18, curl=0.7)]
    roof.append((cyl((0, 0, 6.6), 0.3, 0.3, 10, 0.05), GOLD, 1.0))  # the pearl in the middle of the ridge
    r = new_obj('roof', roof); r.parent = body
    export('dinh', [body, r])
dinh()

# --- market stall (sạp chợ) ----------------------------------------------------------------------------------------
def stall(name, cloth):
    p = []
    for x in (-1.4, 1.4):
        for y in (-0.9, 0.9): p.append((cyl((x, y, 1.1), 0.07, 2.2 if y > 0 else 1.9, 6), BAMBOO, 1.0))
    p.append((cube((0, 0, 0.75), (2.6, 1.4, 0.08)), PLANK, 1.0))
    for x in (-1.2, 1.2):
        for y in (-0.6, 0.6): p.append((cube((x, y, 0.37), (0.08, 0.08, 0.74)), BAMBOO, 1.0))
    for k, x in enumerate((-0.8, 0.0, 0.8)):  # baskets (thúng) of fruit
        p.append((cyl((x, -0.15, 0.92), 0.36, 0.26, 10, 0.3), BAMBOO, 1.0))
        for j in range(4): p.append((cyl((x - 0.15 + (j % 2) * 0.3, -0.25 + (j // 2) * 0.2, 1.1), 0.1, 0.16, 6), FRUIT[(k + j) % 4], 1.0))
    p.append((slab([(-1.7, -1.3, 1.95), (1.7, -1.3, 1.95), (1.7, 1.2, 2.3), (-1.7, 1.2, 2.3)], 0.04), cloth, 1.0))
    export(name, [new_obj(name, p)])
for i, c in enumerate(CLOTH): stall('sap-cho-%d' % i, c)

# --- village gate (cổng làng) --------------------------------------------------------------------------------------
def gate():
    p = []
    for sx in (-1, 1):
        p.append((cube((sx * 2.6, 0, 2.1), (1.1, 1.1, 4.2)), WALL, 2.0))
        p.append((cube((sx * 2.6, 0, 0.2), (1.4, 1.4, 0.4)), BRICK, 1.0))
        p.append((cube((sx * 2.6, 0, 4.35), (1.3, 1.3, 0.3)), WALL, 2.0))
    p.append((cube((0, 0, 4.6), (6.4, 1.3, 0.5)), WALL, 2.0))
    p.append((cube((0, -0.66, 4.6), (2.6, 0.05, 0.42)), RED, 1.0))  # the name board (text added in the game)
    body = new_obj('cong-lang', p)
    r = new_obj('roof', [(b, TILE, 2.0) for b in gable_roof(6.4, 1.3, 4.85, 0.9, 0.5, 0.14, curl=0.35)]); r.parent = body
    export('cong-lang', [body, r])
gate()

# --- well, bamboo bed, swing, bell, haystack, fence, shrine, kiln, stage, school -------------------------------------
export('gieng', [new_obj('gieng', [(cyl((0, 0, 0.45), 0.9, 0.9, 14), BRICK, 1.0), (cyl((0, 0, 0.92), 0.7, 0.06, 14), DARK, 1.0),
    (cube((-1.0, 0, 1.0), (0.12, 0.12, 2.0)), WOOD, 1.0), (cube((1.0, 0, 1.0), (0.12, 0.12, 2.0)), WOOD, 1.0),
    (cyl((0, 0, 1.85), 0.08, 2.2, 6, axis='X'), WOOD, 1.0), (cyl((0.2, 0, 1.25), 0.18, 0.25, 8, 0.15), PLANK, 1.0)])])
chong = [(cube((0, 0, 0.5), (2.0, 1.0, 0.08)), BAMBOO, 1.0)] + [(cube((x, y, 0.25), (0.08, 0.08, 0.5)), BAMBOO, 1.0) for x in (-0.9, 0.9) for y in (-0.4, 0.4)]
export('chong-tre', [new_obj('chong-tre', chong)])
frame = new_obj('xich-du', [(cyl((sx * 1.2, 0, 1.3), 0.08, 2.7, 6, rot=0, axis='Z'), BAMBOO, 1.0) for sx in (-1, 1)] +
    [(cyl((sx * 1.2, sy * 0.6, 1.3), 0.06, 2.6, 6), BAMBOO, 1.0) for sx in (-1, 1) for sy in (-1, 1)] + [(cyl((0, 0, 2.6), 0.08, 2.6, 6, axis='X'), BAMBOO, 1.0)])
seat = new_obj('seat', [(cube((0, 0, -1.95), (0.8, 0.35, 0.06)), PLANK, 1.0), (cube((-0.35, 0, -0.98), (0.02, 0.02, 1.95)), DARK, 1.0), (cube((0.35, 0, -0.98), (0.02, 0.02, 1.95)), DARK, 1.0)])
seat.location = (0, 0, 2.6); seat.parent = frame
export('xich-du', [frame, seat])
# the roof lies on the four posts and a short one under each end of the ridge; the beam the bell hangs from lies across the two side beams
bell_frame = new_obj('gac-chuong', [(cube((sx * 1.0, sy * 1.0, 1.75), (0.18, 0.18, 3.5)), RED, 1.0) for sx in (-1, 1) for sy in (-1, 1)] +
    [(cube((0, 0, 0.15), (2.6, 2.6, 0.3)), BRICK, 1.0), (cube((0, 0, 3.15), (2.5, 0.16, 0.16)), RED, 1.0)] +
    [(cube((sx * 1.0, 0, 2.99), (0.14, 2.4, 0.16)), RED, 1.0) for sx in (-1, 1)] + [(cube((0, sy * 1.0, 3.3), (2.4, 0.12, 0.16)), RED, 1.0) for sy in (-1, 1)] + [(cube((sx * 1.0, 0, 3.6), (0.14, 0.14, 1.1)), RED, 1.0) for sx in (-1, 1)] +
    [(b, TILE, 2.0) for b in gable_roof(2.2, 2.2, 3.3, 0.9, 0.4, 0.1, curl=0.25)])
bell = new_obj('bell', [(cyl((0, 0, -0.55), 0.38, 0.9, 12, 0.2), GOLD, 1.0), (cyl((0, 0, -0.05), 0.08, 0.2, 6), GOLD, 1.0)])
bell.location = (0, 0, 3.05); bell.parent = bell_frame
export('gac-chuong', [bell_frame, bell])
export('cay-rom', [new_obj('cay-rom', [(cyl((0, 0, 1.0), 1.15, 2.0, 12, 0.9), THATCH, 1.5), (cyl((0, 0, 2.35), 0.9, 0.9, 12, 0.08), THATCH, 1.5), (cyl((0, 0, 2.6), 0.05, 1.4, 5), BAMBOO, 1.0)])])
fence = [(cube((0, 0, 0.55), (4.0, 0.06, 0.06)), BAMBOO, 1.0), (cube((0, 0, 0.95), (4.0, 0.06, 0.06)), BAMBOO, 1.0)] + [(cyl((-1.9 + k * 0.42, 0, 0.6), 0.04, 1.2, 5), BAMBOO, 1.0) for k in range(10)]
export('hang-rao', [new_obj('hang-rao', fence)])
mieu = [(cube((0, 0, 0.3), (3.0, 3.0, 0.6)), BRICK, 1.0)] + [(b, WALL, 2.0) for b in walls(2.2, 2.0, 1.8, 0.15, 0.6, door=0.9, door_h=1.4)] + [(cube((0, 0.6, 1.1), (0.9, 0.4, 0.9)), RED, 1.0), (cyl((0, 0.6, 1.62), 0.1, 0.14, 8), GOLD, 1.0)] + [(b, WALL, 2.0) for b in under_roof(2.2, 2.0, 2.4, 1.0, 0.5, 0.12, curl=0.3)]
mb = new_obj('mieu', mieu); mr = new_obj('roof', [(b, TILE, 2.0) for b in gable_roof(2.2, 2.0, 2.4, 1.0, 0.5, 0.12, curl=0.3)]); mr.parent = mb
export('mieu', [mb, mr])
kiln = [(cyl((0, 0, 1.0), 1.8, 2.0, 14, 1.3), BRICK, 1.5), (cyl((0, 0, 2.3), 1.3, 0.6, 14, 0.5), BRICK, 1.5), (cyl((0, 0, 3.0), 0.3, 1.4, 8, 0.25), BRICK, 1.0), (cube((0, -1.55, 0.55), (0.9, 0.5, 1.1)), DARK, 1.0)]
export('lo-gom', [new_obj('lo-gom', kiln)])
stage = [(cube((0, 0, 0.5), (7.0, 5.0, 1.0)), PLANK, 1.5)] + [(cyl((sx * 3.3, sy * 2.3, 2.6), 0.14, 3.2, 8), RED, 1.0) for sx in (-1, 1) for sy in (-1, 1)] + [(cube((0, 2.45, 2.6), (6.6, 0.1, 3.2)), CLOTH[0], 1.0), (cube((0, -2.3, 4.25), (7.0, 0.14, 0.5)), RED, 1.0)] + [(cube((0, -2.5 - 0.35 * k - 0.175, (0.75 - 0.25 * k) / 2), (2.4, 0.35, 0.75 - 0.25 * k)), PLANK, 1.2) for k in range(3)]
sb = new_obj('san-khau', stage); sr = new_obj('roof', [(b, TILE, 2.0) for b in gable_roof(7.0, 5.0, 4.4, 1.6, 0.6, 0.12, curl=0.4)]); sr.parent = sb
export('san-khau', [sb, sr])
sw, sd = 12.0, 5.0
school = [(cube((0, 0, 0.25), (sw + 1.0, sd + 2.6, 0.5)), FLOOR, 1.2)] + [(b, WALL, 2.5) for b in walls(sw, sd, 3.0, 0.2, 0.5, door=1.8, windows=(-4.2, -2.4, 2.4, 4.2))] + window_bars((-4.2, -2.4, 2.4, 4.2), sd / 2, 0.5, WOOD) + window_glow((-4.2, -2.4, 2.4, 4.2), sd / 2, 0.5)
school += [(cyl((x, -sd / 2 - 1.1, 1.85), 0.13, 2.7, 8), WOOD, 1.0) for x in (-5.9, -2.9, 0, 2.9, 5.9)]
school += [(cube((0, sd / 2 - 0.23, 1.95), (3.2, 0.06, 1.4)), WOOD, 1.0), (cube((0, sd / 2 - 0.27, 1.95), (3.0, 0.05, 1.2)), mat('bang', None, (0.12, 0.25, 0.18), 0.8), 1.0)]  # the blackboard
for x in (-3, 0, 3):
    for y in (-0.4, 0.8):  # a desk and its bench, for two
        school += [(cube((x, y, 1.17), (1.3, 0.5, 0.07)), PLANK, 1.0), (cube((x, y - 0.5, 0.86), (1.2, 0.26, 0.06)), PLANK, 1.0)]
        for sx in (-1, 1): school += [(cube((x + sx * 0.52, y, 0.82), (0.07, 0.4, 0.64)), WOOD, 1.0), (cube((x + sx * 0.45, y - 0.5, 0.67), (0.07, 0.2, 0.34)), WOOD, 1.0)]
scb = new_obj('truong', school); scr = new_obj('roof', [(b, TILE, 2.0) for b in gable_roof(sw, sd, 3.5, 1.8, 1.3, 0.12)] + [(g, WALL, 2.5) for g in under_roof(sw, sd, 3.5, 1.8, 1.3, 0.12)]); scr.parent = scb
export('truong', [scb, scr])

# --- One Pillar Pagoda (chùa Một Cột): a square hall on one stone pillar in the pond, stairs down to the shore --------------
STONE = mat('da', None, (0.62, 0.6, 0.55), 0.9); RICE = [mat('lua-%d' % i, None, c, 0.95) for i, c in enumerate([(0.62, 0.78, 0.3), (0.86, 0.74, 0.3)])]
def hip_roof(half, z, rise, ridge, thick, curl):  # four slopes to a short ridge along x, corners turned up
    parts = []; k = half * 0.62
    for turn in range(4):
        long = turn % 2 == 0; c, s = [(1, 0), (0, 1), (-1, 0), (0, -1)][turn]; R = lambda x, y, h: (x * c - y * s, x * s + y * c, h)
        top = ridge if long else 0.0; back = 0.0 if long else -ridge  # where this side's slope meets the ridge
        eave = [(-half, curl), (-k, 0.0), (k, 0.0), (half, curl)]; tops = [-top, -top * k / half, top * k / half, top]
        parts.append(sheet([R(x, -half, z + up) for x, up in eave], [R(x, back, z + rise) for x in tops], thick))
    return parts
def pagoda():
    F = 3.25; p = [(cyl((0, 0, 1.0), 0.75, 3.4, 14), STONE, 1.0), (cyl((0, 0, 2.6), 0.8, 0.9, 14, 2.1), WOOD, 1.0)]  # the pillar, and the brackets that open like a lotus
    p += [(cube((0, 0, F - 0.12), (4.8, 4.8, 0.24)), PLANK, 1.2), (cube((0, 0, F - 0.3), (4.2, 4.2, 0.16)), RED, 1.0)]
    p += [(b, WALL, 2.0) for b in walls(2.9, 2.9, 1.9, 0.14, F, door=1.0, door_h=1.6)]
    for sx in (-1, 1):
        for sy in (-1, 1): p.append((cyl((sx * 1.95, sy * 1.95, F + 1.0), 0.11, 2.0, 8), RED, 1.0))
    p += [(cube((0, 0.95, F + 0.45), (1.3, 0.6, 0.9)), RED, 1.0), (cyl((0, 0.9, F + 1.05), 0.2, 0.35, 10, 0.1), GOLD, 1.0), (cube((0, -1.5, F + 1.72), (1.2, 0.08, 0.3)), GOLD, 1.0)]
    for a, b, w, d in ((0, 2.3, 4.6, 0.09), (-2.3, 0, 0.09, 4.6), (2.3, 0, 0.09, 4.6), (-1.5, -2.3, 1.6, 0.09), (1.5, -2.3, 1.6, 0.09)):  # rails
        for h in (0.35, 0.7): p.append((cube((a, b, F + h), (w, d, 0.08)), RED, 1.0))
    for x, y in [(sx * 2.3, sy * 2.3) for sx in (-1, 1) for sy in (-1, 1)] + [(-0.7, -2.3), (0.7, -2.3)]: p.append((cube((x, y, F + 0.42), (0.14, 0.14, 0.84)), RED, 1.0))
    n = 10
    for k in range(n): h = F * (n - k) / (n + 1); p.append((cube((0, -2.6 - k * 0.35, h / 2 - 0.15), (1.5, 0.36, h + 0.3)), STONE, 1.0))
    for sx in (-1, 1): p.append((slab([(sx * 0.85 - 0.11, -5.95, 0.55), (sx * 0.85 + 0.11, -5.95, 0.55), (sx * 0.85 + 0.11, -2.4, F + 0.35), (sx * 0.85 - 0.11, -2.4, F + 0.35)], 0.5), STONE, 1.0))
    body = new_obj('chua', p)
    r = new_obj('roof', [(b, TILE, 2.0) for b in hip_roof(2.75, F + 1.95, 1.9, 0.75, 0.14, 0.5)] + [(cyl((0, 0, F + 3.88), 0.13, 1.8, 8, axis='X'), TILE, 1.0)] + [(cyl((sx * 0.85, 0, F + 4.08), 0.12, 0.5, 6, 0.04), GOLD, 1.0) for sx in (-1, 1)] + [(cyl((0, 0, F + 4.1), 0.2, 0.26, 10, 0.05), GOLD, 1.0)]); r.parent = body
    export('chua', [body, r])
pagoda()

# --- rice terraces (ruộng bậc thang): wavy steps up a hill, young and ripe rice, an earth bank round each ---------------------
def terraces():
    p = []; n = 6
    def ring(k, r, y0): return [(math.cos(t) * r * (1 + 0.05 * math.sin(3 * t + k) + 0.035 * math.sin(5 * t + 2 * k)), y0 + math.sin(t) * r * (1 + 0.05 * math.sin(3 * t + k) + 0.035 * math.sin(5 * t + 2 * k)) * 0.92) for t in [q * 2 * math.pi / 30 for q in range(30)]]
    def step(k):
        r = 8.4 - k * 1.25; y0 = k * 0.42; z0, z1 = (k - 1) * 0.72 if k else -0.2, k * 0.72 + 0.62; out = ring(k, r, y0); rim = ring(k, r - 0.28, y0)
        def sides(bm):
            lo = [bm.verts.new((x * 1.03 - 0.0, (y - y0) * 1.03 + y0, z0)) for x, y in out]; hi = [bm.verts.new((x, y, z1)) for x, y in out]; ri = [bm.verts.new((x, y, z1)) for x, y in rim]; dn = [bm.verts.new((x, y, z1 - 0.14)) for x, y in rim]
            for i in range(30): j = (i + 1) % 30; bm.faces.new([lo[i], lo[j], hi[j], hi[i]]); bm.faces.new([hi[i], hi[j], ri[j], ri[i]]); bm.faces.new([ri[i], ri[j], dn[j], dn[i]])
        def top(bm): bm.faces.new([bm.verts.new((x, y, z1 - 0.13)) for x, y in rim])
        return [(sides, DIRT, 1.0), (top, RICE[k % 2], 1.0)]
    for k in range(n): p += step(k)
    export('ruong-bac-thang', [new_obj('ruong-bac-thang', p)])
terraces()
