# issue 11 (쉬는 자리, no original function): where 문길 sits down and looks out.
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --python assets/rest/blender/rest.py -- assets/rest
# Writes <out>/blender/rest.blend and rest_shelter.glb (+Y up, metres; origin on the ground, +Z the side he looks out of).
# 평상 under a 처마: a low plank platform (1.9 x 1.3 m, 0.42 high) under a thatched hip roof on four posts. Every part rests
# on the one below: posts on round footing stones, the front/back beams on the posts, the side and tie beams on those,
# king posts on the ties, the ridge beam on the king posts, the rafters from the ridge beam out past the eaves, the thatch
# on the rafters. The eave is 2.3 m up and reaches 0.55 m past the posts: under it the rain does not fall (RestSpots).
# (툇마루 is not here: the 다원 already has its veranda, and the hall its deck.)
# Same rules as path_props.py: low-poly, flat shaded except the round stones and the cushion (smooth), one Principled
# colour per part, the common ink line (RestSpots → TeaTools.ink).
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.dirname(__file__))
random.seed(11)
bpy.ops.wm.read_factory_settings(use_empty=True)

PALM = 0.075  # 문길's palm width (hand.glb)
GRIP = 0.024  # a grip's thickness: the fingers close round it


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def mat(name, hexc, rough=0.85, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(hexc), 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


M = {  # the camp's palette (make_props.py, tea_tools.py, path_props.py), muted, no shine: wabi
    "stone": mat("stone", "7a766f"), "stone_dark": mat("stone_dark", "5f5b55"),
    "post": mat("post", "4f3a28"), "beam": mat("beam", "5e4530"), "plank": mat("plank", "9a7550"), "plank_old": mat("plank_old", "86664a"),
    "frame": mat("frame", "6b4e34"), "thatch": mat("thatch", "a48d5f"), "thatch_dark": mat("thatch_dark", "8a744c"),
    "thatch_under": mat("thatch_under", "5c4a32"), "rope": mat("rope", "b59a66"), "cushion": mat("cushion", "6d7a5a"),
}


def G(x, y, z):
    """Godot (x, y up, z front) → Blender (x, -z, y)."""
    return Vector((x, -z, y))


def part(name, build, mats, parent=None, smooth=False):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    for m in mats:
        me.materials.append(m)
    if parent:
        o.parent = parent
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = smooth
    return o


def root(name):
    o = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(o)
    return o


def tag(faces, mi):
    for f in faces:
        f.material_index = mi


def faces_of(verts):
    return {f for v in verts for f in v.link_faces}


def cyl(bm, r1, r2, h, seg, at=(0, 0, 0), mi=0, axis="z", cap=True):
    """A cone/cylinder, base centre at `at` (Blender), along +Z (or +X / +Y)."""
    g = bmesh.ops.create_cone(bm, cap_ends=cap, segments=seg, radius1=r1, radius2=r2, depth=h)
    for v in g["verts"]:
        v.co.z += h / 2
        if axis == "x":
            v.co = Vector((v.co.z, v.co.y, -v.co.x))
        elif axis == "y":
            v.co = Vector((v.co.x, v.co.z, -v.co.y))
        v.co += Vector(at)
    tag(faces_of(g["verts"]), mi)
    return g["verts"]


def lathe(bm, prof, seg, mi=0, at=(0, 0, 0)):
    """prof: [(r, z)] bottom to top; a closed turned shape."""
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new((at[0] + r * math.cos(2 * math.pi * k / seg), at[1] + r * math.sin(2 * math.pi * k / seg), at[2] + z)) for k in range(seg)])
    fs = []
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            fs.append(bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k])))
    if prof[0][0] > 0:
        fs.append(bm.faces.new(list(reversed(rings[0]))))
    if prof[-1][0] > 0:
        fs.append(bm.faces.new(rings[-1]))
    tag(fs, mi)
    return fs


def box(bm, c, s, mi=0, rz=0.0):
    g = bmesh.ops.create_cube(bm, size=1)
    for v in g["verts"]:
        v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
        if rz:
            v.co.rotate(__import__("mathutils").Euler((0, 0, rz)))
        v.co += Vector(c)
    tag(faces_of(g["verts"]), mi)
    return g["verts"]


def tube(bm, pts, r, seg=6, mi=0):
    """A bent rod through `pts` (Blender), round section."""
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.orthogonal().normalized()
        b = d.cross(a)
        rings.append([bm.verts.new(p + (a * math.cos(2 * math.pi * k / seg) + b * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)])
    fs = []
    for q, w in zip(rings, rings[1:]):
        for k in range(seg):
            fs.append(bm.faces.new((q[k], q[(k + 1) % seg], w[(k + 1) % seg], w[k])))
    fs.append(bm.faces.new(list(reversed(rings[0]))))
    fs.append(bm.faces.new(rings[-1]))
    tag(fs, mi)


def blob(bm, c, r, sub=1, jitter=0.12, squash=1.0, mi=0):
    g = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in g["verts"]:
        v.co *= 1 + random.uniform(-jitter, jitter)
        v.co.z *= squash
        v.co += Vector(c)
    tag(faces_of(g["verts"]), mi)



def river(bm, c, r, h, oval=0.82, mi=0, seg=20, tilt=0.0):
    """A flat, round-edged pebble: bottom at c.z, height h."""
    prof = [(0.0, 0.0), (r * 0.62, 0.0), (r * 0.9, h * 0.14), (r, h * 0.42), (r * 0.94, h * 0.7), (r * 0.72, h * 0.93), (r * 0.36, h), (0.0, h)]
    rings = []
    for pr, z in prof:
        if pr == 0.0:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((pr * math.cos(2 * math.pi * k / seg), pr * oval * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    fs = []
    for q, w in zip(rings, rings[1:]):
        if len(q) == 1:
            fs += [bm.faces.new((q[0], w[(k + 1) % seg], w[k])) for k in range(seg)]
        elif len(w) == 1:
            fs += [bm.faces.new((q[k], q[(k + 1) % seg], w[0])) for k in range(seg)]
        else:
            fs += [bm.faces.new((q[k], q[(k + 1) % seg], w[(k + 1) % seg], w[k])) for k in range(seg)]
    tag(fs, mi)
    vs = {v for q in rings for v in q}
    for v in vs:
        v.co.rotate(__import__("mathutils").Euler((tilt, 0, 0)))
        v.co += Vector(c)



PX, PZ = 1.35, 1.0  # posts
EX, EZ = 1.9, 1.55  # eaves
EAVE = 2.3  # underside of the eave
RIDGE = 3.02  # underside at the ridge
RX = 0.78  # the ridge's half length


def gbox(bm, c, s, mi=0):
    """A box in Godot coordinates: centre c (x, y, z), size s (x, y, z)."""
    return box(bm, tuple(G(*c)), (s[0], s[2], s[1]), mi)


def gcyl(bm, r1, r2, h, seg, at, mi=0):
    """An upright cylinder in Godot coordinates, base at `at`."""
    return cyl(bm, r1, r2, h, seg, tuple(G(*at)), mi)


def grod(bm, a, b, r, seg=6, mi=0):
    tube(bm, [G(*a), G(*b)], r, seg, mi)


def under_y(x, z):
    """The thatch's underside height above (x, z): the hip roof's lower of its two slopes."""
    fz = (EZ - abs(z)) / EZ  # 0 at the front/back eave, 1 at the ridge line
    fx = (EX - abs(x)) / (EX - RX) if abs(x) > RX else 1.0
    return EAVE + (RIDGE - EAVE) * max(0.0, min(fz, fx, 1.0))


def footing(bm):
    for sx in (-PX, PX):
        for sz in (-PZ, PZ):
            river(bm, tuple(G(sx, 0.0, sz)), 0.19, 0.13, 0.9, 0, 18, 0.0)


def timber(bm):
    top = under_y(PX, PZ) - 0.14  # the posts carry the front/back beams just under the thatch
    for sx in (-PX, PX):
        for sz in (-PZ, PZ):
            gcyl(bm, 0.085, 0.08, top - 0.11, 8, (sx, 0.11, sz), 0)  # posts, on the stones
    yb = top + 0.075
    for sz in (-PZ, PZ):  # front/back beams (창방) on the posts, a little past them
        gbox(bm, (0, yb, sz), (2 * PX + 0.42, 0.15, 0.17), 1)
    ys = yb + 0.13
    for sx in (-PX, PX):  # side beams across them
        gbox(bm, (sx, ys, 0), (0.15, 0.12, 2 * PZ + 0.36), 1)
    for sx in (-0.6, 0.6):  # tie beams, king posts and the ridge beam they hold up
        gbox(bm, (sx, ys, 0), (0.13, 0.12, 2 * PZ + 0.2), 1)
        gbox(bm, (sx, (ys + RIDGE) / 2, 0), (0.1, RIDGE - ys, 0.1), 0)
    gbox(bm, (0, RIDGE - 0.02, 0), (2 * RX + 0.3, 0.13, 0.15), 1)
    for k in range(5):  # rafters from the ridge beam, lying under the thatch, out past the eaves
        x = -1.2 + 0.6 * k
        for sz in (-1, 1):
            a = (x, under_y(x, 0.0) - 0.05, 0.0)
            b = (x, EAVE - 0.06, sz * (EZ + 0.02))
            grod(bm, a, b, 0.035, 5, 1)
    for sx in (-1, 1):  # hip rafters to the corners
        for sz in (-1, 1):
            grod(bm, (sx * RX, RIDGE - 0.06, 0.0), (sx * (EX + 0.02), EAVE - 0.06, sz * (EZ + 0.02)), 0.04, 5, 1)


def pyeongsang(bm):
    W, D, T = 1.9, 1.3, 0.42
    n = 7
    for i in range(n):  # planks along x, each its own, a hair apart
        z = -D / 2 + D * (i + 0.5) / n
        gbox(bm, (random.uniform(-0.01, 0.01), T - 0.02, z - 0.1), (W, 0.04, D / n - 0.014), i % 2)
    for sz in (-1, 1):  # the apron frame under the plank ends
        gbox(bm, (0, T - 0.08, sz * (D / 2 - 0.04) - 0.1), (W - 0.02, 0.09, 0.07), 2)
    for sx in (-1, 1):
        gbox(bm, (sx * (W / 2 - 0.04), T - 0.08, -0.1), (0.07, 0.09, D - 0.02), 2)
    for sx in (-0.86, 0.0, 0.86):  # six legs, on the ground
        for sz in (-1, 1):
            gbox(bm, (sx, (T - 0.12) / 2, sz * (D / 2 - 0.06) - 0.1), (0.08, T - 0.12, 0.08), 2)
    for sz in (-1, 1):  # a low stretcher between them
        gbox(bm, (0, 0.09, sz * (D / 2 - 0.06) - 0.1), (1.72, 0.05, 0.05), 2)


def cushion(bm):
    """방석: a round flat cushion where he sits (smooth)."""
    river(bm, tuple(G(-0.25, 0.42, 0.12)), 0.27, 0.06, 0.92, 0, 20, 0.0)


def thatch(bm):
    """A thick hip roof of straw: an outer surface in rings from the eave to the ridge (a little sag, a little
    unevenness), an underside, and the rounded eave band joining them."""
    corners = [(-1, 1), (1, 1), (1, -1), (-1, -1)]  # front-left, front-right, back-right, back-left
    def ridge_of(cx):
        return cx * RX
    rings = []
    for t in range(5):  # outer, eave (t = 0) to just under the ridge (t = 4)
        u = t / 5
        ring = []
        for cx, cz in corners:
            x = cx * (EX + 0.06) * (1 - u) + ridge_of(cx) * u
            z = cz * (EZ + 0.06) * (1 - u)
            y = EAVE + 0.16 + (RIDGE + 0.2 - EAVE - 0.16) * u - 0.05 * math.sin(math.pi * u)
            ring.append(bm.verts.new(tuple(G(x + random.uniform(-0.02, 0.02) * (t > 0), y + random.uniform(-0.015, 0.015) * (t > 0), z))))
        rings.append(ring)
    top = [bm.verts.new(tuple(G(-RX, RIDGE + 0.2, 0))), bm.verts.new(tuple(G(RX, RIDGE + 0.2, 0)))]
    fs = []
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            fs.append(bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])))
    last = rings[-1]
    fs.append(bm.faces.new((last[0], last[1], top[1], top[0])))  # front
    fs.append(bm.faces.new((last[1], last[2], top[1])))  # right
    fs.append(bm.faces.new((last[2], last[3], top[0], top[1])))  # back
    fs.append(bm.faces.new((last[3], last[0], top[0])))  # left
    tag(fs, 0)
    # the underside, eave to ridge, and the band at the eave
    ue = [bm.verts.new(tuple(G(cx * EX, EAVE, cz * EZ))) for cx, cz in corners]
    ur = [bm.verts.new(tuple(G(-RX, RIDGE, 0))), bm.verts.new(tuple(G(RX, RIDGE, 0)))]
    us = [bm.faces.new((ue[1], ue[0], ur[0], ur[1])), bm.faces.new((ur[1], ue[2], ue[1])),
          bm.faces.new((ur[0], ur[1], ue[2], ue[3])), bm.faces.new((ur[0], ue[3], ue[0]))]
    tag(us, 2)
    band = []
    for k in range(4):
        band.append(bm.faces.new((ue[k], ue[(k + 1) % 4], rings[0][(k + 1) % 4], rings[0][k])))
    tag(band, 1)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    # the ridge: a rolled straw cap bound with rope
    cyl(bm, 0.11, 0.11, 2 * RX + 0.34, 8, tuple(G(-RX - 0.17, RIDGE + 0.2, 0)), 1, "x")
    for x in (-RX, -RX / 3, RX / 3, RX):
        cyl(bm, 0.125, 0.125, 0.04, 8, tuple(G(x - 0.02, RIDGE + 0.2, 0)), 3, "x")


props = []
o = root("rest_shelter")
part("footing", footing, [M["stone"]], o, True)
part("timber", timber, [M["post"], M["beam"]], o)
part("pyeongsang", pyeongsang, [M["plank"], M["plank_old"], M["frame"]], o)
part("cushion", cushion, [M["cushion"]], o, True)
part("thatch", thatch, [M["thatch"], M["thatch_dark"], M["thatch_under"], M["rope"]], o)
props.append(o)

os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "rest.blend"))
for t in props:
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    for c in t.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, t.name + ".glb"), use_selection=True, export_yup=True, export_apply=True)
print("REST OK", out, [t.name for t in props])
