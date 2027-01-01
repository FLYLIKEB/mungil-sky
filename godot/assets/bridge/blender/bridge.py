# 끊긴 백합교 on the world map: the same bridge the prologue walks (prologue.js ruins()), seen whole from outside.
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --python assets/bridge/blender/bridge.py -- assets/bridge
# Writes <out>/blender/bridge.blend and <out>/broken_bridge.glb (+Y up, metres).
# Frame (BrokenBridge.frame): origin = the 솔재 bridgehead on the deck top, +Z along the bridge towards 이슬터, +X across.
# The sea is at y = SEA. The prologue's vocabulary and colours: transverse stone slabs 0.72 x 0.22 x 4.8 every 0.74 on
# 1.1 x 3 x 5 ash blocks, wooden posts with a tilted lintel, torn red banners and a diagonal brace, dodecahedron rubble,
# and four drooping planks at the broken end. What the prologue never showed: the masonry piers down to the sea, the
# stump of the middle pier, the sunken deck, the cut hand ropes, the far tower and its stair down onto 이슬터.
# Never rebuilt (스토리 00-spine 3장: 백합교는 다시 놓이지 않는다).
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Euler

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.dirname(__file__))
random.seed(230)
bpy.ops.wm.read_factory_settings(use_empty=True)

SEA = -15.0 - 29.25  # world sea level in the frame (BrokenBridge.DECK_Y = 29.25)
FOOT = SEA - 6.0  # where the masonry stops (under water, out of sight)
P1, P2, TOWER = 5.8, 10.0, 13.0  # z of the near pier, the stump, the far tower's front
NEAR_END, FAR_END = 8.1, 11.6  # the planks' tips: the open gap between them


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def mat(name, hexc, rough=0.9):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(hexc), 1)
    b.inputs["Roughness"].default_value = rough
    return m


M = {  # prologue.js ruins(): wood 382c31, stone 67555a, ash 423c45, rock 504460, banner 923f30; the rest is new and muted
    "stone": mat("stone", "67555a"), "stone2": mat("stone2", "5c4c52"), "ash": mat("ash", "423c45"), "rock": mat("rock", "504460"),
    "wood": mat("wood", "382c31"), "rotten": mat("rotten", "4a3c38"), "red": mat("red", "923f30"),
    "wet": mat("wet", "3b3339"), "weed": mat("weed", "3d4a38"), "rope": mat("rope", "7d6a52"),
}


def G(x, y, z):
    """Godot (x, y up, z front) → Blender (x, -z, y)."""
    return Vector((x, -z, y))


def part(name, build, mats, parent=None):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    for m in mats:
        me.materials.append(M[m])
    if parent:
        o.parent = parent
    bpy.context.scene.collection.objects.link(o)
    return o


def pivoted(name, build, mats, parent, at):
    """A part whose origin is `at` (Godot coords): Godot swings it there (banners, rope ends)."""
    o = part(name, build, mats, parent)
    off = G(*at)
    for v in o.data.vertices:
        v.co -= off
    o.location = off
    return o


CUBE = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def obox(bm, c, s, rot=(0.0, 0.0, 0.0), mi=0):
    """A box in Godot coords: centre c, size s, turned by rot (x, y, z radians, three.js order YXZ)."""
    R = Euler(rot, "YXZ").to_matrix()
    vs = [bm.verts.new(G(*(R @ Vector((((k & 1) - 0.5) * s[0], ((k >> 1 & 1) - 0.5) * s[1], ((k >> 2 & 1) - 0.5) * s[2])) + Vector(c))))
          for k in range(8)]
    for f in CUBE:
        bm.faces.new([vs[i] for i in f]).material_index = mi


def rock(bm, c, s, rot=None, mi=0, jitter=0.14):
    """prologue.js's DodecahedronGeometry(.5) scaled: a faceted stone (icosphere, flat)."""
    g = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
    R = Euler(rot or (random.uniform(0, 3), random.uniform(0, 3), random.uniform(0, 3)), "YXZ").to_matrix()
    for v in g["verts"]:
        p = Vector((v.co.x * s[0], v.co.z * s[1], v.co.y * s[2])) * (1 + random.uniform(-jitter, jitter))
        v.co = G(*(R @ p + Vector(c)))
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = mi


def rope(bm, pts, r=0.035, seg=5, mi=0):
    """A rope through Godot points, round section; both ends capped flat (the cut: 단면이 곧다)."""
    pts = [G(*p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.orthogonal().normalized()
        b = d.cross(a)
        rings.append([bm.verts.new(p + (a * math.cos(2 * math.pi * k / seg) + b * math.sin(2 * math.pi * k / seg)) * r) for k in range(seg)])
    for q, w in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((q[k], q[(k + 1) % seg], w[(k + 1) % seg], w[k])).material_index = mi
    bm.faces.new(list(reversed(rings[0]))).material_index = mi
    bm.faces.new(rings[-1]).material_index = mi


def hang(a, b, sag, n=10):
    """Points of a rope slung from a to b, sagging by `sag` in the middle."""
    return [tuple(Vector(a).lerp(Vector(b), i / n) - Vector((0, sag * 4 * (i / n) * (1 - i / n), 0))) for i in range(n + 1)]


def lerp(a, b, t):
    return a + (b - a) * t


# ---- masonry: a pier course by course, tapering; stone / stone2 at random so the joints read ---------------------------
def masonry(bm, z0, z1, x0, x1, y0, y1, taper=0.0, top_ragged=0, skip=0.0):
    """Courses of dressed stone filling x0..x1 (across) x z0..z1 (along) from y0 up to y1. taper: metres the faces lean
    in from y0 to y1 on each side. top_ragged: the top few courses lose blocks (the stump). mi 0 stone, 1 stone2, 2 wet."""
    y = y0
    row = 0
    while y < y1 - 0.05:
        h = min(random.uniform(0.78, 1.02), y1 - y)
        f = (y + h * 0.5 - y0) / max(0.01, y1 - y0)
        ix = taper * f
        iz = taper * f * 0.7
        ax, bx, az, bz = x0 + ix, x1 - ix, z0 + iz, z1 - iz
        under = y + h < SEA - 2.5
        n = 1 if under else (3 if row % 2 == 0 else 4)
        cuts = [ax] + sorted(lerp(ax, bx, (k + random.uniform(0.25, 0.75)) / n) for k in range(n - 1)) + [bx]
        left = y1 - y - h
        for k in range(n):
            if top_ragged and left < top_ragged * 0.9 and random.random() < 0.45 + 0.2 * (top_ragged - left):
                continue
            if skip and random.random() < skip:
                continue
            w = cuts[k + 1] - cuts[k]
            split = not under and row % 2 == 1 and (bz - az) > 1.6
            zs = [(az, bz)] if not split else [(az, (az + bz) / 2 + random.uniform(-0.2, 0.2)), None]
            if split:
                zs[1] = (zs[0][1], bz)
            for za, zb in zs:
                mi = 2 if SEA - 2.5 < y + h * 0.5 < SEA + 1.7 else random.choice((0, 0, 1))
                bulge = random.uniform(0.0, 0.07)
                obox(bm, ((cuts[k] + cuts[k + 1]) / 2, y + h / 2, (za + zb) / 2), (w - 0.03 + bulge, h - 0.03, zb - za - 0.03 + bulge),
                     (random.uniform(-0.012, 0.012), random.uniform(-0.015, 0.015), random.uniform(-0.012, 0.012)), mi)
        y += h
        row += 1
    return y


def weed_band(bm, z0, z1, x0, x1, at=SEA):
    """Sea wrack round a pier at the waterline: ragged flat tufts hugging the stone (mi 3)."""
    for k in range(34):
        side = k % 4
        t = random.uniform(0.05, 0.95)
        h = random.uniform(0.25, 0.75)
        y = at - 0.35 + random.uniform(-0.15, 0.25) + h / 2
        if side < 2:
            x = lerp(x0, x1, t)
            z = z0 - 0.05 if side == 0 else z1 + 0.05
            obox(bm, (x, y, z), (random.uniform(0.3, 0.7), h, 0.12), (0, 0, random.uniform(-0.2, 0.2)), 3)
        else:
            z = lerp(z0, z1, t)
            x = x0 - 0.05 if side == 2 else x1 + 0.05
            obox(bm, (x, y, z), (0.12, h, random.uniform(0.3, 0.7)), (random.uniform(-0.2, 0.2), 0, 0), 3)


STONES = ["stone", "stone2", "wet", "weed"]
root = bpy.data.objects.new("broken_bridge", None)
bpy.context.scene.collection.objects.link(root)

# ---- piers ---------------------------------------------------------------------------------------------------------------
DECK_BOTTOM = -3.0  # the ash blocks under the slabs go down to here


def pier_near(bm):
    yy = masonry(bm, P1 - 1.25, P1 + 1.25, -2.9, 2.9, FOOT, DECK_BOTTOM - 0.5, taper=0.55)
    obox(bm, (0, DECK_BOTTOM - 0.27, P1), (5.2, 0.5, 2.1), mi=1)  # the cap course, a little proud
    weed_band(bm, P1 - 1.2, P1 + 1.2, -2.85, 2.85)


def pier_stump(bm):
    """The middle pier: cut down to a ragged stump about six metres out of the water (00-spine 3장: the bridge was cut)."""
    masonry(bm, P2 - 1.2, P2 + 1.2, -2.8, 2.8, FOOT, SEA + 6.2, taper=0.3, top_ragged=3)
    weed_band(bm, P2 - 1.15, P2 + 1.15, -2.75, 2.75)
    for k in range(9):  # fallen blocks round its foot, some breaking the surface
        a = random.uniform(0, math.tau)
        r = random.uniform(1.6, 3.6)
        obox(bm, (math.cos(a) * r * 1.4, SEA + random.uniform(-1.4, 0.35), P2 + math.sin(a) * r * 0.8),
             (random.uniform(0.7, 1.3), random.uniform(0.55, 0.9), random.uniform(0.6, 1.1)),
             (random.uniform(-0.5, 0.5), random.uniform(0, 3), random.uniform(-0.5, 0.5)), random.choice((0, 1, 2)))


def tower(bm):
    """The far abutment: a square tower from the sea against 이슬터's cliff, the stair on top."""
    masonry(bm, TOWER, 21.2, -3.2, 3.2, FOOT, DECK_BOTTOM - 0.5, taper=0.35)
    obox(bm, (0, DECK_BOTTOM - 0.27, (TOWER + 21.2) / 2), (6.7, 0.5, 21.2 - TOWER + 0.3), mi=1)
    weed_band(bm, TOWER, 21.2, -3.15, 3.15)


part("pier_near", pier_near, STONES, root)
part("pier_stump", pier_stump, STONES, root)
part("tower", tower, STONES, root)


# ---- the decks: prologue slabs on ash blocks -----------------------------------------------------------------------------
def slabs(bm, z0, z1, broken_end=0):
    """Transverse slabs every 0.74 from z0 to z1 on 1.1 x 3 x 5 ash blocks (mi 0 stone, 1 ash). broken_end: +1 the deck
    breaks at z1 (near side), -1 at z0 (far side): the last slabs are cracked, tilted, one fallen half."""
    n = int((z1 - z0) / 0.74) + 1
    for i in range(n):
        z = z0 + i * 0.74
        end = (i >= n - 2) if broken_end > 0 else (i <= 1) if broken_end < 0 else False
        last = (i == n - 1) if broken_end > 0 else (i == 0) if broken_end < 0 else False
        tilt = random.uniform(-0.012, 0.012)
        if last:  # split: one half stays, tilted; the other is gone
            obox(bm, (-1.2, -0.16, z), (2.3, 0.22, 0.72), (0.08 * broken_end, 0, -0.1), 0)
        elif end:
            obox(bm, (0, -0.13, z), (4.8, 0.22, 0.72), (0.05 * broken_end, 0, 0.03), 0)
        else:
            obox(bm, (0, -0.11, z), (4.8, 0.22, 0.72), (tilt, 0, random.uniform(-0.01, 0.01)), 0)
        if not last:
            obox(bm, (random.uniform(-0.05, 0.05), -1.54, z), (5.0, 3.0, 1.1), (random.uniform(-0.02, 0.02), 0, 0), 1)
        else:
            obox(bm, (-1.0, -1.7, z - 0.1 * broken_end), (3.0, 2.6, 0.9), (0.1 * broken_end, 0, -0.06), 1)


def near_deck(bm):
    slabs(bm, -0.5, P1 + 0.6, broken_end=1)
    for k, (y, z) in enumerate(((-0.33, -1.25), (-0.66, -2.0))):  # two steps up from the meadow onto the bridgehead
        obox(bm, (0, y - 0.11, z), (4.2 - 0.4 * k, 0.22, 0.74), (0, 0, random.uniform(-0.02, 0.02)), 0)
        obox(bm, (0, y - 0.9, z), (4.4 - 0.4 * k, 1.4, 0.8), mi=1)
    for z in (-0.5, 3.0):  # the abutment's side walls going into the ground
        for s in (-1, 1):
            obox(bm, (s * 2.62, -1.2, z + 1.6), (0.5, 2.6, 3.4), (0, 0, s * 0.02), 1)


def far_deck(bm):
    slabs(bm, FAR_END + 1.3, 15.2, broken_end=-1)
    # the stair down onto 이슬터: 14 steps (0.33 up, 0.5 along) between two kerbs
    for i in range(14):
        z = 15.2 + i * 0.5 + 0.25
        y = -(i + 1) * 0.33
        obox(bm, (random.uniform(-0.03, 0.03), y - 0.11, z), (4.0, 0.22, 0.56), (random.uniform(-0.015, 0.015), 0, 0), 0)
        obox(bm, (0, (y + DECK_BOTTOM - 0.5) / 2 - 0.1, z), (4.2, y - DECK_BOTTOM + 0.3, 0.5), mi=1)
        for s in (-1, 1):
            obox(bm, (s * 2.3, y + 0.2, z), (0.45, 0.9, 0.52), (0, 0, s * 0.01), 1)


part("near_deck", near_deck, ["stone", "ash"], root)
part("far_deck", far_deck, ["stone", "ash"], root)


# ---- the broken ends: four drooping planks each (prologue: 2 x .18 x .38 at i*.46 - .7, rotation -.1 i) -----------------
def planks(bm, z_root, sign):
    """sign +1: they reach towards +Z (the near side); -1: towards -Z (the far side). mi 0 wood, 1 rotten."""
    for i in range(4):
        if sign < 0 and i == 2:
            continue  # one gone on the far side
        x = i * 0.46 - 0.7
        ln = 2.0 + (0.35 if i == 1 else 0.0) - (0.5 if i == 3 else 0.0)
        a = -0.1 * (i + 1)
        c = (x, -0.2 + math.sin(a) * ln / 2, z_root + sign * math.cos(a) * ln / 2)
        obox(bm, c, (0.38, 0.18, ln), (-a * sign, random.uniform(-0.05, 0.05), random.uniform(-0.06, 0.06)), 0 if i != 3 else 1)
    # a split plank hanging almost straight down from the stringer
    obox(bm, (1.25, -1.5, z_root + sign * 0.55), (0.34, 2.4, 0.16), (sign * 0.18, 0.2, 0.1), 1)
    # the stringers under them, snapped
    for x in (-0.9, 0.9):
        obox(bm, (x, -0.5, z_root + sign * 0.6), (0.26, 0.3, 1.8), (sign * 0.12, 0, 0), 0)


part("near_planks", lambda bm: planks(bm, P1 + 0.7, 1), ["wood", "rotten"], root)
part("far_planks", lambda bm: planks(bm, FAR_END + 1.6, -1), ["wood", "rotten"], root)

# ---- posts, lintels, braces (prologue: .28 x 3.3 x .3 at y 1.48, lintel 3.6 long at y 2.86, brace .16 x 2.9) -------------
POSTS = [(-1.75, 0.3, 0.13, 0.18), (-1.75, 3.4, -0.06, -0.53), (-1.75, 6.2, 0.2, 0.3), (-1.75, 13.6, -0.1, 0.12), (1.75, 14.6, 0.07, -0.2)]


def posts(bm):
    for x, z, lean, lt in POSTS:
        obox(bm, (x, 1.48, z), (0.3, 3.3, 0.28), (-lean, 0, 0), 0)
        obox(bm, (x, 2.86, z + 0.2), (0.32, 0.24, 3.6), (-lt, 0, 0), 0)
        obox(bm, (x, 0.66, z - 1.0), (0.16, 2.9, 0.16), (1.12, 0, 0), 0)
        obox(bm, (x, 0.05, z), (0.5, 0.2, 0.5), (0, 0.3, 0), 1)  # the foot block it is pinned into
    for x, z in ((1.75, 1.8), (1.75, 5.0), (1.75, 12.9)):  # short rope posts on the other side
        obox(bm, (x, 0.55, z), (0.2, 1.3, 0.2), (random.uniform(-0.1, 0.1), 0, random.uniform(-0.08, 0.08)), 0)


part("posts", posts, ["wood", "ash"], root)


def banner(bm, x, z):
    """The torn red banner (prologue: .64 x 1.12 and four strips under it), in the post's plane; origin at its top."""
    obox(bm, (x + 0.2, 2.28, z + 0.4), (0.05, 1.12, 0.64), (0, 0, 0.0), 0)
    for i in range(4):
        obox(bm, (x + 0.2, 1.74 - i % 2 * 0.08 - 0.2, z + 0.12 + i * 0.16), (0.05, 0.33 + i % 2 * 0.15, 0.13), (0.06 * (i - 1.5), 0, 0), 0)


for k, (x, z, _l, _t) in enumerate(POSTS):
    if k == 1:
        continue  # the one with the broken lintel lost its banner
    pivoted("banner_%d" % k, lambda bm, x=x, z=z: banner(bm, x, z), ["red"], root, (x + 0.2, 2.84, z + 0.4))


# ---- ropes: the hand ropes, cut where the bridge was cut (the cut end hangs with a straight section) ---------------------
def rails(bm):
    near = [(-1.75, 1.05, 0.3), (-1.75, 1.05, 3.4), (-1.75, 1.05, 6.2)]
    for a, b in zip(near, near[1:]):
        rope(bm, hang(a, b, 0.22))
    far = [(-1.75, 1.05, 13.6)]
    rope(bm, hang((1.75, 0.95, 1.8), (1.75, 0.95, 5.0), 0.2))
    rope(bm, hang((1.75, 0.95, 12.9), (1.75, 0.95 - 0.8, 15.2), 0.15))
    rope(bm, hang(far[0], (-1.75, 1.05 - 0.9, 15.6), 0.15))


part("rails", rails, ["rope"], root)


def cut_end(bm, a, drop, lean):
    pts = [(a[0] + lean * 0.3 * (i / 8) ** 2, a[1] - drop * (i / 8), a[2] + 0.35 * math.sin(i / 8 * 2.2)) for i in range(9)]
    rope(bm, pts)


pivoted("rope_near_a", lambda bm: cut_end(bm, (-1.75, 1.05, 6.2), 6.5, -1.0), ["rope"], root, (-1.75, 1.05, 6.2))
pivoted("rope_near_b", lambda bm: cut_end(bm, (1.75, 0.95, 5.0), 3.2, 0.6), ["rope"], root, (1.75, 0.95, 5.0))
pivoted("rope_far", lambda bm: cut_end(bm, (1.75, 0.95, 12.9), 4.6, 0.7), ["rope"], root, (1.75, 0.95, 12.9))


# ---- rubble (prologue: 90 small dodecahedra along the deck's edges, bigger ash rocks beside it) --------------------------
def rubble(bm):
    for span in ((-0.5, P1 + 0.3), (FAR_END + 1.5, 15.0)):
        for i in range(36):
            z = random.uniform(*span)
            s = random.choice((-1, 1))
            x = s * random.uniform(1.55, 2.35)
            w = 0.14 + (i % 4) * 0.1
            rock(bm, (x, 0.02 + w * 0.2, z), (w, 0.12 + (i % 3) * 0.1, 0.38), mi=i % 2)
    for i in range(5):  # bigger stones off the bridgehead on the meadow
        h = 0.6 + abs(math.sin(i * 4)) * 1.0
        rock(bm, (random.choice((-3.1, 3.2)) + random.uniform(-0.3, 0.3), -0.6 + h * 0.3, random.uniform(-2.5, 1.5)), (1.2, h, 0.9), mi=1)


part("rubble", rubble, ["stone", "ash"], root)


# ---- the sunken deck: a section that fell with the middle pier, under the water between it and the tower ----------------
def sunken(bm):
    """mi 0 rotten, 1 rope, 2 weed. Lies at y SEA-2 .. SEA-4.6 (the dive reaches SEA-3.4): the boat and the swimmer pass over."""
    base = Vector((0.4, SEA - 3.4, P2 + 1.8))
    d = Vector((0.25, -0.35, 1.0)).normalized()
    side = Vector((1, 0, -0.25)).normalized()
    for k in range(9):  # cross planks, a few missing
        if k in (3, 6):
            continue
        c = base + d * (k * 0.42)
        obox(bm, tuple(c + side * random.uniform(-0.1, 0.1)), (2.6 + random.uniform(-0.4, 0.2), 0.14, 0.34),
             (math.asin(-d.y) * 0.9 + random.uniform(-0.05, 0.05), math.atan2(-side.z, side.x), random.uniform(-0.1, 0.1)), 0)
    for s in (-0.9, 0.9):
        c = base + d * 1.7 + side * s + Vector((0, -0.2, 0))
        obox(bm, tuple(c), (0.24, 0.28, 3.8), (math.asin(-d.y), math.atan2(d.x, d.z), 0), 0)
    # the rope that went down with it, in loose coils round the planks
    rope(bm, [tuple(base + d * (t * 0.5) + side * (1.4 * math.sin(t * 1.3)) + Vector((0, 0.25 * math.cos(t * 2.1) - 0.1, 0))) for t in range(9)], 0.04, 5, 1)
    # kelp ribbons standing up from the stump's foot towards the light
    for k in range(10):
        a = k * 0.62
        x0, z0 = math.cos(a) * 2.9, P2 + math.sin(a) * 1.6
        h = random.uniform(1.6, 3.1)
        y0 = SEA - 4.6
        for j in range(4):
            obox(bm, (x0 + 0.08 * math.sin(j + k), y0 + h * (j + 0.5) / 4, z0), (0.16, h / 4 + 0.05, 0.03), (0, a, 0.12 * math.sin(j * 1.7 + k)), 2)


part("sunken", sunken, ["rotten", "rope", "weed"], root)


# ---- the anchor ropes tied to the stump (sea-rower 바-2: 닻줄을 물속 기둥에 묶는다) -------------------------------------
def anchors(bm):
    for a, b in (((-2.4, SEA + 0.6, P2 - 0.9), (-5.2, SEA - 3.2, P2 - 2.6)), ((2.5, SEA + 1.2, P2 + 0.6), (5.6, SEA - 3.0, P2 + 2.9))):
        rope(bm, hang(a, b, -0.4, 8), 0.05)
        obox(bm, a, (0.2, 0.22, 2.5 if a[0] < 0 else 2.4), mi=0)  # the lashing band round the stone


part("anchor_ropes", anchors, ["rope"], root)

for ob in bpy.context.scene.objects:
    if ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = False

os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "bridge.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "broken_bridge.glb"), export_format="GLB", export_yup=True, export_apply=True)
print("BRIDGE OK", sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH"), "faces")
