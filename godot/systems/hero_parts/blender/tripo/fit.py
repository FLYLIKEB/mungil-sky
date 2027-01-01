"""Fit the Tripo parts (parts_src.npz, three coords, sole at y = 0, height 1) onto 문길's rig.
Each part goes into the space of the rig node it rides on, shaped slice by slice to the width
and depth of the part it replaces (body0.json = today's 문길, body1.json = the hand-built outfit,
both from hero_face_shots.gd --dump), then pushed off the body that stays visible.
Out: fit.npz with <name>_v (three coords, node space), <name>_f, <name>_c (sRGB per face)."""
import json, sys, numpy as np
from scipy.spatial import cKDTree

SRC, B0, B1, OUT, WORK = sys.argv[1:6]
P = np.load(SRC)
def part(n): return P[n + '_v'].copy(), P[n + '_f'].copy(), P[n + '_c'].copy()

def meshes(path):
    d = json.load(open(path)); out = []
    for m in d['meshes']:
        t = np.array(m['tris'], float).reshape(-1, 3, 3)
        if len(t): out.append((m['group'], m['path'], t, m.get('vc', False), m.get('eye', False)))
    return out, d['xf']
M0, XF = meshes(B0); M1, _ = meshes(B1)

def pick(ms, group, test=lambda path: True):
    ts = [t for g, pth, t, *_ in ms if g == group and test(pth)]
    return np.concatenate(ts) if ts else np.zeros((0, 3, 3))

def xf(name):
    a = XF[name]; B = np.array(a[:9]).reshape(3, 3)  # rows = basis x, y, z (columns of the matrix)
    return B.T, np.array(a[9:])
def to_space(pts, frm, to):
    Bf, of = xf(frm); Bt, ot = xf(to)
    w = pts @ Bf.T + of
    return (w - ot) @ np.linalg.inv(Bt).T

def tri_samples(t, n=30000):
    if len(t) == 0: return np.zeros((0, 3)), np.zeros((0, 3))
    area = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1)
    rng = np.random.default_rng(1)
    k = rng.choice(len(t), n, p=area / area.sum())
    u, w = rng.random(n), rng.random(n); fl = u + w > 1; u[fl], w[fl] = 1 - u[fl], 1 - w[fl]
    pts = t[k, 0] + u[:, None] * (t[k, 1] - t[k, 0]) + w[:, None] * (t[k, 2] - t[k, 0])
    nr = np.cross(t[k, 1] - t[k, 0], t[k, 2] - t[k, 0]); nr /= np.linalg.norm(nr, axis=1, keepdims=True) + 1e-12
    return pts, nr

def slice_fit(v, tgt, nb=28, lo=2, hi=98, axes=(0, 2), smooth=2):
    """Per height bin, scale/shift x and z of v so their lo..hi percentile span matches tgt's."""
    y0, y1 = v[:, 1].min(), v[:, 1].max()
    edges = np.linspace(y0, y1, nb + 1); mids = (edges[:-1] + edges[1:]) / 2
    win = (y1 - y0) / nb
    out = v.copy()
    for a in axes:
        sc, sh, ok = np.ones(nb), np.zeros(nb), np.zeros(nb, bool)
        for i in range(nb):
            sv = v[(v[:, 1] >= edges[i] - win * 0.5) & (v[:, 1] <= edges[i + 1] + win * 0.5), a]
            st = tgt[(tgt[:, 1] >= edges[i] - win * 0.5) & (tgt[:, 1] <= edges[i + 1] + win * 0.5), a]
            if len(sv) < 8 or len(st) < 8: continue
            s0, s1 = np.percentile(sv, [lo, hi]); t0, t1 = np.percentile(st, [lo, hi])
            sc[i] = (t1 - t0) / max(s1 - s0, 1e-4); sh[i] = (t0 + t1) / 2 - (s0 + s1) / 2 * sc[i]; ok[i] = True
        if not ok.any(): continue
        med = np.median(sc[ok]); bad = ok & ((sc < med * 0.45) | (sc > med * 2.2)); ok &= ~bad
        sc = np.interp(mids, mids[ok], sc[ok]); sh = np.interp(mids, mids[ok], sh[ok])
        for _ in range(smooth):
            sc = np.convolve(np.pad(sc, 1, mode='edge'), [0.25, 0.5, 0.25], 'valid')
            sh = np.convolve(np.pad(sh, 1, mode='edge'), [0.25, 0.5, 0.25], 'valid')
        out[:, a] = v[:, a] * np.interp(v[:, 1], mids, sc) + np.interp(v[:, 1], mids, sh)
    return out

def push_out(v, keep_tris, margin, centre=None):
    """Move vertices that are inside (or within margin of) the keep-out surface to margin outside."""
    if len(keep_tris) == 0: return v
    pts, nr = tri_samples(keep_tris, 40000)
    c = pts.mean(0) if centre is None else centre
    flip = ((pts - c) * nr).sum(1) < 0; nr[flip] *= -1  # outward, about the centre
    tree = cKDTree(pts); dd, k = tree.query(v)
    q, n = pts[k], nr[k]
    depth = ((v - q) * n).sum(1)
    bad = (depth < margin) & (dd < 0.08)
    v = v.copy(); v[bad] += n[bad] * (margin - depth[bad])[:, None]
    return v

def drop_faces(v, f, c, keep):
    used, inv = np.unique(f[keep], return_inverse=True)
    return v[used], inv.reshape(-1, 3), c[keep]

def ymap(v, src, dst):
    """Piecewise-linear in y, carried on straight past both ends."""
    y = v[:, 1]; out = np.interp(y, src, dst)
    lo, hi = y < src[0], y > src[-1]
    out[lo] = dst[0] + (y[lo] - src[0]) * (dst[1] - dst[0]) / (src[1] - src[0])
    out[hi] = dst[-1] + (y[hi] - src[-1]) * (dst[-1] - dst[-2]) / (src[-1] - src[-2])
    v = v.copy(); v[:, 1] = out; return v

def sample_v(t): return t.reshape(-1, 3)

res = {}
def put(name, v, f, c):
    res[name + '_v'], res[name + '_f'], res[name + '_c'] = v, f, c
    print('FIT', name, len(f), v.min(0).round(3), v.max(0).round(3))

def envelope_to(v, tgt_pts, centre, weight, gap=0.006, nb=(48, 96)):
    """Move v (by weight) onto the outer envelope of tgt_pts as seen from centre."""
    def sph(d):
        r = np.linalg.norm(d, axis=1) + 1e-9
        return r, np.arccos(np.clip(d[:, 1] / r, -1, 1)), np.arctan2(d[:, 2], d[:, 0])
    rt, tht, pht = sph(tgt_pts - centre)
    it = np.clip((tht / np.pi * nb[0]).astype(int), 0, nb[0] - 1); ip = np.clip(((pht + np.pi) / (2 * np.pi) * nb[1]).astype(int), 0, nb[1] - 1)
    env = np.zeros(nb); np.maximum.at(env, (it, ip), rt)
    # fill empty bins from neighbours, then soften
    for _ in range(6):
        e = env.copy(); z = env == 0
        nbh = np.maximum.reduce([np.roll(env, 1, 0), np.roll(env, -1, 0), np.roll(env, 1, 1), np.roll(env, -1, 1)])
        e[z] = nbh[z]; env = e
    env = (env * 2 + np.roll(env, 1, 0) + np.roll(env, -1, 0) + np.roll(env, 1, 1) + np.roll(env, -1, 1)) / 6
    d = v - centre; r, th, ph = sph(d)
    iv = np.clip((th / np.pi * nb[0]).astype(int), 0, nb[0] - 1); jv = np.clip(((ph + np.pi) / (2 * np.pi) * nb[1]).astype(int), 0, nb[1] - 1)
    tr = env[iv, jv]; ok = tr > 0
    new = r.copy(); new[ok] = tr[ok] + gap
    w = weight * ok
    return v + d / r[:, None] * ((new - r) * w)[:, None]

def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

# --- torso: top (today's robe layers as the shape), obi (hand-built obi) ---
# the robe body and back panel only (not the lapels that stand out), so the top is no wider than today's
old_torso = pick(M0, 'torso', lambda p: '/n90/' in p or '/n92/' in p)
neck = pick(M1, 'torso', lambda p: '/n88/' in p)
v, f, c = part('top')
v = ymap(v, [0.612, 0.80], [0.15, 0.555])
v = slice_fit(v, sample_v(old_torso))
v = push_out(v, neck, 0.006)
v, f, c = drop_faces(v, f, c, v[f][:, :, 1].mean(1) > 0.15)  # under the obi (export_glb cuts it straight at 0.17)
put('top', v, f, c); top_tris = v[f]
v, f, c = part('obi')
v = ymap(v, [0.555, 0.612], [0.006, 0.174])
v = slice_fit(v, sample_v(pick(M1, 'torso', lambda p: p.endswith('/obi'))), nb=8)
v = push_out(v, top_tris, 0.009, centre=np.array([0, 0.09, 0]))
put('obi', v, f, c); obi_tris = v[f]

# --- hakama: one half per leg, in leg space; hanging obi ends on the N leg ---
thigh = {s: pick(M1, 'leg' + s, lambda p: not ('hakama' in p or 'obi_ends' in p)) for s in 'NP'}
shin = {s: to_space(sample_v(pick(M1, 'knee' + s, lambda p: 'zori' not in p)), 'knee' + s, 'leg' + s).reshape(-1, 3, 3) for s in 'NP'}
v0, f0, c0 = part('hakama')
hak = {}
for s, sgn in (('N', -1), ('P', 1)):
    keep = (v0[f0][:, :, 0].mean(1) * sgn) > -0.004
    used, inv = np.unique(f0[keep], return_inverse=True)
    v, f, c = v0[used], inv.reshape(-1, 3), c0[keep]
    v = ymap(v, [0.075, 0.555], [0.075, 0.865])
    v[:, 1] -= 0.83; v[:, 0] -= sgn * 0.099 * 0  # pivot -> leg space below (x handled by the fit)
    v = slice_fit(v, sample_v(pick(M1, 'leg' + s, lambda p: 'hakama' in p)))
    v = push_out(v, np.concatenate([thigh[s], shin[s]]), 0.008, centre=None)
    v, f, c = drop_faces(v, f, c, v[f][:, :, 1].mean(1) < 0.035)  # under the obi (leg space; cut straight at 0.012)
    put('hakama_' + s, v, f, c); hak[s] = v[f]
# the two hanging ends: clean ribbons on the Tripo outline, laid on the front of the hakama
D0 = np.load(WORK + '/t.npz'); lab0 = np.load(WORK + '/lab.npy')
tv = np.stack([D0['v'][:, 1], D0['v'][:, 2] + 0.5, D0['v'][:, 0]], 1); tc = tv[D0['f']].mean(1)
front = tc[np.isin(lab0, ['obiends', 'hakama', 'obi'])]
tree = cKDTree(front[:, :2])
rv, rf = [], []
for x0, x1, yb in ((-0.066, -0.037, 0.415), (-0.035, -0.004, 0.425)):
    NX, NY = 3, 14
    base = len(rv)
    for j in range(NY + 1):
        yy = 0.566 + (yb - 0.566) * j / NY
        for i in range(NX + 1):
            xx = x0 + (x1 - x0) * i / NX
            _, k = tree.query([[xx, yy]], k=12)
            zz = front[k[0], 2].max() + 0.003
            rv.append([xx, yy, zz])
    for j in range(NY):
        for i in range(NX):
            a0 = base + j * (NX + 1) + i
            rf += [[a0, a0 + 1, a0 + NX + 1], [a0 + 1, a0 + NX + 2, a0 + NX + 1]]
v, f = np.array(rv), np.array(rf)
c = np.tile([0.43, 0.3, 0.23], (len(f), 1))
v = ymap(v, [0.075, 0.555], [0.075, 0.865]); v[:, 1] -= 0.83
# same x/z mapping as the hakama half it lies on: fit it with the hakama's own slices
hsrc = P['hakama_v'][(P['hakama_v'][:, 0] < 0.004)]
hsrc = ymap(hsrc, [0.075, 0.555], [0.075, 0.865]); hsrc[:, 1] -= 0.83
both = slice_fit(np.concatenate([hsrc, v]), sample_v(pick(M1, 'legN', lambda p: 'hakama' in p)))
v = both[len(hsrc):]
hp = hak['N'].reshape(-1, 3)
ht = cKDTree(hp[:, :2])
for i in range(len(v)):  # lay each ribbon point on the front of the fitted hakama
    k = ht.query_ball_point(v[i, :2], 0.045)
    v[i, 2] = (hp[k, 2].max() if k else v[i, 2]) + 0.016
put('obi_ends', v, f, c)

# --- feet: tabi + zori per knee ---
v0, f0, c0 = part('feet')
for s, sgn in (('N', -1), ('P', 1)):
    keep = v0[f0][:, :, 0].mean(1) * sgn > 0
    used, inv = np.unique(f0[keep], return_inverse=True)
    v, f, c = v0[used], inv.reshape(-1, 3), c0[keep]
    v = ymap(v, [0.0, 0.075], [-0.414, -0.27])
    v = slice_fit(v, sample_v(pick(M1, 'knee' + s, lambda p: 'zori' in p)), nb=8)
    v = push_out(v, pick(M1, 'knee' + s, lambda p: 'zori' not in p), 0.004)
    put('zori_' + s, v, f, c)

# --- sleeves: straighten the A-pose arm, then today's sleeve shape in arm space ---
v0, f0, c0 = part('sleeve')
D = np.load(WORK + '/t.npz'); lab = np.load(WORK + '/lab.npy')
tp = np.stack([D['v'][:, 1], D['v'][:, 2] + 0.5, D['v'][:, 0]], 1)[D['f']].mean(1)
for s, sgn in (('N', -1), ('P', 1)):
    keep = v0[f0][:, :, 0].mean(1) * sgn > 0
    used, inv = np.unique(f0[keep], return_inverse=True)
    v, f, c = v0[used], inv.reshape(-1, 3), c0[keep]
    hand = tp[(lab == 'skin') & (tp[:, 1] < 0.62) & (tp[:, 0] * sgn > 0.09)]
    W = hand[hand[:, 1] > np.percentile(hand[:, 1], 85)].mean(0)
    S = np.array([sgn * 0.10, 0.75, 0.0])
    d = W - S; ang = np.arctan2(d[0], -d[1])  # tilt of the arm from straight down, in the x-y plane
    ca, sa = np.cos(ang), np.sin(ang)
    R = np.array([[ca, sa, 0], [-sa, ca, 0], [0, 0, 1]])
    v = (v - S) @ R.T
    v[:, 1] *= 0.46 / -v[:, 1].min()  # cuff just past the wrist, like today's sleeve (-0.448)
    tgt = pick(M0, 'arm' + s, lambda p: '/n128/' in p or '/n148/' in p)
    v = slice_fit(v, sample_v(tgt))
    # a round shoulder like today's: the upper sleeve onto the outer envelope of today's
    # sleeve top and upper arm, seen from inside the shoulder
    env, _ = tri_samples(pick(M0, 'arm' + s, lambda p: any(k in p for k in ('/n128/', '/n148/', '/n129/', '/n149/'))), 40000)
    v = envelope_to(v, env[env[:, 1] > -0.3], np.array([0.0, -0.13, 0.0]), sstep(-0.2, -0.08, v[:, 1]), gap=0.004)
    v = push_out(v, pick(M1, 'arm' + s, lambda p: 'hand' in p), 0.004)
    # at rest the sleeve hangs beside the robe: keep its inner side off the top and obi
    body = to_space(np.concatenate([top_tris, obi_tris]).reshape(-1, 3), 'torso', 'arm' + s).reshape(-1, 3, 3)
    v = push_out(v, body, 0.006, centre=to_space(np.array([[0.0, 0.2, 0.0]]), 'torso', 'arm' + s)[0])
    put('sleeve_' + s, v, f, c)

# --- hair: head space, today's hair volume ---
def is_hair(g, pth, t, vc, eye):
    if g != 'head' or eye: return False
    if pth.endswith('hair_side'): return False
    if '/n4/' in pth or '/n31/' in pth: return False
    cen = t.reshape(-1, 3).mean(0)
    return pth.endswith(('hair_back', 'hair_base')) or (vc and cen[1] > -0.05) or '/n33/' in pth
old_hair = np.concatenate([t for m in M0 if is_hair(*m) for t in [m[2]]])
skull = pick(M0, 'head', lambda p: any(k in p for k in ('/n4/', '/n5/', '/n6/', '/n18/', '/n19/')))
v, f, c = part('hair')
v = ymap(v, [0.893, 1.0], [0.01, 0.275])
v = slice_fit(v, sample_v(old_hair))
# today's silhouette: the hair mostly onto the outer envelope of today's hair (the Tripo back
# of the head was rounder), keeping a little of its own lock relief
env, _ = tri_samples(old_hair, 60000)
v = envelope_to(v, env, np.array([0.0, 0.02, -0.01]), 0.75 * sstep(0.02, 0.06, np.linalg.norm(v - [0, 0.02, -0.01], axis=1)), gap=0.002)
v = push_out(v, skull, 0.006, centre=np.array([0, 0, 0]))
# the fringe stays today's (owner): drop the Tripo hair over the forehead and parting;
# hero_outfit.gd keeps today's front locks (centre z > FRONT_Z in head space) on
cen = v[f].mean(1)
v, f, c = drop_faces(v, f, c, ~((cen[:, 2] > 0.075) & (cen[:, 1] > -0.06) & (np.abs(cen[:, 0]) < 0.15)))
put('hair', v, f, c)


# --- sword: scabbard in sheath space, grip + tsuba in hilt space ---
v0, f0, c0 = part('sword')
cen = v0.mean(0); _, _, vt = np.linalg.svd(v0 - cen, full_matrices=False)
ax = vt[0] * (1 if vt[0][1] < 0 else -1)  # from the grip end down to the tip
t = (v0 - cen) @ ax; A = cen + ax * t.min(); t -= t.min(); L = t.max()
e1 = np.cross(ax, [0, 1, 0]); e1 /= np.linalg.norm(e1); e2 = np.cross(ax, e1)
off = v0 - A - t[:, None] * ax
rx, ry = off @ e1, off @ e2; rr = np.hypot(rx, ry)
bins = np.linspace(0, L, 41); rmax = [np.percentile(rr[(t >= bins[i]) & (t < bins[i + 1])], 95) if ((t >= bins[i]) & (t < bins[i + 1])).sum() > 5 else 0 for i in range(40)]
ib = int(np.argmax(rmax[:24])); t_ts = (bins[ib] + bins[ib + 1]) / 2
r_s = np.median(rr[t > t_ts + 0.03])
print('SWORD L', round(L, 3), 'tsuba t', round(t_ts, 3), 'scabbard r', round(r_s, 4))
k = 0.034 / r_s
fm = t[f0].mean(1)
for name, sel in (('hilt', fm <= t_ts + 0.006), ('sheath', fm > t_ts + 0.006)):
    used, inv = np.unique(f0[sel], return_inverse=True)
    tt, x_, y_ = t[used], rx[used] * k, ry[used] * k
    if name == 'hilt':
        z_ = (t_ts - tt) * (0.276 / t_ts)
    else:
        z_ = 0.14 - (tt - t_ts) * (1.17 / (L - t_ts))
        y_ = y_ + 0.016 * 0  # the grip sits at (0, 0.016, 0.14) in sheath space
    put(name, np.stack([x_, y_, z_], 1), inv.reshape(-1, 3), c0[sel])

# --- tail: per vertex (u along the tail, across / up / along offsets), MungilTail's ring frame ---
v, f, c = part('tail')
# one straight axis (the Tripo tail is a fat, nearly straight brush): smooth u and frame
cen = v.mean(0); _, _, vt = np.linalg.svd(v - cen, full_matrices=False)
T = vt[0] * (1 if vt[0][1] < 0 else -1)  # root (top, at the back) -> tip
t = (v - cen) @ T; t0, t1 = np.percentile(t, [0.5, 99.5]); TL = t1 - t0
print('TAIL tripo length', round(TL, 3))
U = np.clip((t - t0) / TL, 0, 1)
OFF = v - (cen + (t0 + U[:, None] * TL) * T)
acr = np.array([-T[2], 0, T[0]]); acr /= np.linalg.norm(acr); up = np.cross(acr, T)
tl = np.stack([U, OFF @ acr / TL, OFF @ up / TL, OFF @ T / TL], 1)
res['tail_uv'] = tl; res['tail_f'] = f; res['tail_c'] = c; res['tail_v'] = v
print('FIT tail', len(f), 'radius/length', np.percentile(np.hypot(tl[:, 1], tl[:, 2]), 95).round(3))

np.savez(OUT, **res)
