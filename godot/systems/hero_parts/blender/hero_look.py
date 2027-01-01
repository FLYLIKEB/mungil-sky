"""문길 to 연이's finish (owner 2027-01-01, reference/style/owner-yeoni-level-ref.png), on the
original character.js model. Same face, same front locks; new finish for:
  eye_N / eye_P   head space (character.js `head`, before its 1.025 x 0.895 squash), one per eye
                  group: white with a lid shadow, amber iris with a dark rim and a darker top,
                  pupil, two glints, the upper lid let down a little over the top (calm, as the
                  owner asked), a lash line that thickens to a small upturned wing, a few short
                  outer lashes, a soft lower lid line and a faint lid crease. The fox/cat
                  upturn of character.js eyePoint() is kept; the eye is ~5 % wider and ~40 % taller
                  (the lid covers its top tenth), the iris ~15 % larger, so it reads at game distance.
  collar_juban_N/P  torso space: the white under-collar along the inside of the V (ink cut)
  collar_eri_N/P    torso space: a collar band on each lapel's inner edge (tinted from the coat)
  cuff_lining / cuff_hem  arm space: the lining inside each sleeve opening and its rolled hem
  hair_crown      head space: broad soft bundles from the side part over the crown to the
                  temples and back to the whorl, lying on the hair cap, so the top reads as
                  locks (yeoni.js) instead of a glossy shell between looping strands.
The method is yeoni.js' (and cast/blender make_people.py eye3()): grids laid on the face
surface depth(x, y), vertex colours, swept strands with a sheen band.

Run (no UI):
  /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
      --python systems/hero_parts/blender/hero_look.py -- <out dir>
Writes <out>/hero_look.blend and <out>/hero_look.glb.
"""
import math, os, sys
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else HERE
src = open(os.path.join(HERE, 'hero_parts.py')).read().rsplit('\nbuild()', 1)[0]
HP = {'__file__': os.path.join(HERE, 'hero_parts.py')}
sys_argv = sys.argv
exec(compile(src, 'hero_parts.py', 'exec'), HP)   # Part, lock(), lin(), add_object(), catmull() ...
Part, lock, lin, mixc, add_object, catmull = HP['Part'], HP['lock'], HP['lin'], HP['mixc'], HP['add_object'], HP['catmull']
V = Vector
PI, TAU = math.pi, math.tau
sin, cos = math.sin, math.cos

# ------------------------------------------------------------------ character.js face surface
FACE = [(-0.228, 0.004, 0.016, 0.081), (-0.22, 0.05, 0.067, 0.052), (-0.195, 0.087, 0.109, 0.023),
        (-0.16, 0.119, 0.137, 0.008), (-0.105, 0.146, 0.155, 0.001), (-0.045, 0.166, 0.162, 0.0),
        (0.01, 0.171, 0.161, 0.0), (0.076, 0.174, 0.161, 0.0), (0.136, 0.165, 0.15, -0.005),
        (0.19, 0.136, 0.123, -0.01), (0.223, 0.076, 0.075, -0.012), (0.24, 0.002, 0.002, -0.012)]


def profile(y):
    n = len(FACE)
    i = n - 1 if y >= 0.24 else max(1, next((k for k, a in enumerate(FACE) if a[0] >= y), n - 1))
    a, b = FACE[i - 1], FACE[i]
    f = (y - a[0]) / (b[0] - a[0])
    bf, af = FACE[max(0, i - 2)], FACE[min(n - 1, i + 1)]
    out = []
    for j in (1, 2, 3):
        m = (b[j] - bf[j]) / (b[0] - bf[0])
        q = (af[j] - a[j]) / (af[0] - a[0])
        out.append(a[j] + f * f * (3 - 2 * f) * (b[j] - a[j]) + f * (1 - f) * ((1 - f) * m - f * q) * (b[0] - a[0]))
    return out


def gauss(x, y, w, h):
    return math.exp(-((x * x) / (w * w) + (y * y) / (h * h)))


def depth(x, y):
    w, d, z = profile(y)
    a = abs(x)
    return (z + d * math.sqrt(max(0.0, 1 - (x / w) ** 2)) + 0.008 * gauss(a - 0.09, y + 0.05, 0.046, 0.038)
            - 0.005 * gauss(a - 0.068, y, 0.045, 0.02) + 0.009 * gauss(x, y + 0.033, 0.016, 0.055)
            + 0.014 * gauss(x, y + 0.074, 0.018, 0.015) + 0.006 * gauss(a - 0.018, y + 0.079, 0.01, 0.009)
            + 0.001 * gauss(x, y + 0.14, 0.065, 0.032))


def sheet(part, n, k, fn):
    """A (n+1) x (k+1) open grid; fn(u, t) -> (Vector, colour)."""
    rows, cols = [], []
    for j in range(k + 1):
        r, c = [], []
        for i in range(n + 1):
            p, col = fn(i / n, j / k)
            r.append(p); c.append(col)
        rows.append(r); cols.append(c)
    part.grid(rows, lambda j, i: cols[j][i], close=False)


def tube(part, pts, r0, r1, col, n=6, k=8):
    """A thin tapered hair (a lash), as yeoni.js strand()."""
    rows = []
    for j in range(k + 1):
        t = j / k
        at = catmull(pts, t)
        dn = (catmull(pts, min(1, t + 0.02)) - catmull(pts, max(0, t - 0.02))).normalized()
        a = dn.cross(V((0, 0, 1)))
        if a.length < 1e-6:
            a = dn.cross(V((0, 1, 0)))
        a.normalize()
        b = dn.cross(a)
        r = r0 + (r1 - r0) * t
        rows.append([at + a * r * cos(TAU * i / n) + b * r * sin(TAU * i / n) for i in range(n)])
    s = part.grid(rows, lambda j, i: col)
    part.cap(s, n, catmull(pts, 0.0), col, flip=True)
    part.cap(s + k * n, n, catmull(pts, 1.0), col)


# ------------------------------------------------------------------ eyes
SKIN = lin(0xffc7a2)
LID = lin(0xeaa98c)            # the let-down lid, a little warmer than the skin
INK = lin(0x1c1620)
WHITE = lin(0xf7ece3)
WHITE_SH = lin(0xd9c3bd)       # shadow of the upper lid on the white
IRIS_LO = lin(0xb77b3d)        # amber (character.js b0763e), lighter low in the iris
IRIS_HI = lin(0x3f2517)
PUPIL = lin(0x1a1218)
LOWER = lin(0xc08474)
CREASE = lin(0xe49e86)
EYE = dict(x0=0.031, w=0.09, up=0.025, lo=-0.0145, open=0.037, cx=0.0715, cy=0.0,
           iris=0.0215, pupil=0.0088, top=0.88)


def eye_point(s, u, f):
    e = EYE
    x = s * (e['x0'] + u * e['w'])
    arch = max(0.0, sin(PI * u)) ** 0.78
    y = -0.0095 + e['up'] * u ** 1.38 + arch * (e['lo'] + f * e['open'])
    return V((x, y, depth(x, y) + 0.002 + arch * 0.003))


def eye(s):
    part = Part()
    e = EYE
    e['cy'] = eye_point(1, 0.45, 0.47).y   # the iris sits in the middle of the open eye
    top = e['top']

    def ball(u, f):
        p = eye_point(s, u, f)
        if f > top:                      # the upper lid let down over the top of the eye
            return p + V((0, 0, 0.0006 * (f - top) / (1 - top))), LID
        r = math.hypot(abs(p.x) - e['cx'], p.y - e['cy'])
        R = e['iris']
        under = max(0.0, (f - 0.45) / (top - 0.45)) ** 1.6   # the lid's shadow on the upper eye
        if r < e['pupil']:
            c = PUPIL
        elif r < R:
            k = (r - e['pupil']) / (R - e['pupil'])
            c = mixc(IRIS_LO, IRIS_HI, min(1.0, 0.3 + 1.05 * f ** 1.1))
            c = mixc(c, IRIS_HI, 0.55 * k ** 4)                 # the dark rim
            c = mixc(c, lin(0xe0a45e), 0.35 * max(0.0, 1 - f * 2.2) * (1 - k))   # warm light below the pupil
            c = mixc(c, PUPIL, 0.45 * under)
        else:
            c = mixc(WHITE, WHITE_SH, 0.75 * under + 0.25 * max(0.0, 1 - 3 * min(u, 1 - u)))
        return p, c
    sheet(part, 112, 30, ball)

    # The lash line on the lid's edge: thin inside, thick at the outer corner, then a small wing.
    def lash_line(u, f):
        q = u * 1.1
        if q <= 1.0:
            p = eye_point(s, q, top)
            th = 0.0016 + 0.005 * sin(PI * q) + 0.0036 * q ** 3
            return V((p.x, p.y - 0.0012 * sin(PI * q) + th * f, p.z + 0.0012)), INK
        w = (q - 1.0) / 0.1                              # wing: past the corner, up and out, tapering
        p = eye_point(s, 1.0, top)
        th = 0.0034 * (1 - w)
        return V((p.x + s * 0.0075 * w, p.y + 0.0042 * w + th * f, p.z - 0.0018 * w + 0.0012)), INK
    sheet(part, 40, 2, lash_line)
    for q, ln in ((0.66, 0.006), (0.76, 0.0075), (0.86, 0.0088), (0.95, 0.0095)):   # short outer lashes
        p = eye_point(s, q, top)
        y0 = p.y + 0.0012 + 0.0044 * sin(PI * q) + 0.0034 * q ** 3
        tube(part, [V((p.x, y0, p.z + 0.0012)), V((p.x + s * ln * 0.45, y0 + ln * 0.55, p.z - 0.0006)),
                    V((p.x + s * ln, y0 + ln * 0.85, p.z - 0.0036))], 0.00125, 0.00025, INK)

    def lower(u, f):                                      # soft lower lid line, outer two thirds
        q = 0.22 + 0.78 * u
        p = eye_point(s, q, 0)
        fade = sin(PI * u) ** 0.6
        return V((p.x, p.y - 0.0013 * f * fade, p.z + 0.0006)), mixc(SKIN, LOWER, 0.85 * fade)
    sheet(part, 30, 2, lower)

    def crease(u, f):                                     # a faint fold above the lid
        q = 0.12 + 0.86 * u
        p = eye_point(s, q, 1.0)
        x, y = p.x, p.y + 0.0058 + 0.0016 * q + 0.0015 * f
        fade = sin(PI * u) ** 0.8
        return V((x, y, depth(x, y) + 0.0012)), mixc(SKIN, CREASE, 0.5 * fade)
    sheet(part, 30, 2, crease)

    # Glints: a round one at the upper inner edge of the pupil, a small one low and out.
    for (ox, oy, r, c) in ((-0.0045, 0.0042, 0.0034, lin(0xffffff)), (0.0058, -0.0058, 0.0016, lin(0xfff1dc))):
        cx = s * (e['cx'] + ox * s)
        cy = e['cy'] + oy
        z = depth(cx, cy) + 0.002 + 0.003 + 0.0009

        def dot(u, t, cx=cx, cy=cy, z=z, r=r, c=c):
            a = TAU * u
            return V((cx + r * t * cos(a), cy + r * t * sin(a), z + 0.0004 * (1 - t))), c
        sheet(part, 14, 2, dot)
    return part


# ------------------------------------------------------------------ crown bundles
CAP_C, CAP_R = V((0, 0.066, -0.06)), V((0.196, 0.2, 0.166))
TOP_C, TOP_R = V((0, 0.179, -0.014)), V((0.172, 0.079, 0.16))
O = V((0, 0.1, -0.04))


def hit(c, r, d):
    oc = V(((O.x - c.x) / r.x, (O.y - c.y) / r.y, (O.z - c.z) / r.z))
    dd = V((d.x / r.x, d.y / r.y, d.z / r.z))
    a, b, cc = dd.dot(dd), 2 * oc.dot(dd), oc.dot(oc) - 1
    disc = b * b - 4 * a * cc
    return (-b + math.sqrt(max(0.0, disc))) / (2 * a)


def on_cap(theta, phi, lift):
    """Point on the union of the hair cap and top ovals, theta from the crown, phi from the front (+z)."""
    d = V((sin(theta) * sin(phi), cos(theta), sin(theta) * cos(phi)))
    t = max(hit(CAP_C, CAP_R, d), hit(TOP_C, TOP_R, d))
    return O + d * (t + lift)


HAIR = [lin(h) for h in (0x1d1a25, 0x221f2a, 0x1a1823, 0x25212d)]


def crown():
    part = Part()
    part_phi = -0.09           # the side part, a little to his right (x < 0), as the front locks
    # Each side: bundles leave the part line (front to whorl) and sweep down over the side of
    # the head to just above the ear, under the front locks and onto the back hair.
    for s in (-1, 1):
        n = 6 if s > 0 else 5   # the wide side of the part has one more
        for k in range(n):
            f = k / (n - 1)
            th_a = 0.55 - 0.42 * f                     # from the front hairline (theta 0.55, phi 0) to the crown
            end_ph = s * (0.95 + 0.55 * f)             # to the temple (front) ... behind the ear (back)
            pts = []
            for i in range(5):
                t = i / 4
                th = th_a + (1.35 - th_a + 0.15 * f) * t ** 1.1
                ph = part_phi + (end_ph - part_phi) * t ** 0.8
                lift = 0.004 + 0.009 * sin(PI * min(1.0, t * 1.2)) * (1 - 0.3 * f)
                pts.append(on_cap(th, ph, lift))
            w = 0.034 + 0.01 * sin(PI * f)
            lock(part, pts, w, w * 0.32, HAIR[(k + (s > 0)) % 4])
    # Back over the crown towards the whorl, so no shell shows between the two sides.
    for k in range(4):
        side = -1 if k % 2 == 0 else 1
        spread = 0.35 + 0.3 * (k // 2)
        pts = [on_cap(0.15 + 0.3 * t, part_phi + side * spread * PI * t ** 0.7, 0.004 + 0.006 * sin(PI * t))
               for t in (0.0, 0.33, 0.66, 1.0)]
        lock(part, pts, 0.04, 0.012, HAIR[k % 4])
    return part


# ------------------------------------------------------------------ clothes (ink cut)
def strand(part, pts, w, d, col, hint=V((0, 0, 1)), taper=0.85, n=10, k=24, close_ends=True):
    """yeoni.js strand(): cloth swept along a Catmull-Rom path, an ellipse of half width w
    (across, in the plane of hint) and half depth d (along hint), tapering to taper at the ends."""
    rows = []
    for j in range(k + 1):
        t = j / k
        at = catmull(pts, t)
        dn = (catmull(pts, min(1, t + 0.01)) - catmull(pts, max(0, t - 0.01))).normalized()
        a = hint.cross(dn).normalized()
        b = dn.cross(a)
        kk = taper + (1 - taper) * max(0.0, sin(PI * t)) ** 0.56
        rows.append([at + a * w * cos(TAU * i / n) * kk + b * d * sin(TAU * i / n) * kk for i in range(n)])
    c = col if callable(col) else (lambda j, i: col)
    s0 = part.grid(rows, c)
    if close_ends:
        part.cap(s0, n, catmull(pts, 0.0), c(0, 0), flip=True)
        part.cap(s0 + k * n, n, catmull(pts, 1.0), c(k, 0))


def lapel(side, u, t):
    """character.js ink lapel (the robe's front band), torso space."""
    x = side * (0.123 - 0.264 * t + (u - 0.5) * 0.1)
    z = 0.135 - 0.05 * (1 - t) ** 8 + 0.051 * sin(PI * t) + 0.022 * t + (0.008 if side > 0 else 0)
    return V((x, 0.512 - 0.398 * t, z))


JUBAN = lin(0xeee6d6)   # the white under-robe collar (as yeoni.js lining d9cabd, a little cooler)
TRIM = (1.0, 1.0, 1.0)  # tinted at run time from the coat's own colour (any dye)


def collar(side):
    """The white under-collar showing along the inside of the V, and a collar band (eri) on the
    lapel's inner edge, as yeoni.js' lining + shade strands. Torso space (ink layer)."""
    juban, eri = Part(), Part()
    pts = [V((side * 0.062, 0.556, 0.012)), V((side * 0.074, 0.536, 0.055))]   # up round the side of the neck
    for t in (0.0, 0.09, 0.18, 0.27, 0.35):
        p = lapel(side, 0.0, t)
        pts.append(V((p.x - side * 0.011, p.y + 0.005, p.z - 0.0045)))
    strand(juban, pts, 0.015, 0.0045, JUBAN, taper=0.9)
    band = [lapel(side, 0.13, t) + V((0, 0, 0.0032)) for t in (0.0, 0.18, 0.36, 0.56, 0.78, 1.0)]
    strand(eri, band, 0.0135, 0.0032, TRIM, taper=0.95)
    return juban, eri


def sleeve_point(u, t, grow=1.0):
    """character.js ink sleeve surface (arm space)."""
    a = TAU * u
    fold = 0.01 * cos(a * 5 + t) * t
    w = (0.079 + 0.051 * sin(PI * t * 0.8) + 0.037 * t + fold) * grow
    x = w * sin(a)
    z = (w + 0.074 * t * grow) * cos(a)
    y = 0.023 - 0.417 * t - 0.046 * t * cos(a * 2) + 0.024 * (1 - t) * cos(a)
    return V((x, y, z))


def cuff():
    """Inside the sleeve opening: a lining band; at its edge a slightly raised hem band."""
    lining, hem = Part(), Part()
    rows = [[sleeve_point(i / 48, 0.9 + 0.1 * j / 6, 0.975) for i in range(48)] for j in range(7)]
    lining.grid(rows, lambda j, i: TRIM)
    hem_rows = []
    for j in range(7):
        f = j / 6
        t = 0.955 + 0.045 * min(1.0, f * 1.25)
        g = 1.0 + 0.018 * sin(PI * f)   # a soft rolled edge
        hem_rows.append([sleeve_point(i / 48, t, g) for i in range(48)])
    hem.grid(hem_rows, lambda j, i: TRIM)
    return lining, hem


# ------------------------------------------------------------------ soft hands (yeoni.js: plump touching fingers)
def soft_hand(part, origin, W, L, Nrm, pose, wrist=True):
    """hero_parts.py hand() with plump fingers set close together (a soft groove, not gaps),
    a fuller palm and thumb, less taper: yeoni.js' fingers are thick strands side by side."""
    curl, spread, tcurl = pose
    blob = HP['blob']; tube_ = HP['tube']; finger_path = HP['finger_path']
    KN, GR = HP['KNUCKLE'], HP['GRIP_R']
    blob(part, origin - Nrm * 0.0035, (W, L, Nrm), (0.0335, 0.034, 0.0155), HSKIN, power=2.4)
    if wrist:
        tube_(part, [origin - L * 0.085, origin - L * 0.05, origin - L * 0.03], [0.024, 0.023, 0.022], HSKIN, sides=12)
    fingers = [(0.0252, 0.9, 0.0086), (0.0086, 1.0, 0.0093), (-0.0083, 0.95, 0.009), (-0.0245, 0.78, 0.0079)]
    for k, (w, scale, r) in enumerate(fingers):
        sp = spread * (1.5 - k) * 0.35
        Lk = (L + W * sp).normalized()
        base = origin + L * (KN - 0.008) + W * w
        lens = [l * scale * 0.9 * (1.12 if curl == 'wrap' else 1.0) for l in FINGER_SOFT]
        angs = [l / GR for l in lens] if curl == 'wrap' else [curl[0] * (1 + 0.08 * k), curl[1], curl[2]]
        pts = finger_path(base, Lk, V(Nrm), lens, angs)
        tube_(part, pts, [r * (1 - 0.18 * i / (len(pts) - 1)) for i in range(len(pts))], HSKIN)
    tb = origin + W * 0.029 - L * 0.016 + Nrm * 0.006
    td = (W * 0.55 + L * 0.75 + Nrm * 0.35).normalized()
    tn = (Nrm - td * Nrm.dot(td)).normalized()
    pts = finger_path(tb, td, tn, [0.025, 0.02], [tcurl * 0.6, tcurl])
    tube_(part, pts, [0.0128 - 0.002 * i / (len(pts) - 1) for i in range(len(pts))], HSKIN)


HSKIN = lin(0xfccfb1)      # the new face skin (hero_look.gd fdd1b5), a touch deeper on the hands
FINGER_SOFT = (0.03, 0.023, 0.018)


def soft_solid(ob):
    """hero_parts smooth_solid() with a finer, rounder fuse (no bony knuckles) in the hand colour."""
    HP['SKIN'] = HSKIN
    rm = ob.modifiers.new('fuse', 'REMESH'); rm.mode = 'VOXEL'; rm.voxel_size = 0.0019; rm.adaptivity = 0.0
    sm_ = ob.modifiers.new('soft', 'SMOOTH'); sm_.factor = 0.7; sm_.iterations = 10
    dec = ob.modifiers.new('light', 'DECIMATE'); dec.ratio = 0.22
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    attr = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    for d in attr.data:
        d.color = (*HSKIN, 1.0)
    me.color_attributes.active_color = attr
    for poly in me.polygons:
        poly.use_smooth = True
    me.materials.append(bpy.data.materials['HeroPartsMat'])


def hands(mat):
    HP['hand'] = soft_hand   # arm_hand() and open_palm() call hand() by name
    for s, k in ((-1, 'N'), (1, 'P')):
        for pose, name, grip in ((HP['RELAX'], 'relax', False), (HP['CUP'], 'cup', False), (HP['GRIP'], 'grip', True)):
            HP['GRIP_R'] = 0.0445 if grip else 0.039   # plumper fingers and palm: a little more room round the grip
            part = HP['arm_hand'](s, pose, grip=grip)
            if grip:
                print('SOFT GRIP', k, 'vertices inside the sword grip:', HP['check_grip'](part))
            soft_solid(add_object('look_hand_%s_%s' % (name, k), part, mat))
    soft_solid(add_object('look_hand_open', HP['open_palm'](), mat))


# ------------------------------------------------------------------ obi and sword cord (2차)
def ring(part, pt, n, r, col, k=72, sides=8):
    """A closed tube through pt(u) (u 0..1 around)."""
    rows = []
    for j in range(k):
        u = j / k
        p = pt(u)
        d = (pt((j + 1) / k) - pt((j - 1) / k)).normalized()
        a = n(u).normalized()
        b = d.cross(a).normalized()
        rows.append([p + a * r[0] * cos(TAU * i / sides) + b * r[1] * sin(TAU * i / sides) for i in range(sides)])
    rows.append(rows[0])
    part.grid(rows, lambda j, i: col)


def obi_edge():
    """character.js obi (0.267 x 0.193, 0.155 .. 0.018 with a 0.012 tilt): a soft rolled fold at its
    top and bottom edge in the obi's own colour (no piping), so it meets the coat and hakama cleanly."""
    part = Part()
    for y0, out in ((0.155, 0.004), (0.018, 0.005)):
        def pt(u, y0=y0, out=out):
            a = TAU * u
            return V(((0.267 + out) * sin(a), y0 + 0.012 * sin(a), (0.193 + out) * cos(a)))
        ring(part, pt, lambda u: V((sin(TAU * u) / 0.267, 0, cos(TAU * u) / 0.193)), (0.0075, 0.006), TRIM)
    return part


def sageo():
    """Sheath space (character.js sheath group): a flat cord wound twice round the scabbard where
    it passes the obi, instead of the lacquer tube simply going through the cloth."""
    part = Part()
    # the scabbard axis near the mouth: from (0, 0, 0.14) towards (0, -0.075, -0.29)
    c0, axis = V((0, 0, 0.14)), V((0, -0.075, -0.43)).normalized()
    u1 = axis.cross(V((1, 0, 0))).normalized()
    u2 = axis.cross(u1).normalized()
    for z in (0.045, 0.012):
        c = c0 + axis * (0.14 - z + 0.02)
        ring(part, lambda u, c=c: c + (u1 * cos(TAU * u) + u2 * sin(TAU * u)) * 0.0375,
             lambda u: (u1 * cos(TAU * u) + u2 * sin(TAU * u)), (0.0035, 0.006), TRIM, k=40, sides=6)
    return part


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new('HeroPartsMat')
    mat.use_nodes = True
    nt = mat.node_tree
    vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'
    nt.links.new(vc.outputs['Color'], nt.nodes['Principled BSDF'].inputs['Base Color'])
    add_object('eye_N', eye(-1), mat)
    add_object('eye_P', eye(1), mat)
    add_object('hair_crown', crown(), mat)
    for side, k in ((-1, 'N'), (1, 'P')):
        j, e = collar(side)
        add_object('collar_juban_' + k, j, mat)
        add_object('collar_eri_' + k, e, mat)
    hands(mat)
    add_object('obi_edge', obi_edge(), mat)
    add_object('sageo', sageo(), mat)
    li, he = cuff()
    add_object('cuff_lining', li, mat)
    add_object('cuff_hem', he, mat)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'hero_look.blend'))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'hero_look.glb'), export_format='GLB',
                              export_yup=True, export_apply=False, export_animations=False,
                              export_vertex_color='ACTIVE')
    print('HERO_LOOK ->', OUT)


build()
