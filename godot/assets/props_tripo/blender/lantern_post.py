# The camp's paper-lantern post (camp.js: a 1.1 m pole, a paper shade at 1.18 m, a flat cap), made in Blender
# directly (thin wood: Tripo reads it badly). The baked round shade is hidden and its material (the sky warms
# it, NightPlay puts it out) goes on this post's flat paper panels; Emitters still halo the hidden shade's box. This is: a footing stone, a square cedar post, a frame of four
# slender posts with rails, flat paper panels inside it (lantern_paper) and a small hipped cap. Vertex colours, one material.
#   Blender -b --python lantern_post.py -- <out prop_lantern_post.glb> [--preview png]
# Origin on the ground under the post, +Y up in the glb. The shade (radius 0.13-0.15, 0.3 tall, centre 1.18 m)
# sits inside the frame (inner 0.31 m).
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
out = argv[0]
preview = argv[argv.index("--preview") + 1] if "--preview" in argv else ""
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
col = bm.loops.layers.color.new("Col")


def srgb(h):
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def paint(faces, base, var=0.06, grad=None):
    for f in faces:
        z = f.calc_center_median().z
        k = 1.0 + random.uniform(-var, var)
        if grad:
            k *= grad(z)
        c = tuple(min(1.0, x * k) for x in base)
        for l in f.loops:
            l[col] = (*c, 1.0)


def box(c, s, taper=1.0, bevel=0.0):  # bevel is ignored: flat faces read cleanly under the ink line
    r = bmesh.ops.create_cube(bm, size=1.0)
    vs = r["verts"]
    for v in vs:
        t = taper if v.co.z > 0 else 1.0
        v.co = Vector((v.co.x * s[0] * t, v.co.y * s[1] * t, v.co.z * s[2])) + Vector(c)
    return list({f for v in vs for f in v.link_faces})


cedar = srgb("6b4a33")
cedar_l = srgb("8a6646")
stone = srgb("7a7264")  # warm grey (the sky's blue fill turned the lighter grey blue on top)
roof = srgb("4a3a2e")

# footing stone: a low rough block
fs = box((0, 0, 0.06), (0.24, 0.22, 0.12), taper=0.86, bevel=0.02)
for f in fs:
    for v in f.verts:
        v.co += Vector((random.uniform(-0.008, 0.008), random.uniform(-0.008, 0.008), random.uniform(-0.004, 0.006) if v.co.z > 0.05 else 0))
paint(fs, stone, 0.08)
# the post: square cedar, a little narrower at the top, bevelled edges; darker where the rain splashes
post = box((0, 0, 0.12 + 0.4225), (0.075, 0.075, 0.845), taper=0.88, bevel=0.008)  # up to the battens, not into the paper
paint(post, cedar, 0.05, lambda z: 0.78 + 0.22 * min(1.0, z / 0.6))
# frame round the shade: bottom and top square rails, four slender corner posts
H0, H1, R = 1.01, 1.35, 0.175
for z, t in ((H0, 0.035), (H1, 0.03)):
    for sx, sy, w, d in ((0, R, 2 * R + 0.03, 0.03), (0, -R, 2 * R + 0.03, 0.03), (R, 0, 0.03, 2 * R + 0.03), (-R, 0, 0.03, 2 * R + 0.03)):
        paint(box((sx, sy, z), (w, d, t), bevel=0.004), cedar_l, 0.05)
for sx in (-R, R):
    for sy in (-R, R):
        paint(box((sx, sy, (H0 + H1) / 2), (0.028, 0.028, H1 - H0), bevel=0.004), cedar_l, 0.05)
# the post's top runs up into the frame's bottom rail: two cross battens under the shade
for ang in (0.0, math.pi / 2):
    f = box((0, 0, H0 - 0.03), (2 * R, 0.03, 0.03), bevel=0.004)
    bmesh.ops.rotate(bm, verts=list({v for x in f for v in x.verts}), cent=(0, 0, H0 - 0.03), matrix=Matrix.Rotation(ang, 3, "Z"))
    paint(f, cedar, 0.05)
# the cap: a small hipped roof, eaves lifted a little at the corners, a knob on top
r = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.33, radius2=0.03, depth=0.13)
cv = r["verts"]
for v in cv:
    v.co = Matrix.Rotation(math.pi / 4, 3, "Z") @ v.co
    if v.co.z < 0:
        v.co.z += 0.03 * (abs(v.co.x) + abs(v.co.y)) / 0.33  # the corners lift
    v.co.z += H1 + 0.02 + 0.065
cap = list({f for v in cv for f in v.link_faces})
paint(cap, roof, 0.06)
kn = box((0, 0, H1 + 0.165), (0.05, 0.05, 0.045))
paint(kn, roof, 0.04)

# the paper: four flat panels inside the frame (a square andon, not the round shade); a second object
# named lantern_paper, CampProps gives it the baked shade's material so the sky and 등롱 light it
pb = bmesh.new()
pcol = pb.loops.layers.color.new("Col")
P, PZ0, PZ1 = R - 0.006, H0 + 0.018, H1 - 0.015
for k in range(4):  # one outward-facing sheet a side: a see-through paper material sorts cleanly (no inner faces)
    rot = Matrix.Rotation(k * math.pi / 2, 3, "Z")
    vs = [pb.verts.new(rot @ Vector(c)) for c in ((-P, -P, PZ0), (P, -P, PZ0), (P, -P, PZ1), (-P, -P, PZ1))]
    pb.faces.new(vs)
for f in pb.faces:
    for l in f.loops:
        l[pcol] = (*srgb("f1dfb6"), 1.0)
pm = bpy.data.meshes.new("lantern_paper")
pb.normal_update()
pb.to_mesh(pm)
pb.free()
po = bpy.data.objects.new("lantern_paper", pm)
bpy.context.collection.objects.link(po)
pm.color_attributes.active_color = pm.color_attributes["Col"]

me = bpy.data.meshes.new("lantern_post")
bm.normal_update()
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new("lantern_post", me)
bpy.context.collection.objects.link(ob)
me.color_attributes.active_color = me.color_attributes["Col"]
for p in me.polygons:
    p.use_smooth = False
mat = bpy.data.materials.new("lantern_post")
mat.use_nodes = True
vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Col"
mat.node_tree.links.new(vc.outputs["Color"], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
me.materials.append(mat)
pm.materials.append(mat)
print("POST tris %d" % sum(len(p.vertices) - 2 for p in me.polygons))
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_attributes=True,
                          export_vertex_color="ACTIVE", export_materials="EXPORT")
bpy.ops.wm.save_as_mainfile(filepath=out.rsplit(".", 1)[0] + ".blend")
if preview:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "VERTEX"
    sc.render.resolution_x, sc.render.resolution_y = 480, 800
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.82, 0.8, 0.76)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.location = Vector((1.4, -2.2, 1.3))
    cam.rotation_euler = (Vector((0, 0, 0.78)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = preview
    bpy.ops.render.render(write_still=True)
