# 문길 cheek fullness (hero.cheek): a shape key on the original face skin.
# Rebuilds character.js skinMesh (surface(head, .., 100, 88) with profile()/depth())
# exactly, adds a soft pad below the cheekbone toward the mouth corners, and writes the
# per-vertex move + normal change for HeroParts.set_cheek().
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
# The pad: centre (|x|, y) in eye-relative metres, radii, height along the normal.
PAD = dict(x=0.078, y=-0.06, rx=0.042, ry=0.036, h=0.028)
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
key = ob.shape_key_add(name="cheek")
moved = []
for k, p in enumerate(verts):
    x, y, z = p
    s = pad(x, y, math.cos((k % (N + 1) / N - 0.5) * 2 * math.pi))
    if s < 5e-6:
        continue
    n = base_n[k]
    key.data[k].co = (me.vertices[k].co.x + n[0] * s, me.vertices[k].co.y + n[1] * s,
                      me.vertices[k].co.z + n[2] * s)
    moved.append(k)

# Normals of the full pad: evaluate the shape key as a mesh.
key.value = 1.0
dg = bpy.context.evaluated_depsgraph_get()
ev = ob.evaluated_get(dg).to_mesh()
full_n = [tuple(v.normal) for v in ev.vertices]
full_p = [tuple(v.co) for v in ev.vertices]
for k, p in enumerate(verts):  # lean the normals to the egg (Blender axes: (x, -z, y))
    ca = math.cos((k % (N + 1) / N - 0.5) * 2 * math.pi)
    # On the front cheeks the pad's own shading shows through the egg, so they read round.
    m = egg_mask(p[0], p[1], ca) * (1 - 0.8 * min(1.0, pad(p[0], p[1], ca) / (0.5 * PAD["h"])))
    if m <= 0.0:
        continue
    q = full_p[k]
    e = egg_normal((q[0], q[2], -q[1]))
    e = (e[0], -e[2], e[1])
    n = [full_n[k][i] * (1 - m) + e[i] * m for i in range(3)]
    ln = math.sqrt(sum(v * v for v in n))
    full_n[k] = tuple(v / ln for v in n)
ob.evaluated_get(dg).to_mesh_clear()
key.value = 0.0
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "hero_cheek.blend"))


def three(v):  # Blender (x, -z, y) back to three.js / Godot (x, y, z)
    return (v[0], v[2], -v[1])


# Normals change one ring beyond the moved vertices too.
touched = sorted(set(moved) | {k for k in range(len(verts))
                               if math.dist(full_n[k], base_n[k]) > 1e-5})
idx, base, move = [], [], []
for k in touched:
    p0, p1 = three(me.vertices[k].co), three(full_p[k])
    n0, n1 = three(base_n[k]), three(full_n[k])
    idx.append(k)
    base += [round(c, 5) for c in p0]
    move += [round(p1[c] - p0[c], 5) for c in range(3)] + [round(n1[c] - n0[c], 4) for c in range(3)]

with open(os.path.join(HERE, "..", "hero_cheek_data.gd"), "w") as f:
    f.write("# generated by blender/hero_cheek.py (do not edit): face skin vertices the cheek pad touches\n")
    f.write("const PAD := %s\n" % repr(PAD).replace("'", '"'))
    f.write("const IDX := %s\n" % idx)
    f.write("const BASE := %s  # rest x, y, z (checked before use)\n" % base)
    f.write("const MOVE := %s  # dx, dy, dz, dnx, dny, dnz at hero.cheek 1 (normals also lean to EGG)\n" % move)
print("cheek: moved %d, touched %d, max move %.4f" % (len(moved), len(touched),
      max(math.dist(three(me.vertices[k].co), three(full_p[k])) for k in moved)))
