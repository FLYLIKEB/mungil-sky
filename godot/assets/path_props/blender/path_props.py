# issue 10 (길과 풍경, no original function): what stands along the ways 문길 walks.
#   돌탑 · 징검다리 · 물레방아 · 대숲 · 솟대 · 풍경 · 나룻배
# (석등 and 우물 are not here: the 다원 already has both, built with the inn, and the hall garden its stone lantern.)
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --python assets/path_props/blender/path_props.py -- assets/path_props
# Writes <out>/blender/path_props.blend and one path_<name>.glb per piece (+Y up, metres).
# Same rules as tea_tools.py / make_props.py: low-poly, flat shaded, one Principled colour per part (Godot's
# MakingStage.relight turns it into the world's Lambert) and the common ink line (PathProps.make → TeaTools.ink).
# Pieces that move (the mill wheel, the chime, the bamboo, the boat, the cairn's stones) are separate files.
# Round stones (the cairn) are smooth shaded; everything else flat.
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.dirname(__file__))
random.seed(10)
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


M = {  # the camp's palette (make_props.py, tea_tools.py), muted, no shine: wabi
    "stone": mat("stone", "7a766f"), "stone_dark": mat("stone_dark", "5a5650"), "stone_light": mat("stone_light", "a8a398"), "stone_warm": mat("stone_warm", "6e645a"),
    "moss": mat("moss", "5f7040"), "wood": mat("wood", "8c6139"),
    "wood_dark": mat("wood_dark", "5e4128"), "wood_grey": mat("wood_grey", "7d7263"), "rope": mat("rope", "b59a66"),
        "bronze": mat("bronze", "4f7a68", 0.5, 0.6), "bronze_dark": mat("bronze_dark", "35544a", 0.5, 0.6),
    "bamboo": mat("bamboo", "4f8a2a"), "bamboo_old": mat("bamboo_old", "6f9430"), "bamboo_node": mat("bamboo_node", "3a6a22"),
    "water": mat("water", "b8dbe4", 0.3), "foam": mat("foam", "e6eef0"),
    "leaf": mat("leaf", "3c8a2c"), "leaf_dark": mat("leaf_dark", "276a22"), "red": mat("red", "9a3b2c"),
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



props = []


def add(name, parts, smooth=False):
    o = root("path_" + name)
    for pname, build, mats in parts:
        part(pname, build, mats, o, smooth)
    props.append(o)
    return o


def ring_pts(r, z, seg, phase=0.0, jit=0.0):
    return [Vector((r * (1 + random.uniform(-jit, jit)) * math.cos(phase + 2 * math.pi * k / seg), r * (1 + random.uniform(-jit, jit)) * math.sin(phase + 2 * math.pi * k / seg), z)) for k in range(seg)]


# --- 돌탑: the player stacks it himself. Round, flat river stones (turned, smooth shaded, like the old sphere
# cairn but flat), each one whole and clear under its ink line. cairn_base is the footing: three wide stones
# and one on them (origin on the ground, top at 0.2 m); cairn_stone / cairn_stone_b are one stone each
# (origin at its bottom, 0.27 x 0.22 x 0.07 m), light and dark, that PathProps stacks in turn.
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


def cairn_base(bm):
    for i, (x, y, r, t) in enumerate([(-0.15, -0.06, 0.2, 0.06), (0.16, -0.05, 0.18, -0.05), (0.0, 0.16, 0.17, 0.04)]):
        river(bm, (x, y, 0.0), r, 0.11, 0.8, i % 2, 20, t)
    river(bm, (0.0, 0.0, 0.1), 0.19, 0.1, 0.84, 0)


def cairn_stone(bm):
    river(bm, (0, 0, 0), 0.135, 0.07, 0.8, 0)


def cairn_stone_b(bm):
    river(bm, (0, 0, 0), 0.13, 0.07, 0.86, 0)


add("cairn_base", [("cairn_base", cairn_base, [M["stone"], M["stone_dark"]])], True)
add("cairn_stone", [("cairn_stone", cairn_stone, [M["stone_light"]])], True)
add("cairn_stone_b", [("cairn_stone_b", cairn_stone_b, [M["stone_warm"]])], True)


# --- 징검다리: one flat stepping stone, 0.5 x 0.4 m, its top 0.1 m above the origin (set at water level).
def stepping(bm):
    blob(bm, (0, 0, 0.0), 0.26, 1, 0.1, 0.38, 0)
    for v in bm.verts:
        v.co.y *= 0.8
    box(bm, (0.04, 0.02, 0.085), (0.18, 0.12, 0.02), 1)  # a worn, flat top


add("stepping", [("stepping", stepping, [M["stone"], M["stone_light"]])])


# --- 물레방아: an overshot wheel. The wheel (radius 0.95 m, 0.46 wide, 12 paddles; origin on its axle, the axle
# along X, 1.1 m long so it lies in both bearings) turns in PathProps. The frame: two posts either side standing
# in the stream bed, the axle's bearings on them, a crossbeam over the wheel top; the flume comes in on that
# beam from behind (+Y Blender = -Z Godot) and pours a sheet of water onto the paddles just past the top,
# which falls with them into the foam where the wheel's bottom turns under the creek (origin 0.55 m above it).
def mill_wheel(bm):
    for sx in (-0.2, 0.2):
        tube(bm, [Vector((sx, 0.95 * math.cos(2 * math.pi * k / 24), 0.95 * math.sin(2 * math.pi * k / 24))) for k in range(25)], 0.035, 6, 0)
        for k in range(6):  # spokes
            a = k * math.pi / 3
            tube(bm, [Vector((sx, 0, 0)), Vector((sx, 0.93 * math.cos(a), 0.93 * math.sin(a)))], 0.025, 5, 1)
        cyl(bm, 0.12, 0.12, 0.08, 8, (sx - 0.04, 0, 0), 1, "x")  # hubs
    for k in range(12):  # paddles across the two rims
        a = k * math.pi / 6
        c = Vector((0, 0.9 * math.cos(a), 0.9 * math.sin(a)))
        g = bmesh.ops.create_cube(bm, size=1)
        for v in g["verts"]:
            v.co = Vector((v.co.x * 0.46, v.co.y * 0.03, v.co.z * 0.24))
            v.co.rotate(__import__("mathutils").Euler((a, 0, 0)))
            v.co += c
        tag(faces_of(g["verts"]), 0)
    cyl(bm, 0.06, 0.06, 1.1, 8, (-0.55, 0, 0), 1, "x")  # the axle, into both bearings


def mill_frame(bm):
    for sx in (-0.42, 0.42):
        box(bm, (sx, 0, 0.1), (0.12, 0.14, 2.3), 0)  # posts: stream bed (-1.05) to the crossbeam (1.25)
        box(bm, (sx, 0, 0.0), (0.2, 0.24, 0.16), 1)  # bearings round the axle
        box(bm, (sx, 0, -0.35), (0.14, 0.5, 0.06), 1)  # a brace at the waterline
    box(bm, (0, 0, 1.2), (1.0, 0.14, 0.1), 1)  # crossbeam over the wheel top
    # the flume: a trough 0.36 wide on the crossbeam, running back 2.1 m on two legs, its lip just past the top
    y0, y1 = -0.22, 2.0
    box(bm, (0, (y0 + y1) / 2, 1.27), (0.36, y1 - y0, 0.04), 0)
    for sx in (-0.17, 0.17):
        box(bm, (sx, (y0 + y1) / 2, 1.34), (0.03, y1 - y0, 0.14), 0)
    for sy in (1.1, 1.9):
        box(bm, (0, sy, 0.1), (0.08, 0.08, 2.3), 1)
    # the water on it, and the sheet pouring off the lip onto the paddles then down with them
    box(bm, (0, (y0 + y1) / 2 + 0.05, 1.3), (0.3, y1 - y0 - 0.1, 0.02), 2)
    # off the lip, down into the buckets between the rims (radius 0.9), round with them to the creek
    sheet = [Vector((0, y0 - 0.02, 1.29)), Vector((0, y0 - 0.06, 1.1))]
    for th in (20, 40, 62, 85, 108, 128):
        a = math.radians(th)
        sheet.append(Vector((0, -0.9 * math.sin(a), 0.9 * math.cos(a))))
    rows = [(bm.verts.new(p + Vector((-0.14, 0, 0))), bm.verts.new(p + Vector((0.14, 0, 0))), bm.verts.new(p + Vector((0.14, -0.025, 0))), bm.verts.new(p + Vector((-0.14, -0.025, 0)))) for p in sheet]
    fs = []
    for q, w in zip(rows, rows[1:]):
        fs += [bm.faces.new((q[i], q[(i + 1) % 4], w[(i + 1) % 4], w[i])) for i in range(4)]
    fs += [bm.faces.new(rows[0]), bm.faces.new(list(reversed(rows[-1])))]
    tag(fs, 2)
    # foam where the water and the wheel come down into the creek
    for fx, fy, fr in [(0.0, -0.7, 0.24), (0.15, -0.45, 0.2), (-0.16, -0.5, 0.2), (0.05, -0.15, 0.22), (-0.1, 0.2, 0.2),
                       (0.14, 0.45, 0.17), (-0.05, 0.7, 0.15), (0.3, -0.8, 0.14), (-0.3, -0.2, 0.14)]:
        blob(bm, (fx, fy, -0.55), fr, 1, 0.2, 0.5, 3)  # half under the surface (the frame origin is 0.55 up)


add("mill_wheel", [("mill_wheel", mill_wheel, [M["wood"], M["wood_dark"]])])
add("mill_frame", [("mill_frame", mill_frame, [M["wood_grey"], M["wood_dark"], M["water"], M["foam"]])])


# --- 대숲: one clump of seven culms, 3.2–4.6 m, each its own thickness and lean, node rings every 0.45 m; up the
# last half thin twigs go out and long narrow leaves (0.2–0.26 x 0.025 m) hang from them in drooping sprays.
# Several clumps, turned and scaled, make the grove; PathProps sways the clump and flutters the leaves.
CULMS = []
for k in range(7):
    a = k * 2.4 + random.uniform(-0.3, 0.3)
    r = 0.06 + 0.2 * random.random()
    h = 3.2 + 1.4 * ((k * 37) % 7) / 6
    lean = Vector((math.cos(a), math.sin(a), 0)) * random.uniform(0.02, 0.09) * h
    CULMS.append((Vector((r * math.cos(a), r * math.sin(a), 0)), h, lean, random.uniform(0.022, 0.042), a))


def culm_at(c, t):
    base, h, lean, _, _ = c
    return base + lean * t * t + Vector((0, 0, h * t))


def bamboo_culms(bm):
    for k, c in enumerate(CULMS):
        base, h, lean, w, _ = c
        tube(bm, [culm_at(c, t / 6) for t in range(7)], w, 6, k % 2)
        for z in range(1, int(h / 0.45)):
            t = z * 0.45 / h
            p = culm_at(c, t)
            cyl(bm, w * 1.3 * (1 - 0.3 * t), w * 1.3 * (1 - 0.3 * t), 0.022, 6, (p.x, p.y, p.z), 2)
        for s in range(5):  # twigs
            t = 0.5 + 0.1 * s
            p = culm_at(c, t)
            d = Vector((math.cos(c[4] + s * 2.2), math.sin(c[4] + s * 2.2), 0.25)).normalized()
            tube(bm, [p, p + d * 0.32, p + d * 0.5 + Vector((0, 0, -0.06))], 0.007, 4, 2)


def blade(bm, root_, d, length, width, mi):
    """A long narrow leaf from root_ along d, drooping at the tip; a thin closed sliver so the ink hull has a body."""
    side = d.cross(Vector((0, 0, 1)))
    side = side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))
    up = side.cross(d).normalized()
    mid = root_ + d * length * 0.45 + Vector((0, 0, -0.03))
    tip = root_ + d * length + Vector((0, 0, -0.1 * length / 0.24))
    v = [bm.verts.new(root_), bm.verts.new(mid + side * width), bm.verts.new(tip), bm.verts.new(mid - side * width),
         bm.verts.new(mid + up * 0.006), bm.verts.new(mid - up * 0.006)]
    fs = [bm.faces.new((v[0], v[1], v[4])), bm.faces.new((v[1], v[2], v[4])), bm.faces.new((v[2], v[3], v[4])), bm.faces.new((v[3], v[0], v[4])),
          bm.faces.new((v[0], v[5], v[1])), bm.faces.new((v[1], v[5], v[2])), bm.faces.new((v[2], v[5], v[3])), bm.faces.new((v[3], v[5], v[0]))]
    tag(fs, mi)


def bamboo_leaves(bm):
    for c in CULMS:
        for s in range(5):
            t = 0.5 + 0.1 * s
            p = culm_at(c, t)
            d = Vector((math.cos(c[4] + s * 2.2), math.sin(c[4] + s * 2.2), 0.25)).normalized()
            for e, at in enumerate((0.3, 0.42, 0.5)):  # three sprays along the twig
                q = p + d * at + Vector((0, 0, -0.03 * e))
                for n in range(5):  # a fan of blades hanging out and down
                    ang = c[4] + s * 2.2 + (n - 2) * 0.5 + random.uniform(-0.15, 0.15)
                    dd = Vector((math.cos(ang), math.sin(ang), -0.35 - 0.25 * random.random())).normalized()
                    blade(bm, q, dd, random.uniform(0.2, 0.26), 0.014, (n + e) % 2)
    # the crown: a few sprays at each culm's tip, hanging over
    for c in CULMS:
        p = culm_at(c, 1.0)
        for n in range(7):
            ang = n * 0.9 + c[4]
            dd = Vector((math.cos(ang), math.sin(ang), -0.2 - 0.3 * random.random())).normalized()
            blade(bm, p, dd, random.uniform(0.22, 0.28), 0.015, n % 2)
    # fuller up top: two more rings of hanging sprays down the last fifth of each culm (own generator, so the
    # other models' random shapes stay as they were)
    rnd = random.Random(27)
    for c in CULMS:
        for t in (0.82, 0.9):
            p = culm_at(c, t)
            for n in range(9):
                ang = n * 0.7 + c[4] + t * 3.0
                dd = Vector((math.cos(ang), math.sin(ang), -0.25 - 0.3 * rnd.random())).normalized()
                blade(bm, p + dd * 0.05, dd, rnd.uniform(0.22, 0.28), 0.015, n % 2)


add("bamboo", [("bamboo_culms", bamboo_culms, [M["bamboo"], M["bamboo_old"], M["bamboo_node"]]),
               ("bamboo_leaves", bamboo_leaves, [M["leaf"], M["leaf_dark"]])])


# --- 솟대: a thin pole (3.2 m) with a carved wooden bird looking along +X (Godot); the village gate's sign.
def sotdae(bm):
    tube(bm, [Vector((0, 0, 0)), Vector((0.02, 0.01, 1.6)), Vector((0.0, 0.03, 3.2))], 0.045, 6, 0)
    c = Vector((0.0, 0.03, 3.28))
    blob(bm, c, 0.11, 1, 0.05, 0.55, 1)  # body
    for v in [v for v in bm.verts if (v.co - c).length < 0.13]:
        v.co.x = c.x + (v.co.x - c.x) * 1.9
    tube(bm, [c + Vector((0.14, 0, 0.02)), c + Vector((0.2, 0, 0.16)), c + Vector((0.24, 0, 0.2))], 0.03, 5, 1)  # neck
    blob(bm, c + Vector((0.27, 0, 0.21)), 0.05, 0, 0.0, 1.0, 1)  # head
    box(bm, c + Vector((0.34, 0, 0.2)), (0.07, 0.025, 0.02), 2)  # beak
    box(bm, c + Vector((-0.24, 0, 0.05)), (0.1, 0.07, 0.02), 1)  # tail


add("sotdae", [("sotdae", sotdae, [M["wood_grey"], M["wood"], M["red"]])])


# --- 풍경: the eave bell. Origin at the hook; a bronze bell (0.11 m), the clapper, and the fish plate the
# wind catches. PathProps swings it about the hook.
def chime(bm):
    tube(bm, [Vector((0, 0, 0)), Vector((0, 0, -0.05))], 0.006, 4, 1)
    lathe(bm, [(0.0, -0.05), (0.025, -0.052), (0.045, -0.08), (0.055, -0.14), (0.062, -0.165), (0.05, -0.165), (0.045, -0.145), (0.0, -0.14)], 10, 0)
    tube(bm, [Vector((0, 0, -0.14)), Vector((0, 0, -0.23))], 0.004, 4, 1)
    blob(bm, (0, 0, -0.175), 0.014, 0, 0.0, 1.0, 1)
    g = bmesh.ops.create_cube(bm, size=1)  # the fish
    for v in g["verts"]:
        v.co = Vector((v.co.x * 0.004, v.co.y * 0.07, v.co.z * 0.045))
        if v.co.y > 0:
            v.co.z *= 0.3
        v.co += Vector((0, 0, -0.26))
    tag(faces_of(g["verts"]), 0)


add("chime", [("chime", chime, [M["bronze"], M["bronze_dark"]])])


# --- 나룻배: a flat-bottomed ferry punt, 3.2 m along X (Godot), 0.95 wide, sides 0.32; thwarts, the pole
# (삿대) laid along it. Origin at the waterline, middle of the boat.
def boat(bm):
    L, Wd, D = 1.6, 0.47, 0.32
    prof = []
    for t in range(9):
        x = -L + 2 * L * t / 8
        k = 1 - ((x / L) ** 2) * 0.55
        prof.append((x, Wd * k, -0.12 + 0.1 * (x / L) ** 4))
    rows = []
    for x, w, zb in prof:
        zt = zb + D + 0.08 * (x / L) ** 2
        rows.append([bm.verts.new((x, -w * 0.78, zb)), bm.verts.new((x, -w, zt)), bm.verts.new((x, w, zt)), bm.verts.new((x, w * 0.78, zb))])
    fs = []
    for a, b in zip(rows, rows[1:]):
        for i in range(3):
            fs.append(bm.faces.new((a[i], b[i], b[i + 1], a[i + 1])))
    fs.append(bm.faces.new(list(reversed(rows[0]))))
    fs.append(bm.faces.new(rows[-1]))
    tag(fs, 0)
    for x in (-0.7, 0.1, 0.8):  # thwarts
        box(bm, (x, 0, 0.12), (0.12, 0.8, 0.04), 1)
    tube(bm, [Vector((-1.9, 0.18, 0.2)), Vector((1.5, 0.22, 0.2))], 0.025, 5, 1)  # the pole
    box(bm, (0, 0, -0.06), (2.6, 0.62, 0.02), 2)  # the floor inside (darker)


add("boat", [("boat", boat, [M["wood"], M["wood_dark"], M["wood_grey"]])])

for i, t in enumerate(props):  # side by side in the .blend, 1.6 m apart
    t.location = Vector((i * 1.6, 0, 0))
os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "path_props.blend"))
for t in props:
    t.location = Vector((0, 0, 0))
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    for c in t.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, t.name + ".glb"), use_selection=True, export_yup=True, export_apply=True)
print("PATH PROPS OK", out, [t.name for t in props])
