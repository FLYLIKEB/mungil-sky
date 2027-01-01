"""Blender: fit.npz -> hero_tripo.glb / .blend. One object per part, node-space three coords
written as Blender (x, -z, y); plain colours: each part's Tripo colours are smoothed over the
surface, split into as many groups as the part has colours (by brightness) and replaced by
the game palette."""
import bpy, sys, numpy as np
from mathutils import Vector
a = sys.argv[sys.argv.index('--') + 1:]
R = np.load(a[0]); OUT = a[1]
def lin(h):
    c = np.array([((h >> s) & 255) / 255 for s in (16, 8, 0)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
PAL = {  # dark -> light
    'top': [0x162031, 0x1f2b3f], 'sleeve_N': [0x1f2b3f], 'sleeve_P': [0x1f2b3f],
    'hakama_N': [0x18233a], 'hakama_P': [0x18233a], 'obi': [0x6e4d3a], 'obi_ends': [0x6e4d3a],
    'hilt': [0x1c2230, 0x9a8554], 'sheath': [0x16161c, 0x9a8554],
    'zori_N': [0x1b1e27, 0x5c4330, 0x8d6e50], 'zori_P': [0x1b1e27, 0x5c4330, 0x8d6e50],
    'hair': [0x201d28, 0x2e2a39], 'tail': [0x7a4532, 0xa86340, 0xecd6b4],
}
SPLIT = {'top': [0.55], 'hilt': [0.86], 'sheath': [0.9], 'zori_N': [0.35, 0.8], 'zori_P': [0.35, 0.8],
         'hair': [0.8], 'tail': [0.45, 0.78]}  # brightness quantiles between the colours

LINED = {'top', 'sleeve_N', 'sleeve_P', 'hakama_N', 'hakama_P', 'obi', 'obi_ends', 'zori_N', 'zori_P', 'sheath', 'hilt', 'hair'}
NSMOOTH = {'obi': 14, 'obi_ends': 10, 'top': 6, 'sleeve_N': 6, 'sleeve_P': 6, 'hakama_N': 6, 'hakama_P': 6,
           'hair': 3, 'zori_N': 3, 'zori_P': 3, 'hilt': 2, 'sheath': 2}

def smooth_faces(f, c, nv, it=3):
    for _ in range(it):
        acc = np.zeros((nv, 3)); cnt = np.zeros(nv)
        for k in range(3):
            np.add.at(acc, f[:, k], c); np.add.at(cnt, f[:, k], 1)
        vc = acc / np.maximum(cnt, 1)[:, None]
        c = vc[f].mean(1)
    return c

for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for name, hexes in PAL.items():
    v, f, c = R[name + '_v'], R[name + '_f'], R[name + '_c']
    lum = smooth_faces(f, c, len(v)) @ [0.3, 0.55, 0.15]
    idx = np.zeros(len(f), int)
    if len(hexes) > 1:
        qs = np.quantile(lum, SPLIT[name]); idx = np.searchsorted(qs, lum)
    col = np.array([lin(h) for h in hexes])[idx]
    me = bpy.data.meshes.new(name)
    me.from_pydata([(x, -z, y) for x, y, z in v], [], [tuple(t) for t in f])
    me.update()
    at = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    c4 = np.ones((len(me.loops), 4)); c4[:, :3] = np.repeat(col, 3, axis=0)
    at.data.foreach_set('color', c4.ravel())
    me.shade_smooth()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    CUT = {'top': (0.17, 'below'), 'hakama_N': (0.012, 'above'), 'hakama_P': (0.012, 'above')}
    if name in CUT:  # a straight edge under the obi instead of the ragged face line
        import bmesh
        h, side = CUT[name]
        bm = bmesh.new(); bm.from_mesh(me)
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(0, 0, h), plane_no=(0, 0, 1))
        kill = [fa for fa in bm.faces if ((fa.calc_center_median().z < h) if side == 'below' else (fa.calc_center_median().z > h))]
        bmesh.ops.delete(bm, geom=kill, context='FACES')
        bm.to_mesh(me); bm.free(); me.update()
    if name not in ('tail', 'obi_ends'):  # calm the scan noise so the toon bands lie in clean shapes
        sm = ob.modifiers.new('s', 'SMOOTH'); sm.factor = 0.5; sm.iterations = 4 if name == 'hair' else 5
        bpy.context.view_layer.objects.active = ob; bpy.ops.object.modifier_apply(modifier='s')
    if name == 'tail':  # u, across, up, along for hero_outfit.gd, as a second UV pair
        tl = R['tail_uv']
        for nm, (i, j) in (('UVMap', (0, 1)), ('UV2', (2, 3))):
            uv = me.uv_layers.new(name=nm)
            per = tl[f.ravel()][:, [i, j]]
            uv.data.foreach_set('uv', per.ravel())
    if name in LINED:  # an inner shell facing in, darker, so the inside reads as cloth (the material culls back faces)
        import bmesh
        me = ob.data
        vn = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get('normal', vn); vn = vn.reshape(-1, 3)
        bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
        lay = bm.loops.layers.float_color['Col']
        old, faces = list(bm.verts), list(bm.faces)
        new = [bm.verts.new(v.co - 0.003 * Vector(vn[v.index])) for v in old]
        for fa in faces:
            cols = [tuple(lp[lay]) for lp in fa.loops]
            try:
                g = bm.faces.new([new[v.index] for v in reversed(fa.verts)])
            except ValueError:  # a doubled face of the scan
                continue
            g.smooth = True
            for lp, cc in zip(g.loops, reversed(cols)):
                lp[lay] = (cc[0] * 0.55, cc[1] * 0.55, cc[2] * 0.55, 1.0)
        bm.to_mesh(me); bm.free(); me.update()
    k = NSMOOTH.get(name, 0)
    if k:  # toon bands follow smoothed normals, not every scan wrinkle (the two shells share no edge)
        me = ob.data; nv = len(me.vertices)
        vn = np.zeros(nv * 3); me.vertices.foreach_get('normal', vn); vn = vn.reshape(-1, 3)
        e = np.zeros(len(me.edges) * 2, np.int32); me.edges.foreach_get('vertices', e); e = e.reshape(-1, 2)
        for _ in range(k):
            acc = vn.copy(); np.add.at(acc, e[:, 0], vn[e[:, 1]]); np.add.at(acc, e[:, 1], vn[e[:, 0]])
            vn = acc / (np.linalg.norm(acc, axis=1, keepdims=True) + 1e-12)
        me.normals_split_custom_set_from_vertices([tuple(n) for n in vn])
    print('OBJ', name, len(f))
bpy.ops.wm.save_as_mainfile(filepath=OUT + '.blend')
bpy.ops.export_scene.gltf(filepath=OUT + '.glb', export_format='GLB', export_vertex_color='ACTIVE',
                          export_all_vertex_colors=False, export_normals=True, export_texcoords=True, export_materials='NONE')
