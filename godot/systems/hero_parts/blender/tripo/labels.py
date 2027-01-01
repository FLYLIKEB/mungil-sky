"""Split the decimated Tripo mesh (t.npz: v, f, c = sRGB face colour) into parts by region.
Three coords: x = Tripo Y, y = Tripo Z + 0.5 (sole = 0), z = Tripo X (front)."""
import sys, numpy as np
src, out = sys.argv[1], sys.argv[2]
d = np.load(src); v, f, c = d['v'], d['f'], d['c']
p = np.stack([v[:, 1], v[:, 2] + 0.5, v[:, 0]], 1)
fc = p[f].mean(1); x, y, z = fc.T
r, g, b = c.T
warm = (r - b > 0.09) & (r > 0.25)
skin = (r > 0.55) & (r > g) & (g > b) & (r - b > 0.1)
lab = np.full(len(f), '', '<U8')
# sword: tube around the axis A (hilt top) -> B (tip), tsuba disc wider
A = np.array([0.056, 0.657, 0.118]); B = np.array([0.117, 0.385, 0.050])
ax = (B - A) / np.linalg.norm(B - A)
t = (fc - A) @ ax
dist = np.linalg.norm(fc - A - t[:, None] * ax, axis=1)
L = np.linalg.norm(B - A)
sword = (t > -0.01) & (t < L + 0.01) & (dist < 0.02)
tsuba_t = float(sys.argv[3]) if len(sys.argv) > 3 else 0.075
sword |= (abs(t - tsuba_t) < 0.012) & (dist < 0.034)
lab[sword] = 'sword'
free = lab == ''
lab[free & warm & (z < -0.045) & (y < 0.55) & (y > 0.2)] = 'tail'
free = lab == ''
lab[free & skin] = 'skin'
free = lab == ''
face_front = (z > 0.03) & (y < 0.925) & (abs(x) < 0.058) & (y > 0.8)
lab[free & (y > 0.8) & face_front] = 'face'
lab[free & (y > 0.8) & ~face_front] = 'hair'
free = lab == ''
lab[free & (y < 0.07)] = 'feet'
free = lab == ''
sleeve = ((abs(x) > 0.093) & (y > 0.56)) | ((abs(x) > 0.135) & (y > 0.44))
lab[free & sleeve] = 'sleeve'
free = lab == ''
lab[free & (y >= 0.558) & (y <= 0.618)] = 'obi'
free = lab == ''
# the hanging ends: the front-most layer over the hakama below the knot
nz = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]); nz = nz[:, 2] / (np.linalg.norm(nz, axis=1) + 1e-12)
box = free & (x > -0.07) & (x < 0.002) & (y > 0.405) & (y < 0.562)
ix = ((x - -0.07) / 0.004).astype(int); iy = ((y - 0.405) / 0.004).astype(int)
front = np.full((20, 45), -1.0)
np.maximum.at(front, (ix[box], iy[box]), z[box])
lab[box & (z > front[ix.clip(0, 19), iy.clip(0, 44)] - 0.0045)] = 'obiends'
free = lab == ''
lab[free & (y > 0.612)] = 'top'
lab[free & (y < 0.562)] = 'hakama'
for k in np.unique(lab): print(k or '-', (lab == k).sum())
np.save(out, lab)
