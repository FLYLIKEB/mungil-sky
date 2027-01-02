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
NEAR_SLAB, FAR_SLAB = P1 + 0.6, 12.3  # where the slabs break off; the planks reach on over the gap
BODY = -1.25  # over the water the deck is a 1.25 m stone beam (on land and on the tower, 3 m of ash blocks)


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
    "stone": mat("stone", "74605a"), "stone2": mat("stone2", "5a4b51"), "stone3": mat("stone3", "73625d"), "salt": mat("salt", "8c8478"), "ash": mat("ash", "4b4247"), "rock": mat("rock", "504460"),
    "wood": mat("wood", "4a3830"), "rotten": mat("rotten", "5a4a40"), "red": mat("red", "923f30"),
    "wet": mat("wet", "3c353b"), "mortar": mat("mortar", "2a2428"),
    # the new masonry (piers, tower, the far body): the prologue's warm stone family, apart from the world's cool grey cliffs
    "pstone": mat("pstone", "7a6c64"), "pstone2": mat("pstone2", "6a5d57"), "pstone3": mat("pstone3", "86776c"),
    # seven years of weather: moss, ivy, grass (the owner's target: ruins gone green on top)
    "moss": mat("moss", "7a9a4c"), "moss_dark": mat("moss_dark", "54703a"), "grass": mat("grass", "93b058"), "weed": mat("weed", "3d4a38"), "rope": mat("rope", "7d6a52"),
}


def G(x, y, z):
    """Godot (x, y up, z front) → Blender (x, -z, y)."""
    return Vector((x, -z, y))


def part(name, build, mats, parent=None, recalc=True):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    build(bm)
    if recalc:  # closed pieces; the blades are paired faces, left as built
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


CUBE = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]  # outward (k = x + 2y + 4z)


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


def rope(bm, pts, r=0.048, seg=5, mi=0):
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
def masonry(bm, z0, z1, x0, x1, y0, y1, taper=0.0, top_ragged=0, skip=0.0, nose=False):
    """Courses of dressed stone filling x0..x1 (across) x z0..z1 (along) from y0 up to y1. taper: metres the faces lean
    in from y0 to y1 on each side. top_ragged: the top few courses lose blocks (the stump). nose: a cutwater at each end across (the strait runs across the bridge). mi 0 stone, 1 stone2,
    2 wet, 4 stone3, 5 salt (the pale band the spray leaves above the wet stone)."""
    y = y0
    row = 0
    while y < y1 - 0.05:
        h = min(random.uniform(0.62, 1.12), y1 - y)
        f = (y + h * 0.5 - y0) / max(0.01, y1 - y0)
        ix = taper * f
        iz = taper * f * 0.7
        ax, bx, az, bz = x0 + ix, x1 - ix, z0 + iz, z1 - iz
        under = y + h < SEA - 2.5
        n = 1 if under else (3 if row % 2 == 0 else 4)
        cuts = [ax] + sorted(lerp(ax, bx, (k + random.uniform(0.25, 0.75)) / n) for k in range(n - 1)) + [bx]
        left = y1 - y - h
        for k in range(n):
            if top_ragged and y + h * 0.5 > y1 - top_ragged * 0.8 * ((cuts[k] + cuts[k + 1]) / 2 - ax) / (bx - ax) - random.uniform(0.0, 0.6):
                continue  # the break runs down across the stump: high on -X, low on +X
            if skip and random.random() < skip:
                continue
            w = cuts[k + 1] - cuts[k]
            split = not under and row % 2 == 1 and (bz - az) > 1.6
            zs = [(az, bz)] if not split else [(az, (az + bz) / 2 + random.uniform(-0.2, 0.2)), None]
            if split:
                zs[1] = (zs[0][1], bz)
            for za, zb in zs:
                mi = tone(y + h * 0.5)
                bulge = random.uniform(0.0, 0.07)
                obox(bm, ((cuts[k] + cuts[k + 1]) / 2, y + h / 2, (za + zb) / 2), (w - JOINT + bulge, h - JOINT, zb - za - JOINT + bulge),
                     (random.uniform(-0.012, 0.012), random.uniform(-0.015, 0.015), random.uniform(-0.012, 0.012)), mi)
        if not under and not (top_ragged and left < top_ragged * 0.9):  # the mortar bed behind the joints (mi 6)
            obox(bm, ((ax + bx) / 2, y + h / 2, (az + bz) / 2), (bx - ax - 0.1, h, bz - az - 0.1), mi=6)
        if nose and not under and not (top_ragged and left < top_ragged * 0.9):
            d = bz - az
            for xe in ((ax, bx) if nose is True else (bx,)):  # a diamond of stone at each end: the cutwater's point
                obox(bm, (xe, y + h / 2, (az + bz) / 2), (d * 0.7, h - 0.03, d * 0.7), (0, math.pi / 4 + random.uniform(-0.03, 0.03), 0), tone(y + h * 0.5))
        y += h
        row += 1
    return y


JOINT = 0.055  # the gap round each block: the dark mortar shows through it


def tone(y):
    if y < SEA + 1.1:
        return 2
    if y < SEA + 2.6:
        return random.choice((5, 5, 2))
    if y < SEA + 5.0:
        return random.choice((1, 1, 0, 5))
    return random.choice((0, 0, 1, 4))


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


STONES = ["pstone", "pstone2", "wet", "weed", "pstone3", "salt", "mortar"]
root = bpy.data.objects.new("broken_bridge", None)
bpy.context.scene.collection.objects.link(root)

# ---- piers ---------------------------------------------------------------------------------------------------------------
DECK_BOTTOM = -3.0  # the ash blocks under the slabs go down to here


def pier_near(bm):
    masonry(bm, P1 - 1.1, P1 + 1.1, -2.5, 2.5, FOOT, BODY - 0.45, taper=0.45, nose=True)
    obox(bm, (0, BODY - 0.22, P1), (5.3, 0.45, 2.0), mi=4)  # the cap course, a little proud
    obox(bm, (0, BODY - 0.62, P1), (4.9, 0.35, 1.75), mi=1)
    # the bridgehead's wall down the cliff face under the deck (솔재's rim runs obliquely under it)
    masonry(bm, 1.0, 3.4, -2.9, 2.9, -8.5, -3.0, taper=-0.25)
    weed_band(bm, P1 - 1.05, P1 + 1.05, -2.45, 2.45)


def pier_stump(bm):
    """The middle pier: cut down to a ragged stump about six metres out of the water (00-spine 3장: the bridge was cut)."""
    masonry(bm, P2 - 1.1, P2 + 1.1, -2.3, 2.5, FOOT, SEA + 6.2, taper=0.3, top_ragged=3, nose="+")  # 이슬터's cliff is a metre off its -X face: no cutwater there
    weed_band(bm, P2 - 1.05, P2 + 1.05, -2.45, 2.45)
    for k in range(9):  # fallen blocks round its foot, some breaking the surface
        a = random.uniform(0, math.tau)
        r = random.uniform(1.6, 3.6)
        obox(bm, (math.cos(a) * r * 1.4, SEA + random.uniform(-1.4, 0.35), P2 + math.sin(a) * r * 0.8),
             (random.uniform(0.7, 1.3), random.uniform(0.55, 0.9), random.uniform(0.6, 1.1)),
             (random.uniform(-0.5, 0.5), random.uniform(0, 3), random.uniform(-0.5, 0.5)), random.choice((0, 1, 2)))


def tower(bm):
    """The far abutment: a square tower from the sea against 이슬터's cliff, the stair on top."""
    masonry(bm, TOWER, 21.2, -3.2, 3.2, FOOT, DECK_BOTTOM - 0.5, taper=0.35)
    obox(bm, (0, DECK_BOTTOM - 0.27, (TOWER + 21.2) / 2), (6.7, 0.5, 21.2 - TOWER + 0.3), mi=4)
    for k in range(5):  # the front's top corner broke away when the span fell: loose blocks, one hanging
        obox(bm, (random.uniform(-2.6, 2.6), DECK_BOTTOM - 0.5 - random.uniform(0.0, 0.9), TOWER + random.uniform(0.1, 0.5)),
             (random.uniform(0.7, 1.2), random.uniform(0.5, 0.8), random.uniform(0.6, 0.9)), (random.uniform(-0.25, 0.25), random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3)), 1)
    weed_band(bm, TOWER, 21.2, -3.15, 3.15)


part("pier_near", pier_near, STONES, root)
part("pier_stump", pier_stump, STONES, root)
part("tower", tower, STONES, root)


# ---- the decks: prologue slabs on ash blocks -----------------------------------------------------------------------------
def slabs(bm, z0, z1, broken_end=0, deep=lambda z: True):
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
            h = 3.0 if deep(z) is True else 0.32 if deep(z) == "thin" else -BODY - 0.04
            obox(bm, (random.uniform(-0.05, 0.05), -0.04 - h / 2, z), (5.0, h, 1.1), (random.uniform(-0.02, 0.02), 0, 0), 1)
        else:  # the last block hangs on by one corner, cracked
            obox(bm, (-1.0, -0.75, z - 0.1 * broken_end), (3.0, -BODY - 0.1, 0.9), (0.14 * broken_end, 0, -0.08), 1)
            obox(bm, (1.5, -0.95, z - 0.05 * broken_end), (1.4, 0.9, 0.8), (0.3 * broken_end, 0.2, 0.25), 1)


def near_deck(bm):
    slabs(bm, -0.5, NEAR_SLAB, broken_end=1, deep=lambda z: z < 2.4)
    for k, (y, z) in enumerate(((-0.33, -1.25), (-0.66, -2.0))):  # two steps up from the meadow onto the bridgehead
        obox(bm, (0, y - 0.11, z), (4.2 - 0.4 * k, 0.22, 0.74), (0, 0, random.uniform(-0.02, 0.02)), 0)
        obox(bm, (0, y - 0.9, z), (4.4 - 0.4 * k, 1.4, 0.8), mi=1)
    for z in (-0.5, 3.0):  # the abutment's side walls going into the ground
        for s in (-1, 1):
            obox(bm, (s * 2.62, -1.2, z + 1.6), (0.5, 2.6, 3.4), (0, 0, s * 0.02), 1)


def far_deck(bm):
    slabs(bm, FAR_SLAB, 15.2, broken_end=-1, deep=lambda z: "thin" if z > TOWER + 0.5 else False)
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
# over the tower the far deck's body is coursed stone (seen end-on across the gap), not the prologue's ash blocks
part("far_body", lambda bm: masonry(bm, TOWER + 0.45, 15.25, -2.55, 2.55, DECK_BOTTOM - 0.5, -0.33), STONES, root)


# ---- the broken ends: four drooping planks each (prologue: 2 x .18 x .38 at i*.46 - .7, rotation -.1 i) -----------------
def planks(bm, z_root, sign):
    """sign +1: they reach towards +Z (the near side); -1: towards -Z (the far side). mi 0 wood, 1 rotten."""
    for i in range(4):
        if sign < 0 and i == 2:
            continue  # one gone on the far side
        x = i * 0.46 - 0.7
        ln = (2.0 + (0.35 if i == 1 else 0.0) - (0.5 if i == 3 else 0.0)) * (1.0 if sign > 0 else 0.8)
        a = -(0.16 + 0.15 * i) if sign > 0 else -(0.6 + 0.24 * i)  # the far ones hang off their broken stringer
        c = (x, -0.2 + math.sin(a) * ln / 2, z_root + sign * math.cos(a) * ln / 2)
        obox(bm, c, (0.38, 0.18, ln), (-a * sign, random.uniform(-0.05, 0.05), random.uniform(-0.06, 0.06)), 0 if i != 3 else 1)
        tip = Vector(c) + Vector((0, math.sin(a), sign * math.cos(a))) * (ln / 2)
        for k, (w, l) in enumerate(((0.16, 0.34), (0.11, 0.24))):  # the splinters where it snapped
            obox(bm, tuple(tip + Vector(((k - 0.5) * 0.17, 0, 0)) + Vector((0, math.sin(a), sign * math.cos(a))) * (l / 2 - 0.04)), (w, 0.1, l),
                 (-(a + random.uniform(-0.25, 0.25)) * sign, random.uniform(-0.2, 0.2), random.uniform(-0.1, 0.1)), 1)
    # a split plank hanging almost straight down from the stringer
    obox(bm, (1.25, -1.5, z_root + sign * 0.55), (0.34, 2.4, 0.16), (sign * 0.18, 0.2, 0.1), 1)
    # the stringers under them, snapped
    for x in (-0.9, 0.9):
        obox(bm, (x, -0.5, z_root + sign * 0.6), (0.26, 0.3, 1.8), (sign * 0.12, 0, 0), 0)


part("near_planks", lambda bm: planks(bm, NEAR_SLAB + 0.1, 1), ["wood", "rotten"], root)
part("far_planks", lambda bm: planks(bm, FAR_SLAB + 0.1, -1), ["wood", "rotten"], root)

HEAP_X, LOG_X = -2.05, 2.0  # the parapet's rubble and the charred logs (prologue: z -2 and +2)

# ---- posts, lintels, braces (prologue: .28 x 3.3 x .3 at y 1.48, lintel 3.6 long at y 2.86, brace .16 x 2.9) -------------
POSTS = [(-1.75, 0.3, 0.13, 0.18), (-1.75, 3.4, -0.06, -0.53), (-1.75, 6.2, 0.2, 0.3), (-1.75, 13.6, -0.1, 0.12), (1.75, 14.6, 0.07, -0.2)]


def posts(bm):
    for x, z, lean, lt in POSTS:
        obox(bm, (x, 1.48, z), (0.3, 3.3, 0.28), (-lean, 0, 0), 0)
        obox(bm, (x, 2.86, z + 0.2), (0.32, 0.24, 3.6), (-lt, 0, 0), 0)
        obox(bm, (x, 0.66, z - 1.0), (0.16, 2.9, 0.16), (1.12, 0, 0), 0)
        obox(bm, (x, 0.05, z), (0.5, 0.2, 0.5), (0, 0.3, 0), 1)  # the foot block it is pinned into
    for z0, z1 in ((-0.2, NEAR_SLAB - 0.4), (FAR_SLAB + 0.5, 15.0)):  # prologue: wood rocks 1.2 x .55 x .65 along +2
        for i in range(int((z1 - z0) / 0.8) + 1):
            rock(bm, (LOG_X, -0.05, z0 + i * 0.8), (0.65, 0.55, 1.2), mi=0)
    for x, z in ((1.75, 1.8), (1.75, 5.0), (1.75, 12.9)):  # short rope posts on the other side
        obox(bm, (x, 0.55, z), (0.2, 1.3, 0.2), (random.uniform(-0.1, 0.1), 0, random.uniform(-0.08, 0.08)), 0)


part("posts", posts, ["wood", "ash"], root)


def banner(bm, x, z, lt=0.0):
    """The torn red banner (prologue: .64 x 1.12 and four strips under it), in the post's plane; origin at its top.
    Hung over the lintel by a hem (the lintel's height there: lt is its tilt), in three panels for a slight wave."""
    dy = 0.2 * math.sin(lt)
    for k in range(3):
        obox(bm, (x + 0.2 + (0.03 if k == 1 else 0.0), 2.28 + dy, z + 0.19 + k * 0.21), (0.05, 1.12 - 0.04 * k, 0.22), (0, 0.22 * (1 - k), 0), 0)
    obox(bm, (x + 0.08, 2.93 + dy, z + 0.4), (0.34, 0.12, 0.64), (-lt, 0, 0), 0)  # the hem folded over the lintel
    for i, (l, tilt) in enumerate(((0.44, 0.08), (0.26, -0.05), (0.52, 0.12), (0.33, -0.1))):
        obox(bm, (x + 0.2, 1.72 + dy - l / 2 + 0.12, z + 0.14 + i * 0.16), (0.05, l, 0.12 - 0.02 * (i % 2)), (tilt, 0, 0), 0)


for k, (x, z, _l, _t) in enumerate(POSTS):
    if k == 1:
        continue  # the one with the broken lintel lost its banner
    pivoted("banner_%d" % k, lambda bm, x=x, z=z, lt=_t: banner(bm, x, z, lt), ["red"], root, (x + 0.2, 2.84 + 0.2 * math.sin(_t), z + 0.4))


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
    """prologue.js: 90 small stones over the outer halves of the deck (across ±(.75 + |sin 33i|)), a heap of ash rocks
    along the -X edge (1.6 x h x 1, h .6 + 1.2|sin 4i|) that once was the parapet. mi 0 stone, 1 ash."""
    posts = [z for _x, z, _l, _t in POSTS]
    for z0, z1, count in ((-0.4, NEAR_SLAB - 0.2, 34), (FAR_SLAB + 0.4, 15.0, 14)):
        for i in range(count):
            near = [p for p in posts if z0 <= p <= z1]
            if near and i % 3 == 0:  # gathered where the posts came down
                z = random.choice(near) + random.uniform(-0.7, 0.7)
                x = -1.75 + random.uniform(-0.2, 0.9)
            else:
                z = random.uniform(z0, z1)
                x = math.copysign(random.uniform(0.55, 2.0), math.sin(i * 33))
            s = random.uniform(0.9, 1.7)
            rock(bm, (x, 0.02 + 0.06 * s, z), (0.38 * s, (0.14 + i % 3 * 0.1) * s, (0.2 + i % 4 * 0.1) * s), mi=i % 2)
        for i in range(int((z1 - z0) / 0.7) + 1):
            h = 0.6 + abs(math.sin(i * 4)) * 1.2
            hx = HEAP_X + random.uniform(-0.15, 0.2)
            rock(bm, (hx, h * 0.35 - 0.1, z0 + i * 0.7), (1.0, h, 1.6), mi=1)
            if i % 3 != 1:  # moss on the heap's tops
                rock(bm, (hx + random.uniform(-0.1, 0.1), h * 0.78 - 0.12, z0 + i * 0.7 + random.uniform(-0.2, 0.2)), (0.78, 0.2, 1.15), (0, random.uniform(0, 3), 0), 2)
    for i in range(5):  # bigger stones off the bridgehead on the meadow
        h = 0.6 + abs(math.sin(i * 4)) * 1.0
        rock(bm, (random.choice((-3.1, 3.2)) + random.uniform(-0.3, 0.3), -0.6 + h * 0.3, random.uniform(-2.5, 1.5)), (1.2, h, 0.9), mi=1)


part("rubble", rubble, ["stone", "ash", "moss"], root)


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

# ---- green: moss crowns, hanging ivy, grass tufts (mi 0 moss, 1 moss_dark, 2 grass) ---------------------------------------
def tuft(bm, c, h, mi=2, n=5):
    """A clump of grass: n thin leaning blades (flat wedges) round c."""
    for k in range(n):
        a = k * math.tau / n + random.uniform(-0.3, 0.3)
        lean = random.uniform(0.25, 0.6)
        hh = h * random.uniform(0.6, 1.0)
        base = Vector(c) + Vector((math.cos(a) * 0.03, 0, math.sin(a) * 0.03))
        tip = base + Vector((math.cos(a) * lean * hh, hh, math.sin(a) * lean * hh))
        side = Vector((-math.sin(a), 0, math.cos(a))) * 0.035
        for order in ((base - side, base + side, tip), (base + side, base - side, tip)):  # both sides (the back is culled)
            bm.faces.new([bm.verts.new(G(*p)) for p in order]).material_index = mi


def leaf(bm, c, n, ang, s, mi):
    """An ivy leaf: a pointed card lying on the face (outward normal n), tipped out a little; both sides."""
    h = Vector((-n.z, 0, n.x))
    d = Vector((0, -1, 0)) * math.cos(ang) + h * math.sin(ang)
    sd = h * math.cos(ang) + Vector((0, 1, 0)) * math.sin(ang)
    c = Vector(c)
    pts = [c, c + d * s * 0.45 + sd * s * 0.32 + n * 0.02, c + d * s + n * 0.07, c + d * s * 0.45 - sd * s * 0.32 + n * 0.02]
    for order in (pts, list(reversed(pts))):
        bm.faces.new([bm.verts.new(G(*p)) for p in order]).material_index = mi


def ivy(bm, top, face, length, drift=0.0):
    """A strand of ivy from `top` hanging down a face whose outward normal is `face` (x, z): a thin stem with leaves on
    both sides every 0.15 m, smaller towards its end."""
    n = Vector((face[0], 0, face[1]))
    y = 0.0
    x, z = top[0] + face[0] * 0.03, top[2] + face[1] * 0.03
    stem = []
    while y < length:
        w = 1.0 - 0.55 * y / length
        stem.append((x, top[1] - y, z))
        for side in (-1, 1):
            leaf(bm, (x, top[1] - y, z), n, side * random.uniform(0.5, 1.1), 0.24 * w, random.choice((0, 1, 1)))
        y += random.uniform(0.13, 0.18)
        x += random.uniform(-0.04, 0.04) - drift * face[1]
        z += random.uniform(-0.04, 0.04) + drift * face[0]
    if len(stem) > 1:
        rope(bm, stem, 0.016, 4, 1)


def green(bm):
    # the stump's crown: a mossy cap over the ragged top, grass in it, ivy down its faces to the wrack
    top = SEA + 6.2
    for k in range(8):
        rock(bm, (random.uniform(-2.0, -0.2), top - random.uniform(0.2, 0.7), P2 + random.uniform(-0.75, 0.75)), (random.uniform(0.7, 1.2), 0.3, random.uniform(0.6, 0.9)), (0, random.uniform(0, 3), 0), random.choice((0, 0, 1)))
    for k in range(4):
        tuft(bm, (random.uniform(-1.8, -0.4), top - random.uniform(0.2, 0.5), P2 + random.uniform(-0.6, 0.6)), random.uniform(0.35, 0.6))
    for k in range(5):
        side = random.choice((-1, 1))
        ivy(bm, (random.uniform(-1.6, 1.8), top - 0.9, P2 + side * 1.08), (0, side), random.uniform(1.8, 4.5))
    # ivy down the near pier from under its cap, and from the deck's sides over the water
    for k in range(6):
        side = random.choice((-1, 1))
        ivy(bm, (random.uniform(-1.8, 1.8), BODY - 0.5, P1 + side * 0.83), (0, side), random.uniform(3.0, 8.0))
    for k in range(7):
        sx = random.choice((-1, 1))
        ivy(bm, (sx * 2.5, -0.15, random.uniform(2.7, NEAR_SLAB - 0.4)), (sx, 0), random.uniform(1.5, 4.0))
    # the far tower: moss along the broken front's top and ivy down the front
    for k in range(12):
        rock(bm, (random.uniform(-3.0, 3.0), DECK_BOTTOM - 0.02, TOWER + random.uniform(0.05, 0.4)), (random.uniform(0.6, 1.0), 0.22, 0.5), (0, random.uniform(-0.3, 0.3), 0), random.choice((0, 1)))
    for k in range(8):
        tuft(bm, (random.uniform(-2.9, 2.9), DECK_BOTTOM + 0.05, TOWER + random.uniform(0.1, 0.35)), random.uniform(0.3, 0.55))
    for k in range(8):
        ivy(bm, (random.uniform(-2.8, 2.8), DECK_BOTTOM - 0.55, TOWER - 0.02), (0, -1), random.uniform(2.5, 9.0))
    for k in range(5):
        sx = random.choice((-1, 1))
        ivy(bm, (sx * 3.22, DECK_BOTTOM - 0.55, random.uniform(TOWER + 0.5, 20.5)), (sx, 0), random.uniform(2.0, 6.0))
    # moss in the slabs' seams towards the edges (clear of the walk's middle), grass at the bridgehead's steps
    for z0, z1 in ((-0.4, NEAR_SLAB - 0.5), (FAR_SLAB + 0.6, 15.0)):
        for k in range(int(z1 - z0)):
            tuft(bm, (math.copysign(random.uniform(1.6, 2.35), random.uniform(-1, 1)), 0.0, random.uniform(z0, z1)), random.uniform(0.18, 0.35))
    for k in range(14):  # at the ends of the two steps up from the meadow
        step = k % 2
        tuft(bm, (math.copysign(random.uniform(1.4, 2.0 - 0.2 * step), random.uniform(-1, 1)), (-0.33, -0.66)[step], (-1.25, -2.0)[step] + random.uniform(-0.3, 0.3)), random.uniform(0.2, 0.4))


part("green", green, ["moss", "moss_dark", "grass"], root, recalc=False)

for ob in bpy.context.scene.objects:
    if ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = False

os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "bridge.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "broken_bridge.glb"), export_format="GLB", export_yup=True, export_apply=True)
print("BRIDGE OK", sum(len(o.data.polygons) for o in bpy.context.scene.objects if o.type == "MESH"), "faces")
