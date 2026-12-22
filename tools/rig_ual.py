# Rig a Tripo T-pose chibi with a full humanoid skeleton and give it real motion-capture moves:
# Quaternius Universal Animation Library (CC0, glTF copy: github.com/J-Ponzo/gltf-universal-animation-library).
# Each move is copied bone by bone as a world-space turn away from the T-pose (both rigs rest in a T-pose),
# so the chibi's short limbs and big head keep the motion's timing and weight. A few game-only poses
# (pull, holding-both, wave, climb) are keyed by hand on the same skeleton.
# Usage: python rig_ual.py <chibi.glb> <ual1.gltf> <ual2.fbx> <out.glb>  (UAL 2: farm work, carrying, throwing, holding)
import bpy, sys, math
from mathutils import Vector, Matrix, Quaternion
from mathutils.kdtree import KDTree
args = [a for a in sys.argv if a != '--blocky']
src, ual, ual2, dst = args[-4], args[-3], args[-2], args[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
mesh = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
for o in list(bpy.context.scene.objects):
    if o != mesh: bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = mesh; mesh.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
dec = mesh.modifiers.new('dec', 'DECIMATE'); dec.ratio = 3200 / max(1, len(mesh.data.polygons)) # 21 villagers drawn twice (shadows): every face counts in the browser
if dec.ratio < 1: bpy.ops.object.modifier_apply(modifier='dec')
else: mesh.modifiers.remove(dec)
vs = [v.co.copy() for v in mesh.data.vertices]
minz = min(v.z for v in vs); H = max(v.z for v in vs) - minz
cx = sum(v.x for v in vs) / len(vs); cy = sum(v.y for v in vs) / len(vs)
for v in mesh.data.vertices: v.co -= Vector((cx, cy, minz))
vs = [v.co.copy() for v in mesh.data.vertices]
print("tris", len(mesh.data.polygons), "H", H)

# ---- landmarks (Blender: z up, the model faces -y, its left is +x) ----
body = [v for v in vs if 0.3 * H < v.z < 0.66 * H]
xmax = max(v.x for v in body)
arm_z = sum(v.z for v in body if v.x > xmax * 0.9) / max(1, len([v for v in body if v.x > xmax * 0.9]))
def span(z0, z1):
    s = sorted(abs(v.x) for v in vs if z0 < v.z < z1)
    return s[int(len(s) * 0.6)] if s else 0.1
crotch = H * 0.17
legs = [v for v in vs if v.z < crotch]
leg_x = sum(abs(v.x) for v in legs) / max(1, len(legs))
toe_y = min(v.y for v in legs if v.z < 0.05 * H)
neck = H * 0.47 if arm_z < H * 0.47 else arm_z + H * 0.05
sh = span(arm_z - H * 0.08, arm_z - H * 0.03) * 0.9
hip = crotch + H * 0.04
t0, t1 = hip, neck - H * 0.02 # torso from hips to the base of the neck
tz = lambda f: t0 + (t1 - t0) * f
B = { # name: (head, tail, parent, UAL bone it copies)
 'hips': ((0, 0, tz(0)), (0, 0, tz(0.22)), None, 'DEF-hips'),
 'spine': ((0, 0, tz(0.22)), (0, 0, tz(0.48)), 'hips', 'DEF-spine.001'),
 'chest': ((0, 0, tz(0.48)), (0, 0, tz(0.74)), 'spine', 'DEF-spine.002'),
 'chest2': ((0, 0, tz(0.74)), (0, 0, tz(1)), 'chest', 'DEF-spine.003'),
 'neck': ((0, 0, tz(1)), (0, 0, neck + H * 0.03), 'chest2', 'DEF-neck'),
 'head': ((0, 0, neck + H * 0.03), (0, 0, H), 'neck', 'DEF-head'),
}
reach = xmax - sh
for s, k in (('L', 1), ('R', -1)):
    B['shoulder.' + s] = ((k * sh * 0.25, 0, arm_z + H * 0.01), (k * sh, 0, arm_z), 'chest2', 'DEF-shoulder.' + s)
    B['upperarm.' + s] = ((k * sh, 0, arm_z), (k * (sh + reach * 0.45), 0, arm_z), 'shoulder.' + s, 'DEF-upper_arm.' + s)
    B['forearm.' + s] = ((k * (sh + reach * 0.45), 0, arm_z), (k * (sh + reach * 0.82), 0, arm_z), 'upperarm.' + s, 'DEF-forearm.' + s)
    B['hand.' + s] = ((k * (sh + reach * 0.82), 0, arm_z), (k * xmax, 0, arm_z), 'forearm.' + s, 'DEF-hand.' + s)
    B['thigh.' + s] = ((k * leg_x, 0, hip), (k * leg_x, 0, hip * 0.5), 'hips', 'DEF-thigh.' + s)
    B['shin.' + s] = ((k * leg_x, 0, hip * 0.5), (k * leg_x, 0, H * 0.035), 'thigh.' + s, 'DEF-shin.' + s)
    B['foot.' + s] = ((k * leg_x, 0, H * 0.035), (k * leg_x, toe_y * 0.55, H * 0.012), 'shin.' + s, 'DEF-foot.' + s)
    B['toe.' + s] = ((k * leg_x, toe_y * 0.55, H * 0.012), (k * leg_x, toe_y, H * 0.012), 'foot.' + s, 'DEF-toe.' + s)
order = list(B)
arm = bpy.data.armatures.new('rig'); rig = bpy.data.objects.new('rig', arm); bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
for n in order:
    h, t, p, _ = B[n]; b = arm.edit_bones.new(n); b.head = h; b.tail = t
    if p: b.parent = arm.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')

# ---- weights: arms are what joins each hand without crossing the shoulder line (ears and thumbs sit at the same height) ----
nb = [[] for _ in vs]
for e in mesh.data.edges: a, b = e.vertices; nb[a].append(b); nb[b].append(a)
kd = KDTree(len(vs))
for i, v in enumerate(vs): kd.insert(v, i)
kd.balance()
for i, v in enumerate(vs):
    for _, j, _ in kd.find_range(v, H * 0.004):
        if j != i: nb[i].append(j)
arm_set = {1: set(), -1: set()}
for side in (1, -1):
    tip = max(range(len(vs)), key=lambda i: side * vs[i].x if 0.3 * H < vs[i].z < 0.66 * H else -9)
    todo = [tip]; arm_set[side].add(tip)
    while todo:
        i = todo.pop()
        for j in nb[i]:
            if j not in arm_set[side] and side * vs[j].x > sh * 0.8 and abs(vs[j].z - arm_z) < H * 0.13: arm_set[side].add(j); todo.append(j)
def seg_d(p, a, b):
    a, b = Vector(a), Vector(b); ab = b - a; t = max(0, min(1, (p - a).dot(ab) / ab.length_squared)); return (p - (a + ab * t)).length
groups = {n: mesh.vertex_groups.new(name=n) for n in order}
ARM, LEG = ('shoulder', 'upperarm', 'forearm', 'hand'), ('thigh', 'shin', 'foot', 'toe')
for i, v in enumerate(vs):
    side = 1 if v.x >= 0 else -1; sname = 'L' if side > 0 else 'R'
    if i in arm_set[side]: allowed = [f'{a}.{sname}' for a in ARM[1:]] + [f'shoulder.{sname}']
    elif v.z < hip + H * 0.03 and abs(v.x) > leg_x * 0.15: allowed = [f'{l}.{sname}' for l in LEG] + (['hips'] if v.z > hip * 0.8 else [])
    elif v.z > neck + H * 0.01: allowed = ['head'] + (['neck'] if v.z < neck + H * 0.05 else [])
    else: allowed = ['hips', 'spine', 'chest', 'chest2', 'neck', f'shoulder.{sname}']
    cand = sorted((seg_d(v, B[n][0], B[n][1]), n) for n in allowed)[:2]
    if len(cand) == 1 or cand[1][0] > cand[0][0] * 2.5: groups[cand[0][1]].add([i], 1.0, 'REPLACE'); continue
    w0 = 1 / (cand[0][0] + 1e-3) ** 3; w1 = 1 / (cand[1][0] + 1e-3) ** 3
    groups[cand[0][1]].add([i], w0 / (w0 + w1), 'REPLACE'); groups[cand[1][1]].add([i], w1 / (w0 + w1), 'REPLACE')
# smooth skin: Blender's automatic (heat) weights bend elbows and knees softly; the hand-made weights above are the fallback
auto_ok = False
if '--blocky' not in sys.argv:
    keep = {g.name: g for g in mesh.vertex_groups}
    for g in list(mesh.vertex_groups): mesh.vertex_groups.remove(g)
    bpy.ops.object.select_all(action='DESELECT'); mesh.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
    def heat():
        bpy.ops.object.select_all(action='DESELECT'); mesh.select_set(True); rig.select_set(True); bpy.context.view_layer.objects.active = rig
        bpy.ops.object.parent_set(type='ARMATURE_AUTO')
        return sum(1 for v in mesh.data.vertices if any(g.weight > 0.01 for g in v.groups))
    try:
        if heat() < len(mesh.data.vertices) * 0.95: # heat weighting fails on split seams: weld them and try again
            mesh.parent = None
            for g in list(mesh.vertex_groups): mesh.vertex_groups.remove(g)
            for m in list(mesh.modifiers): mesh.modifiers.remove(m)
            bpy.context.view_layer.objects.active = mesh; bpy.ops.object.select_all(action='DESELECT'); mesh.select_set(True)
            bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=H * 0.002); bpy.ops.object.mode_set(mode='OBJECT')
            heat()
        has = [any(g.weight > 0.01 for g in v.groups) for v in mesh.data.vertices]
        weighted = sum(has); auto_ok = weighted > len(has) * 0.95
        print("auto weights", weighted, "/", len(has))
        if auto_ok and weighted < len(has): # a few loose vertices (buttons, hair tips): copy the nearest weighted vertex's weights
            kd2 = KDTree(weighted)
            for i, v in enumerate(mesh.data.vertices):
                if has[i]: kd2.insert(v.co, i)
            kd2.balance()
            for i, v in enumerate(mesh.data.vertices):
                if has[i]: continue
                _, j, _ = kd2.find(v.co)
                for g in mesh.data.vertices[j].groups: mesh.vertex_groups[g.group].add([i], g.weight, 'REPLACE')
    except Exception as e: print("auto weights failed", e)
if auto_ok: # heat weights bleed across gaps (a hat brim near the hands): above the shoulders only head and neck pull a vertex
    names = {g.index: g.name for g in mesh.vertex_groups}; top = arm_z + H * 0.1
    for v in mesh.data.vertices:
        if v.co.z <= top: continue
        bad = [g.group for g in v.groups if not names[g.group] in ('head', 'neck', 'chest2')]
        for gi in bad: mesh.vertex_groups[gi].remove([v.index])
        if not any(g.weight > 0.001 for g in v.groups): mesh.vertex_groups['head'].add([v.index], 1.0, 'REPLACE')
if not auto_ok:
    print("using hand weights")
    if '--blocky' not in sys.argv:
        raise SystemExit("auto weights failed; run with --blocky")
    mesh.parent = rig; mod = mesh.modifiers.new('rig', 'ARMATURE'); mod.object = rig

# ---- the motion libraries ----
UE = {'hips': 'pelvis', 'spine': 'spine_01', 'chest': 'spine_02', 'chest2': 'spine_03', 'neck': 'neck_01', 'head': 'Head'}
for s_, k_ in (('L', 'l'), ('R', 'r')):
    UE.update({f'shoulder.{s_}': f'clavicle_{k_}', f'upperarm.{s_}': f'upperarm_{k_}', f'forearm.{s_}': f'lowerarm_{k_}', f'hand.{s_}': f'hand_{k_}',
               f'thigh.{s_}': f'thigh_{k_}', f'shin.{s_}': f'calf_{k_}', f'foot.{s_}': f'foot_{k_}', f'toe.{s_}': f'ball_{k_}'})
def load_lib(path, names):
    before = set(bpy.data.objects); acts0 = set(bpy.data.actions)
    if path.endswith('.fbx'): bpy.ops.import_scene.fbx(filepath=path)
    else: bpy.ops.import_scene.gltf(filepath=path)
    r = [o for o in bpy.data.objects if o not in before and o.type == 'ARMATURE'][0]
    for o in bpy.data.objects:
        if o not in before and o.type == 'MESH': o.hide_render = True
    acts = {a.name.split('|')[-1]: a for a in bpy.data.actions if a not in acts0}
    r.animation_data_create()
    # the reference T-pose: its A_TPose clip (both libraries carry one); turn the library to face -y with its left on +x
    r.animation_data.action = acts['A_TPose']; bpy.context.scene.frame_set(int(acts['A_TPose'].frame_range[0])); bpy.context.view_layer.update()
    W = r.matrix_world
    foot, ball = W @ r.pose.bones[names['foot.L']].head, W @ r.pose.bones[names['toe.L']].head
    turn = Quaternion((0, 0, 1), math.pi) if ball.y > foot.y else Quaternion()
    rest = {n: (W @ r.pose.bones[names[n]].matrix).to_quaternion() for n in order}
    hip0 = (W @ r.pose.bones[names['hips']].head).copy()
    return {'rig': r, 'acts': acts, 'names': names, 'turn': turn, 'rest': rest, 'hip0': hip0}
L1 = load_lib(ual, {n: B[n][3] for n in order})
L2 = load_lib(ual2, UE)
restC = {n: rig.data.bones[n].matrix_local.copy() for n in order}
restCq = {n: restC[n].to_quaternion() for n in order}
rig.animation_data_create()
for pb in rig.pose.bones: pb.rotation_mode = 'QUATERNION'
def add_track(name, a):
    tr = rig.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, a)
def retarget(name, L, src_name, step=1):
    sr = L['rig']; sa = L['acts'][src_name]; sr.animation_data.action = sa; W = sr.matrix_world; tq = L['turn']
    scale = tz(0) / L['hip0'].z # hips height ratio: how far the chibi's hips travel for the same move
    a = bpy.data.actions.new(name); rig.animation_data.action = a
    f0, f1 = int(sa.frame_range[0]), int(sa.frame_range[1])
    for f in range(f0, f1 + 1, step):
        bpy.context.scene.frame_set(f)
        pose = {}
        for n in order:
            d = (W @ sr.pose.bones[L['names'][n]].matrix).to_quaternion() @ L['rest'][n].inverted()
            pose[n] = (tq @ d @ tq.inverted()) @ restCq[n]
        for n in order:
            p = B[n][2]; pb = rig.pose.bones[n]
            if p: basis = (restCq[n].inverted() @ restCq[p]) @ pose[p].inverted() @ pose[n]
            else: basis = restCq[n].inverted() @ pose[n]
            k = AMP.get(name, 1.0) if n.startswith(('thigh', 'shin')) else 1.0
            if k != 1.0: # chibi legs are short: swing them wider so the stride covers the ground a village walk needs
                ax, ang = basis.to_axis_angle(); basis = Quaternion(ax, ang * (k if n.startswith('thigh') else 1 + (k - 1) * 0.6))
            pb.rotation_quaternion = basis
            if n == 'hips':
                move = tq @ ((W @ sr.pose.bones[L['names']['hips']].head) - L['hip0'])
                pb.location = restCq[n].inverted() @ (move * scale)
            else: pb.location = (0, 0, 0)
            pb.keyframe_insert('rotation_quaternion', frame=f - f0 + 1); pb.keyframe_insert('location', frame=f - f0 + 1)
    add_track(name, a); rig.animation_data.action = None
AMP = {'walk': 1.4, 'run': 1.35, 'sprint': 1.3, 'carry': 1.3}
MOVES = {'idle': (L1, 'Idle_Loop'), 'walk': (L1, 'Walk_Loop'), 'run': (L1, 'Jog_Fwd_Loop'), 'sprint': (L1, 'Sprint_Loop'), 'jump': (L1, 'Jump_Start'),
         'sit': (L1, 'Sitting_Idle_Loop'), 'talk': (L1, 'Idle_Talking_Loop'), 'interact-right': (L1, 'Interact'), 'pickup': (L1, 'PickUp_Table'),
         'kneel-work': (L1, 'Fixing_Kneeling'), 'push': (L1, 'Push_Loop'), 'dance': (L1, 'Dance_Loop'), 'swim': (L1, 'Swim_Fwd_Loop'), 'crouch': (L1, 'Crouch_Idle_Loop'),
         'fish': (L2, 'Idle_Lantern_Loop'), 'plant': (L2, 'Farm_PlantSeed'), 'harvest': (L2, 'Farm_Harvest'), 'water': (L2, 'Farm_Watering'),
         'carry': (L2, 'Walk_Carry_Loop'), 'hoe': (L2, 'TreeChopping_Loop'), 'throw': (L2, 'OverhandThrow'), 'fold-arms': (L2, 'Idle_FoldArms_Loop'),
         'yes': (L2, 'Yes'), 'eat': (L2, 'Consume')}
for n, (L, src_name) in MOVES.items():
    if src_name in L['acts']: retarget(n, L, src_name); print("move", n, "<-", src_name)
lib_actions = {**{k: v for k, v in L1['acts'].items()}, **{('2:' + k): v for k, v in L2['acts'].items()}}

# ---- hand-keyed game poses: per bone a turn in degrees about the armature's axes (x left, -y forward, z up) ----
R = math.radians
def apply_pose(pose):
    M = {}
    for n in order:
        p = B[n][2]
        base = M[p] @ restC[p].inverted() @ restC[n] if p else restC[n]
        a = pose.get(n, (0, 0, 0)); rot = Matrix.Rotation(R(a[0]), 4, 'X') @ Matrix.Rotation(R(a[1]), 4, 'Y') @ Matrix.Rotation(R(a[2]), 4, 'Z') # z, then y (lower the arm), then x (swing it forward)
        h = base.to_translation(); M[n] = Matrix.Translation(h) @ rot @ Matrix.Translation(-h) @ base
        if n == 'hips': M[n] = Matrix.Translation((0, 0, pose.get('lift', 0) * H)) @ M[n]
    for n in order:
        p = B[n][2]; pb = rig.pose.bones[n]
        rel = (restC[p].inverted() @ restC[n]) if p else restC[n]
        basis = rel.inverted() @ (M[p].inverted() @ M[n] if p else M[n])
        pb.rotation_quaternion = basis.to_quaternion(); pb.location = basis.to_translation()
def act(name, keys):
    a = bpy.data.actions.new(name); rig.animation_data.action = a
    for f, pose in keys:
        apply_pose(pose)
        for pb in rig.pose.bones: pb.keyframe_insert('rotation_quaternion', frame=f); pb.keyframe_insert('location', frame=f)
    add_track(name, a); rig.animation_data.action = None
D = 74
def arms(fl=0, fr=0, l=0, r=0): return {'upperarm.L': (-fl, D - l, 0), 'upperarm.R': (-fr, -(D - r), 0)}
def legs(fl=0, fr=0, kl=0, kr=0): return {'thigh.L': (-fl, 0, 0), 'thigh.R': (-fr, 0, 0), 'shin.L': (kl, 0, 0), 'shin.R': (kr, 0, 0)}
def tug(lean, step, knee, lift):  # rope at the waist in both hands, leaning back, front foot braced
    return {'spine': (-lean * 0.55, 0, 0), 'chest': (-lean * 0.45, 0, 0), 'head': (lean * 0.5, 0, 0),
            'upperarm.L': (-50, 72, -8), 'upperarm.R': (-50, -72, 8), 'forearm.L': (-25, 0, 0), 'forearm.R': (-25, 0, 0),
            'thigh.L': (-38, 0, 0), 'shin.L': (knee, 0, 0), 'foot.L': (-10, 0, 0), 'thigh.R': (18 + step, 0, 0), 'shin.R': (12 + step * 0.4, 0, 0), 'lift': lift}
act('pull', [(1, tug(22, 0, 32, -0.05)), (8, tug(32, 10, 42, -0.08)), (14, tug(36, 18, 46, -0.09)), (22, tug(26, 4, 36, -0.06)), (29, tug(22, 0, 32, -0.05))])
act('holding-both', [(1, tug(18, 0, 26, -0.04)), (24, tug(22, 2, 30, -0.05)), (48, tug(18, 0, 26, -0.04))])
wave = lambda w: {**arms(0, 0, 4, 0), 'upperarm.R': (0, -(D - 150), 0), 'forearm.R': (0, w, 0)}
act('wave', [(1, wave(25)), (12, wave(-15)), (24, wave(25))])
def climb(a):  # hugging the trunk: one arm reaches up while the opposite knee pulls up
    return {'upperarm.L': (-25 - a * 0.4, -60 - a, 0), 'upperarm.R': (-25 + a * 0.4, 60 - a, 0), 'forearm.L': (-30 - a, 0, 0), 'forearm.R': (-30 + a, 0, 0),
            'thigh.L': (-55 - a, 0, 10), 'thigh.R': (-55 + a, 0, -10), 'shin.L': (70 + a * 0.5, 0, 0), 'shin.R': (70 - a * 0.5, 0, 0), 'spine': (8, 0, a * 0.2), 'head': (-15, 0, 0)}
act('climb', [(1, climb(-25)), (12, climb(25)), (24, climb(-25))])

for o in [o for o in bpy.data.objects if o not in (rig, mesh)]: bpy.data.objects.remove(o)
ours = {t.name for t in rig.animation_data.nla_tracks}
for a in list(bpy.data.actions):
    if a.name not in ours: bpy.data.actions.remove(a)
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS',
                          export_force_sampling=True, export_image_format='JPEG', export_jpeg_quality=85)
print("done", dst)
