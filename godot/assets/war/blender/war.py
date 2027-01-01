# issue 12 (전쟁의 흔적, no original function): what the day 백합교 was cut left on 솔재, seven years on.
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --python assets/war/blender/war.py -- assets/war
# Writes <out>/blender/war.blend and war_spears.glb, war_armour.glb, war_house.glb (+Y up, metres, origin on the ground).
# Quiet, not grim (no bodies, no blood): a spear broken in two by the old bridgehead, a faded red tassel (홍국) on one half
# and a torn white cloth (백국) tied to the other, with stones someone laid round it and wild chrysanthemums; a lamellar coat
# hung over a mossy boulder with a bird's nest in the upturned helmet; the ferry-keeper's burnt house, whose parts are the
# rebuild stages (stones and hearth always; burnt → pile + fresh frame → thatch → lamp). The broken bridge itself is not
# here (운룡's side is choosing its place; WarTraces only proposes one).
# Same rules as rest.py (helpers copied from it): low-poly, flat shaded except the round stones, moss and iron (smooth),
# one Principled colour per material, the common ink line (WarTraces → TeaTools.ink). Thin petals, round stones,
# every part resting on the one below.
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.dirname(__file__))
random.seed(12)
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




def pivoted(name, build, mats, parent, at, smooth=False):
    """A part whose origin is `at` (Godot coords): Godot can turn it there (the cloth in the wind)."""
    o = part(name, build, mats, parent, smooth)
    off = G(*at)
    for v in o.data.vertices:
        v.co -= off
    o.location = off
    return o


def petals(bm, c, r, n, mi, tilt=0.35):
    """A small flower head (구절초-like): n thin petals round a centre, Godot coords; each petal a flat quad pair."""
    cx, cy, cz = c
    for k in range(n):
        a = 2 * math.pi * k / n + random.uniform(-0.1, 0.1)
        d = (math.cos(a), math.sin(a))
        w = r * 0.28
        p0 = G(cx, cy, cz)
        p1 = G(cx + d[0] * r, cy + r * tilt, cz + d[1] * r)
        side = Vector((-d[1], 0, d[0])) * w  # Blender (x, y, z) from Godot (x, z) sideways
        side = G(-d[1] * w, 0, d[0] * w)
        m = (p0 + p1) / 2
        vs = [bm.verts.new(p0), bm.verts.new(m + side), bm.verts.new(p1), bm.verts.new(m - side)]
        f = bm.faces.new(vs)
        f.material_index = mi
    gcyl(bm, r * 0.22, r * 0.18, 0.012, 6, (cx, cy - 0.004, cz), mi + 1)


def jagged(bm, base, d, r, n=6, mi=0):
    """A splintered end: spikes of different lengths round a broken shaft (Blender coords, d = the shaft's direction)."""
    a = d.orthogonal().normalized()
    b = d.cross(a)
    ring = [bm.verts.new(base + (a * math.cos(2 * math.pi * k / n) + b * math.sin(2 * math.pi * k / n)) * r) for k in range(n)]
    tips = [bm.verts.new(base + d * random.uniform(0.02, 0.09) + (a * math.cos(2 * math.pi * (k + 0.5) / n) + b * math.sin(2 * math.pi * (k + 0.5) / n)) * r * 0.45) for k in range(n)]
    fs = []
    for k in range(n):
        fs.append(bm.faces.new((ring[k], ring[(k + 1) % n], tips[k])))
    c = bm.verts.new(base + d * 0.015)
    for k in range(n):
        fs.append(bm.faces.new((tips[k], ring[(k + 1) % n], c)))
        fs.append(bm.faces.new((ring[k], tips[k], c)))
    tag(fs, mi)


# ---- 부러진 창: one spear in two halves (the butt half stuck slantwise, the head half in the grass) -------------
BUTT_D = Vector((-0.25, 1.0, 0.3)).normalized()  # Godot: the stuck half leans towards the front-left
BUTT_LEN = 1.0
TIE = 0.8  # m along the stuck half: the cloth's knot


def butt_pt(t):
    return Vector((BUTT_D.x * t, BUTT_D.y * t - 0.12, BUTT_D.z * t))  # from 12 cm under the ground


HEAD_A = Vector((-0.62, 0.02, 0.62))  # Godot: the head half, broken end ...
HEAD_B = Vector((0.36, 0.03, 0.86))   # ... to the socket


def spear_shaft(bm):
    a, b = butt_pt(0.0), butt_pt(BUTT_LEN)
    tube(bm, [G(*a), G(*b)], 0.027, 7, 0)  # thicker than life: it has to read on a phone
    jagged(bm, G(*b), (G(*b) - G(*a)).normalized(), 0.027, 6, 1)
    tube(bm, [G(*HEAD_A), G(*HEAD_B)], 0.026, 7, 0)
    jagged(bm, G(*HEAD_A), (G(*HEAD_A) - G(*HEAD_B)).normalized(), 0.026, 6, 1)


def spear_iron(bm):
    d = (HEAD_B - HEAD_A).normalized()
    s0 = HEAD_B
    s1 = HEAD_B + d * 0.1
    tube(bm, [G(*s0), G(*s1)], 0.032, 8, 0)  # the socket over the shaft's end
    side = Vector((-d.z, 0, d.x))  # Godot, level and across the blade
    tip = s1 + d * 0.24
    w = 0.065
    mid = s1 + d * 0.08
    up = Vector((0, 0.009, 0))
    vs = [G(*s1), G(*(mid + side * w)), G(*tip), G(*(mid - side * w))]
    top = [bm.verts.new(v + G(*up)) for v in vs]
    bot = [bm.verts.new(v - G(*up)) for v in vs]
    fs = [bm.faces.new(top), bm.faces.new(list(reversed(bot)))]
    for k in range(4):
        fs.append(bm.faces.new((bot[k], bot[(k + 1) % 4], top[(k + 1) % 4], top[k])))
    tag(fs, 1)
    for k in range(2):  # two rust-dark bands on the socket
        t = s0 + d * (0.025 + 0.05 * k)
        tube(bm, [G(*t), G(*(t + d * 0.012))], 0.035, 8, 1)


def spear_tassel(bm):
    """The faded red horsehair tassel under the head, lying spread on the grass."""
    d = (HEAD_B - HEAD_A).normalized()
    root_at = HEAD_B + d * 0.02
    for k in range(9):
        a = -1.2 + 2.4 * k / 8
        end = root_at + Vector((math.cos(a) * -d.x - math.sin(a) * d.z, 0.0, math.cos(a) * -d.z + math.sin(a) * d.x)) * random.uniform(0.11, 0.16)
        end.y = 0.006
        tube(bm, [G(*(root_at + Vector((0, 0.02, 0)))), G(*end)], 0.008, 4, 0)


CLOTH_AT = butt_pt(TIE)


def spear_cloth(bm):
    """A torn strip of white cloth tied round the stuck half, hanging down-wind: a knot and a ragged tail."""
    tube(bm, [G(*(CLOTH_AT - BUTT_D * 0.02)), G(*(CLOTH_AT + BUTT_D * 0.02))], 0.028, 8, 0)  # the knot
    cols = 5
    rows = 4
    grid = []
    for r in range(rows + 1):
        row = []
        for c in range(cols + 1):
            u = c / cols  # along the strip, away from the knot
            v = r / rows  # across it
            x = CLOTH_AT.x + 0.03 + u * 0.42
            y = CLOTH_AT.y - 0.05 - v * 0.09 - u * 0.2 - 0.03 * math.sin(u * 5.0)
            z = CLOTH_AT.z + 0.02 * math.sin(u * 7.0 + v)
            if c == cols and r % 2 == 1:
                x -= 0.08  # ragged, torn end
            row.append(bm.verts.new(G(x, y, z)))
        grid.append(row)
    fs = []
    for r in range(rows):
        for c in range(cols):
            fs.append(bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c])))
    tag(fs, 0)


def spear_stones(bm):
    """Round stones someone laid round the stuck half."""
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.4
        r = random.uniform(0.055, 0.085)
        river(bm, tuple(G(math.cos(a) * 0.2, 0.0, math.sin(a) * 0.2)), r, r * 0.8, 0.85, 0, 16, random.uniform(-0.1, 0.1))


def wildflowers(bm, spots):
    for (x, z, h) in spots:
        tube(bm, [G(x, 0.0, z), G(x + random.uniform(-0.03, 0.03), h * 0.6, z + random.uniform(-0.03, 0.03)), G(x, h, z)], 0.004, 4, 0)
        petals(bm, (x, h, z), 0.035, 7, 1)


# ---- 버려진 갑옷: a lamellar coat left on a mossy boulder like a scarecrow's, the helmet upturned on the grass with a nest in it
ROCK_R = 0.24
COAT_Y = 0.36  # the coat's lower hem, resting on the boulder's shoulders
COAT_H = 0.5
ROWS = 6


def coat_r(v):
    """The coat's half width / half depth at height fraction v (0 hem .. 1 neck): a torso, narrower at the waist."""
    w = 0.19 + 0.035 * math.sin(v * math.pi * 0.9) - 0.07 * max(0.0, v - 0.82) / 0.18  # the chest wider than the hem, in at the neck
    return w, w * 0.62


def armour_rock(bm):
    blob(bm, tuple(G(0.0, ROCK_R * 0.8, 0.0)), ROCK_R, 2, 0.06, 1.05, 0)
    blob(bm, tuple(G(0.3, 0.07, -0.1)), 0.1, 1, 0.1, 0.7, 0)


def armour_coat(bm):
    """A torso shell (the lacquered leather under the plates), rows of overlapping small plates (찰갑) round it, each row
    hanging over the one below, the white lacing down the front opening, shoulder straps over the top."""
    seg = 16
    rings = []
    for k in range(ROWS + 1):
        v = k / ROWS
        w, d = coat_r(v)
        rings.append([bm.verts.new(G(math.cos(2 * math.pi * i / seg) * w * 0.94, COAT_Y + v * COAT_H, math.sin(2 * math.pi * i / seg) * d * 0.94)) for i in range(seg)])
    fs = []
    for q, w2 in zip(rings, rings[1:]):
        for i in range(seg):
            fs.append(bm.faces.new((q[i], q[(i + 1) % seg], w2[(i + 1) % seg], w2[i])))
    tag(fs, 0)
    for k in range(ROWS):
        v = (k + 0.5) / ROWS
        w, d = coat_r(v)
        n = 24
        for i in range(n):
            a = 2 * math.pi * (i + 0.5 * (k % 2)) / n
            if abs(math.atan2(math.sin(a), math.cos(a)) - math.pi / 2) < 0.16:
                continue  # the opening down the front
            x, z = math.cos(a) * w, math.sin(a) * d
            nrm = math.atan2(math.sin(a) * w, math.cos(a) * d)  # the ellipse's outward direction
            g = bmesh.ops.create_cube(bm, size=1)
            for vv in g["verts"]:
                vv.co = Vector((vv.co.x * 0.075, vv.co.y * 0.014, vv.co.z * (COAT_H / ROWS + 0.025)))  # wide, thin, a little taller than a row: they overlap
                vv.co.rotate(__import__("mathutils").Euler((0.07, 0, 0)))  # the lower edge a little out, over the row below
                vv.co.rotate(__import__("mathutils").Euler((0, 0, math.pi / 2 - nrm)))  # Blender y is Godot -z: the ellipse turns the other way
                vv.co += G(x, COAT_Y + v * COAT_H, z)
            tag(faces_of(g["verts"]), 3 if (i * 7 + k * 3) % 11 == 0 else (1 if k % 2 else 2))  # iron rows, a shade apart; a rust plate here and there
    for k in range(ROWS):  # the lacing either side of the opening
        v0, v1 = k / ROWS, (k + 1) / ROWS
        for s in (-1, 1):
            w0, d0 = coat_r(v0)
            w1, d1 = coat_r(v1)
            a = math.pi / 2 + s * 0.22
            tube(bm, [G(math.cos(a) * w0 * 1.08, COAT_Y + v0 * COAT_H, math.sin(a) * d0 * 1.08), G(math.cos(a - s * 0.1) * w1 * 1.08, COAT_Y + v1 * COAT_H, math.sin(a - s * 0.1) * d1 * 1.08)], 0.004, 4, 4)
    top = COAT_Y + COAT_H
    for s in (-1, 1):  # shoulder straps and the shoulder guards hanging off them
        tube(bm, [G(s * 0.1, top - 0.01, 0.12), G(s * 0.12, top + 0.05, 0.0), G(s * 0.1, top - 0.01, -0.12)], 0.022, 5, 0)
        for j in range(3):  # shoulder guards: three rows of plates hanging off each strap, wider than the coat
            tube(bm, [G(s * (0.2 + 0.03 * j), top - 0.01 - 0.07 * j, -0.1), G(s * (0.25 + 0.035 * j), top - 0.04 - 0.07 * j, 0.0), G(s * (0.2 + 0.03 * j), top - 0.01 - 0.07 * j, 0.1)], 0.036, 6, 1 if j % 2 else 2)
    hem = G(0.0, COAT_Y, 0.0)
    for vv in bm.verts:  # slumped: the whole coat leans back a little on the boulder
        vv.co = hem + __import__("mathutils").Matrix.Rotation(0.14, 3, "X") @ (vv.co - hem)


def armour_moss(bm):
    for (x, y, z, r) in [(0.0, ROCK_R * 1.3, -0.1, 0.11), (-0.2, ROCK_R * 0.35, 0.2, 0.08), (0.26, ROCK_R * 1.1, -0.05, 0.06), (0.3, 0.13, -0.12, 0.06)]:
        blob(bm, tuple(G(x, y, z)), r, 1, 0.15, 0.35, 0)


HELM = (0.5, 0.0, 0.36)


def armour_helmet(bm):
    """The helmet upturned on the grass: the bowl up, brim at the ground, the crest knob underneath."""
    hx, hy, hz = HELM
    lathe(bm, [(0.02, 0.0), (0.1, 0.01), (0.14, 0.05), (0.155, 0.1), (0.15, 0.14), (0.18, 0.145), (0.18, 0.16), (0.145, 0.16), (0.13, 0.12), (0.12, 0.06), (0.06, 0.03), (0.0, 0.03)], 14, 0, tuple(G(hx, hy, hz)))
    for k in range(4):  # rivets round the brim
        a = 2 * math.pi * k / 4 + 0.3
        blob(bm, tuple(G(hx + math.cos(a) * 0.15, hy + 0.12, hz + math.sin(a) * 0.15)), 0.012, 0, 0.0, 1.0, 1)


def armour_nest(bm):
    hx, hy, hz = HELM
    for k in range(10):  # twigs round inside the bowl
        a0 = 2 * math.pi * k / 10
        a1 = a0 + 1.2
        tube(bm, [G(hx + math.cos(a0) * 0.1, hy + 0.13, hz + math.sin(a0) * 0.1), G(hx + math.cos(a0 + 0.6) * 0.115, hy + 0.15, hz + math.sin(a0 + 0.6) * 0.115), G(hx + math.cos(a1) * 0.1, hy + 0.135, hz + math.sin(a1) * 0.1)], 0.007, 4, 0)
    for k in range(3):
        a = 2 * math.pi * k / 3
        blob(bm, tuple(G(hx + math.cos(a) * 0.03, hy + 0.135, hz + math.sin(a) * 0.03)), 0.022, 1, 0.0, 1.25, 1)


# ---- 불탄 집터: the ferry-keeper's house. The stones and the hearth stay; the burnt part is stage 0, the pile and the fresh
#      frame stage 1, the thatch stage 2, the lamp stage 3 (WarTraces, RebuildView.stage_of) -------------------------------
HX, HZ = 1.5, 1.1  # post grid: x -1.5, 0, 1.5; z -1.1, 1.1 (3.6 x 2.8 m with the eaves' reach)
POSTS = [(x, z) for x in (-HX, 0.0, HX) for z in (-HZ, HZ)]
EAVE_H = 1.95
RIDGE_H = 2.75


def house_stones(bm):
    for (x, z) in POSTS:
        river(bm, tuple(G(x, 0.0, z)), 0.17, 0.12, 0.92, 0, 18, 0.0)
    for k in range(9):  # the low stone edge (기단) along the front
        x = -1.75 + 3.5 * k / 8
        river(bm, tuple(G(x + random.uniform(-0.04, 0.04), 0.0, HZ + 0.42)), random.uniform(0.11, 0.14), 0.09, 0.8, 1, 14, random.uniform(-0.08, 0.08))


def house_hearth(bm):
    """The 부뚜막 at the back left: a clay-and-stone box with a fire mouth, and the iron pot on it (cold)."""
    hx, hz = -0.95, -0.75
    gbox(bm, (hx, 0.24, hz), (0.78, 0.48, 0.52), 0)
    for k in range(5):  # stones set in its face
        river(bm, tuple(G(hx - 0.3 + 0.15 * k, 0.05 + 0.18 * (k % 2), hz + 0.26)), 0.07, 0.06, 0.8, 1, 12, 1.5)
    gbox(bm, (hx, 0.14, hz + 0.27), (0.22, 0.18, 0.03), 2)  # the dark fire mouth
    lathe(bm, [(0.0, 0.0), (0.12, 0.0), (0.2, 0.06), (0.22, 0.13), (0.24, 0.14), (0.24, 0.15), (0.0, 0.15)], 14, 3, tuple(G(hx, 0.48, hz)))
    lathe(bm, [(0.0, 0.0), (0.21, 0.0), (0.19, 0.03), (0.05, 0.06), (0.04, 0.09), (0.0, 0.09)], 14, 4, tuple(G(hx, 0.63, hz)))


STUMPS = {(-HX, -HZ): 1.25, (0.0, -HZ): 0.55, (HX, -HZ): 0.85, (-HX, HZ): 0.35, (HX, HZ): 0.6}


def house_burnt(bm):
    """Charred post stumps (jagged tops) on five of the stones, a fallen beam and broken roof tiles: seven years on."""
    for (x, z), h in STUMPS.items():
        a = G(x, 0.11, z)
        b = G(x, h, z)
        tube(bm, [a, b], 0.075, 7, 0)
        jagged(bm, b, (b - a).normalized(), 0.075, 7, 0)
    a = G(-HX + 0.05, 1.15, -HZ + 0.05)  # the beam: from the tall stump down to the ground
    b = G(0.9, 0.08, 0.6)
    tube(bm, [a, b], 0.07, 6, 0)
    jagged(bm, b, (b - a).normalized(), 0.07, 6, 0)
    for k in range(7):  # broken tiles
        x = random.uniform(-1.2, 1.3)
        z = random.uniform(-0.5, 1.0)
        rz = random.uniform(0, math.pi)
        box(bm, tuple(G(x, 0.02, z)), (0.2, 0.13, 0.025), 1, rz)


def house_pile(bm):
    """Stage 1: the charred wood stacked at the side, out of the way."""
    for row, n in enumerate((3, 2, 1)):
        for k in range(n):
            z = -0.2 + (k - (n - 1) / 2) * 0.16
            tube(bm, [G(HX + 0.75, 0.07 + row * 0.13, z - 0.02), G(HX + 0.75 + 0.9, 0.07 + row * 0.13, z + 0.03)], 0.065, 7, 0)


def house_frame(bm):
    """Stage 1: fresh timber on the stones: six posts, the wall plates, tie beams, king posts and the ridge beam."""
    for (x, z) in POSTS:
        gcyl(bm, 0.075, 0.07, EAVE_H - 0.11, 8, (x, 0.11, z), 0)
    for z in (-HZ, HZ):
        gbox(bm, (0.0, EAVE_H + 0.06, z), (2 * HX + 0.36, 0.13, 0.15), 1)
    for x in (-HX, 0.0, HX):
        gbox(bm, (x, EAVE_H + 0.17, 0.0), (0.13, 0.11, 2 * HZ + 0.3), 1)
        gbox(bm, (x, (EAVE_H + 0.2 + RIDGE_H) / 2, 0.0), (0.09, RIDGE_H - EAVE_H - 0.2, 0.09), 0)
    gbox(bm, (0.0, RIDGE_H, 0.0), (2 * HX + 0.5, 0.12, 0.13), 1)
    for k in range(7):  # rafters, ridge to eave
        x = -HX - 0.15 + (2 * HX + 0.3) * k / 6
        for s in (-1, 1):
            grod(bm, (x, RIDGE_H - 0.02, 0.0), (x, EAVE_H + 0.04, s * (HZ + 0.5)), 0.03, 5, 1)


def house_roof(bm):
    """Stage 2: a thatched gable roof in four overlapping courses a slope (each hangs over the one below, a rounded
    straw roll at its lower edge), a ridge roll, straw-rope bands."""
    L = HX + 0.45
    e = HZ + 0.55
    courses = 4
    for s in (-1, 1):
        for c in range(courses):
            u0 = c / courses
            u1 = min(1.0, (c + 1.35) / courses)  # overlap the next course up
            def at(u, lift):
                return (EAVE_H + 0.02 + (RIDGE_H + 0.06 - EAVE_H - 0.02) * u + lift, s * e * (1 - u))
            y0, z0 = at(u0, 0.0)
            y1, z1 = at(u1, 0.0)
            t = 0.11
            sag = [0.0, 0.025, 0.03, 0.025, 0.0]
            xs = [-L - 0.03 * (c % 2), -L / 2, 0.0, L / 2, L + 0.03 * (c % 2)]
            lo = [bm.verts.new(G(x, y0 + t - sg, z0)) for x, sg in zip(xs, sag)]
            hi = [bm.verts.new(G(x, y1 + t, z1)) for x in xs]
            lo_u = [bm.verts.new(G(x, y0 - sg, z0)) for x, sg in zip(xs, sag)]
            hi_u = [bm.verts.new(G(x, y1, z1)) for x in xs]
            fs = []
            for i in range(4):
                fs.append(bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]) if s > 0 else (hi[i], hi[i + 1], lo[i + 1], lo[i])))
                fs.append(bm.faces.new((lo_u[i + 1], lo_u[i], hi_u[i], hi_u[i + 1]) if s > 0 else (hi_u[i + 1], hi_u[i], lo_u[i], lo_u[i + 1])))
                fs.append(bm.faces.new((lo_u[i], lo_u[i + 1], lo[i + 1], lo[i]) if s > 0 else (lo[i], lo[i + 1], lo_u[i + 1], lo_u[i])))
            for side, i in ((0, 0), (1, 4)):
                q = (lo_u[i], lo[i], hi[i], hi_u[i])
                fs.append(bm.faces.new(q if (side == 0) == (s > 0) else tuple(reversed(q))))
            tag(fs, 0 if c % 2 == 0 else 1)
            cyl(bm, t * 0.55, t * 0.55, 2 * L + 0.06, 7, tuple(G(-L - 0.03, y0 + t * 0.5, z0)), 0 if c % 2 else 1, "x")  # the rolled lower edge
    cyl(bm, 0.11, 0.11, 2 * L + 0.1, 8, tuple(G(-L - 0.05, RIDGE_H + 0.2, 0.0)), 0, "x")
    for x in (-L * 0.7, 0.0, L * 0.7):
        for s in (-1, 1):
            grod(bm, (x, RIDGE_H + 0.27, 0.0), (x, EAVE_H + 0.2, s * e), 0.018, 4, 2)


LAMP = (0.75, EAVE_H - 0.42, HZ + 0.02)


def house_lamp(bm):
    lx, ly, lz = LAMP
    grod(bm, (lx, EAVE_H, lz), (lx, ly + 0.3, lz), 0.006, 4, 1)
    lathe(bm, [(0.0, 0.0), (0.06, 0.0), (0.1, 0.05), (0.11, 0.15), (0.1, 0.25), (0.06, 0.3), (0.0, 0.3)], 12, 0, tuple(G(lx, ly, lz)))


M.update({
    "shaft": mat("shaft", "6e5a44"), "splinter": mat("splinter", "9a8262"), "iron": mat("iron", "4b4d50", 0.7, 0.35), "iron_dark": mat("iron_dark", "3a3836", 0.8, 0.3),
    "tassel": mat("tassel", "8e4436"), "cloth": mat("cloth", "d6d0be"), "petal": mat("petal", "e9e4d6"), "petal_eye": mat("petal_eye", "d8b24a"), "stem": mat("stem", "4f6b3a"),
    "rock": mat("rock", "77736a"), "lacquer": mat("lacquer", "3b3531"), "rust": mat("rust", "7a5238"), "lace": mat("lace", "cfc8b6"), "plate": mat("plate", "5d6369", 0.75, 0.3), "plate_b": mat("plate_b", "4c5157", 0.75, 0.3), "moss": mat("moss", "5f7145"),
    "twig": mat("twig", "6e5638"), "egg": mat("egg", "d8d0bd"),
    "clay": mat("clay", "86684c"), "fire_mouth": mat("fire_mouth", "1d1b19"), "pot": mat("pot", "37342f", 0.75, 0.2),
    "char": mat("char", "2d2a27"), "tile": mat("tile", "565b5f"), "fresh": mat("fresh", "c9a97c"), "fresh_beam": mat("fresh_beam", "b89668"),
    "lamp_paper": mat("lamp_paper", "f1d9a0"),
    "straw": mat("straw", "c8a257"), "straw_dark": mat("straw_dark", "ae8844"),  # warmer than rest.py's thatch: under the blue sky light (Lambert) that one reads slate
})

props = []  # part names unique across the file: Blender would suffix a second "flowers" (.001) and the game looks parts up by name
o = root("war_spears")
part("shaft", spear_shaft, [M["shaft"], M["splinter"]], o)
part("iron", spear_iron, [M["iron"], M["iron_dark"]], o, True)
part("tassel", spear_tassel, [M["tassel"]], o)
pivoted("cloth", spear_cloth, [M["cloth"]], o, tuple(CLOTH_AT))
part("ring_stones", spear_stones, [M["stone"]], o, True)
part("spears_flowers", lambda bm: wildflowers(bm, [(0.28, 0.1, 0.2), (-0.26, -0.08, 0.16), (0.1, 0.35, 0.24), (-0.35, 0.3, 0.13)]), [M["stem"], M["petal"], M["petal_eye"]], o)
props.append(o)

o = root("war_armour")
part("rock", armour_rock, [M["rock"]], o, True)
part("coat", armour_coat, [M["lacquer"], M["plate"], M["plate_b"], M["rust"], M["lace"]], o)
part("moss", armour_moss, [M["moss"]], o, True)
part("helmet", armour_helmet, [M["iron"], M["rust"]], o, True)
part("nest", armour_nest, [M["twig"], M["egg"]], o, True)
part("armour_flowers", lambda bm: wildflowers(bm, [(-0.42, 0.18, 0.2), (0.15, 0.42, 0.22), (0.62, 0.1, 0.18)]), [M["stem"], M["petal"], M["petal_eye"]], o)
props.append(o)

o = root("war_house")
part("footing", house_stones, [M["stone"], M["stone_dark"]], o, True)
part("hearth", house_hearth, [M["clay"], M["stone"], M["fire_mouth"], M["pot"], M["pot"]], o)
part("burnt", house_burnt, [M["char"], M["tile"]], o)
part("pile", house_pile, [M["char"]], o)
part("frame", house_frame, [M["fresh"], M["fresh_beam"]], o)
part("roof", house_roof, [M["straw"], M["straw_dark"], M["rope"]], o)
part("lamp", house_lamp, [M["lamp_paper"], M["iron_dark"]], o, True)
part("house_flowers", lambda bm: wildflowers(bm, [(0.4, 0.2, 0.3), (-0.3, 0.5, 0.26), (1.1, -0.3, 0.2), (-1.2, 0.6, 0.24)]), [M["stem"], M["petal"], M["petal_eye"]], o)
props.append(o)

os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "war.blend"))
for t in props:
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    for c in t.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, t.name + ".glb"), use_selection=True, export_yup=True, export_apply=True)
print("WAR OK", out, [t.name for t in props])
