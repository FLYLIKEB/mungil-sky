# The iron kettle after refine.py: fit it to the scenes' measures and give it a bail.
#   Blender -b --python kettle_finish.py -- <prop_iron_kettle.blend> <out tool_kettle.glb> [--preview png]
# Measures kept from the old kettle (assets/tea_tools/blender/tea_tools.py, tools/tea_tools_check.gd):
#   origin at the body's middle, spout tip at Godot (-0.2, 0.06, 0) (the 찻자리 pour stream starts there),
#   a bail "kettle_bail" (>= a palm wide inside, grip 1.6-3 cm thick). It swings in the spout's plane (X), as a
#   real tetsubin's does; tea_tools_check measures it that way in this bundle's patch.
# Blender axes here: Z up, spout to -X (glTF: Blender -Y = Godot +Z).
import bpy, bmesh, sys, math
import numpy as np
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
preview = argv[argv.index("--preview") + 1] if "--preview" in argv else ""
bpy.ops.wm.open_mainfile(filepath=src)
k = bpy.data.objects["iron_kettle"]
me = k.data
co = np.array([v.co[:] for v in me.vertices])

# axis: the lid knob (the top 4 % of the height) sits on it
top = co[co[:, 2] > co[:, 2].max() - 0.04 * np.ptp(co[:, 2])]
axis = top[:, :2].mean(0)
# spout tip: the vertex furthest from the axis
r = np.linalg.norm(co[:, :2] - axis, axis=1)
tip = co[r.argmax()]
ang = math.atan2(tip[1] - axis[1], tip[0] - axis[0])
me.transform(Matrix.Translation(Vector((-axis[0], -axis[1], 0))))
me.transform(Matrix.Rotation(math.pi - ang, 4, "Z"))  # spout to -X
co = np.array([v.co[:] for v in me.vertices])
body = co[co[:, 0] > -0.5 * np.abs(co[:, 0]).max()]  # without the spout
zmid = 0.5 * (co[:, 2].min() + co[:, 2].max())
me.transform(Matrix.Translation(Vector((0, 0, -zmid))))
co = np.array([v.co[:] for v in me.vertices])
t = co[co[:, 0].argmin()]
s = 0.2 / -t[0]
me.transform(Matrix.Scale(s, 4))
me.update()
co = np.array([v.co[:] for v in me.vertices])
t = co[co[:, 0].argmin()]
R = np.abs(co[np.abs(co[:, 2]) < 0.01][:, 1]).max()  # body radius at the middle, across
ztop = co[:, 2].max()
print("KETTLE scale %.3f tip %s body r %.3f top %.3f bottom %.3f" % (s, np.round(t, 3), R, ztop, co[:, 2].min()))

# the two ear lugs: Tripo put them in line with the spout (as on a real tetsubin the bail swings in the
# spout's plane), the upper vertices furthest out at azimuth 0 and 180 degrees
up = co[co[:, 2] > 0.55 * ztop]
rr = np.linalg.norm(up[:, :2], axis=1)
lug = up[rr > 0.85 * rr.max()]
ry = float(np.abs(lug[:, 0]).mean())
zs = float(lug[:, 2].mean())
print("LUGS at x +-%.3f z %.3f" % (ry, zs))
peak = ztop + 0.075
pts = []
N = 28
for i in range(N + 1):
    u = i / N
    th = math.pi * u
    x = -ry * math.cos(th)
    z = zs + (peak - zs) * math.sin(th) ** 0.7
    pts.append(Vector((x, 0.0, z)))
bm = bmesh.new()
def ring(c, tan, rad, seg=8):
    tan = tan.normalized()
    a = tan.orthogonal().normalized()
    b = tan.cross(a)
    return [bm.verts.new(c + rad * (math.cos(i * 2 * math.pi / seg) * a + math.sin(i * 2 * math.pi / seg) * b)) for i in range(seg)]
rings = []
for i, p in enumerate(pts):
    tan = (pts[min(i + 1, N)] - pts[max(i - 1, 0)])
    grip = abs(p.x) < 0.55 * ry
    rad = 0.0115 if grip else 0.0055
    rings.append((ring(p, tan, rad), grip))
faces = []
for (r0, g0), (r1, g1) in zip(rings, rings[1:]):
    for j in range(8):
        f = bm.faces.new((r0[j], r0[(j + 1) % 8], r1[(j + 1) % 8], r1[j]))
        faces.append((f, g0 and g1))
for rr, _ in (rings[0], rings[-1]):
    bm.faces.new(rr[::-1] if rr is rings[0][0] else rr)
bail = bpy.data.meshes.new("kettle_bail")
bm.to_mesh(bail)
bm.free()
ob = bpy.data.objects.new("kettle_bail", bail)
bpy.context.collection.objects.link(ob)
ca = bail.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
iron = (0.13, 0.12, 0.11, 1.0)
bamboo = (0.55, 0.42, 0.26, 1.0)
for poly in bail.polygons:
    z = poly.center.z
    g = abs(poly.center.x) < 0.55 * ry
    band = g and (int((poly.center.x + 1.0) / 0.012) % 2 == 0)  # the cane wrap in bands
    c = (bamboo if not band else (0.47, 0.35, 0.21, 1.0)) if g else iron
    for li in poly.loop_indices:
        ca.data[li].color_srgb = c
bail.color_attributes.active_color = ca
bail.materials.append(k.data.materials[0])
for p in bail.polygons:
    p.use_smooth = True
print("BAIL across %.3f m (inside %.3f), grip thick %.3f, peak %.3f" % (2 * ry * 1.02 + 0.011, 2 * ry * 1.02 - 0.011, 0.023, peak))

# glTF names: the parts keep the old names (tea_tools_check reads kettle / kettle_bail)
k.name = "kettle"
k.data.name = "kettle"
root = bpy.data.objects.new("tool_kettle", None)
bpy.context.collection.objects.link(root)
k.parent = root
ob.parent = root
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_attributes=True,
                          export_vertex_color="ACTIVE", export_materials="EXPORT")
bpy.ops.wm.save_as_mainfile(filepath=out.rsplit(".", 1)[0] + ".blend")

if preview:
    sc = bpy.context.scene
    cam = sc.camera or bpy.data.objects.get("cam")
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.color_type = "VERTEX"
    sc.render.resolution_x = sc.render.resolution_y = 640
    cam.location = Vector((0.25, -0.55, 0.22))
    cam.rotation_euler = (Vector((0, 0, 0.02)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = preview
    bpy.ops.render.render(write_still=True)
