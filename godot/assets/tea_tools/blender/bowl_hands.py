# systems/taste (no original): 문길's two hands cradling the cracked bowl (crack_bowl.py), for the look down into it
# (Taste.camera: seen as he sees them, from above and behind). The hands are the common template's
# (systems/hero_parts/blender/hero_parts.py: its palm, fingers and fuse, the same skin) in a new pose: each palm
# against the bowl's low belly, the four fingers wrapping under it, the thumb up the wall and over the rim.
# The sleeves end at the wrists: a loose cuff over each, running back out of the frame.
# Run (no UI):
#   /Users/jwp/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
#       --python assets/tea_tools/blender/bowl_hands.py -- assets/tea_tools
# Writes <out>/blender/bowl_hands.blend and <out>/tool_bowl_hands.glb, in the bowl's frame (Godot: +Y up, foot
# at y 0, his body towards -Z, his right hand at +X).
import math, os, sys
import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
src = open(os.path.join(ROOT, "systems", "hero_parts", "blender", "hero_parts.py")).read()
src = src[:src.rindex("\nbuild()")]  # its functions only, not its own build
hp = {"__file__": os.path.join(ROOT, "systems", "hero_parts", "blender", "hero_parts.py")}
exec(compile(src, "hero_parts.py", "exec"), hp)
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(HERE)
V = hp["Vector"]
Part, blob, tube, finger_path, add_object = hp["Part"], hp["blob"], hp["tube"], hp["finger_path"], hp["add_object"]
SKIN = hp["SKIN"]
FINGER, KNUCKLE = hp["FINGER"], hp["KNUCKLE"]


def outer_r(y):  # crack_bowl.py OUTER (r at y), the belly up to the rim
    prof = [(0.0295, 0.011), (0.036, 0.015), (0.047, 0.024), (0.056, 0.036), (0.0625, 0.050), (0.066, 0.062), (0.067, 0.070)]
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        if y0 <= y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return prof[-1][0] if y > 0.07 else prof[0][0]


def on_wall(a, y, off):
    r = outer_r(y) + off
    return V((r * math.cos(a), y, r * math.sin(a)))


DEBUG = False
SCALE = 1.12  # the template's hand is in the rig's arm space; a touch larger round a real-sized bowl
A = math.radians(-38)  # where his right palm lies: on the belly, towards him (-Z)
CURL = (0.95, 0.75, 0.5)  # the fingers hook in under the foot
SPREAD = 0.05


def bowl_hand(curl):
    """His right hand in the bowl's frame (the template's hand() with its thumb set on the rim)."""
    part = Part()
    y0 = 0.042
    Nrm = (V((-math.cos(A), 0.0, -math.sin(A))) + V((0, 0.55, 0))).normalized()  # the palm faces the bowl, a little up
    origin = on_wall(A, y0, 0.0) - Nrm * 0.0175 * SCALE  # the palm just off the glaze (its pad is 0.014 thick)
    tang = V((-math.sin(A), 0.0, math.cos(A)))  # round the bowl, towards its front
    L = (V((0, -1, 0)) + V((-math.cos(A), 0, -math.sin(A))) * 0.45 + tang * 0.25).normalized()
    L = (L - Nrm * L.dot(Nrm)).normalized()  # down the wall, then (CURL) in under the foot
    W = Nrm.cross(L)
    if W.y < 0:
        W = -W  # the index finger uppermost, the little finger under the foot
    s = SCALE
    blob(part, origin - Nrm * 0.003 * s, (W, L, Nrm), (0.03 * s, 0.032 * s, 0.0125 * s), SKIN, power=2.6)
    wrist = [origin - L * 0.062 * s, origin - L * 0.046 * s, origin - L * 0.03 * s]  # short: it ends inside the cuff
    tube(part, wrist, [0.022 * s, 0.021 * s, 0.02 * s], SKIN, sides=12)
    for k, (w, scale, r) in enumerate([(0.0235, 0.92, 0.0068), (0.0078, 1.0, 0.007), (-0.0078, 0.94, 0.0067), (-0.0225, 0.76, 0.006)]):
        sp = SPREAD * (1.5 - k) * 0.5
        Lk = (L + W * sp).normalized()
        base = origin + L * (KNUCKLE - 0.006) * s + W * w * s
        lens = [l * scale * s for l in FINGER]
        pts = finger_path(base, Lk, V(Nrm), lens, [curl[0] * (1 + 0.08 * k), curl[1], curl[2]])
        tube(part, pts, [r * s * (1 - 0.3 * i / (len(pts) - 1)) for i in range(len(pts))], SKIN)
    # The thumb: from the palm's index side up the wall, over the rim, its tip resting just inside.
    tb = origin + W * 0.028 * s - L * 0.018 * s + Nrm * 0.004 * s
    a = A + math.radians(10)
    th = [tb, on_wall(a - 0.05, 0.05, 0.0145), on_wall(a, 0.066, 0.0135), on_wall(a + 0.03, 0.0815, 0.004), on_wall(a + 0.06, 0.0812, -0.0045)]  # on the rim (its top at 0.0725)
    tube(part, th, [0.0105 * s, 0.0098 * s, 0.009 * s, 0.0085 * s, 0.0078 * s], SKIN)
    return part, origin, L


def inside(part):
    """Hand vertices in the bowl (its wall, well or foot): none may be, or a finger shows through. The rim band
    (above 0.0715) is left out: the thumb rests on it."""
    n = 0
    for p in part.v:
        r = math.hypot(p.x, p.z)
        if -0.001 < p.y < 0.0715 and r < (outer_r(p.y) if p.y > 0.011 else 0.0295) + 0.0015:
            n += 1
            if DEBUG:
                print("  in", round(p.x, 4), round(p.y, 4), round(p.z, 4), "r", round(r, 4))
    return n


def fit():
    """The most curl (up to CURL) that keeps every finger outside the bowl."""
    for k in [1.0 - 0.05 * i for i in range(15)]:
        c = tuple(x * k for x in CURL)
        part, wrist, back = bowl_hand(c)
        print("curl x%.2f: %d inside" % (k, inside(part)))
        if inside(part) == 0:
            print("curl x%.2f" % k)
            return part, wrist, back
    global DEBUG
    DEBUG = True
    inside(part)
    print("WARNING: fingers inside the bowl at every curl")
    return part, wrist, back


def cuff(origin, L):
    """The sleeve's end: a loose cloth tube over the wrist (along it first, so no skin shows past the cloth), then
    bending smoothly back towards his elbow and out of the frame from its lower corner. Rings framed against a fixed axis (Z), so the bend does not twist."""
    part = Part()
    s = SCALE
    d = (V((0, 0, -1)) + V((0, -0.2, 0)) + V((0.6, 0, 0))).normalized()  # his forearm: back to his elbow, a little down and out (below his eyes: it leaves the frame at its lower corner, never through the lens)
    p0 = origin - L * 0.046 * s
    p1 = p0 - L * 0.035 * s  # the bend's control point: still along the wrist
    p2 = p1 + d * 0.4  # on past the frame's lower corner: its end never shows
    n, sides = 14, 18
    rows, cols = [], []
    for i in range(n + 1):
        t = i / n
        c = p0 * (1 - t) ** 2 + p1 * 2 * (1 - t) * t + p2 * t * t  # quadratic bezier
        tan = ((p1 - p0) * 2 * (1 - t) + (p2 - p1) * 2 * t).normalized()
        a = tan.cross(V((0, 0, 1))).normalized()
        b = tan.cross(a).normalized()
        r = 0.0285 + 0.016 * t  # just over the wrist (0.025), widening towards the elbow
        rows.append([c + (a * math.cos(math.tau * k / sides) + b * math.sin(math.tau * k / sides)) * r for k in range(sides)])
        cols.append(CLOTH)
    st = part.grid(rows, lambda i, j: cols[i])
    part.cap(st, sides, p0 - (p1 - p0).normalized() * 0.004, HEM, flip=True)  # the open end (dark inside reads as shade)
    part.cap(st + n * sides, sides, p2, CLOTH)
    return part


HEM = hp["lin"](0x3a4455)
CLOTH = hp["lin"](0x2b3649)


def mat(name, c):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*c, 1)
    b.inputs["Roughness"].default_value = 0.9
    m.diffuse_color = (*c, 1)
    return m


def fuse(ob, m, voxel=0.0018, smooth=6):
    """hero_parts.smooth_solid: palm, fingers, thumb and wrist as one smooth skin."""
    rm = ob.modifiers.new("fuse", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = voxel; rm.adaptivity = 0.0
    sm_ = ob.modifiers.new("soft", "SMOOTH"); sm_.factor = 0.6; sm_.iterations = smooth
    dec = ob.modifiers.new("light", "DECIMATE"); dec.ratio = 0.3
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    old = ob.data
    ob.data = me
    bpy.data.meshes.remove(old)
    for poly in me.polygons:
        poly.use_smooth = True
    me.materials.clear()
    me.materials.append(m)


def mirror(part):
    p = Part()
    p.v = [V((-v.x, v.y, v.z)) for v in part.v]
    p.f = [tuple(reversed(f)) for f in part.f]
    p.c = list(part.c)
    return p


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.data.materials.new("HeroPartsMat")  # add_object looks for it
    skin = mat("hand_skin", SKIN)
    cloth = mat("sleeve", CLOTH)
    h, origin, L = fit()
    c = cuff(origin, L)
    obs = []
    for side, (hp_, cp_) in (("R", (h, c)), ("L", (mirror(h), mirror(c)))):
        oh = add_object("hand_" + side, hp_, skin)
        fuse(oh, skin)
        oc = add_object("cuff_" + side, cp_, cloth)
        oc.data.materials.clear()
        oc.data.materials.append(cloth)
        obs += [oh, oc]
    os.makedirs(os.path.join(OUT, "blender"), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "blender", "bowl_hands.blend"))
    for o in bpy.context.scene.objects:
        o.select_set(o in obs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "tool_bowl_hands.glb"), use_selection=True, export_yup=True, export_apply=True)
    print("BOWL HANDS OK", [len(o.data.vertices) for o in obs])


build()
