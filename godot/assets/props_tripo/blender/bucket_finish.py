# The bucket after refine.py: the old bucket's measures and part names (tools/tea_tools_check.gd, WaterDraw):
#   base at the origin, 0.30 m across, 0.35 m up to the top of the posts; "bucket" (body and posts) and
#   "bucket_bar" (the cross bar his hands hold, along Godot X, 1.6-3 cm thick).
#   Blender -b --python bucket_finish.py -- <prop_bucket.blend> <out tool_bucket.glb>
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.open_mainfile(filepath=argv[0])
ob = bpy.data.objects["bucket"]
me = ob.data
co = np.array([v.co[:] for v in me.vertices])
top = co[co[:, 2] > 0.9 * co[:, 2].max()]
if np.ptp(top[:, 1]) > np.ptp(top[:, 0]):  # the bar along X
    me.transform(Matrix.Rotation(math.pi / 2, 4, "Z"))
co = np.array([v.co[:] for v in me.vertices])
body = co[co[:, 2] < 0.2]
w = max(np.ptp(body[:, 0]), np.ptp(body[:, 1]))
me.transform(Matrix.Diagonal(Vector((0.3 / w, 0.3 / w, 1.0, 1.0))))
me.update()
co = np.array([v.co[:] for v in me.vertices])
top = co[co[:, 2] > 0.9 * co[:, 2].max()]
ext = np.abs(top[:, 0]).max()
# the posts: the top vertices near the ends; the bar: faces over the rim between the posts' inner faces
ends = top[np.abs(top[:, 0]) > 0.7 * ext]
inner = np.abs(ends[:, 0]).min()
bars = co[(co[:, 2] > 0.27) & (np.abs(co[:, 0]) < inner - 0.004)]
zlo = bars[:, 2].min() if len(bars) else 0.3
bm = bmesh.new()
bm.from_mesh(me)
sel = [f for f in bm.faces if f.calc_center_median().z > zlo - 0.002 and abs(f.calc_center_median().x) < inner - 0.003]
bar = bm.copy()
keep = {f.index for f in sel}
bmesh.ops.delete(bar, geom=[f for f in bar.faces if f.index not in keep], context="FACES")
bmesh.ops.delete(bar, geom=[v for v in bar.verts if not v.link_faces], context="VERTS")
bmesh.ops.delete(bm, geom=sel, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(me)
bm.free()
bme = bpy.data.meshes.new("bucket_bar")
bar.to_mesh(bme)
bar.free()
for l in me.materials:
    bme.materials.append(l)
bo = bpy.data.objects.new("bucket_bar", bme)
bpy.context.collection.objects.link(bo)
me.update(); bme.update()
bc = np.array([v.co[:] for v in bme.vertices])
print("BUCKET body %.3f x %.3f x %.3f, bar len %.3f thick y %.3f z %.3f, posts inner %.3f" % (
    np.ptp(co[:, 0]), np.ptp(co[:, 1]), co[:, 2].max(), np.ptp(bc[:, 0]), np.ptp(bc[:, 1]), np.ptp(bc[:, 2]), inner))
root = bpy.data.objects.new("tool_bucket", None)
bpy.context.collection.objects.link(root)
ob.parent = root
bo.parent = root
out = argv[1]
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_attributes=True,
                          export_vertex_color="ACTIVE", export_materials="EXPORT")
bpy.ops.wm.save_as_mainfile(filepath=out.rsplit(".", 1)[0] + ".blend")
