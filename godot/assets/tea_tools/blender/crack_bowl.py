# systems/taste (no original): 문길's cracked bowl (금 간 사발, 00-spine 5장 · 02 "첫 물"). 연이 sent it; 利休 is
# pressed into its foot. A plain 막사발 of the 이도 kind: loquat glaze over grey-brown clay, a bare foot ring,
# a rim that is not quite round, and one crack from the rim down the side that lets the tea seep (it leaks a
# little). No handle: he holds it in both hands. The same bowl is the tasteless cup at 솔재 and the bowl of
# 산하's first water.
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --python assets/tea_tools/blender/crack_bowl.py -- assets/tea_tools
# Writes <out>/blender/crack_bowl.blend and <out>/tool_crack_bowl.glb (+Y up, metres, foot at y 0).
# Size against 문길's hand (palm 7.5 cm): 13.4 cm across, 7.2 cm tall, a bowl two palms hold from below.
# The liquid in Godot (systems/vista/vista_tea.gd) is a disc at FILL_Y with radius FILL_R (the inner wall there).
import bpy, bmesh, math, os, random, sys
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.dirname(__file__))
random.seed(17)
bpy.ops.wm.read_factory_settings(use_empty=True)
SEG = 56


def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((v / 12.92) if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c)


def mat(name, hexc, rough=0.8):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(hexc), 1)
    b.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*srgb(hexc), 1)  # the viewport's colour too (previews)
    return m


GLAZE = mat("glaze", "c9a577")  # 비파색: the loquat glaze, outside
GLAZE_IN = mat("glaze_in", "d2b88f")  # the well, a little paler where the tea sits
CLAY = mat("bowl_clay", "8f6d52")  # the bare foot and the unglazed band above it
CRACK = mat("crack", "3a2c22")  # the crack and its stain

# Profile (r, y) in Godot metres: outer from the foot's inside up to the rim, then the inner wall down.
OUTER = [(0.000, 0.007), (0.021, 0.007), (0.023, 0.001), (0.0265, 0.000), (0.029, 0.002), (0.0295, 0.011),
         (0.036, 0.015), (0.047, 0.024), (0.056, 0.036), (0.0625, 0.050), (0.066, 0.062), (0.067, 0.070)]
RIM = [(0.0655, 0.0725), (0.0635, 0.0722)]
INNER = [(0.0612, 0.0685), (0.0585, 0.056), (0.0535, 0.042), (0.045, 0.030), (0.034, 0.021), (0.018, 0.0155), (0.000, 0.0145)]
FILL_Y = 0.050
GLAZE_FROM = 2  # outer rings from this index up are glazed; below is the bare foot
BAND = 5  # ... and up to this ring the glaze stops in an uneven line (below: clay)


def wob(k, y, a=None):
    """The rim is pulled by hand: low, uneven waves, more at the top."""
    a = 2 * math.pi * k / SEG if a is None else a
    t = max(0.0, (y - 0.02) / 0.05)
    return 1.0 + t * (0.018 * math.sin(3 * a + 0.7) + 0.011 * math.sin(5 * a + 2.1) + 0.006 * math.sin(11 * a))


def bowl(bm):
    prof = OUTER + RIM + INNER
    rings = []
    for i, (r, y) in enumerate(prof):
        ring = []
        for k in range(SEG):
            a = 2 * math.pi * k / SEG
            rr = r * wob(k, y)
            yy = y + (0.0016 * math.sin(2 * a + 1.3) + 0.0009 * math.sin(7 * a) if i >= len(OUTER) - 1 and i < len(OUTER) + len(RIM) + 1 else 0.0)
            ring.append(bm.verts.new(Vector((rr * math.cos(a), rr * math.sin(a), yy))))  # Blender Z up = Godot y
        rings.append(ring)
    fs = []
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(SEG):
            f = bm.faces.new((a[k], a[(k + 1) % SEG], b[(k + 1) % SEG], b[k]))
            if i < len(OUTER) - 1:
                glazed = i >= BAND or (i >= GLAZE_FROM and (math.sin(2 * math.pi * k / SEG * 4 + 1.0) + 0.5 * math.sin(2 * math.pi * k / SEG * 9)) > 0.15 * (BAND - i))
                f.material_index = 0 if glazed else 2
            elif i < len(OUTER) + len(RIM) - 1:
                f.material_index = 0
            else:
                f.material_index = 1
            fs.append(f)
    # close the foot's underside and the well's bottom (both rings at r 0 are fans already: merge them)
    bmesh.ops.remove_doubles(bm, verts=rings[0] + rings[-1], dist=1e-6)
    return fs


CRACK_A = math.radians(-58)  # where the crack runs: towards his right hand, seen in the look
CRACK_OUT = [(0.0700, 0.0), (0.063, 0.0025), (0.056, -0.0015), (0.049, 0.002), (0.043, -0.001), (0.037, 0.0015), (0.033, 0.0)]  # y, sideways wander (m)
CRACK_IN = [(0.0680, 0.0), (0.066, 0.0022), (0.0625, 0.0006), (0.059, 0.0028), (0.0555, 0.0012), (0.052, 0.0024), (0.049, 0.0016)]


def surface(prof, y):  # the wall's radius at y (y must be inside the profile, or the axis comes back)
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        if (y0 - y) * (y1 - y) <= 0 and y0 != y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return prof[-1][0]


def crack(bm, pts, prof, out_sign):
    """A thin dark strip lying on the wall (0.5 mm off it), wandering as it runs down."""
    left, right = [], []
    for j, (y, side) in enumerate(pts):
        a = CRACK_A + side / 0.06
        r = surface(prof, y) * wob(0, y, a) + out_sign * 0.0007
        w = 0.0011 if j == 0 else 0.0008 * (1.0 - j / len(pts)) + 0.00025
        c = Vector((r * math.cos(a), r * math.sin(a), y))
        t = Vector((-math.sin(a), math.cos(a), 0.0))
        left.append(bm.verts.new(c - t * w))
        right.append(bm.verts.new(c + t * w))
    for j in range(len(pts) - 1):
        f = bm.faces.new((left[j], right[j], right[j + 1], left[j + 1]) if out_sign > 0 else (left[j], left[j + 1], right[j + 1], right[j]))
        f.material_index = 3


def seep(bm):
    """Where the tea comes through: a darker stain round the crack's lower end, and one bead hanging there."""
    y = CRACK_OUT[-1][0]
    r = surface(OUTER, y) * wob(0, y, CRACK_A) + 0.0005
    c = Vector((r * math.cos(CRACK_A), r * math.sin(CRACK_A), y - 0.002))
    g = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.0022)
    for v in g["verts"]:
        v.co.z *= 1.35
        v.co += c
    for f in {f for v in g["verts"] for f in v.link_faces}:
        f.material_index = 3


me = bpy.data.meshes.new("crack_bowl")
bm = bmesh.new()
bowl(bm)
crack(bm, CRACK_OUT, OUTER, 1)
crack(bm, CRACK_IN, INNER, -1)
seep(bm)
bm.normal_update()
bm.to_mesh(me)
bm.free()
for m in (GLAZE, GLAZE_IN, CLAY, CRACK):
    me.materials.append(m)
for p in me.polygons:
    p.use_smooth = p.material_index != 3  # a turned bowl reads round; the crack stays a crisp line
me.validate()
o = bpy.data.objects.new("tool_crack_bowl", me)
bpy.context.scene.collection.objects.link(o)
bpy.ops.object.select_all(action="DESELECT")
o.select_set(True)
os.makedirs(os.path.join(out, "blender"), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "blender", "crack_bowl.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "tool_crack_bowl.glb"), use_selection=True, export_yup=True, export_apply=True)
print("CRACK BOWL OK fill r %.4f at y %.3f" % (surface(INNER, FILL_Y) * 1.0, FILL_Y))
