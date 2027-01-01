# Ground map for systems/grass (GrassField): what the ground under each 0.5 m cell is,
# read from a bake of the original (tools/ref/bake.cjs play <dir>).
#   python3 tools/grass_map.py <bake dir> systems/grass
# Writes ground.png (RGB = ground colour as three lit it before lighting, sRGB; A = grass mask,
# soft at the edges), height.png (RG = 16-bit ground height), ground.json (bounds, cell size).
# Grass may grow where the top surface is open ground: the island terrain (meadow lobes,
# plateau, the "찻길" ground with its surface kind 0 and no trail), not steep, not snow or sand,
# with nothing (house floor, deck, rock, stream water, fire ring) within 2.5 m above it.
import json, os, struct, sys, zlib
import numpy as np

CELL = 0.5
X0, X1, Z0, Z1 = -100.0, 80.0, -200.0, 45.0
H0, HSPAN = -40.0, 200.0

bake, out = sys.argv[1], sys.argv[2]
m = json.load(open(os.path.join(bake, 'manifest.json')))
W, H = int((X1 - X0) / CELL), int((Z1 - Z0) / CELL)


def attr(gid, name):
    for a in m['geometries'][gid]['attributes']:
        if a['name'] == name:
            with open(os.path.join(bake, 'geo', '%d.bin' % gid), 'rb') as f:
                f.seek(a['offset'])
                return np.frombuffer(f.read(a['count'] * a['itemSize'] * 4), dtype='<f4').reshape(-1, a['itemSize'])
    return None


def world(me, p):
    M = np.array(me['matrix'], dtype=np.float64).reshape(4, 4).T
    return p @ M[:3, :3].T + M[:3, 3]


ground_top = np.full(H * W, -1e9)
ground_col = np.zeros((H * W, 3))
ground_ok = np.zeros(H * W)
covered = np.zeros(H * W, bool)  # some other surface lies on or just above the ground here


def triangles(me):
    g = m['geometries'][me['geometry']]
    if g['index'] is not None:
        with open(os.path.join(bake, 'geo', '%d.bin' % g['id']), 'rb') as f:
            f.seek(g['index']['offset'])
            idx = np.frombuffer(f.read(g['index']['count'] * 4), dtype='<i4')
    else:
        idx = np.arange(g['attributes'][0]['count'], dtype=np.int32)
    return idx[: len(idx) // 3 * 3].reshape(-1, 3)


def raster(P, T, fn):
    """Call fn(cell, tri, (w0,w1,w2)) for every cell centre inside a triangle (x-z plane).
    Small triangles (the usual case) are vectorised; big ones loop over their boxes."""
    A, B, C = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    lo = np.floor((np.minimum(np.minimum(A, B), C)[:, [0, 2]] - [X0, Z0]) / CELL - 0.5).astype(int)
    hi = np.ceil((np.maximum(np.maximum(A, B), C)[:, [0, 2]] - [X0, Z0]) / CELL - 0.5).astype(int)
    span = (hi - lo + 1).max(1)
    for size in range(1, int(span.max()) + 1):
        sel = np.flatnonzero(span == size)
        if sel.size == 0:
            continue
        for du in range(size):
            for dv in range(size):
                u = lo[sel, 0] + du
                v = lo[sel, 1] + dv
                x = X0 + (u + 0.5) * CELL
                z = Z0 + (v + 0.5) * CELL
                a, b, c = A[sel], B[sel], C[sel]
                d = (b[:, 2] - c[:, 2]) * (a[:, 0] - c[:, 0]) + (c[:, 0] - b[:, 0]) * (a[:, 2] - c[:, 2])
                ok = np.abs(d) > 1e-9
                d = np.where(ok, d, 1)
                w0 = ((b[:, 2] - c[:, 2]) * (x - c[:, 0]) + (c[:, 0] - b[:, 0]) * (z - c[:, 2])) / d
                w1 = ((c[:, 2] - a[:, 2]) * (x - c[:, 0]) + (a[:, 0] - c[:, 0]) * (z - c[:, 2])) / d
                w2 = 1 - w0 - w1
                inside = ok & (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6) & (u >= 0) & (u < W) & (v >= 0) & (v < H)
                if inside.any():
                    k = np.flatnonzero(inside)
                    fn((v[k] * W + u[k]), sel[k], np.stack([w0[k], w1[k], w2[k]], 1))


terrain_meshes, cover_meshes = [], []
for i, me in enumerate(m['meshes']):
    g = m['geometries'][me['geometry']]
    names = [a['name'] for a in g['attributes']]
    mt = m['materials'][me['materials'][0]]
    if me.get('node') is not None or ' · ' in me['name'] or 'root' in names or me['kind'] != 'Mesh' or me.get('inst') is not None:
        continue  # rigs, animals, grass itself, points, lines, instanced props
    if mt['program'] in ('p10', 'p11', 'p12'):  # sunlight.js leafLight copies of the island ground (meadow lobes)
        terrain_meshes.append(me)
    elif g['attributes'][0]['count'] >= 3 and me['name'] != '절벽과 담쟁이':
        cover_meshes.append(me)

cache = os.environ.get('GRASS_CACHE')
if cache and os.path.exists(cache):
    z = np.load(cache)
    ground_top, ground_col, ground_ok, covered = z['gt'], z['gc'], z['go'], z['cv']
else:
    for me in terrain_meshes:
        P = world(me, attr(me['geometry'], 'position').astype(np.float64))
        col = attr(me['geometry'], 'color')[:, :3] * np.array(m['materials'][me['materials'][0]]['color'] or [1, 1, 1])[:3]
        T = triangles(me)
        n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
        ny = np.abs(n[:, 1]) / np.maximum(1e-9, np.linalg.norm(n, axis=1))

        def put(cell, tri, w, P=P, T=T, col=col, ny=ny):
            y = (P[T[tri], 1] * w).sum(1)
            top = y > ground_top[cell]
            cell, tri, w, y = cell[top], tri[top], w[top], y[top]
            ground_top[cell] = y
            ground_col[cell] = (col[T[tri]] * w[:, :, None]).sum(1)
            c = ground_col[cell]
            snowy = (c.min(1) > 0.35) & (c.max(1) - c.min(1) < 0.22)  # 돌샘 snow, pale sand
            ground_ok[cell] = (ny[tri] > 0.8) & ~snowy
        raster(P, T, put)

    for me in cover_meshes:
        g = m['geometries'][me['geometry']]
        P = world(me, attr(me['geometry'], 'position').astype(np.float64))
        T = triangles(me)
        fk = attr(me['geometry'], 'finishKind')
        tr = attr(me['geometry'], 'onTrail')
        if fk is not None:  # scenery.js groves: path strips and wood/stone cover; their low foliage does not
            trail = tr[:, 0] > 0.5 if tr is not None else np.zeros(len(fk), bool)
            keep = (trail | (fk[:, 0] > 4.5))[T].all(1)
            T = T[keep]
        if len(T) == 0:
            continue

        def cov(cell, tri, w, P=P, T=T):
            y = (P[T[tri], 1] * w).sum(1)
            g = ground_top[cell]
            hit = (y > g - 0.6) & (y < g + 2.5)
            covered[cell[hit]] = True
        raster(P, T, cov)
    if cache:
        np.savez(cache, gt=ground_top, gc=ground_col, go=ground_ok, cv=covered)

has = ground_top > -1e8
# Something standing on this cell: its surface lies 2.5 m or less above the ground (stream water
# may sit a little below the bank). Tree crowns and roofs high above keep grass beneath.
covered &= has
mask = (has & (ground_ok > 0.5) & ~covered).astype(np.float64).reshape(H, W)

# solids (houses, walls, rocks) and pines from the bake, with the original's clearance
for b in m.get('solids', []):
    r = np.hypot(b['w'], b['d']) + 0.14
    u0, u1 = int((b['x'] - r - X0) / CELL), int((b['x'] + r - X0) / CELL) + 1
    v0, v1 = int((b['z'] - r - Z0) / CELL), int((b['z'] + r - Z0) / CELL) + 1
    for v in range(max(0, v0), min(H, v1)):
        for u in range(max(0, u0), min(W, u1)):
            x, z = X0 + (u + 0.5) * CELL - b['x'], Z0 + (v + 0.5) * CELL - b['z']
            if abs(x * b['c'] - z * b['s']) < b['w'] + 0.14 and abs(x * b['s'] + z * b['c']) < b['d'] + 0.14:
                mask[v, u] = 0
for pine in m.get('obstacles', {}).get('pines', []):
    u, v = int((pine['x'] - X0) / CELL), int((pine['z'] - Z0) / CELL)
    mask[max(0, v - 1):v + 2, max(0, u - 1):u + 2] = 0

# fill ground colour/height into empty neighbours (so blades at a mask edge still find ground)
hh = ground_top.reshape(H, W).copy()
cc = ground_col.reshape(H, W, 3).copy()
known = has.reshape(H, W).copy()
for _ in range(3):
    for dv, du in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        src = np.roll(np.roll(known, dv, 0), du, 1)
        fill = src & ~known
        hh[fill] = np.roll(np.roll(hh, dv, 0), du, 1)[fill]
        cc[fill] = np.roll(np.roll(cc, dv, 0), du, 1)[fill]
        known |= fill

# soft edges: blur the mask (about 1 m), so grass thins out towards paths and yards
k = np.array([1, 4, 6, 4, 1], dtype=np.float64)
k /= k.sum()
soft = mask.copy()
for ax in (0, 1):
    soft = sum(np.roll(soft, s - 2, ax) * k[s] for s in range(5))
soft = np.minimum(soft, mask * 0.35 + soft)  # stays low where the ground itself is bare
soft = np.clip((soft - 0.2) / 0.7, 0, 1)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def png(path, rgba):
    h, w = rgba.shape[:2]
    raw = b''.join(b'\0' + rgba[y].tobytes() for y in range(h))
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6, 0, 0, 0)) + chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


os.makedirs(out, exist_ok=True)
rgba = np.zeros((H, W, 4), dtype=np.uint8)
rgba[..., :3] = np.round(srgb(cc) * 255)
rgba[..., 3] = np.round(soft * 255)
png(os.path.join(out, 'ground.png'), rgba)
q = np.round(np.clip((np.where(known, hh, H0) - H0) / HSPAN, 0, 1) * 65535).astype(np.uint32)
hb = np.zeros((H, W, 4), dtype=np.uint8)
hb[..., 0] = q >> 8
hb[..., 1] = q & 255
hb[..., 3] = 255
png(os.path.join(out, 'height.png'), hb)
json.dump({'source': 'tools/grass_map.py ' + os.path.basename(bake.rstrip('/')), 'sha': m.get('sha'), 'cell': CELL,
           'origin': [X0, Z0], 'size': [W, H], 'height': [H0, HSPAN]}, open(os.path.join(out, 'ground.json'), 'w'), indent=1)
print('ground map', W, 'x', H, 'grass cells', int((soft > 0.5).sum()), 'of ground', int(has.sum()))
