# Tripo GLB -> game prop (Blender 4.5, background):
#   Blender -b --python refine.py -- <in.glb> <out.glb> --name N --height H [--tris T] [--rotz DEG]
#          [--sat S] [--val V] [--warm W] [--lum L] [--tex PX] [--keep FRAC] [--preview out.png]
# 1. join the parts, weld, drop floating bits smaller than --keep of the biggest piece
# 2. decimate to --tris triangles (phone budget), recalc normals, smooth by angle (30 deg)
# 3. the baked texture -> vertex colours: each vertex takes the texture under it on the Tripo mesh, read
#    from a --tex px copy (so the colour is soft, painted patches, not photo grain), then a gentle grade
#    (--sat saturation, --val value, --warm warm shift). The game's prop shader multiplies albedo by these
#    colours (use_color) and gives it the world's Lambert, the toon bands and the common ink line.
# 4. base on the ground at the origin (x/y centred), --height metres tall, +Y up in the glb, front to +Z.
# Saves <out>.blend next to the glb and, with --preview, a workbench picture of the result.
import bpy, bmesh, sys, os, math, argparse
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
ap = argparse.ArgumentParser()
ap.add_argument("src"); ap.add_argument("out")
ap.add_argument("--name", required=True)
ap.add_argument("--height", type=float, required=True)
ap.add_argument("--tris", type=int, default=3000)
ap.add_argument("--rotz", type=float, default=0.0)
ap.add_argument("--sat", type=float, default=0.9)
ap.add_argument("--val", type=float, default=1.0)
ap.add_argument("--warm", type=float, default=0.0)
ap.add_argument("--lum", type=float, default=0.0)  # >0: scale so the mean luminance is this (the game palette is lighter than a photo albedo)
ap.add_argument("--tex", type=int, default=160)
ap.add_argument("--keep", type=float, default=0.02)
ap.add_argument("--smooth", type=float, default=30.0)
ap.add_argument("--preview", default="")
ap.add_argument("--remesh", type=float, default=0.0)  # >0: voxel remesh at this fraction of the height first (even triangles, spikes gone)
ap.add_argument("--corner", action="store_true")  # keep per-corner colours (sharp borders, but triangle blotches)
ap.add_argument("--flat", type=int, default=0)  # colour smoothing passes over neighbouring vertices (flat painted masses, no scan blotches)
ap.add_argument("--olive", type=float, default=0.0)  # pull green (moss) toward the world's olive by this much
ap.add_argument("--dark", type=float, nargs=3, default=None)  # Z0 Z1 K: colours between these fractions of the height times K (a lantern's fire-chamber frame, lit from inside at night)
ap.add_argument("--bands", type=int, default=0)  # >0: value in this many flat steps (painted masses, like the game's other props)
ap.add_argument("--relax", type=int, default=0)  # smoothing passes before decimating (soft clay/iron, not stone)
a = ap.parse_args(argv)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=a.src)
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
bpy.ops.object.select_all(action="DESELECT")
for o in objs:
    o.select_set(True)
bpy.context.view_layer.objects.active = objs[0]
if len(objs) > 1:
    bpy.ops.object.join()
hi = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)
hi.data.transform(Matrix.Rotation(math.radians(a.rotz), 4, "Z"))
hi.data.update()

# the texture of the Tripo mesh, downsampled (soft patches of colour)
img = None
for m in hi.data.materials:
    if m and m.use_nodes:
        for n in m.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                img = n.image
assert img is not None, "no baked texture in the Tripo glb"
small = img.copy()
small.scale(a.tex, a.tex)
W = H = a.tex
px = np.array(small.pixels[:], dtype=np.float32).reshape(H, W, 4)[:, :, :3]  # sRGB values as stored
hi_full = np.array(img.pixels[:], dtype=np.float32).reshape(img.size[1], img.size[0], 4)[:, :, :3]

tri = bmesh.new()
tri.from_mesh(hi.data)
bmesh.ops.triangulate(tri, faces=tri.faces[:])
tri.faces.ensure_lookup_table()
uvl = tri.loops.layers.uv.active
tree = BVHTree.FromBMesh(tri)

# low mesh: a copy, cleaned and decimated
lo = hi.copy()
lo.data = hi.data.copy()
lo.name = a.name
bpy.context.collection.objects.link(lo)
bm = bmesh.new()
bm.from_mesh(lo.data)
size = max(lo.dimensions)
bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=size * 0.0008)
# floating bits: keep pieces with at least --keep of the biggest piece's faces
bm.faces.ensure_lookup_table()
seen, pieces = set(), []
for f in bm.faces:
    if f.index in seen:
        continue
    stack, piece = [f], []
    seen.add(f.index)
    while stack:
        g = stack.pop()
        piece.append(g)
        for e in g.edges:
            for h in e.link_faces:
                if h.index not in seen:
                    seen.add(h.index)
                    stack.append(h)
    pieces.append(piece)
pieces.sort(key=len, reverse=True)
drop = [f for p in pieces if len(p) < a.keep * len(pieces[0]) for f in p]
print("pieces", len(pieces), "dropped", sum(1 for p in pieces if len(p) < a.keep * len(pieces[0])), "faces", len(drop))
bmesh.ops.delete(bm, geom=drop, context="FACES")
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
bm.to_mesh(lo.data)
bm.free()
lo.data.materials.clear()
for layer in list(lo.data.uv_layers):
    lo.data.uv_layers.remove(layer)
bpy.context.view_layer.objects.active = lo
for o in bpy.context.scene.objects:
    o.select_set(o == lo)
if a.remesh > 0:
    rm = lo.modifiers.new("rm", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = lo.dimensions.z * a.remesh
    rm.adaptivity = 0.0
    bpy.ops.object.modifier_apply(modifier="rm")
if a.relax > 0:
    sm = lo.modifiers.new("sm", "CORRECTIVE_SMOOTH")
    sm.iterations = a.relax
    sm.smooth_type = "SIMPLE"
    sm.use_only_smooth = True
    sm.rest_source = "ORCO"
    bpy.ops.object.modifier_apply(modifier="sm")
nt = sum(len(p.vertices) - 2 for p in lo.data.polygons)
if nt > a.tris:
    md = lo.modifiers.new("dec", "DECIMATE")
    md.ratio = a.tris / nt
    md.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier="dec")
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.normals_make_consistent(inside=False)
bpy.ops.mesh.delete_loose()
bpy.ops.object.mode_set(mode="OBJECT")

# colours: per face corner, the texture at a point pulled a little toward the face centre (keeps colour
# borders on edges), averaged over 3 samples, from the soft copy
def sample(p: Vector) -> np.ndarray:
    loc, nrm, fi, d = tree.find_nearest(p)
    f = tri.faces[fi]
    v0, v1, v2 = (l.vert.co for l in f.loops)
    from mathutils.geometry import barycentric_transform
    uvs = [l[uvl].uv for l in f.loops]
    uv = barycentric_transform(loc, v0, v1, v2, Vector((*uvs[0], 0)), Vector((*uvs[1], 0)), Vector((*uvs[2], 0)))
    x = min(W - 1, max(0, int((uv.x % 1.0) * W)))
    y = min(H - 1, max(0, int((uv.y % 1.0) * H)))
    return px[y, x]

me = lo.data
attr = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
cols = np.zeros((len(me.loops), 3), dtype=np.float32)
for poly in me.polygons:
    c = Vector(poly.center)
    for li in poly.loop_indices:
        v = Vector(me.vertices[me.loops[li].vertex_index].co)
        acc = np.zeros(3, dtype=np.float32)
        for t in (0.15, 0.4, 0.65):
            acc += sample(v.lerp(c, t))
        cols[li] = acc / 3.0

# one colour per vertex (the mean of its corners): soft painted gradients, no triangle-shaped blotches
if not a.corner:
    vi = np.array([l.vertex_index for l in me.loops])
    sums = np.zeros((len(me.vertices), 3), dtype=np.float32)
    np.add.at(sums, vi, cols)
    cnt = np.bincount(vi, minlength=len(me.vertices)).astype(np.float32)
    vc = sums / np.maximum(cnt, 1)[:, None]
    if a.flat > 0:
        ed = np.array([e.vertices[:] for e in me.edges])
        deg = np.bincount(ed.ravel(), minlength=len(me.vertices)).astype(np.float32)[:, None]
        for _ in range(a.flat):
            nb = np.zeros_like(vc)
            np.add.at(nb, ed[:, 0], vc[ed[:, 1]])
            np.add.at(nb, ed[:, 1], vc[ed[:, 0]])
            vc = 0.5 * vc + 0.5 * nb / np.maximum(deg, 1)
    cols = vc[vi]

if a.olive > 0:
    g = np.clip((cols[:, 1] - np.maximum(cols[:, 0], cols[:, 2])) * 8.0, 0.0, 1.0)[:, None] * a.olive
    l0 = (cols @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[:, None]
    cols = cols * (1 - g) + g * l0 * np.array([1.15, 1.12, 0.62], dtype=np.float32) / 1.08
# grade in HSV-ish space: saturation, value, warm shift
lum = cols @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
cols = lum[:, None] + (cols - lum[:, None]) * a.sat
cols = cols * a.val
if a.lum > 0:
    cols = cols * (a.lum / max(1e-4, float((cols @ np.array([0.299, 0.587, 0.114], dtype=np.float32)).mean())))
cols += np.array([1.0, 0.35, -0.6], dtype=np.float32) * a.warm * 0.06
if a.bands > 0:
    W3 = np.array([0.299, 0.587, 0.114], dtype=np.float32)
    l0 = np.maximum(cols @ W3, 1e-4)
    lo_, hi_ = np.percentile(l0, 4), np.percentile(l0, 96)
    t = np.clip((l0 - lo_) / max(1e-4, hi_ - lo_), 0, 1)
    q = lo_ + (np.floor(t * a.bands - 1e-4).clip(0, a.bands - 1) + 0.5) / a.bands * (hi_ - lo_)
    cols = cols * (q / l0)[:, None]
if a.dark:
    vz = np.array([v.co.z for v in me.vertices], dtype=np.float32)
    fz = ((vz - vz.min()) / max(1e-6, vz.max() - vz.min()))[np.array([l.vertex_index for l in me.loops])]
    inb = (fz > a.dark[0]) & (fz < a.dark[1])
    cols[inb] *= a.dark[2]
cols = np.clip(cols, 0.0, 1.0)
for i, l in enumerate(attr.data):
    l.color_srgb = (*cols[i], 1.0)
me.color_attributes.active_color = attr
me.color_attributes.render_color_index = me.color_attributes.find("Col")

# shading: smooth with sharp edges over --smooth degrees (glTF keeps the split normals)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(a.smooth))

# ground and size: base at z 0, x/y centred on the bounding box, --height tall
bb = [lo.matrix_world @ Vector(c) for c in lo.bound_box]
mn = Vector((min(v.x for v in bb), min(v.y for v in bb), min(v.z for v in bb)))
mx = Vector((max(v.x for v in bb), max(v.y for v in bb), max(v.z for v in bb)))
s = a.height / (mx.z - mn.z)
me.transform(Matrix.Translation(Vector((-(mn.x + mx.x) / 2, -(mn.y + mx.y) / 2, -mn.z))))
me.transform(Matrix.Scale(s, 4))
me.update()

mat = bpy.data.materials.new(a.name)
mat.use_nodes = True
bsdf = mat.node_tree.nodes["Principled BSDF"]
vc = mat.node_tree.nodes.new("ShaderNodeVertexColor")
vc.layer_name = "Col"
mat.node_tree.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.9
me.materials.append(mat)

bpy.data.objects.remove(hi)
tri.free()
bpy.context.view_layer.update()
ntri = sum(len(p.vertices) - 2 for p in me.polygons)
d = lo.dimensions
print("RESULT %s tris %d verts %d size %.3f x %.3f x %.3f m" % (a.name, ntri, len(me.vertices), d.x, d.y, d.z))

os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=a.out, export_format="GLB", use_selection=False, export_yup=True,
                          export_attributes=True, export_vertex_color="ACTIVE", export_materials="EXPORT")
bpy.ops.wm.save_as_mainfile(filepath=a.out.rsplit(".", 1)[0] + ".blend")

if a.preview:
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.display.shading.show_cavity = False
    sc.render.resolution_x = sc.render.resolution_y = 768
    sc.render.film_transparent = False
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.82, 0.8, 0.76)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    h = a.height
    dist = max(d) * 2.6
    cam.location = Vector((dist * 0.55, -dist * 0.8, h * 0.5 + dist * 0.35))
    look = Vector((0, 0, h * 0.5)) - cam.location
    cam.rotation_euler = look.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    sc.render.filepath = a.preview
    bpy.ops.render.render(write_still=True)
