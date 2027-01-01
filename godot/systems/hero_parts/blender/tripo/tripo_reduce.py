"""Blender: import the Tripo GLB (about 1.6M faces, 2048 textures), collapse it to 8 %, and
keep each face's base-colour texel (sRGB) -> <work>/t.npz (v, f, c). The textures stop here."""
import bpy, sys, numpy as np
a = sys.argv[sys.argv.index('--') + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a[0])
o = [o for o in bpy.data.objects if o.type == 'MESH'][0]
bpy.context.view_layer.objects.active = o
m = o.modifiers.new('d', 'DECIMATE'); m.ratio = 0.08
bpy.ops.object.modifier_apply(modifier='d')
me = o.data; me.calc_loop_triangles()
img = [i for i in bpy.data.images if i.name.startswith('Color')][0]
W, H = img.size; px = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)
uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
n = len(me.loop_triangles)
lp = np.zeros(n * 3, np.int32); me.loop_triangles.foreach_get('loops', lp)
vi = np.zeros(n * 3, np.int32); me.loop_triangles.foreach_get('vertices', vi)
c = uv[lp.reshape(-1, 3)].mean(1)
xs = np.clip((c[:, 0] * W).astype(int), 0, W - 1); ys = np.clip((c[:, 1] * H).astype(int), 0, H - 1)
v = np.zeros(len(me.vertices) * 3); me.vertices.foreach_get('co', v)
np.savez(a[1] + '/t.npz', v=v.reshape(-1, 3), f=vi.reshape(-1, 3), c=px[ys, xs, :3])
print('REDUCED', n)
