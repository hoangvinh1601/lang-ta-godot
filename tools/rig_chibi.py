# Rig a Tripo T-pose chibi headlessly: build a small humanoid skeleton from the mesh's own shape,
# weight each vertex to its nearest bones (smooth falloff), key idle/walk/run/pull/jump/sit/wave/climb, export GLB.
import bpy, sys, math
from mathutils import Vector
src, dst = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
mesh = [o for o in bpy.context.scene.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = mesh
for o in bpy.context.scene.objects: o.select_set(o == mesh)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
dec = mesh.modifiers.new('dec', 'DECIMATE'); dec.ratio = 4000 / max(1, len(mesh.data.polygons)) # about 4,000 triangles: a crowd of 20 stays cheap
if dec.ratio < 1: bpy.ops.object.modifier_apply(modifier='dec')
else: mesh.modifiers.remove(dec)
print("tris", len(mesh.data.polygons))
mesh.parent = None
vs = [mesh.matrix_world @ v.co for v in mesh.data.vertices]
# Blender: z up, model faces -y
minz = min(v.z for v in vs); maxz = max(v.z for v in vs); H = maxz - minz
for v in mesh.data.vertices: v.co.z -= minz
vs = [v.co.copy() for v in mesh.data.vertices]
cx = sum(v.x for v in vs) / len(vs); cy = sum(v.y for v in vs) / len(vs)
for v in mesh.data.vertices: v.co.x -= cx; v.co.y -= cy
vs = [v.co.copy() for v in mesh.data.vertices]
# arm line: vertices furthest out sideways
body = [v for v in vs if 0.3 * H < v.z < 0.66 * H] # hands, not pigtails or hat brims
xmax = max(v.x for v in body)
tips = [v for v in body if v.x > xmax * 0.9]
arm_z = sum(v.z for v in tips) / len(tips)
# body width at the arm line (where the sleeve meets the shoulder): narrowest x span just under the arms
def span(z0, z1):
    s = [abs(v.x) for v in vs if z0 < v.z < z1]
    return sorted(s)[int(len(s) * 0.6)] if s else 0.1
crotch = H * 0.17
legs = [v for v in vs if v.z < crotch]
leg_x = sum(abs(v.x) for v in legs) / max(1, len(legs))
neck = H * 0.47 if arm_z < H * 0.47 else arm_z + H * 0.05
sh = span(arm_z - H * 0.08, arm_z - H * 0.03) * 0.9
ear = max([abs(v.x) for v in vs if v.z > arm_z + H * 0.035] or [0]); print("ear", ear, "H", H, "arm_z", arm_z, "xmax", xmax, "shoulder", sh, "leg_x", leg_x, "neck", neck)
bones = { # name: (head, tail, parent)
 'hips': ((0, 0, crotch + H * 0.04), (0, 0, crotch + H * 0.12), None),
 'spine': ((0, 0, crotch + H * 0.12), (0, 0, neck - H * 0.03), 'hips'),
 'head': ((0, 0, neck - H * 0.03), (0, 0, H), 'spine'),
}
for s, k in (('L', 1), ('R', -1)):
    bones['upperarm.' + s] = ((k * sh, 0, arm_z), (k * (sh + (xmax - sh) * 0.48), 0, arm_z), 'spine')
    bones['forearm.' + s] = ((k * (sh + (xmax - sh) * 0.48), 0, arm_z), (k * xmax, 0, arm_z), 'upperarm.' + s)
    bones['thigh.' + s] = ((k * leg_x, 0, crotch + H * 0.06), (k * leg_x, 0, H * 0.08), 'hips')
    bones['shin.' + s] = ((k * leg_x, 0, H * 0.08), (k * leg_x, -H * 0.03, 0.0), 'thigh.' + s)
arm = bpy.data.armatures.new('rig'); rig = bpy.data.objects.new('rig', arm); bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT')
for n, (h, t, p) in bones.items():
    b = arm.edit_bones.new(n); b.head = h; b.tail = t
    if p: b.parent = arm.edit_bones[p]; b.use_connect = False
bpy.ops.object.mode_set(mode='OBJECT')
# weights: distance to each bone segment, sharp falloff; arms only take vertices outside the shoulder, legs only below the hips
def seg_d(p, a, b):
    a, b = Vector(a), Vector(b); ab = b - a; t = max(0, min(1, (p - a).dot(ab) / ab.length_squared)); return (p - (a + ab * t)).length, t
groups = {n: mesh.vertex_groups.new(name=n) for n in bones}
# the arms are what is joined to each hand without passing the shoulder line or climbing to the head (ears and thumbs sit at the same height)
nb = [[] for _ in vs]
for e in mesh.data.edges: a, b = e.vertices; nb[a].append(b); nb[b].append(a)
from mathutils.kdtree import KDTree # seams split vertices: join the ones that sit on the same spot
kd = KDTree(len(vs))
for k, v in enumerate(vs): kd.insert(v, k)
kd.balance()
for k, v in enumerate(vs):
    for _, m, _ in kd.find_range(v, H * 0.004):
        if m != k: nb[k].append(m)
arm_set = set()
for side in (1, -1):
    tip = max(range(len(vs)), key=lambda k: side * vs[k].x if 0.3 * H < vs[k].z < 0.66 * H else -9)
    todo = [tip]; arm_set.add(tip)
    while todo:
        k = todo.pop()
        for m in nb[k]:
            if m not in arm_set and side * vs[m].x > sh * 0.8 and abs(vs[m].z - arm_z) < H * 0.13: arm_set.add(m); todo.append(m)
print("arm vertices", len(arm_set))
for i, v in enumerate(vs):
    cand = []
    for n, (h, t, p) in bones.items():
        if n.startswith(('upperarm', 'forearm')) and (i not in arm_set or math.copysign(1, v.x) != (1 if n.endswith('L') else -1)): continue
        if n.startswith(('thigh', 'shin')) and (v.z > crotch + H * 0.07 or math.copysign(1, v.x) != (1 if n.endswith('L') else -1)): continue
        if n == 'head' and v.z < neck - H * 0.06: continue
        d, _ = seg_d(v, h, t); cand.append((d, n))
    cand.sort(); cand = cand[:2]
    if len(cand) == 1 or cand[1][0] > cand[0][0] * 2.5: groups[cand[0][1]].add([i], 1.0, 'REPLACE'); continue
    w0 = 1 / (cand[0][0] + 1e-3) ** 3; w1 = 1 / (cand[1][0] + 1e-3) ** 3
    groups[cand[0][1]].add([i], w0 / (w0 + w1), 'REPLACE'); groups[cand[1][1]].add([i], w1 / (w0 + w1), 'REPLACE')
mesh.parent = rig; mod = mesh.modifiers.new('rig', 'ARMATURE'); mod.object = rig
# actions. Each pose gives, per bone, a turn in degrees about the armature's own axes (x = the character's left,
# -y = forward, z = up), on top of the parent's pose. Built as matrices so the bones' own axes don't matter.
from mathutils import Matrix
R = math.radians
order = list(bones)  # parents come before children
rest = {n: rig.data.bones[n].matrix_local.copy() for n in order}
def apply(pose):
    M = {}
    for n in order:
        p = bones[n][2]
        base = M[p] @ rest[p].inverted() @ rest[n] if p else rest[n]
        a = pose.get(n, (0, 0, 0)); rot = (Matrix.Rotation(R(a[2]), 4, 'Z') @ Matrix.Rotation(R(a[1]), 4, 'Y') @ Matrix.Rotation(R(a[0]), 4, 'X'))
        h = base.to_translation(); M[n] = Matrix.Translation(h) @ rot @ Matrix.Translation(-h) @ base
        if n == 'hips': M[n] = Matrix.Translation((0, 0, pose.get('lift', 0) * H)) @ M[n]
    for n in order:
        pb = rig.pose.bones[n]; pb.matrix = M[n]; bpy.context.view_layer.update()
def act(name, keys):
    rig.animation_data_create(); a = bpy.data.actions.new(name); rig.animation_data.action = a
    for pb in rig.pose.bones: pb.rotation_mode = 'QUATERNION'
    for f, pose in keys:
        apply(pose)
        for pb in rig.pose.bones: pb.keyframe_insert('rotation_quaternion', frame=f); pb.keyframe_insert('location', frame=f)
    tr = rig.animation_data.nla_tracks.new(); tr.name = name; tr.strips.new(name, 1, a); rig.animation_data.action = None
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='POSE')
D = 74 # arms from the T-pose down to the sides
def arms(fl=0, fr=0, l=0, r=0): # fl/fr: swing forward (+) of each arm; l/r: lift sideways
    return {'upperarm.L': (-fl, D - l, 0), 'upperarm.R': (-fr, -(D - r), 0)}
def legs(fl=0, fr=0, kl=0, kr=0): # thigh swing forward (+), knee bend (+)
    return {'thigh.L': (-fl, 0, 0), 'thigh.R': (-fr, 0, 0), 'shin.L': (kl, 0, 0), 'shin.R': (kr, 0, 0)}
act('idle', [(1, {**arms(0, 0, 4, 4)}), (24, {**arms(3, 3, 8, 8), 'spine': (-2, 0, 0), 'lift': -0.006}), (48, {**arms(0, 0, 4, 4)})])
def walk(sw, lift, n, bob=0.0):
    a = {**arms(-sw, sw, 6, 6), **legs(sw, -sw, 0, sw * 0.9), 'spine': (4, 0, 5)}
    b = {**arms(sw, -sw, 6, 6), **legs(-sw, sw, sw * 0.9, 0), 'spine': (4, 0, -5)}
    mid = {**arms(0, 0, 6, 6), **legs(0, 0, 10, 10), 'spine': (4, 0, 0), 'lift': lift}
    return [(1, a), (n // 4 + 1, mid), (n // 2 + 1, b), (3 * n // 4 + 1, mid), (n + 1, a)]
act('walk', walk(28, 0.02, 24)); act('run', walk(45, 0.045, 16)); act('sprint', walk(50, 0.05, 14))
pull = {'upperarm.L': (-80, 10, 0), 'upperarm.R': (-80, -10, 0), 'forearm.L': (0, 0, 15), 'forearm.R': (0, 0, -15), 'spine': (-14, 0, 0), **legs(30, -15, 30, 0), 'lift': -0.03}
act('pull', [(1, pull), (12, {**pull, 'spine': (-20, 0, 0), **legs(38, -20, 36, 0)}), (24, pull)])
act('holding-both', [(1, pull), (24, {**pull, 'spine': (-16, 0, 0)}), (48, pull)])
hoe = lambda up: {'upperarm.L': (-(60 + up), 25, 0), 'upperarm.R': (-(60 + up), -25, 0), 'forearm.L': (0, 0, 30), 'forearm.R': (0, 0, -30), 'spine': (12 - up * 0.2, 0, 0), **legs(15, -5, 15, 0)}
act('interact-right', [(1, hoe(70)), (10, hoe(0)), (18, hoe(-10)), (30, hoe(70))])
act('jump', [(1, {**arms(-20, -20, 10, 10), **legs(30, 30, 55, 55), 'lift': -0.06}), (7, {**arms(40, 40, 30, 30), **legs(-5, -5, 5, 5)}),
             (14, {**arms(20, 20, 40, 40), **legs(25, 25, 40, 40)}), (24, {**arms(0, 0, 4, 4)})])
sit = {**arms(25, 25, 6, 6), **legs(85, 85, 85, 85), 'lift': -0.14}
act('sit', [(1, sit), (48, {**sit, 'spine': (3, 0, 0)}), (96, sit)])
act('wave', [(1, {**arms(0, 0, 4, 0), 'upperarm.R': (0, -(D - 150), 0), 'forearm.R': (0, 25, 0)}), (12, {**arms(0, 0, 4, 0), 'upperarm.R': (0, -(D - 150), 0), 'forearm.R': (0, -15, 0)}),
            (24, {**arms(0, 0, 4, 0), 'upperarm.R': (0, -(D - 150), 0), 'forearm.R': (0, 25, 0)})])
climb = lambda a: {**arms(150 + a, 150 - a, 10, 10), **legs(50 + a, 20 - a, 70, 40)}
act('climb', [(1, climb(0)), (12, climb(-20)), (24, climb(0))])
bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.export_scene.gltf(filepath=dst, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_force_sampling=True, export_image_format='JPEG', export_jpeg_quality=85)
