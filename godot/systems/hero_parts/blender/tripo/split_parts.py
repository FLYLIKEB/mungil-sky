"""Blender: build one object per label from the decimated Tripo mesh, weld, decimate to a budget,
write <out>.npz with, per part, verts (three coords), tris and per-face sRGB colour."""
import bpy, bmesh, sys, numpy as np
a = sys.argv[sys.argv.index('--') + 1:]
d = np.load(a[0]); lab = np.load(a[1]); out = a[2]
v, f, c = d['v'], d['f'], d['c']
p = np.stack([v[:, 1], v[:, 2] + 0.5, v[:, 0]], 1)
BUDGET = {'top': 5000, 'sleeve': 5000, 'hakama': 7000, 'obi': 1800, 'obiends': 500, 'sword': 2400,
          'feet': 2000, 'hair': 12000, 'tail': 5000}
res = {}
for name, budget in BUDGET.items():
    sel = np.where(lab == name)[0]
    ff = f[sel]; used, inv = np.unique(ff, return_inverse=True)
    bm = bmesh.new()
    vs = [bm.verts.new(p[i]) for i in used]
    inv = inv.reshape(-1, 3)
    col = bm.loops.layers.float_color.new('c')
    for k, tri in enumerate(inv):
        try:
            face = bm.faces.new([vs[j] for j in tri])
        except ValueError:
            continue
        for lp in face.loops:  # (filled holes get the colour of their first neighbour below)
            lp[col] = (*c[sel[k]], 1.0)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1.2e-3)
    # close the small holes of the scan (the cut edges and real openings are much longer)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=12)
    # drop crumbs: islands of fewer than 40 faces
    seen = set()
    for fa in list(bm.faces):
        if fa in seen or not fa.is_valid: continue
        isl, st = [], [fa]; seen.add(fa)
        while st:
            q = st.pop(); isl.append(q)
            for e in q.edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); st.append(g)
        if len(isl) < 40:
            bmesh.ops.delete(bm, geom=isl, context='FACES')
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    n0 = len(me.polygons)
    if n0 > budget:
        m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = budget / n0
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier='d')
    me = ob.data; me.calc_loop_triangles()
    nv = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get('co', nv)
    nt = len(me.loop_triangles); tri = np.zeros(nt * 3, np.int32); me.loop_triangles.foreach_get('vertices', tri)
    lt = np.zeros(nt * 3, np.int32); me.loop_triangles.foreach_get('loops', lt)
    cc = np.zeros(len(me.loops) * 4); me.color_attributes['c'].data.foreach_get('color', cc)
    fcol = cc.reshape(-1, 4)[lt.reshape(-1, 3)][:, :, :3].mean(1)
    res[name + '_v'] = nv.reshape(-1, 3); res[name + '_f'] = tri.reshape(-1, 3); res[name + '_c'] = fcol
    print('PART', name, n0, '->', nt)
np.savez(out, **res)
