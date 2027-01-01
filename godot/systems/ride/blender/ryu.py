# 운룡 (ride-giant): the cloud-sea dragon for RideGiant / RideDragonLook. Built here from a traditional
# East Asian dragon's parts (a long scaled body, deer-like antlers, long whiskers and brows, a beard,
# a soft mane, small four-clawed feet); no other work's dragon is copied.
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender -b -P ryu.py [-- <out dir>]
# Writes ryu.glb and ryu.blend next to this file. Coordinates are built in Godot's frame (x right,
# y up, z ahead: the head looks +Z, the body runs to -Z) and turned into Blender's by to_blender.
# Objects:
#   body   : 120 m, neck joint at z = 0 to the tail tip at z = -120, skinned to 41 flat bones b00..b40
#            (bone i at z = -3 i). RADIUS(f) and SQUASH must match ride_dragon_look.gd.
#   head   : origin at the neck joint, about 10 m ahead; eyes, antlers, brows, beard and whiskers on it.
#   tuft_a, tuft_b, tuft_c : mane locks, root at the origin, rising (+Y) and streaming back (-Z).
#   tuft_tail : the tail-end tuft.   leg : a small folded leg, root at the origin, claws below.
# Vertex colours are linear (the game's Lambert reads them as linear).
import math, os, random, sys
import bpy, bmesh
from mathutils import Vector as V

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else HERE
TAU, PI = math.tau, math.pi
random.seed(7)
L = 120.0
BONES = 41
SQUASH = 0.92   # the body is a little lower than wide (y × 0.92)


def lin(h):
    c = [((h >> s) & 255) / 255 for s in (16, 8, 0)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def skin(c):  # the dragon's hide: vertex alpha 0 tells Godot to recolour it (ride_play.gd, ride.color_*)
    return (*c[:3], 0.0)


def mixc(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def sm(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def catmull(pts, t):
    n = len(pts) - 1
    f = min(t * n, n - 1e-6)
    i = int(f)
    u = f - i
    p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n)]
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)


def noise(x, y, z):  # cheap smooth value noise
    return (math.sin(x * 1.7 + math.sin(z * 0.9)) * math.sin(z * 1.3 + y * 0.7) + math.sin(x * 0.6 - z * 0.45 + 1.3)) * 0.35 + 0.5


# colours (sRGB hex → linear). Old celadon and moss, ivory belly, soft grey-cream mane.
BACK = lin(0x4d6f57)
FLANK = lin(0x86ad93)
MOSS = lin(0x7a8944)
BELLY = lin(0xdcd3b2)
SCALE_EDGE = lin(0x3f5a47)
MANE = lin(0xf2efe4)       # white in the middle of a lock
MANE_ROOT = lin(0xb9c2b2)  # a little grey-green at the root
MANE_TIP = lin(0xa9d6c2)   # pale jade at the tips
HORN = lin(0xcdbf9b)
HORN_TIP = lin(0x6f624c)
EYE = lin(0x17130c)        # the slit pupil
EYE_RING = lin(0xe0a92e)   # clear gold iris
EYE_GLINT = lin(0xfffbea)
FANG = lin(0xeee6cf)
LID = lin(0x7fa58c)
NOSE = lin(0x93b39a)
CLAW = lin(0xe6dcc0)
INK = lin(0x2c2a24)


def RADIUS(f):  # body radius along it (0 = neck joint, 1 = tail tip); ride_dragon_look.gd radius()
    if f < 0.04:
        return 2.2 + (2.5 - 2.2) * f / 0.04
    if f < 0.2:
        return 2.5 + (3.4 - 2.5) * (f - 0.04) / 0.16
    if f < 0.62:
        return 3.4 + (2.9 - 3.4) * (f - 0.2) / 0.42
    return 2.9 + (0.35 - 2.9) * ((f - 0.62) / 0.38) ** 1.2


class Part:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def grid(self, rows, col, close=True):
        base = len(self.v)
        n = len(rows[0])
        for i, r in enumerate(rows):
            for j, p in enumerate(r):
                self.v.append(V(p)); self.c.append(col(i, j, V(p)))
        for i in range(len(rows) - 1):
            for j in range(n if close else n - 1):
                a = base + i * n + j
                b = base + i * n + (j + 1) % n
                self.f.append((a, base + (i + 1) * n + j, base + (i + 1) * n + (j + 1) % n, b))
        return base

    def cap(self, start, n, center, color, flip=False):
        c = len(self.v)
        self.v.append(V(center)); self.c.append(color)
        for j in range(n):
            a, b = start + j, start + (j + 1) % n
            self.f.append((c, b, a) if not flip else (c, a, b))


def tube(part, pts, radii, color, sides=10, flat=1.0):
    rows = []
    n = len(pts)
    up = V((0, 1, 0))
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        a = t.cross(up)
        a = a.normalized() if a.length > 1e-4 else t.orthogonal().normalized()
        b = a.cross(t).normalized()
        rows.append([p + (a * math.cos(TAU * k / sides) + b * flat * math.sin(TAU * k / sides)) * radii[i] for k in range(sides)])
    col = color if callable(color) else (lambda i, j, p: color)
    s = part.grid(rows, lambda i, j, p: col(i / (n - 1), j, p))
    part.cap(s, sides, pts[0] - (pts[1] - pts[0]).normalized() * radii[0] * 0.5, col(0.0, 0, pts[0]), flip=True)
    part.cap(s + (n - 1) * sides, sides, pts[-1] + (pts[-1] - pts[-2]).normalized() * radii[-1] * 0.6, col(1.0, 0, pts[-1]))


def blob(part, center, radii, color, seg=18, rings=12, power=2.4):
    X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
    e = 2 / power
    sgn = lambda v: math.copysign(abs(v) ** e, v)
    rows = []
    for i in range(1, rings):
        th = PI * i / rings
        rows.append([center + X * radii[0] * sgn(math.sin(th)) * sgn(math.cos(TAU * j / seg))
                     + Y * radii[1] * sgn(math.cos(th)) + Z * radii[2] * sgn(math.sin(th)) * sgn(math.sin(TAU * j / seg)) for j in range(seg)])
    col = color if callable(color) else (lambda i, j, p: color)
    s = part.grid(rows, col)
    part.cap(s, seg, center + Y * radii[1], col(0, 0, center + Y * radii[1]), flip=True)
    part.cap(s + (rings - 2) * seg, seg, center - Y * radii[1], col(0, 0, center - Y * radii[1]))


def mane_col(t):  # root grey-green, white body, pale jade tip
    return mixc(mixc(MANE_ROOT, MANE, sm(0.0, 0.3, t)), MANE_TIP, sm(0.55, 1.0, t))


def strand(part, pts, width, thick, split=3, fan=0.35, N=6, K=18, seed=0):
    """A thin hair lock that parts into split finer tips over its last half (no plank)."""
    rnd = random.Random(seed)
    if split <= 1:
        return lock(part, pts, width, thick, None, None, N=N, K=K, colour=mane_col)
    d = (pts[-1] - pts[0]).normalized()
    side = d.cross(V((0, 1, 0)))
    side = side.normalized() if side.length > 1e-3 else V((1, 0, 0))
    for i in range(split):
        o = (i - (split - 1) / 2) * fan + rnd.uniform(-0.08, 0.08)
        lift = rnd.uniform(-0.12, 0.12)
        q = [p + (side * o + V((0, lift, 0))) * sm(0.35, 1.0, j / (len(pts) - 1)) for j, p in enumerate(pts)]
        q[-1] = q[-1] + d * rnd.uniform(-0.3, 0.1) * (pts[-1] - pts[0]).length * 0.15
        lock(part, q, width / (0.7 + 0.5 * split), thick, None, None, N=N, K=K, colour=mane_col)


def lock(part, pts, width, thick, c0, c1, N=8, K=16, colour=None):
    """A soft mane lock: a flattened tube, thin at the root, full in the middle, a pointed tip."""
    if colour is None:
        colour = lambda t: mixc(c0, c1, sm(0.0, 0.6, t))
    c0, c1 = colour(0.0), colour(1.0)
    rows = []
    for j in range(K + 1):
        t = j / K
        at = catmull(pts, t)
        dn = (catmull(pts, min(1, t + 0.01)) - catmull(pts, max(0, t - 0.01))).normalized()
        side = dn.cross(V((0, 1, 0)))
        side = side.normalized() if side.length > 1e-3 else V((1, 0, 0))
        nrm = side.cross(dn).normalized()
        taper = math.sin(0.5 * PI * min(1.0, (t + 0.05) / 0.3)) * min(1.0, ((1 - t) / 0.7) ** 0.9)
        rows.append([at + side * width * math.cos(u / N * TAU) * taper + nrm * thick * math.sin(u / N * TAU) * taper for u in range(N)])
    s = part.grid(rows, lambda i, j, p: colour(i / K))
    part.cap(s, N, catmull(pts, 0.0), c0, flip=True)
    part.cap(s + K * N, N, catmull(pts, 1.0), c1)


def to_blender(p):
    return (p.x, -p.z, p.y)


MAT = None


def add_object(name, part, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_blender(p) for p in part.v], [], part.f)
    me.update()
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for i, c in enumerate(part.c):
        attr.data[i].color = (*c, 1.0) if len(c) == 3 else c  # alpha 0 = skin (Godot recolours it: ride.color_*)
    me.color_attributes.active_color = attr
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    for poly in me.polygons:
        poly.use_smooth = smooth
    me.materials.append(MAT)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def fuse(ob, voxel, colour, smooth=4, ratio=0.4, soft=0):
    """Voxel-remesh a union of shapes into one smooth skin, then colour it by position (Godot coords)."""
    rm = ob.modifiers.new('fuse', 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = voxel; rm.adaptivity = 0.0
    s = ob.modifiers.new('soft', 'SMOOTH'); s.factor = 0.8; s.iterations = smooth
    d = ob.modifiers.new('light', 'DECIMATE'); d.ratio = ratio
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    bm = bmesh.new(); bm.from_mesh(me)  # decimation leaves some faces wound the other way: lit as back faces
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    for a in list(me.color_attributes):  # the remesh carries the shapes' colours over, smeared: drop them
        me.color_attributes.remove(a)
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for i, v in enumerate(me.vertices):
        p = V((v.co.x, v.co.z, -v.co.y))
        c = colour(p)
        attr.data[i].color = (*c, 1.0) if len(c) == 3 else c
    me.color_attributes.active_color = attr
    me.color_attributes.render_color_index = me.color_attributes.active_color_index
    for poly in me.polygons:
        poly.use_smooth = True
    if soft:  # the game's toon bands trace every remesh wobble: shade with the normals of a much smoother copy
        src = ob.copy(); src.data = me.copy(); bpy.context.collection.objects.link(src)
        m = src.modifiers.new('s', 'SMOOTH'); m.factor = 1.0; m.iterations = soft
        dt = ob.modifiers.new('n', 'DATA_TRANSFER'); dt.object = src
        dt.use_loop_data = True; dt.data_types_loops = {'CUSTOM_NORMAL'}; dt.loop_mapping = 'POLYINTERP_NEAREST'
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier='n')
        bpy.data.objects.remove(src)
    me.materials.clear(); me.materials.append(MAT)
    return len(me.vertices)


def join(obs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
    return obs[0]


# ---------------------------------------------------------------- body
def scale_shade(a, z, r):
    """Overlapping scale rows on the back and flanks: 1 in a scale's middle, 0 at its rim."""
    u = a * r / 1.7  # big enough to read from the rider's seat (a scale ~ 3-4 vertices across)
    v = -z / 1.25
    row = math.floor(v)
    u += 0.5 * (row % 2)
    fu = u - math.floor(u) - 0.5
    fv = v - row
    return max(0.0, 1.0 - (fu * fu * 3.0 + (fv - 0.35) ** 2 * 2.2))


def body():
    part = Part()
    sides = 56
    rows = []
    rings = 400
    zs = [-L * (i / rings) ** 1.0 for i in range(rings + 1)]
    for z in zs:
        f = -z / L
        r = RADIUS(f)
        ring = []
        for k in range(sides):
            a = TAU * k / sides - PI / 2  # k = 0 at the belly
            up = math.sin(a)
            rr = r
            if up < -0.5:  # belly plates: a soft rise in the middle of each
                rr *= 1.0 + 0.03 * math.sin(PI * ((-z / 1.3) % 1.0)) * sm(-0.5, -0.8, up)
            else:
                rr *= 1.0 + 0.018 * scale_shade(a, z, r)
            if 0.5 < f < 0.97:  # soft dorsal spines behind the mane
                tooth = max(0.0, 1.0 - abs(((-z / 1.6) % 1.0) - 0.3) * 3.2)
                rr += 0.5 * r * 0.2 * tooth * math.exp(-((a - PI / 2) / 0.12) ** 2)
            y = rr * math.sin(a) * SQUASH
            if up < -0.6:
                y *= 0.94  # a flatter belly
            ring.append(V((rr * math.cos(a), y, z)))
        rows.append(ring)

    def col(i, j, p):
        z = p.z
        f = -z / L
        a = TAU * j / sides - PI / 2
        up = math.sin(a)
        c = mixc(FLANK, BACK, sm(0.05, 0.85, up))
        c = mixc(SCALE_EDGE, c, 0.2 + 0.8 * sm(0.0, 0.5, scale_shade(a, z, RADIUS(f))))  # scale rims clear
        band = math.exp(-((((-z / 2.6) % 1.0) - 0.5) / 0.07) ** 2)  # 마디: a darker ring every 2.6 m
        c = mixc(c, SCALE_EDGE, 0.55 * band * sm(-0.35, 0.0, up))
        c = mixc(c, SCALE_EDGE, 0.75 * sm(0.9, 0.985, up))  # the dark line down the spine
        plate = 0.5 + 0.5 * math.cos(TAU * (-z / 1.3))
        belly = mixc(BELLY, mixc(BELLY, FLANK, 0.35), 0.45 * (1 - plate))
        c = mixc(c, belly, sm(-0.12, -0.45, up))  # a wide pale belly, seen from the side
        return skin(mixc(c, MANE, 0.3 * sm(0.9, 1.0, f)))
    s = part.grid(rows, col)
    part.cap(s, sides, V((0, 0, 0.6)), skin(FLANK), flip=True)
    part.cap(s + rings * sides, sides, V((0, 0, -L - 0.3)), MANE)
    ob = add_object('body', part)
    return ob


def rig(ob):
    arm = bpy.data.armatures.new('ryu_rig')
    ao = bpy.data.objects.new('ryu_rig', arm)
    bpy.context.scene.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode='EDIT')
    step = L / (BONES - 1)
    for i in range(BONES):
        b = arm.edit_bones.new('b%02d' % i)
        z = -step * i
        b.head = to_blender(V((0, 0, z)))
        b.tail = to_blender(V((0, 0, z - step * 0.8)))
    bpy.ops.object.mode_set(mode='OBJECT')
    groups = [ob.vertex_groups.new(name='b%02d' % i) for i in range(BONES)]
    for v in ob.data.vertices:
        z = -v.co.y  # Godot z
        g = min(max(-z / step, 0.0), BONES - 1 - 1e-6)
        i = int(g)
        t = g - i
        t = t * t * (3 - 2 * t)
        groups[i].add([v.index], 1.0 - t, 'REPLACE')
        groups[i + 1].add([v.index], t, 'REPLACE')
    mod = ob.modifiers.new('rig', 'ARMATURE'); mod.object = ao
    ob.parent = ao
    return ao


# ---------------------------------------------------------------- head
def head_colour(p):
    c = mixc(FLANK, BACK, sm(0.3, 2.0, p.y) * sm(-1.0, 3.0, 5.0 - p.z))
    c = mixc(c, BELLY, sm(-0.35, -0.8, p.y))           # lip line down: jaw and throat
    return skin(c)


# The head's profile along z (Godot, +z = snout): centre y, half width, top, bottom. Big planes,
# a long tapering snout: a high brow ridge, the stop below it, a long bridge and a slight nose pad.
HEAD_PROFILE = [  # z, cy, w, top, bottom
    (-1.2, 0.15, 2.2, 2.0, 2.0),
    (0.2, 0.45, 2.35, 2.15, 1.95),
    (1.6, 0.7, 2.3, 1.95, 1.65),
    (2.9, 0.72, 1.95, 1.6, 1.3),
    (4.0, 0.5, 1.5, 1.08, 1.05),
    (5.4, 0.38, 1.3, 0.98, 0.88),
    (6.9, 0.32, 1.15, 0.9, 0.75),
    (8.1, 0.34, 1.12, 1.08, 0.66),
    (9.0, 0.22, 0.88, 0.7, 0.5),
    (9.55, 0.12, 0.38, 0.3, 0.24),
]


def head_loft(part, prof, sides=48, rings=70, brow=0.0, power=2.25, col=head_colour):
    zs = [V(r) for r in prof]
    rows = []
    e = 2 / power
    sgn = lambda v: math.copysign(abs(v) ** e, v)
    for i in range(rings + 1):
        z, cy, w, top, bot = catmull(zs, i / rings)
        ring = []
        for k in range(sides):
            a = TAU * k / sides
            ca, sa = math.cos(a), math.sin(a)
            y = cy + (top if sa > 0 else bot) * sgn(sa)
            x = w * sgn(ca)
            if brow and sa > 0:  # the brow ridges over the eyes and the raised bridge between them
                ridge = brow * math.exp(-((z - 2.9) / 0.75) ** 2)
                y += ridge * math.exp(-((abs(a - PI / 2) - 0.62) / 0.3) ** 2)
                x += math.copysign(ridge * 0.35, ca) * math.exp(-((abs(a - PI / 2) - 0.75) / 0.35) ** 2)
            ring.append(V((x, y, z)))
        rows.append(ring)
    s = part.grid(rows, lambda i, j, p: col(p))
    part.cap(s, sides, V((0, prof[0][1], prof[0][0] - 0.3)), col(V((0, 0, prof[0][0]))), flip=True)
    part.cap(s + rings * sides, sides, V((0, prof[-1][1], prof[-1][0] + 0.12)), col(V((0, 0, prof[-1][0]))))


JAW_PROFILE = [  # the long closed lower jaw under the snout, its line running far back
    (1.8, -0.35, 1.5, 0.5, 0.7),
    (3.5, -0.5, 1.2, 0.45, 0.55),
    (5.5, -0.55, 0.98, 0.4, 0.42),
    (7.5, -0.5, 0.86, 0.36, 0.36),
    (8.7, -0.38, 0.62, 0.3, 0.28),
    (9.2, -0.32, 0.22, 0.14, 0.12),
]


def head():
    part = Part()
    head_loft(part, HEAD_PROFILE, brow=0.6)
    sk = add_object('head_skin', part)
    jp = Part()
    head_loft(jp, JAW_PROFILE, sides=32, rings=40, power=2.4)
    jaw = add_object('jaw', jp)
    extras = []

    def extra(name, build):
        q = Part(); build(q); extras.append(add_object(name, q))
    for s in (-1, 1):
        E = V((s * 1.4, 1.2, 3.45))  # set into the head under the brow ridge

        def eye(q, E=E, s=s):  # a big clear gold eye, a round dark pupil, one glint
            def c(i, j, p):
                d = p - E
                return EYE if s * d.x > 0.3 and (d.y * d.y + d.z * d.z) < 0.05 else EYE_RING
            blob(q, E, (0.4, 0.46, 0.56), c, seg=28, rings=18, power=2.0)
            blob(q, E + V((s * 0.36, 0.15, 0.13)), (0.06, 0.07, 0.07), EYE_GLINT, seg=8, rings=6, power=2.0)
        extra('eye', eye)

        def lid(q, E=E, s=s):  # the upper lid: a skin fold over the top third, level (calm, not sad)
            blob(q, E + V((s * 0.03, 0.33, -0.02)), (0.44, 0.24, 0.68), lambda i, j, p: mixc(FLANK, BACK, 0.35), power=2.0)
            blob(q, E + V((s * 0.0, -0.42, 0.0)), (0.4, 0.12, 0.6), lambda i, j, p: FLANK, power=2.0)
        extra('lid', lid)
        extra('nostril', lambda q, s=s: blob(q, V((s * 0.5, 1.12, 8.5)), (0.2, 0.1, 0.22), INK, power=2.0))

        def fang(q, s=s):  # one small fang over the lip, just showing
            base = V((s * 0.72, -0.2, 8.0))
            tube(q, [base, base + V((0, -0.22, 0.02)), base + V((0, -0.4, 0.05))], [0.09, 0.06, 0.01], FANG, sides=7)
        extra('fang', fang)

        def antler(q, s=s):
            beam = [V((s * 0.9, 2.3, 0.6)), V((s * 1.15, 3.2, -0.1)), V((s * 1.6, 4.3, -1.2)), V((s * 1.95, 5.1, -2.7)), V((s * 2.1, 5.5, -3.9))]
            hc = lambda t, j, p: mixc(HORN, HORN_TIP, sm(0.75, 1.0, t))
            pts = [catmull(beam, i / 12) for i in range(13)]
            tube(q, pts, [0.34 - 0.24 * i / 12 for i in range(13)], hc, sides=9)
            for a, b in (((s * 1.3, 3.6, -0.5), (s * 1.6, 4.9, 0.3)), ((s * 1.75, 4.7, -1.9), (s * 2.6, 5.4, -1.5)), ((s * 2.0, 5.3, -3.1), (s * 2.0, 6.2, -3.0))):
                A, B = V(a), V(b)
                tp = [A.lerp(B, i / 6) + V((0, 0.25 * math.sin(PI * i / 6), 0)) for i in range(7)]
                tube(q, tp, [0.17 - 0.12 * i / 6 for i in range(7)], hc, sides=7)
        extra('antler', antler)

        def brows(q, s=s):  # long pale brows sweeping back and up
            for k in range(3):
                base = V((s * (0.75 + 0.3 * k), 2.05, 3.0 - 0.3 * k))
                pts = [base, base + V((s * 0.5, 0.6, -1.2)), base + V((s * (1.1 + 0.2 * k), 1.0, -2.6)), base + V((s * (1.6 + 0.3 * k), 1.1, -3.8))]
                strand(q, pts, 0.36, 0.08, split=2, fan=0.18, seed=k + (10 if s > 0 else 0))
        extra('brow', brows)

        def cheek_tuft(q, s=s):  # the side mane behind the cheeks, falling back in soft curves
            rnd = random.Random(20 + (10 if s > 0 else 0))
            for k in range(5):
                base = V((s * 1.8, 0.9 - 0.4 * k, 1.0 - 0.15 * k))
                ln = rnd.uniform(0.8, 1.2)
                pts = [base, base + V((s * 0.9, 0.4, -1.2 * ln)), base + V((s * 1.5, 0.1 - 0.3 * k, -2.8 * ln)), base + V((s * 1.7, -0.6 - 0.3 * k, -4.2 * ln)), base + V((s * 1.6, -0.8 - 0.3 * k, -5.2 * ln))]
                strand(q, pts, 0.5, 0.1, split=3, fan=0.22, seed=20 + k + (10 if s > 0 else 0))
        extra('cheek', cheek_tuft)


    def beard(q):  # a soft beard under the chin, locks of uneven length curling back
        rnd = random.Random(41)
        for k in range(5):
            x = (k - 2) * 0.32
            base = V((x, -0.8, 4.9 - abs(x) * 0.5))
            ln = rnd.uniform(0.75, 1.15)
            pts = [base, base + V((x * 0.2, -0.7 * ln, -0.2)), base + V((x * 0.4, -1.5 * ln, -1.0 * ln)), base + V((x * 0.5, -1.9 * ln, -2.3 * ln)), base + V((x * 0.6, -1.8 * ln, -3.4 * ln))]
            strand(q, pts, 0.42, 0.09, split=3, fan=0.16, seed=40 + k)
    extra('beard', beard)

    def mouth(q):  # the closed mouth line, long, running far back and rising a little at the end
        for s in (-1, 1):
            pts = [V((s * 0.6, -0.12, 9.0)), V((s * 1.02, -0.18, 7.6)), V((s * 1.2, -0.16, 5.6)), V((s * 1.45, -0.05, 3.8)), V((s * 1.7, 0.15, 2.5))]
            p = [catmull(pts, i / 16) for i in range(17)]
            tube(q, p, [0.05] * 17, INK, sides=5)
    extra('mouth', mouth)
    return join([sk, jaw] + extras, 'head')


# ---------------------------------------------------------------- mane, tail tuft, leg
def tuft(name, n, height, back, spread, seed):
    """A mane tuft: n thin locks rising a little, then lying back along the body in a wave, tips parted."""
    rnd = random.Random(seed)
    part = Part()
    for k in range(n):
        x = (k - (n - 1) / 2) * spread + rnd.uniform(-0.08, 0.08)
        h = height * rnd.uniform(0.75, 1.1)
        b = back * rnd.uniform(0.85, 1.15)
        base = V((x, -0.15, rnd.uniform(-0.2, 0.2)))
        w = rnd.uniform(0.6, 1.0)
        pts = [base, base + V((x * 0.15, h * 0.7, -b * 0.1)), base + V((x * 0.35, h * 0.85, -b * 0.35)),
               base + V((x * 0.5, h * (0.45 + 0.2 * w), -b * 0.6)), base + V((x * 0.6, h * (0.55 + 0.15 * w), -b * 0.8)), base + V((x * 0.7, h * 0.35, -b))]
        strand(part, pts, rnd.uniform(0.3, 0.4), rnd.uniform(0.07, 0.1), split=3, fan=0.28, seed=seed * 100 + k)
    return add_object(name, part)


def grip_tuft():
    """The lock he holds: separate strands growing out of the back (a darker root, spread at the
    scales), gathered up through his fists (local y 0.7), then parting again as they fall back over
    his hands. RideDragonLook stretches it so y 0.7 sits between his fists."""
    part = Part()
    rnd = random.Random(9)
    root_col = lambda t: mixc(mixc(BACK, MANE_ROOT, sm(0.0, 0.25, t)), mane_col(t), sm(0.2, 0.45, t))
    for k in range(9):
        a = (k - 4) / 4.0
        x0 = a * 0.34 + rnd.uniform(-0.03, 0.03)  # spread where they grow from the scales
        z0 = rnd.uniform(-0.18, 0.18)
        xg = a * 0.07                              # gathered in the fists
        pts = [V((x0, -0.12, z0)), V((x0 * 0.6, 0.25, z0 * 0.5)), V((xg, 0.62, -0.01)), V((xg * 1.1, 0.78, -0.08)),
               V((a * 0.2, 0.84, -0.32)), V((a * 0.34 + rnd.uniform(-0.05, 0.05), 0.7, -0.6 - rnd.uniform(0, 0.15))), V((a * 0.46, 0.5, -0.9 - rnd.uniform(0, 0.2)))]
        lock(part, pts, 0.055, 0.04, None, None, N=6, K=24, colour=root_col)
    return add_object('tuft_grip', part)


def leg():
    part = Part()
    c = FLANK
    tube(part, [V((0, 0.3, 0)), V((0, -0.8, -0.3)), V((0, -1.6, -0.2))], [0.85, 0.7, 0.55], c, sides=12)   # upper leg
    tube(part, [V((0, -1.6, -0.2)), V((0, -2.2, 0.5)), V((0, -2.6, 1.1))], [0.55, 0.45, 0.4], c, sides=12)  # folded lower leg
    blob(part, V((0, -2.8, 1.4)), (0.55, 0.32, 0.55), c, power=2.0)                                        # foot
    sk = add_object('leg_skin', part)
    fuse(sk, 0.07, lambda p: skin(mixc(mixc(FLANK, BACK, sm(-1.0, 0.3, p.y)), BELLY, sm(0.3, -0.4, p.z - 0.0) * 0.4)), smooth=4, ratio=0.5)
    extras = []
    for k in range(4):  # four claws, curled down
        a = (k - 1.5) * 0.45
        q = Part()
        base = V((math.sin(a) * 0.45, -2.85, 1.4 + math.cos(a) * 0.45))
        d = V((math.sin(a), 0, math.cos(a)))
        pts = [base, base + d * 0.35 + V((0, -0.05, 0)), base + d * 0.6 + V((0, -0.3, 0))]
        tube(q, pts, [0.13, 0.09, 0.02], CLAW, sides=7)
        extras.append(add_object('claw', q))
    return join([sk] + extras, 'leg')


def build():
    global MAT
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MAT = bpy.data.materials.new('RyuMat')
    MAT.use_nodes = True
    b = body()
    rig(b)
    head()
    tuft('tuft_a', 6, 0.75, 4.4, 0.16, 1)
    tuft('tuft_b', 5, 0.9, 5.2, 0.18, 2)
    tuft('tuft_c', 7, 0.6, 3.8, 0.14, 3)
    tuft('tuft_tail', 9, 1.0, 6.0, 0.22, 4)
    grip_tuft()
    leg()
    for o in bpy.data.objects:
        if o.type == 'MESH':
            print('RYU', o.name, len(o.data.vertices))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'ryu.glb'), export_format='GLB', export_yup=True,
                              export_apply=False, export_animations=False, export_skins=True,
                              export_vertex_color='ACTIVE')
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'ryu.blend'))
    print('RYU ->', OUT)


build()
