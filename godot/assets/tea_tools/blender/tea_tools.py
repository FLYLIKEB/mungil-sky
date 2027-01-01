# issue 9 (차 도구, no original function): the tools 문길's hands touch in tea and garden work.
#   화로(풍로) · 무쇠 주전자 · 대나무 차솔 · 차 바구니 · 차 묘목 · 물통 · 물지게 · 숯가마
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --python assets/tea_tools/blender/tea_tools.py -- assets/tea_tools
# Writes <out>/blender/tea_tools.blend and one tool_<name>.glb per tool (+Y up, metres).
# Same rules as assets/garden/blender/make_props.py: low-poly, flat shaded, one Principled colour per part
# (Godot's MakingStage.relight turns it into the world's Lambert), and in Godot every tool gets the common
# ink line (render/toon outline.*, TeaTools.make). Sizes are set against 문길's hand (assets/garden/hand.glb:
# palm 7.5 cm wide, 8 cm long, fingers 4.5–5.8 cm): a grip is 1.6–3 cm thick and at least a palm wide.
# Where a tool replaces an older stand-in, it keeps that one's size and anchor (noted per tool), so the
# scenes' hands, streams and cameras stay where they were.
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.dirname(__file__))
random.seed(9)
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


M = {  # the camp's palette (make_props.py), muted, no shine: wabi
    "clay": mat("clay", "a0704c"), "clay_dark": mat("clay_dark", "6e4a33"), "soot": mat("soot", "1b1512"),
    "iron": mat("iron", "2a2826", 0.6, 0.5), "iron_edge": mat("iron_edge", "45403a", 0.6, 0.5),
    "bamboo": mat("bamboo", "c9a86a"), "bamboo_dark": mat("bamboo_dark", "a5854e"), "bamboo_green": mat("bamboo_green", "8a9a55"),
    "wood": mat("wood", "8c6139"), "wood_dark": mat("wood_dark", "5e4128"), "hoop": mat("hoop", "3a3a38", 0.6, 0.4),
    "rope": mat("rope", "b59a66"), "leaf": mat("leaf", "3f6a2c"), "leaf_new": mat("leaf_new", "8fb04f"),
    "bark": mat("bark", "5a4030"), "soil": mat("soil", "5b4330"), "earth": mat("earth", "85614a"),
    "earth_dark": mat("earth_dark", "6a4c39"), "stone": mat("stone", "736f69"), "stone_dark": mat("stone_dark", "57534e"),
}


def G(x, y, z):
    """Godot (x, y up, z front) → Blender (x, -z, y)."""
    return Vector((x, -z, y))


def part(name, build, mats, parent=None):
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
        p.use_smooth = False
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


tools = []

# --- 화로 (풍로): a clay brazier. Replaces vista_tea's stove cylinder: base at the origin, 0.30 m tall, top
# radius 0.1 (the kettle sits on it at 0.39), a fire window facing +Z (Godot) where the embers show.
def brazier(bm):
    lathe(bm, [(0.125, 0.0), (0.132, 0.02), (0.128, 0.05), (0.118, 0.2), (0.108, 0.27), (0.112, 0.285), (0.1, 0.3), (0.075, 0.3), (0.075, 0.24)], 14, 0)
    box(bm, G(0, 0.09, 0.118), (0.09, 0.012, 0.07), 1)  # the fire window (soot, glows in the embers' colour)
    for a in (0.0, 2.094, 4.189):  # three little feet (gotoku) the kettle rests on
        box(bm, (math.cos(a) * 0.085, math.sin(a) * 0.085, 0.31), (0.018, 0.018, 0.022), 2)


o = root("tool_brazier")
part("brazier", brazier, [M["clay"], M["soot"], M["clay_dark"]], o)
tools.append(o)


# --- 무쇠 주전자: iron kettle. Replaces vista_tea's sphere kettle: origin at the body's middle, body radius
# 0.1, spout tip at Godot (-0.2, 0.06, 0) (the pour stream starts there), a bail handle over the top whose
# grip is a palm and a half wide and GRIP thick, a lid knob for the fingertips.
def kettle_body(bm):
    prof = [(0.0, -0.075), (0.07, -0.075), (0.098, -0.05), (0.106, -0.01), (0.1, 0.03), (0.08, 0.06), (0.05, 0.072), (0.0, 0.074)]
    lathe(bm, prof, 14, 0)
    for k in range(14):  # the arare bumps in two rows (iron's rough skin)
        a = 2 * math.pi * (k + 0.5) / 14
        for z, r in ((-0.02, 0.104), (0.02, 0.101)):
            box(bm, (math.cos(a) * r, math.sin(a) * r, z), (0.012, 0.012, 0.012), 0, a)
    lathe(bm, [(0.042, 0.072), (0.045, 0.08), (0.04, 0.086), (0.0, 0.088)], 12, 1)  # the lid
    cyl(bm, 0.011, 0.009, 0.02, 6, (0, 0, 0.086), 1)  # lid knob
    tube(bm, [G(-0.085, -0.01, 0), G(-0.14, 0.015, 0), G(-0.2, 0.06, 0)], 0.014, 6, 0)  # the spout, to −X
    for s in (-1, 1):  # the ears the handle hangs from
        box(bm, G(0, 0.065, s * 0.072), (0.016, 0.012, 0.018), 1)


def kettle_bail(bm):
    w = PALM * 0.75  # half of the grip's span
    pts = [G(0, 0.07, -0.072), G(0, 0.13, -0.066), G(0, 0.165, -w), G(0, 0.175, 0), G(0, 0.165, w), G(0, 0.13, 0.066), G(0, 0.07, 0.072)]
    tube(bm, pts, 0.0045, 6, 0)
    tube(bm, [G(0, 0.172, -w * 0.8), G(0, 0.177, 0), G(0, 0.172, w * 0.8)], GRIP / 2, 8, 1)  # the bamboo-wrapped grip


o = root("tool_kettle")
part("kettle", kettle_body, [M["iron"], M["iron_edge"]], o)
part("kettle_bail", kettle_bail, [M["iron"], M["bamboo_dark"]], o)
tools.append(o)


# --- 대나무 차솔 (차선): one piece of bamboo, the handle split into fine tines that curl in at the tips.
# Origin where his fingers hold it (the handle's middle); tines down (−Y Godot). 11 cm long, handle 1.6 cm.
def whisk(bm):
    cyl(bm, 0.008, 0.008, 0.06, 8, (0, 0, -0.01), 0)  # the handle, 1.6 cm: held in the fingers
    cyl(bm, 0.0085, 0.0085, 0.004, 8, (0, 0, 0.03), 1)  # the node at its top
    n = 16
    for k in range(n):  # the tines: out and down, curled in at the tip
        a = 2 * math.pi * k / n
        d = Vector((math.cos(a), math.sin(a), 0))
        pts = [d * 0.006 + Vector((0, 0, -0.01)), d * 0.016 + Vector((0, 0, -0.04)), d * 0.024 + Vector((0, 0, -0.07)), d * 0.019 + Vector((0, 0, -0.085))]
        tube(bm, pts, 0.0015, 3, 2)
    for k in range(8):  # the inner tines, standing straight
        a = 2 * math.pi * (k + 0.5) / 8
        d = Vector((math.cos(a), math.sin(a), 0))
        tube(bm, [d * 0.004 + Vector((0, 0, -0.01)), d * 0.007 + Vector((0, 0, -0.06))], 0.0015, 3, 2)


o = root("tool_whisk")
part("whisk", whisk, [M["bamboo"], M["bamboo_dark"], M["bamboo_dark"]], o)
tools.append(o)


# --- 차 바구니: a woven bamboo basket. Replaces the charcoal kiln's 대바구니 (base at the origin, top radius
# 0.2, bottom 0.15, 0.18 tall); two loop handles a hand fits through (inner span > a palm).
def basket(bm):
    lathe(bm, [(0.0, 0.0), (0.15, 0.0), (0.172, 0.06), (0.19, 0.12), (0.2, 0.18), (0.185, 0.18), (0.176, 0.125), (0.158, 0.065), (0.138, 0.012), (0.0, 0.012)], 18, 0)
    for z in (0.045, 0.1, 0.15):  # the weave's bands
        r = 0.15 + (0.2 - 0.15) * z / 0.18 + 0.003
        lathe(bm, [(r, z - 0.006), (r + 0.004, z), (r, z + 0.006)], 18, 1)
    lathe(bm, [(0.2, 0.172), (0.212, 0.18), (0.2, 0.19), (0.19, 0.18)], 18, 1)  # the bound rim
    for s in (-1, 1):
        pts = [Vector((s * 0.2, -PALM * 0.7, 0.17)), Vector((s * 0.245, -PALM * 0.55, 0.2)), Vector((s * 0.26, 0, 0.215)), Vector((s * 0.245, PALM * 0.55, 0.2)), Vector((s * 0.2, PALM * 0.7, 0.17))]
        tube(bm, pts, GRIP * 0.35, 6, 1)


o = root("tool_basket")
part("basket", basket, [M["bamboo"], M["bamboo_dark"]], o)
tools.append(o)


# --- 차 묘목: a young tea plant, knee-high, in a mound of soil; new leaves bright at the top.
def seedling(bm):
    lathe(bm, [(0.0, 0.0), (0.16, 0.0), (0.12, 0.04), (0.05, 0.065), (0.0, 0.07)], 10, 0)  # the mound
    tube(bm, [Vector((0, 0, 0.05)), Vector((0.01, 0.0, 0.18)), Vector((-0.005, 0.01, 0.32))], 0.007, 5, 1)  # the stem


def seedling_leaves(bm):
    for i, (z, a, r) in enumerate(((0.12, 0.3, 0.05), (0.16, 2.4, 0.055), (0.2, 4.3, 0.05), (0.24, 1.2, 0.045), (0.27, 3.5, 0.04), (0.3, 5.5, 0.035))):
        d = Vector((math.cos(a), math.sin(a), 0))
        blob(bm, d * r * 0.8 + Vector((0, 0, z)), r * 0.6, 1, 0.05, 0.35, 0 if i < 4 else 1)
    blob(bm, (0.0, 0.01, 0.335), 0.022, 1, 0.05, 0.8, 1)  # the bud


o = root("tool_seedling")
part("seedling", seedling, [M["soil"], M["bark"]], o)
part("seedling_leaves", seedling_leaves, [M["leaf"], M["leaf_new"]], o)
tools.append(o)


# --- 물통: a stave bucket with two iron hoops. Replaces WaterDraw's bucket: base at the origin, radius 0.125
# at the foot and 0.15 at the rim (0.24 tall), two side posts up to the cross bar at 0.34 that his hands hold
# (0.32 wide: both hands side by side, GRIP thick).
def bucket(bm):
    lathe(bm, [(0.0, 0.0), (0.125, 0.0), (0.15, 0.24), (0.138, 0.24), (0.114, 0.012), (0.0, 0.012)], 16, 0)
    for k in range(16):  # stave lines
        a = 2 * math.pi * k / 16
        box(bm, (math.cos(a) * 0.139, math.sin(a) * 0.139, 0.12), (0.004, 0.006, 0.23), 1, a)
    for z in (0.05, 0.19):
        r = 0.125 + 0.025 * z / 0.24
        lathe(bm, [(r + 0.001, z - 0.009), (r + 0.006, z - 0.009), (r + 0.006, z + 0.009), (r + 0.001, z + 0.009)], 16, 2)
    for s in (-1, 1):  # the two taller staves that carry the bar
        box(bm, G(s * 0.145, 0.28, 0), (0.022, 0.03, 0.14), 0)


def bucket_bar(bm):
    cyl(bm, GRIP / 2 + 0.002, GRIP / 2 + 0.002, 0.33, 8, G(-0.165, 0.34, 0), 0, "x")


o = root("tool_bucket")
part("bucket", bucket, [M["wood"], M["wood_dark"], M["hoop"]], o)
part("bucket_bar", bucket_bar, [M["wood_dark"]], o)
tools.append(o)


# --- 물지게: the shoulder pole that carries two buckets, a shallow bow 1.5 m long, thick where it sits on
# the shoulder, a rope and hook hanging at each end. Origin at the pole's middle; along Godot X.
def yoke(bm):
    n = 9
    pts = [G(-0.75 + 1.5 * i / (n - 1), 0.05 * math.cos(math.pi * (i / (n - 1) - 0.5)) - 0.05, 0) for i in range(n)]
    tube(bm, pts, 0.022, 8, 0)
    box(bm, G(0, 0.005, 0), (0.28, 0.06, 0.04), 1)  # the flattened shoulder piece


def yoke_ropes(bm):
    for s in (-1, 1):
        x = s * 0.71
        tube(bm, [G(x, -0.02, 0), G(x, -0.25, 0)], 0.005, 4, 0)
        tube(bm, [G(x, -0.25, 0), G(x + s * 0.0, -0.3, 0.02), G(x, -0.33, 0.0), G(x - s * 0.02, -0.31, -0.01)], 0.006, 5, 1)  # the iron hook


o = root("tool_yoke")
part("yoke", yoke, [M["wood"], M["wood_dark"]], o)
part("yoke_ropes", yoke_ropes, [M["rope"], M["hoop"]], o)
tools.append(o)


# --- 숯가마: an earthen charcoal kiln. Replaces the issue-4 stand-in's dome, footing, chimney and mouth (the
# scene keeps its own door stone, glow, flames and smoke): origin on the ground at the dome's centre, the
# mouth to +Z (Godot) at z 1.02, 0.44 × 0.38 dark opening 0.11 above the ground, chimney at z −0.75.
def kiln_dome(bm):
    prof = [(1.1, 0.18)]
    for i in range(1, 9):
        t = i / 8 * math.pi / 2
        prof.append((1.05 * math.cos(t) * (1.0 + 0.02 * math.sin(i * 2.3)), 0.15 + 0.64 * math.sin(t)))
    prof[-1] = (0.0, 0.8)
    lathe(bm, prof, 20, 0)
    for k in range(12):  # patches of fresh clay plastered over the dome
        a = random.uniform(0, 2 * math.pi)
        t = random.uniform(0.25, 1.1)
        c = Vector((math.cos(a) * 1.05 * math.cos(t), math.sin(a) * 1.05 * math.cos(t), 0.15 + 0.64 * math.sin(t)))
        blob(bm, c, random.uniform(0.12, 0.2), 1, 0.15, 0.35, 1)


def kiln_footing(bm):
    for k in range(22):  # a ring of field stones
        a = 2 * math.pi * k / 22
        if abs(math.atan2(math.sin(a - (-math.pi / 2)), math.cos(a - (-math.pi / 2)))) < 0.3:
            continue  # the mouth's gap (Godot +Z = Blender −Y)
        r = random.uniform(1.1, 1.16)
        blob(bm, (math.cos(a) * r, math.sin(a) * r, 0.09), random.uniform(0.11, 0.15), 1, 0.2, 0.75, 0 if k % 3 else 1)


def kiln_chimney(bm):
    cyl(bm, 0.16, 0.12, 0.6, 9, G(0, 0.66, -0.75), 0)
    cyl(bm, 0.135, 0.135, 0.05, 9, G(0, 1.24, -0.75), 1)
    cyl(bm, 0.085, 0.085, 0.02, 9, G(0, 1.285, -0.75), 2)  # its dark throat


def kiln_mouth(bm):
    box(bm, G(0, 0.3, 0.9), (0.66, 0.3, 0.55), 0)  # the arched entry's bulk
    for s in (-1, 1):  # two upright stones and a lintel frame the mouth
        box(bm, G(s * 0.26, 0.26, 1.03), (0.1, 0.09, 0.5), 1)
    box(bm, G(0, 0.53, 1.03), (0.64, 0.1, 0.12), 1)
    box(bm, G(0, 0.3, 1.02), (0.44, 0.06, 0.38), 2)  # the dark opening


o = root("tool_kiln")
part("kiln_dome", kiln_dome, [M["earth"], M["earth_dark"]], o)
part("kiln_footing", kiln_footing, [M["stone"], M["stone_dark"]], o)
part("kiln_chimney", kiln_chimney, [M["earth"], M["clay_dark"], M["soot"]], o)
part("kiln_mouth", kiln_mouth, [M["earth_dark"], M["stone"], M["soot"]], o)
tools.append(o)

for i, t in enumerate(tools):  # side by side in the .blend, 0.8 m apart (the kiln further)
    t.location = Vector((i * 0.8 if t.name != "tool_kiln" else i * 0.8 + 1.5, 0, 0))
os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "tea_tools.blend"))
for t in tools:
    t.location = Vector((0, 0, 0))
    bpy.ops.object.select_all(action="DESELECT")
    t.select_set(True)
    for c in t.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, t.name + ".glb"), use_selection=True, export_yup=True, export_apply=True)
print("TEA TOOLS OK", out, [t.name for t in tools])
