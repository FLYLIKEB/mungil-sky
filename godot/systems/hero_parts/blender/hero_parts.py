"""문길 replacement parts for the original (character.js) model: the back hair
and the hands. Only these parts change; the face, front locks, body and rig stay.

Run (no UI):
  /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
      --python systems/hero_parts/blender/hero_parts.py -- <out dir>
Writes <out>/hero_parts.blend and <out>/hero_parts.glb with these objects:
  hair_back            head group space (character.js `head`), replaces the 9 nape locks
  hand_relax_N/P       arm group space, hanging hand, fingers loosely curled
  hand_grip_N/P        arm group space, fist round the sword grip at (0, -0.47, 0.02), axis z
  hand_cup_N/P         arm group space, fingers half closed for the tea cup
  hand_open            petting.js `palm` group space, flat offered hand (fingers +z, palm -y)
Coordinates are the game's (three): +Y up, +Z forward, N = the s = -1 side.
Colours are linear vertex colours; the game draws them with the baked three Lambert.
"""
import math, os, sys
import bpy
from mathutils import Vector

OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else os.path.dirname(os.path.abspath(__file__))
TAU, PI = math.tau, math.pi
V = Vector


def lin(h):
    c = [((h >> s) & 255) / 255 for s in (16, 8, 0)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def mixc(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def sm(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


def catmull(pts, t):
    """Centripetal-ish Catmull-Rom through pts (three's CatmullRomCurve3 default is centripetal)."""
    n = len(pts) - 1
    f = min(t * n, n - 1e-6)
    i = int(f)
    u = f - i
    p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, n)]
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)


class Part:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def grid(self, rows, cols_fn, close=True):
        base = len(self.v)
        n = len(rows[0])
        for i, r in enumerate(rows):
            for j, p in enumerate(r):
                self.v.append(V(p)); self.c.append(cols_fn(i, j))
        for i in range(len(rows) - 1):
            for j in range(n if close else n - 1):
                a = base + i * n + j
                b = base + i * n + (j + 1) % n
                self.f.append((a, b, b + n, a + n))
        return base

    def cap(self, ring_start, n, center, color, flip=False):
        c = len(self.v)
        self.v.append(V(center)); self.c.append(color)
        for j in range(n):
            a, b = ring_start + j, ring_start + (j + 1) % n
            self.f.append((a, c, b) if not flip else (b, c, a))


# ------------------------------------------------------------------ hair (head space)
BASE = [lin(h) for h in (0x201d28, 0x25222e, 0x1c1a25, 0x231f2b)]
SHEEN = lin(0x646276)
CAP_C, CAP_R = V((0, 0.066, -0.06)), V((0.196, 0.2, 0.166))   # character.js back-of-head oval
TOP_C, TOP_R = V((0, 0.179, -0.014)), V((0.172, 0.079, 0.16))


def shell(theta, phi, lift, narrow=True):
    """Point on the back-of-head shell. theta from the crown, phi from the back (-z), +x = his left."""
    d = V((math.sin(theta) * math.sin(phi), math.cos(theta), -math.sin(theta) * math.cos(phi)))
    p = V((CAP_C.x + (CAP_R.x + lift) * d.x, CAP_C.y + (CAP_R.y + lift) * d.y, CAP_C.z + (CAP_R.z + lift) * d.z))
    # The nape narrows: pull the sides in below the widest line.
    k = sm(1.55, 2.6, theta) * (1 - sm(1.2, 1.7, abs(phi))) if narrow else 0.0
    p.x *= 1 - 0.38 * k
    p.z = lerp(p.z, p.z + 0.03, k)
    return p


def lerp(a, b, t):
    return a + (b - a) * t


def lock(part, pts, width, thick, base, N=10, K=22):
    """character.js lock(): a tapered flattened tube, with the sheen band along it.
    The root is thin and sinks into the shell (no round blob), the tip is pointed."""
    pts = [clear(p) for p in pts]
    rows = []
    for j in range(K + 1):
        t = j / K
        at = catmull(pts, t)
        dn = (catmull(pts, min(1, t + 0.01)) - catmull(pts, max(0, t - 0.01))).normalized()
        out = (at - CAP_C).normalized()
        side = dn.cross(out).normalized()
        normal = side.cross(dn).normalized()
        taper = math.sin(0.5 * PI * min(1.0, (t + 0.02) / 0.22)) ** 0.9 * min(1.0, ((1 - t) / 0.75) ** 0.85)
        rows.append([at + side * width * math.cos(u / N * TAU) * taper + normal * thick * math.sin(u / N * TAU) * taper
                     for u in range(N)])

    def col(j, i):
        t = j / K
        u = i / N
        band = math.exp(-(((t - 0.3 - 0.04 * math.cos(TAU * u)) / 0.08) ** 2))
        silk = 0.5 + 0.5 * math.cos(TAU * u + t * 0.7)
        return mixc(base, SHEEN, band * (0.05 + 0.17 * silk) + 0.04 * silk ** 5)
    s = part.grid(rows, col)
    part.cap(s, N, catmull(pts, 0.0), col(0, 0), flip=True)
    part.cap(s + K * N, N, catmull(pts, 1.0), col(K, 0))


# character.js face cross-sections [y, half width, back depth d, z] (see hero_cheek.py):
# below the ears the head skin bulges past the back-of-head oval, so hair points are
# pushed out of that ellipse (x / w, z / d) to keep the locks on top of the skin.
FACE = [(-0.228, 0.004, 0.016, 0.081), (-0.22, 0.05, 0.067, 0.052), (-0.195, 0.087, 0.109, 0.023),
        (-0.16, 0.119, 0.137, 0.008), (-0.105, 0.146, 0.155, 0.001), (-0.045, 0.166, 0.162, 0.0),
        (0.01, 0.171, 0.161, 0.0), (0.076, 0.174, 0.161, 0.0)]


def clear(p, gap=1.13):
    if p.y < -0.228 or p.y > 0.07 or p.z > 0.03:
        return p
    i = next(k for k, a in enumerate(FACE) if a[0] >= p.y)
    a, b = FACE[max(i - 1, 0)], FACE[i]
    f = 0.0 if b[0] == a[0] else (p.y - a[0]) / (b[0] - a[0])
    w, d, z0 = (lerp(a[j], b[j], f) for j in (1, 2, 3))
    e = math.hypot(p.x / w, min(0.0, p.z - z0) / d)
    if e >= gap or e < 1e-6:
        return p
    k = gap / e
    return V((p.x * k, p.y, z0 + (p.z - z0) * k if p.z < z0 else p.z))


NAPE_Y = -0.07     # below this (head space) the hair hangs off the skull; hero.backhair scales it
KNEE = 2.2         # shell angle where a lock leaves the skull


def hang(pe, y_end, lift, flick, sway=0.0):
    """Points below the skull: down the nape over the neck (never into it), tips lifting off.
    sway bends the hanging part into a soft S (mid one way, tip the other)."""
    k = shell(KNEE, pe, lift)
    a = abs(pe)
    side = sm(0.55, 1.55, a)
    z_end = lerp(-0.142, k.z + 0.01, side) - flick
    x_end = k.x * lerp(0.8, 0.96, side) - 0.6 * sway
    mid = V((lerp(k.x, x_end, 0.45) + sway, lerp(k.y, y_end, 0.5), lerp(k.z, z_end, 0.35) - 0.006))
    return [mid, V((x_end, y_end, z_end))]


def hair_back():
    """Many fine locks like the fringe: from the whorl behind the crown down over the back of
    the head to the nape, covering most of the neck to just above the collar. Lengths mix,
    the middle is longest, the sides behind the ears shorter; thin strays at the nape."""
    import random
    rnd = random.Random(11)
    part = Part()
    whorl = (0.3, 0.16)   # 가마: just behind the crown, a little to his left
    # Outer layer: a few broad soft clumps (not many even strands), sizes and lengths
    # mixed, each with a gentle S below the skull and its tip flicking out a little.
    n_out = 13
    for k in range(n_out):
        u = k / (n_out - 1)
        pe = lerp(-1.72, 1.72, u) + rnd.uniform(-0.06, 0.06)
        a = abs(pe)
        y_end = lerp(-0.255, -0.19, sm(0.5, 1.75, a) ** 1.2) + (0.016 if k % 2 else -0.01) + rnd.uniform(-0.012, 0.01)
        w = rnd.uniform(0.036, 0.048) * lerp(1.0, 0.8, sm(1.0, 1.7, a))
        h = w * rnd.uniform(0.34, 0.42)
        lift = 0.014 + 0.005 * rnd.random()
        twist = rnd.uniform(-0.22, 0.22)
        pts = []
        for i in range(5):
            t = i / 4
            th = lerp(whorl[0] + 0.06 * rnd.random(), KNEE, t)
            ph = lerp(whorl[1], pe, t ** 0.7) + twist * math.sin(PI * t)
            pts.append(shell(th, ph, lift * (0.2 + 0.8 * math.sin(0.5 * PI * t)) - 0.004 * (1 - t)))
        pts += hang(pe, y_end, lift, 0.012 + 0.014 * rnd.random(), rnd.uniform(-0.012, 0.012))
        lock(part, pts, w, h, BASE[k % 4])
    # Inner layer: shorter clumps between and under the outer ones, so no gap shows.
    n_in = 10
    for k in range(n_in):
        u = (k + 0.5) / n_in
        pe = lerp(-1.66, 1.66, u) + rnd.uniform(-0.05, 0.05)
        a = abs(pe)
        y_end = lerp(-0.222, -0.172, sm(0.4, 1.7, a)) + rnd.uniform(-0.012, 0.01)
        w = rnd.uniform(0.034, 0.042)
        pts = [shell(lerp(1.25, KNEE, i / 3), lerp(pe * 0.85, pe, i / 3), 0.006) for i in range(4)]
        pts += hang(pe, y_end, 0.006, 0.004, rnd.uniform(-0.008, 0.008))
        lock(part, pts, w, w * 0.4, BASE[(k + 2) % 4])
    # Under-sheet: a dark layer over the nape behind the hanging locks, so no neck shows
    # between them; its edge stays above the locks' tips.
    cols, rows_n = 26, 7
    grid_rows = []
    for r in range(rows_n):
        t = r / (rows_n - 1)
        row = []
        for c in range(cols):
            pe = lerp(-1.74, 1.74, c / (cols - 1))
            y_sheet = lerp(-0.212, -0.162, sm(0.45, 1.7, abs(pe)))
            top = shell(KNEE - 0.35, pe, 0.002)
            mid, end = hang(pe, y_sheet, 0.002, 0.0)
            pts_ = [top, shell(KNEE, pe, 0.002), mid, end]
            row.append(clear(catmull(pts_, t) - (catmull(pts_, t) - CAP_C).normalized() * 0.004, 1.07))
        grid_rows.append(row)
    part.grid(grid_rows, lambda i, j: BASE[0], close=False)
    # Nape strays: thin, short, a little apart, pointing down and out.
    for pe, y_end, w in ((-0.62, -0.24, 0.011), (0.3, -0.262, 0.01), (1.0, -0.215, 0.011)):
        pts = [shell(lerp(1.75, KNEE, i / 2), pe, 0.018) for i in range(3)]
        pts += hang(pe, y_end, 0.018, 0.016)
        lock(part, pts, w, w * 0.6, BASE[2], N=8, K=16)
    # Behind and over the ears: fine locks that run from the side of the crown down into the
    # front side locks, covering the join; all roots sink under the outer layer (no round ends).
    for s in (-1, 1):
        for i, (th0, pe, te, w) in enumerate(((0.55, 1.62, 2.05, 0.02), (0.5, 1.78, 1.9, 0.019),
                                               (0.6, 1.92, 1.78, 0.018), (0.5, 2.08, 1.66, 0.017),
                                               (0.62, 1.5, 2.15, 0.021))):
            pts = [shell(lerp(th0, te, j / 4), s * lerp(1.2, pe, j / 4), 0.012 + 0.008 * math.sin(0.5 * PI * j / 4) - 0.004 * (1 - j / 4),
                         narrow=False) for j in range(5)]
            tip = pts[-1] + V((0, -0.022 - 0.006 * i, 0)) + (pts[-1] - CAP_C).normalized() * 0.008
            pts.append(tip)
            lock(part, pts, w, w * 0.5, BASE[(i + 1) % 4])
    return part


def hair_base():
    """Replaces character.js's back-of-head oval: the same shell, but its lower edge is a
    nape line that dips to a point at the middle instead of a flat cut."""
    part = Part()
    col = BASE[0]
    seg, rings = 64, 28

    def bottom(phi):  # lowest theta reached at this azimuth
        a = abs(phi)
        y_min = -0.16 + 0.1 * min(1.0, a / 1.15) ** 1.5 if a < 1.15 else lerp(-0.06, -0.134, sm(1.15, 1.9, a))
        lo, hi = 0.05, PI - 0.02
        for _ in range(30):
            mid = (lo + hi) / 2
            lo, hi = (mid, hi) if shell(mid, phi, 0.0).y > y_min else (lo, mid)
        return lo
    edges = [bottom(TAU * j / seg - PI) for j in range(seg)]
    rows = [[shell(max(0.02, edges[j] * i / rings), TAU * j / seg - PI, 0.0) for j in range(seg)] for i in range(1, rings + 1)]
    s = part.grid(rows, lambda i, j: col)
    part.cap(s, seg, shell(0.0, 0.0, 0.0), col, flip=True)
    return part


# ------------------------------------------------------------------ hands
SKIN = lin(0xffc49c)
SKIN_SH = lin(0xf0ab84)
NAIL = lin(0xffd6bc)


def tube(part, pts, radii, color, sides=10):
    rows = []
    n = len(pts)
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        a = t.orthogonal().normalized()
        b = t.cross(a).normalized()
        rows.append([p + (a * math.cos(TAU * k / sides) + b * math.sin(TAU * k / sides)) * radii[i] for k in range(sides)])
    s = part.grid(rows, lambda i, j: color)
    part.cap(s, sides, pts[0] - (pts[1] - pts[0]).normalized() * radii[0] * 0.7, color, flip=True)
    part.cap(s + (n - 1) * sides, sides, pts[-1] + (pts[-1] - pts[-2]).normalized() * radii[-1] * 0.8, color)


def blob(part, center, axes, radii, color, seg=14, rings=10, power=2.6):
    """A rounded box (superellipsoid) along the given orthonormal axes."""
    X, Y, Z = axes
    rows = []
    e = 2 / power
    sgn = lambda v: math.copysign(abs(v) ** e, v)
    for i in range(1, rings):
        th = PI * i / rings
        rows.append([center + X * radii[0] * sgn(math.sin(th)) * sgn(math.cos(TAU * j / seg)) * 1.0
                     + Y * radii[1] * sgn(math.cos(th))
                     + Z * radii[2] * sgn(math.sin(th)) * sgn(math.sin(TAU * j / seg)) for j in range(seg)])
    s = part.grid(rows, lambda i, j: color)
    part.cap(s, seg, center + Y * radii[1], color, flip=True)
    part.cap(s + (rings - 2) * seg, seg, center - Y * radii[1], color)


def finger_path(base, L, N, lengths, angles, steps=3):
    pts = [base.copy()]
    d = L.copy()
    p = base.copy()
    for seg, a in zip(lengths, angles):
        for k in range(steps):
            ang = a / steps
            d = (d * math.cos(ang) + N * math.sin(ang)).normalized()
            # keep N perpendicular to d while curling (rotate both in the L-N plane)
            N = V(N) - d * N.dot(d)
            N.normalize()
            p = p + d * seg / steps
            pts.append(p.copy())
    return pts


def hand(part, origin, W, L, Nrm, pose, wrist=True):
    """origin = palm centre. W = width axis (towards the index finger), L = along the
    fingers, Nrm = out of the palm. pose = (finger curl per joint, spread, thumb curl)."""
    curl, spread, tcurl = pose
    palm_back = -Nrm
    # Palm: slim and a little domed on the back.
    blob(part, origin + palm_back * 0.003, (W, L, Nrm), (0.03, 0.032, 0.0125), SKIN, power=2.6)
    if wrist:
        tube(part, [origin - L * 0.085, origin - L * 0.05, origin - L * 0.03], [0.022, 0.021, 0.02], SKIN, sides=12)
    # Radii below half the spacing so the remesh keeps a groove between fingers.
    fingers = [(0.0235, 0.92, 0.0068), (0.0078, 1.0, 0.007), (-0.0078, 0.94, 0.0067), (-0.0225, 0.76, 0.006)]
    for k, (w, scale, r) in enumerate(fingers):
        sp = spread * (1.5 - k) * 0.5
        Lk = (L + W * sp).normalized()
        base = origin + L * (KNUCKLE - 0.006) + W * w
        lens = [l * scale * (1.12 if curl == 'wrap' else 1.0) for l in FINGER]
        angs = [l / GRIP_R for l in lens] if curl == 'wrap' else [curl[0] * (1 + 0.08 * k), curl[1], curl[2]]
        pts = finger_path(base, Lk, V(Nrm), lens, angs)
        tube(part, pts, [r * (1 - 0.3 * i / (len(pts) - 1)) for i in range(len(pts))], SKIN)
    # Thumb: from the palm's index side, towards the fingers, curling over the palm.
    tb = origin + W * 0.028 - L * 0.018 + Nrm * 0.006
    td = (W * 0.55 + L * 0.75 + Nrm * 0.35).normalized()
    tn = (Nrm - td * Nrm.dot(td)).normalized()
    pts = finger_path(tb, td, tn, [0.026, 0.022], [tcurl * 0.6, tcurl])
    tube(part, pts, [0.011 - 0.0025 * i / (len(pts) - 1) for i in range(len(pts))], SKIN)


RELAX = ((0.2, 0.3, 0.22), 0.07, 0.25)
CUP = ((0.5, 0.55, 0.4), 0.04, 0.55)
GRIP = ('wrap', 0.0, 1.05)
GRIP_R = 0.039       # grip radius 0.026 + finger radius + a little air
KNUCKLE = 0.03        # knuckles below the palm centre
FINGER = (0.031, 0.024, 0.019)
OPEN = ((0.08, 0.1, 0.06), 0.16, 0.1)


def arm_hand(s, pose, grip=False):
    part = Part()
    W = V((0, 0, 1))          # index finger at the front
    L = V((0, -1, 0))         # hanging
    Nrm = V((-s, 0, 0))       # palm towards the body
    origin = V((0, -0.452, 0.0))
    if grip:
        # Fist round the sword grip (radius 0.026, along z through (0, -0.47)). The
        # fingers bend on a circle of radius GRIP_R about the grip, so the grip lies
        # in the curled fingers just below the knuckles, palm heel above it.
        origin = V((0, -0.47, 0.0)) - L * KNUCKLE - Nrm * GRIP_R
    hand(part, origin, W, L, Nrm, pose)
    return part


def open_palm():
    part = Part()
    # petting.js palm: pads flat in x-z, fingers towards +z, thumb at -x; palm faces down.
    hand(part, V((0, 0, 0)), V((-1, 0, 0)), V((0, 0, 1)), V((0, -1, 0)), OPEN, wrist=False)
    return part


# ------------------------------------------------------------------ build
def to_blender(p):
    return (p.x, -p.z, p.y)


def add_object(name, part, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata([to_blender(p) for p in part.v], [], part.f)
    me.update()
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for i, c in enumerate(part.c):
        attr.data[i].color = (*c, 1.0)
    me.color_attributes.active_color = attr
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def smooth_solid(ob, voxel=0.0022, smooth=6):
    """Fuse the palm, fingers, thumb and wrist into one smooth skin (no seams)."""
    rm = ob.modifiers.new('fuse', 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = voxel; rm.adaptivity = 0.0
    sm_ = ob.modifiers.new('soft', 'SMOOTH'); sm_.factor = 0.6; sm_.iterations = smooth
    dec = ob.modifiers.new('light', 'DECIMATE'); dec.ratio = 0.25   # ~2k vertices a hand
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for d in attr.data:
        d.color = (*SKIN, 1.0)
    me.color_attributes.active_color = attr
    for poly in me.polygons:
        poly.use_smooth = True
    me.materials.append(bpy.data.materials['HeroPartsMat'])
    return len(me.vertices)


def check_grip(part):
    """No hand vertex inside the sword grip (radius 0.026 round the z axis at (0, -0.47))."""
    inside = [p for p in part.v if math.hypot(p.x, p.y + 0.47) < 0.026 and -0.15 < p.z < 0.15]
    for p in inside[:6]:
        print('  in', tuple(round(x, 4) for x in p), round(math.hypot(p.x, p.y + 0.47), 4))
    return len(inside)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new('HeroPartsMat')
    mat.use_nodes = True
    nt = mat.node_tree
    vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'
    nt.links.new(vc.outputs['Color'], nt.nodes['Principled BSDF'].inputs['Base Color'])
    add_object('hair_back', hair_back(), mat)
    add_object('hair_base', hair_base(), mat)
    for s, k in ((-1, 'N'), (1, 'P')):
        smooth_solid(add_object('hand_relax_' + k, arm_hand(s, RELAX), mat))
        smooth_solid(add_object('hand_cup_' + k, arm_hand(s, CUP), mat))
        g = arm_hand(s, GRIP, grip=True)
        print('GRIP', k, 'vertices inside the sword grip:', check_grip(g))
        print('hand verts', smooth_solid(add_object('hand_grip_' + k, g, mat)))
    smooth_solid(add_object('hand_open', open_palm(), mat))
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'hero_parts.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'hero_parts.glb'), export_format='GLB',
                              export_yup=True, export_apply=False, export_animations=False,
                              export_vertex_color='ACTIVE')
    print('HERO_PARTS ->', OUT)


build()
