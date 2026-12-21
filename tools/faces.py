# Paint the Kenney head's eye and mouth vertices (region 0) in the skin colour, in place,
# so Godot can draw its own cute face on top, as the web build does; and keep each vertex's region
# (shirt, pants, shoes, skin, hair) in the alpha channel so Godot can dress villagers in their colours.
# Run once on the original GLBs from the web build: python3 tools/faces.py assets/models/people/*.glb
import sys, json, struct, numpy as np
sys.path.insert(0, '/home/claude/lang-ta-web/tools'); from glbread import load
for p in sys.argv[1:]:
    raw = bytearray(open(p, 'rb').read()); l = struct.unpack('<I', raw[12:16])[0]; j, acc = load(p); base = 20 + l + 8
    for m in j['meshes']:
        at = m['primitives'][0]['attributes']; reg = acc(at['_REGION']).ravel(); col = acc(at['COLOR_0']).copy()
        if m['name'] == 'head-mesh':
            skin = col[reg == 4].mean(0).astype(np.uint8) if (reg == 4).any() else np.array([255, 210, 168, 255], np.uint8)
            col[reg == 0] = skin
        col[:, 3] = reg * 40 + 15  # the region rides in alpha: Godot drops custom attributes (0 keep .. 5 hair)
        a = j['accessors'][at['COLOR_0']]; bv = j['bufferViews'][a['bufferView']]; off = base + bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        assert a['componentType'] == 5121 and not bv.get('byteStride')
        raw[off:off + col.size] = col.tobytes(); print(p, m['name'], 'done')
    open(p, 'wb').write(raw)
