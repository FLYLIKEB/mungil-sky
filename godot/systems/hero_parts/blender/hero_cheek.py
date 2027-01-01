# 문길 cheeks: two shape keys on the original face skin.
# Rebuilds character.js skinMesh (surface(head, .., 100, 88) with profile()/depth())
# exactly and writes per-vertex moves + normal changes for HeroParts:
#   MOVE (hero.cheek, 아래 볼살): the lower side cheeks, nose tip to mouth height, pushed out
#     sideways like a baby's, so from the front the face is narrow above, widest at the low
#     cheeks and rounds in to the chin; it stays off the lips (no pout in profile). The
#     toon-friendly egg normals ride on this key too.
#   BONE (hero.cheekbone, 광대 폭): the earlier apple pad under and beside the eyes.
#   Blender -b -P hero_cheek.py
# Out: hero_cheek.blend (face + shape key "cheek"), ../hero_cheek_data.gd
import bpy, bmesh, math, os

HERE = os.path.dirname(os.path.abspath(__file__))
N, K = 100, 88
FACE = [
    [-0.228, 0.004, 0.016, 0.081], [-0.22, 0.05, 0.067, 0.052], [-0.195, 0.087, 0.109, 0.023],
    [-0.16, 0.119, 0.137, 0.008], [-0.105, 0.146, 0.155, 0.001], [-0.045, 0.166, 0.162, 0],
    [0.01, 0.171, 0.161, 0], [0.076, 0.174, 0.161, 0], [0.136, 0.165, 0.15, -0.005],
    [0.19, 0.136, 0.123, -0.01], [0.223, 0.076, 0.075, -0.012], [0.24, 0.002, 0.002, -0.012],
]
# The apple pad (hero.cheekbone): centre (|x|, y) in eye-relative metres, radii, height along the normal.
PAD = dict(x=0.078, y=-0.06, rx=0.042, ry=0.036, h=0.028)
# The low side cheeks (hero.cheek): height y (nose tip -0.082, mouth -0.13), reach up / down,
# sideways push at hero.cheek 1, and how much of it also goes forward.
LOW = dict(y=-0.115, up=0.036, down=0.04, h=0.03, fwd=0.2)
# Toon-friendly normals: on the front of the face the shading normal leans towards an
# egg round the head, so a one-step toon shadow edge runs as one soft curve over the
# cheek instead of breaking into blocks along the nose, brow and cheekbone.
EGG = dict(c=(0.0, -0.01, -0.03), r=(0.2, 0.3, 0.24), keep=0.9)


def profile(y):
    i = len(FACE) - 1 if y >= 0.24 else max(1, next(k for k, a in enumerate(FACE) if a[0] >= y))
    a, b = FACE[i - 1], FACE[i]
    f = (y - a[0]) / (b[0] - a[0])
    before, after = FACE[max(0, i - 2)], FACE[min(len(FACE) - 1, i + 1)]
    out = []
    for j in (1, 2, 3):
        m = (b[j] - before[j]) / (b[0] - before[0])
        n = (after[j] - a[j]) / (after[0] - a[0])
        out.append(a[j] + f * f * (3 - 2 * f) * (b[j] - a[j]) + f * (1 - f) * ((1 - f) * m - f * n) * (b[0] - a[0]))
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


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def egg_normal(p):
    c, r = EGG["c"], EGG["r"]
    g = [(p[i] - c[i]) / (r[i] * r[i]) for i in range(3)]
    n = math.sqrt(sum(v * v for v in g))
    return [v / n for v in g]


def egg_mask(x, y, cos_a):
    # The face front only; fades out at the sides (silhouette shading), the chin tip and under the hair.
    return EGG["keep"] * smooth(0.12, 0.5, cos_a) * smooth(-0.236, -0.19, y) * (1 - smooth(0.17, 0.23, y))


def pad(x, y, cos_a):
    # Metres along the normal: one broad soft pad a side, from under the cheekbone out to
    # the face outline and down towards the jaw, so the face reads round from the front and
    # the 3/4 view. It stays off the lips and nose (no pouch by the mouth) and fades slowly
    # to nothing at the chin tip, so the jaw line curves in without a corner.
    a = abs(x)
    g = gauss(a - PAD["x"], y - PAD["y"], PAD["rx"], PAD["ry"])
    # Front (apple) cheeks: under the eye, beside the nose, above the mouth corner.
    keep = smooth(0.028, 0.055, a) * smooth(-0.13, -0.07, y) * (1 - smooth(-0.03, -0.008, y)) * smooth(0.3, 0.7, cos_a)
    return PAD["h"] * g * keep


def low(x, y, cos_a):
    """Metres of the low side-cheek push: widest at the face outline seen from the front
    (the side of the grid), fading round to the front, off the lips and the nose, and
    slowly to nothing at the chin so the jaw line stays round."""
    a = abs(x)
    dy = y - LOW["y"]
    g = math.exp(-(dy * dy) / ((LOW["up"] if dy > 0 else LOW["down"]) ** 2))
    side = math.exp(-((cos_a - 0.25) ** 2) / (0.5 ** 2))
    return LOW["h"] * g * side * smooth(0.045, 0.085, a) * smooth(-0.222, -0.13, y)


def low_dir(x, cos_a):  # three.js axes: out to the side, a little forward on the front
    sx = 1.0 if x >= 0 else -1.0
    f = LOW["fwd"] * max(0.0, cos_a)
    n = math.hypot(1.0, f)
    return (sx / n, 0.0, f / n)


verts, faces = [], []
for j in range(K + 1):
    for i in range(N + 1):
        u, t = i / N, j / K
        y = -0.228 + 0.468 * t
        w, d, z = profile(y)
        ang = (u - 0.5) * 2 * math.pi
        x = w * math.sin(ang)
        verts.append((x, y, depth(x, y) if math.cos(ang) > 0 else z + d * math.cos(ang)))
        if i and j:
            b = j * (N + 1) + i
            faces.append((b - N - 2, b - N - 1, b, b - 1))  # same quads as the two three.js triangles

bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("face_skin")
# Blender is Z-up: store three.js (x, y, z) as (x, -z, y) so the .blend looks right.
me.from_pydata([(p[0], -p[2], p[1]) for p in verts], [], faces)
me.update()
ob = bpy.data.objects.new("face_skin", me)
bpy.context.scene.collection.objects.link(ob)
for p in me.polygons:
    p.use_smooth = True
base_n = [tuple(v.normal) for v in me.vertices]

ob.shape_key_add(name="Basis")
kb = ob.shape_key_add(name="cheekbone")
kl = ob.shape_key_add(name="cheek")
moved = []
for k, p in enumerate(verts):
    x, y, z = p
    ca = math.cos((k % (N + 1) / N - 0.5) * 2 * math.pi)
    co = me.vertices[k].co
    s_b = pad(x, y, ca)
    if s_b >= 5e-6:
        n = base_n[k]
        kb.data[k].co = (co.x + n[0] * s_b, co.y + n[1] * s_b, co.z + n[2] * s_b)
    s_l = low(x, y, ca)
    if s_l >= 5e-6:
        d = low_dir(x, ca)  # three.js -> Blender (x, -z, y)
        kl.data[k].co = (co.x + d[0] * s_l, co.y - d[2] * s_l, co.z + d[1] * s_l)
    if s_b >= 5e-6 or s_l >= 5e-6:
        moved.append(k)

dg = bpy.context.evaluated_depsgraph_get()


def full(key):
    """Positions and normals with only this key at 1."""
    for kk in (kb, kl):
        kk.value = 1.0 if kk == key else 0.0
    dg.update()
    ev = ob.evaluated_get(dg).to_mesh()
    out = [tuple(v.co) for v in ev.vertices], [tuple(v.normal) for v in ev.vertices]
    ob.evaluated_get(dg).to_mesh_clear()
    return out


bone_p, bone_n = full(kb)
full_p, full_n = full(kl)
for k, p in enumerate(verts):  # lean the low key's normals to the egg (Blender axes: (x, -z, y))
    ca = math.cos((k % (N + 1) / N - 0.5) * 2 * math.pi)
    # Where the low cheeks swell their own shading shows through the egg, so they read round.
    m = egg_mask(p[0], p[1], ca) * (1 - 0.8 * min(1.0, low(p[0], p[1], ca) / (0.5 * LOW["h"])))
    if m <= 0.0:
        continue
    q = full_p[k]
    e = egg_normal((q[0], q[2], -q[1]))
    e = (e[0], -e[2], e[1])
    n = [full_n[k][i] * (1 - m) + e[i] * m for i in range(3)]
    ln = math.sqrt(sum(v * v for v in n))
    full_n[k] = tuple(v / ln for v in n)
kb.value = kl.value = 0.0
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "hero_cheek.blend"))


def three(v):  # Blender (x, -z, y) back to three.js / Godot (x, y, z)
    return (v[0], v[2], -v[1])


# Normals change one ring beyond the moved vertices too.
touched = sorted(set(moved) | {k for k in range(len(verts))
                               if math.dist(full_n[k], base_n[k]) > 1e-5 or math.dist(bone_n[k], base_n[k]) > 1e-5})
idx, base, move, bone = [], [], [], []
for k in touched:
    p0 = three(me.vertices[k].co)
    n0 = three(base_n[k])
    idx.append(k)
    base += [round(c, 5) for c in p0]
    for (pp, nn, out) in ((full_p[k], full_n[k], move), (bone_p[k], bone_n[k], bone)):
        p1, n1 = three(pp), three(nn)
        out += [round(p1[c] - p0[c], 5) for c in range(3)] + [round(n1[c] - n0[c], 4) for c in range(3)]

with open(os.path.join(HERE, "..", "hero_cheek_data.gd"), "w") as f:
    f.write("# generated by blender/hero_cheek.py (do not edit): face skin vertices the cheek keys touch\n")
    f.write("const PAD := %s\n" % repr(PAD).replace("'", '"'))
    f.write("const LOW := %s\n" % repr(LOW).replace("'", '"'))
    f.write("const IDX := %s\n" % idx)
    f.write("const BASE := %s  # rest x, y, z (checked before use)\n" % base)
    f.write("const MOVE := %s  # hero.cheek 1 (low side cheeks): dx, dy, dz, dnx, dny, dnz (normals also lean to EGG)\n" % move)
    f.write("const BONE := %s  # hero.cheekbone 1 (apple pad under the eyes): dx, dy, dz, dnx, dny, dnz\n" % bone)
print("cheek: moved %d, touched %d, max low %.4f, max bone %.4f" % (len(moved), len(touched),
      max(math.dist(three(me.vertices[k].co), three(full_p[k])) for k in moved),
      max(math.dist(three(me.vertices[k].co), three(bone_p[k])) for k in moved)))
