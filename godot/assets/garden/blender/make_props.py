# Tea-making props for G2 (tea-garden.md §4–5): tea bush, iron pan on a clay stove,
# bamboo tray, straw mat, tea can, one leaf, Munggil's hand. Low-poly, flat shaded, like camp.js props.
#   Blender --background --python make_props.py -- <out dir>
# Writes <out>/garden_props.blend and one <name>.glb per prop (+Y up, metres).
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(__file__)
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, rgb, rough=0.85, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


M = {
    "leaf": mat("bush_leaf", srgb("3f6a2c")), "leaf_dark": mat("bush_leaf_dark", srgb("2d5124")),
    "flush": mat("bush_flush", srgb("b7d36a"), 0.6), "bark": mat("bark", srgb("5a4030")),
    "iron": mat("iron", srgb("2a2826"), 0.55, 0.6), "clay": mat("stove_clay", srgb("a0704c")),
    "clay_dark": mat("stove_clay_dark", srgb("6e4a33")), "soot": mat("soot", srgb("1b1512")),
    "bamboo": mat("bamboo", srgb("c9a86a")), "bamboo_dark": mat("bamboo_dark", srgb("a5854e")),
    "straw": mat("straw", srgb("bfa168")), "straw_dark": mat("straw_dark", srgb("9b7f4c")),
    "can": mat("can_wood", srgb("7b5236"), 0.6), "can_band": mat("can_band", srgb("2f3b35"), 0.5),
    "tealeaf": mat("tea_leaf", srgb("6f9a3a"), 0.7),
    "skin": mat("skin", srgb("f0c9a6"), 0.7), "sleeve": mat("sleeve", srgb("23324f"), 0.9),
    "wood": mat("stand_wood", srgb("8a6a48")), "wood_dark": mat("stand_wood_dark", srgb("6b4f36")),
    "kiln": mat("kiln_clay", srgb("a87a56")), "kiln_dark": mat("kiln_clay_dark", srgb("7a5640")),
    "earth": mat("earth", srgb("6b5137")), "red_clay": mat("red_clay", srgb("9c5a3c")),
    "thatch": mat("thatch", srgb("b39a62")), "fill": mat("glaze_fill", srgb("ffffff"), 0.3),
}


def obj(name, mesh_fn, parent=None, loc=(0, 0, 0), mats=()):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    mesh_fn(bm)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    for m in mats:
        me.materials.append(m)
    o.location = loc
    if parent:
        o.parent = parent
    bpy.context.scene.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = False
    return o


def blob(bm, c, r, sub=1, jitter=0.12, squash=1.0, mat_index=0):
    g = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in g["verts"]:
        v.co *= 1 + random.uniform(-jitter, jitter)
        v.co.z *= squash
        v.co += Vector(c)
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def cyl(bm, r1, r2, h, seg, z0=0.0, cap=True, mat_index=0):
    g = bmesh.ops.create_cone(bm, cap_ends=cap, segments=seg, radius1=r1, radius2=r2, depth=h)
    for v in g["verts"]:
        v.co.z += z0 + h / 2
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = mat_index
    return g


def lathe(bm, prof, seg, mat_index=0):
    """prof: [(r, z)] bottom to top; a surface of revolution (open)."""
    rings = []
    for r, z in prof:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / seg), r * math.sin(2 * math.pi * k / seg), z)) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            f = bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
            f.material_index = mat_index
    return rings


# --- tea bush (약초섬 재래종: small thick leaves, waist high) ----------------
def bush_body(bm):
    for i in range(9):
        a = i * 2.39996
        rr = 0.18 + 0.22 * ((i * 37) % 9) / 9
        blob(bm, (rr * math.cos(a), rr * math.sin(a), 0.45 + 0.28 * ((i * 5) % 7) / 7), 0.26, 1, 0.16, 0.8, i % 2)


def bush_trunk(bm):
    for a in (0.0, 2.1, 4.2):
        g = bmesh.ops.create_cone(bm, cap_ends=True, segments=5, radius1=0.035, radius2=0.02, depth=0.5)
        for v in g["verts"]:
            v.co.z += 0.25
            v.co.x += math.cos(a) * v.co.z * 0.25
            v.co.y += math.sin(a) * v.co.z * 0.25


def bush_flush(bm):
    # new shoots: bright tips on top of the bush (hidden after picking)
    for i in range(14):
        a = i * 2.39996
        rr = 0.05 + 0.4 * math.sqrt((i + 0.5) / 14)
        z = 0.78 + 0.12 * math.cos(rr * 3)
        g = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.035, radius2=0.0, depth=0.12)
        for v in g["verts"]:
            v.co.z += z
            v.co.x += rr * math.cos(a)
            v.co.y += rr * math.sin(a)


bush = bpy.data.objects.new("tea_bush", None)
bpy.context.scene.collection.objects.link(bush)
obj("trunk", bush_trunk, bush, mats=[M["bark"]])
obj("leaves", bush_body, bush, mats=[M["leaf"], M["leaf_dark"]])
obj("flush", bush_flush, bush, mats=[M["flush"]])


# --- iron pan on a clay stove (덖음 솥) ---------------------------------------
def stove(bm):
    cyl(bm, 0.56, 0.5, 0.55, 10, 0, True, 0)  # clay body
    cyl(bm, 0.6, 0.6, 0.06, 10, 0.55, False, 1)  # rim (open ring: a cap would show through the pan bottom)
    # fire mouth: a dark box on the front (−Y)
    g = bmesh.ops.create_cube(bm, size=1)
    for v in g["verts"]:
        v.co.x *= 0.34
        v.co.y = v.co.y * 0.1 - 0.53
        v.co.z = v.co.z * 0.26 + 0.17
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = 2


def pan(bm):
    prof = [(0.0, 0.56), (0.16, 0.565), (0.3, 0.59), (0.42, 0.64), (0.5, 0.7), (0.53, 0.74)]
    lathe(bm, prof, 16, 0)
    inner = [(0.51, 0.735), (0.48, 0.69), (0.4, 0.635), (0.28, 0.6), (0.15, 0.585), (0.0, 0.58)]
    lathe(bm, inner, 16, 0)
    bm.normal_update()


st = bpy.data.objects.new("tea_pan", None)
bpy.context.scene.collection.objects.link(st)
obj("stove", stove, st, mats=[M["clay"], M["clay_dark"], M["soot"]])
obj("pan", pan, st, mats=[M["iron"]])


# --- bamboo tray (채반) -------------------------------------------------------
def tray(bm):
    seg = 24
    cyl(bm, 0.42, 0.42, 0.02, seg, 0.0, True, 0)
    lathe(bm, [(0.42, 0.0), (0.45, 0.05), (0.46, 0.07)], seg, 1)
    lathe(bm, [(0.44, 0.07), (0.41, 0.02)], seg, 1)
    # weave: alternating strips on top
    for i in range(-8, 9):
        w = math.sqrt(max(0.0, 0.41 ** 2 - (i * 0.048) ** 2))
        g = bmesh.ops.create_cube(bm, size=1)
        for v in g["verts"]:
            if i % 2 == 0:
                v.co.x, v.co.y = v.co.x * 2 * w, v.co.y * 0.03 + i * 0.048
            else:
                v.co.x, v.co.y = v.co.x * 0.03 + i * 0.048, v.co.y * 2 * w
            v.co.z = v.co.z * 0.006 + 0.022
        for f in {f for v in g["verts"] for f in v.link_faces}:
            f.material_index = i % 2


tr = obj("tea_tray", tray, mats=[M["bamboo"], M["bamboo_dark"]])


# --- straw mat (멍석) for rolling ---------------------------------------------
def mat_mesh(bm):
    for i in range(10):
        g = bmesh.ops.create_cube(bm, size=1)
        for v in g["verts"]:
            v.co.x *= 0.9
            v.co.y = v.co.y * 0.058 + (i - 4.5) * 0.06
            v.co.z = v.co.z * 0.025 + 0.012
        for f in {f for v in g["verts"] for f in v.link_faces}:
            f.material_index = i % 2


mt = obj("tea_mat", mat_mesh, mats=[M["straw"], M["straw_dark"]])


# --- tea can (차통) ----------------------------------------------------------
def can(bm):
    cyl(bm, 0.07, 0.07, 0.15, 12, 0.0, True, 0)
    cyl(bm, 0.074, 0.074, 0.02, 12, 0.11, True, 1)
    cyl(bm, 0.076, 0.072, 0.035, 12, 0.15, True, 0)  # lid
    cyl(bm, 0.02, 0.02, 0.02, 8, 0.185, True, 1)  # knob


cn = obj("tea_can", can, mats=[M["can"], M["can_band"]])


# --- one tea leaf (Godot instances it on the tray and in the pan) ------------
def leaf(bm):
    # a bent diamond, 4 cm long (Godot draws it double-sided)
    pts = [(0, -0.02, 0), (0.007, -0.008, 0.002), (0.009, 0.004, 0.003), (0, 0.02, 0.001), (-0.009, 0.004, 0.003), (-0.007, -0.008, 0.002)]
    vs = [bm.verts.new(p) for p in pts]
    c = bm.verts.new((0, 0, 0.004))
    for k in range(6):
        bm.faces.new((c, vs[k], vs[(k + 1) % 6]))


lf = obj("tea_leaf", leaf, mats=[M["tealeaf"]])



# --- Munggil's right hand (Godot mirrors it for the left) ----------------------
# Palm down, fingers along −Y (forward from the wrist at the origin), navy sleeve cuff behind.
def hand(bm):
    def box(cx, cy, cz, sx, sy, sz, m, taper=1.0):
        g = bmesh.ops.create_cube(bm, size=1)
        for v in g["verts"]:
            k = taper if v.co.y < 0 else 1.0
            v.co.x = v.co.x * sx * k + cx
            v.co.y = v.co.y * sy + cy
            v.co.z = v.co.z * sz * k + cz
        for f in {f for v in g["verts"] for f in v.link_faces}:
            f.material_index = m
    box(0, -0.045, 0, 0.075, 0.08, 0.026, 0, 0.92)            # palm
    for i, x in enumerate((-0.027, -0.009, 0.009, 0.027)):    # fingers, slightly curled down
        ln = (0.05, 0.058, 0.055, 0.045)[i]
        box(x, -0.085 - ln / 2, -0.006 - ln * 0.12, 0.016, ln, 0.017, 0, 0.85)
    box(0.045, -0.035, -0.006, 0.02, 0.05, 0.019, 0, 0.85)     # thumb
    box(0, 0.025, 0.002, 0.058, 0.07, 0.04, 0)                # wrist (skin shows between hand and sleeve)
    # sleeve: a loose navy forearm back toward the body, wider at the elbow
    g = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.048, radius2=0.075, depth=1.0)
    for v in g["verts"]:
        v.co.y, v.co.z = v.co.z + 0.56, v.co.y
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = 1


hd = obj("hand", hand, mats=[M["skin"], M["sleeve"]])


# --- low work stand (the tray and the mat sit on one each, above the grass) ----
def stand(bm):
    g = bmesh.ops.create_cube(bm, size=1)  # top
    for v in g["verts"]:
        v.co.x, v.co.y, v.co.z = v.co.x * 1.0, v.co.y * 0.8, v.co.z * 0.045 + 0.4
    for x in (-0.43, 0.43):
        for y in (-0.33, 0.33):
            g = bmesh.ops.create_cube(bm, size=1)
            for v in g["verts"]:
                v.co.x, v.co.y, v.co.z = v.co.x * 0.06 + x, v.co.y * 0.06 + y, v.co.z * 0.4 + 0.2
            for f in {f for v in g["verts"] for f in v.link_faces}:
                f.material_index = 1


sd = obj("tea_stand", stand, mats=[M["wood"], M["wood_dark"]])

# --- pottery (tea-garden.md §6): wheel, climbing kiln, drying shelf, glaze tub, clay bank, iron kettle ---
def box(bm, c, size, m=0):
    g = bmesh.ops.create_cube(bm, size=1)
    for v in g["verts"]:
        v.co.x, v.co.y, v.co.z = v.co.x * size[0] + c[0], v.co.y * size[1] + c[1], v.co.z * size[2] + c[2]
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = m


# 물레: a low wooden box, the wheel head (spins in Godot, child "head") at 0.42 m.
def wheel_base(bm):
    box(bm, (0, 0, 0.18), (0.5, 0.5, 0.36), 0)
    box(bm, (0, 0, 0.37), (0.54, 0.54, 0.03), 1)
    cyl(bm, 0.035, 0.035, 0.05, 8, 0.38, True, 1)


def wheel_head(bm):
    cyl(bm, 0.2, 0.2, 0.035, 20, 0.0, True, 0)
    cyl(bm, 0.21, 0.21, 0.012, 20, 0.03, True, 1)


wh = bpy.data.objects.new("pottery_wheel", None)
bpy.context.scene.collection.objects.link(wh)
obj("base", wheel_base, wh, mats=[M["wood"], M["wood_dark"]])
obj("head", wheel_head, wh, loc=(0, 0, 0.42), mats=[M["wood_dark"], M["kiln_dark"]])


# 오름가마: three vaulted chambers stepping up the slope (front = −Y, lowest and hottest),
# fire mouth at the front ("soot" glows in Godot), chimney at the back.
def kiln(bm):
    for i in range(3):
        y, z = i * 0.78, i * 0.2
        g = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.5, radius2=0.5, depth=0.8)
        for v in g["verts"]:
            v.co.y, v.co.z = v.co.z + y, max(v.co.y, -0.08) * 0.95 + z + 0.08  # lie along Y, flat bottom
        for f in {f for v in g["verts"] for f in v.link_faces}:
            f.material_index = 0
        box(bm, (0.5, y, z + 0.28), (0.04, 0.3, 0.34), 1)  # side door (bricked, darker)
    box(bm, (0, -0.42, 0.2), (0.34, 0.06, 0.28), 2)  # fire mouth
    box(bm, (0, -0.46, 0.04), (0.6, 0.16, 0.08), 1)  # step


def kiln_chimney(bm):
    cyl(bm, 0.17, 0.13, 0.95, 8, 0.0, True, 1)


kl = bpy.data.objects.new("pottery_kiln", None)
bpy.context.scene.collection.objects.link(kl)
obj("vaults", kiln, kl, mats=[M["kiln"], M["kiln_dark"], M["soot"]])
obj("chimney", kiln_chimney, kl, loc=(0, 2.0, 0.45), mats=[M["kiln"], M["kiln_dark"]])


# 그늘 선반: two shelves under a small thatched roof.
def shelf(bm):
    for x in (-0.5, 0.5):
        for y in (-0.16, 0.16):
            box(bm, (x, y, 0.62), (0.05, 0.05, 1.24), 1)
    for z in (0.42, 0.82):
        box(bm, (0, 0, z), (1.08, 0.38, 0.03), 0)


def shelf_roof(bm):
    box(bm, (0, -0.06, 1.3), (1.3, 0.62, 0.06), 0)
    box(bm, (0, -0.06, 1.35), (1.2, 0.5, 0.05), 0)


sh = bpy.data.objects.new("pottery_shelf", None)
bpy.context.scene.collection.objects.link(sh)
obj("frame", shelf, sh, mats=[M["wood"], M["wood_dark"]])
obj("roof", shelf_roof, sh, mats=[M["thatch"]])


# 유약 통: a wooden tub; the "fill" child is tinted per glaze in Godot.
def tub(bm):
    lathe(bm, [(0.17, 0.0), (0.19, 0.12), (0.2, 0.24)], 14, 0)
    lathe(bm, [(0.185, 0.24), (0.175, 0.03)], 14, 0)
    cyl(bm, 0.17, 0.17, 0.02, 14, 0.0, True, 0)
    for z in (0.05, 0.19):
        cyl(bm, 0.2, 0.2, 0.025, 14, z, False, 1)


def tub_fill(bm):
    cyl(bm, 0.18, 0.18, 0.01, 14, 0.2, True, 0)


tb = bpy.data.objects.new("pottery_tub", None)
bpy.context.scene.collection.objects.link(tb)
obj("tub", tub, tb, mats=[M["wood"], M["wood_dark"]])
obj("fill", tub_fill, tb, mats=[M["fill"]])


# 흙 둔덕: an earth bank with a red clay face (tap it to dig a handful).
def bank(bm):
    blob(bm, (0, 0.1, 0.1), 0.55, 2, 0.08, 0.5, 0)
    blob(bm, (0.15, -0.2, 0.12), 0.32, 1, 0.1, 0.55, 1)
    blob(bm, (-0.2, -0.12, 0.08), 0.24, 1, 0.1, 0.5, 1)


bk = obj("pottery_bank", bank, mats=[M["earth"], M["red_clay"]])


# 철주전자: iron kettle, origin under the body; spout to −Y, handle arch over the top.
def kettle(bm):
    lathe(bm, [(0.0, 0.0), (0.09, 0.0), (0.13, 0.05), (0.14, 0.1), (0.12, 0.15), (0.06, 0.17), (0.0, 0.17)], 14, 0)
    g = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.025, radius2=0.013, depth=0.14)
    for v in g["verts"]:
        z = v.co.z
        v.co.z = 0.09 + (z + 0.07) * 0.55
        v.co.y = -0.13 - (z + 0.07) * 0.8
    for k in range(9):
        a = math.pi * k / 8
        box(bm, (0.13 * math.cos(a), 0, 0.2 + 0.11 * math.sin(a)), (0.02, 0.02, 0.02), 0)
    cyl(bm, 0.02, 0.015, 0.025, 6, 0.17, True, 0)


ke = obj("tea_kettle", kettle, mats=[M["iron"]])


bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "garden_props.blend"))
for root in (bush, st, tr, mt, cn, lf, hd, sd, wh, kl, sh, tb, bk, ke):
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for c in root.children_recursive:
        c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, root.name + ".glb"), use_selection=True, export_yup=True, export_apply=True)
print("PROPS OK", out)
