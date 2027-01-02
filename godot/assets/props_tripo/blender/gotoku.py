# The hearth kama's iron trivet (gotoku): a ring under the kama's brim on three splayed legs standing in the
# fire, each with a claw turned up under the brim. Made in Blender directly (thin iron: Tripo reads it badly).
#   Blender -b --python gotoku.py -- <out prop_gotoku.glb> --kama <prop_hearth_kama.glb> --lift Y
# --lift: the kama's base over the ground (CampProps.KAMA_Y); the claws' tips meet the underside of its brim.
# Origin on the ground at the kama's axis, +Y up in the glb. Vertex colours, one material.
import bpy, bmesh, sys, math
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
out = argv[0]
LIFT = float(argv[argv.index("--lift") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=argv[argv.index("--kama") + 1])
k = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
vs = [k.matrix_world @ v.co for v in k.data.vertices]
br = max(vs, key=lambda v: math.hypot(v.x, v.y))  # the brim's edge (glb +Y up comes in as Blender +Z)
RR = math.hypot(br.x, br.y) * 0.72
RZ = LIFT + br.z - 0.012 - 0.045  # the claw tips (ring + 0.045) just under the brim
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bm = bmesh.new()
col = bm.loops.layers.color.new("Col")
IRON = (0.17, 0.16, 0.155)  # sRGB, near-black cool iron


def bar(a, b, t):  # a square iron bar from a to b, t thick
    r = bmesh.ops.create_cube(bm, size=1.0)
    d = Vector(b) - Vector(a)
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    m = Matrix.Translation((Vector(a) + Vector(b)) / 2) @ rot @ Matrix.Diagonal((t, t, d.length, 1))
    bmesh.ops.transform(bm, matrix=m, verts=r["verts"])


N = 18
for i in range(N):  # the ring
    a0, a1 = 2 * math.pi * i / N, 2 * math.pi * (i + 1) / N
    bar((RR * math.cos(a0), RR * math.sin(a0), RZ), (RR * math.cos(a1), RR * math.sin(a1), RZ), 0.018)
for k in range(3):  # the legs, splayed out to the ground, and the claws turned up and in under the brim
    a = 2 * math.pi * k / 3 + math.pi / 6
    c, s = math.cos(a), math.sin(a)
    bar((RR * c, RR * s, RZ), (RR * 1.3 * c, RR * 1.3 * s, 0.0), 0.024)
    bar((RR * c, RR * s, RZ), (RR * 0.8 * c, RR * 0.8 * s, RZ + 0.045), 0.016)
for f in bm.faces:
    for l in f.loops:
        l[col] = (*IRON, 1.0)
me = bpy.data.meshes.new("gotoku")
bm.normal_update()
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new("gotoku", me)
bpy.context.collection.objects.link(ob)
me.color_attributes.active_color = me.color_attributes["Col"]
mat = bpy.data.materials.new("gotoku")
mat.use_nodes = True
vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Col"
mat.node_tree.links.new(vc.outputs["Color"], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
me.materials.append(mat)
print("GOTOKU tris %d ring z %.3f r %.3f (brim z %.3f r %.3f)" % (sum(len(p.vertices) - 2 for p in me.polygons), RZ, RR, br.z, math.hypot(br.x, br.y)))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_attributes=True,
                          export_vertex_color="ACTIVE", export_materials="EXPORT")
bpy.ops.wm.save_as_mainfile(filepath=out.rsplit(".", 1)[0] + ".blend")
