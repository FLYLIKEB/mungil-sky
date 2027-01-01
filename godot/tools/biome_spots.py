#!/usr/bin/env python3
"""systems/biomes: a walking spot deep inside each kind (for tools/biome_shots.gd).
  python3 tools/biome_spots.py [godot dir] > tools/biome_spots.json"""
import json, math, sys
import numpy as np
from PIL import Image
from scipy import ndimage

root = sys.argv[1] if len(sys.argv) > 1 else "."
cfg = json.load(open(f"{root}/systems/biomes/biomes.json"))
ox, oz = cfg["origin"]
kinds = list(cfg["kinds"])
pal = np.array([[int(cfg["kinds"][k]["map"][i:i + 2], 16) for i in (0, 2, 4)] for k in kinds])
m = np.asarray(Image.open(f"{root}/systems/biomes/biome_map.png").convert("RGB")).astype(int)
idx = np.abs(m[:, :, None, :] - pal[None, None]).sum(-1).argmin(-1)
g = np.asarray(Image.open(f"{root}/systems/grass/ground.png"))[::2, ::2][: idx.shape[0], : idx.shape[1]]
hp = np.asarray(Image.open(f"{root}/systems/grass/height.png")).astype(float)
gi = json.load(open(f"{root}/systems/grass/ground.json"))
grass = g[:, :, 3] > 200


def height(x, z):
    c = gi["cell"]
    px, pz = int((x - gi["origin"][0]) / c), int((z - gi["origin"][1]) / c)
    p = hp[pz, px]
    return gi["height"][0] + gi["height"][1] * (p[0] * 65280 + p[1] * 255) / 65535 / 255


out = {}
for k, name in enumerate(kinds):
    if name == "none":
        continue
    inside = (idx == k) & grass
    hh = np.array([[height(ox + x + 0.5, oz + z + 0.5) for x in range(idx.shape[1])] for z in range(idx.shape[0])])
    bases = [(0, 30, 0), (-5, 21, -42), (7, 27, -89), (0, 32, -139), (33, 29, 0), (-28, 26, -89)]
    zz, xx = np.mgrid[0:idx.shape[0], 0:idx.shape[1]]
    near = np.argmin([((ox + xx - bx) ** 2 + (oz + zz - bz) ** 2) for bx, by, bz in bases], axis=0)
    flat = np.abs(hh - np.array([b[1] for b in bases])[near]) < 2.5  # the island's walking level, not a ridge
    inside &= flat
    d = ndimage.distance_transform_edt(inside)
    z, x = np.unravel_index(d.argmax(), d.shape)
    best, look = -1, 0.0
    for a in np.linspace(0, 2 * math.pi, 24, endpoint=False):
        run = 0
        for r in range(1, 30):
            xx, zz = int(x + math.sin(a) * r), int(z + math.cos(a) * r)
            if not (0 <= zz < idx.shape[0] and 0 <= xx < idx.shape[1]) or idx[zz, xx] != k or g[zz, xx, 3] == 0:
                break
            run = r
        if run > best:
            best, look = run, a
    wx, wz = ox + x + 0.5, oz + z + 0.5
    out[name] = {"x": wx, "z": wz, "y": round(height(wx, wz), 3), "look": look, "yaw": look + math.pi, "depth_m": float(d.max()), "run_m": best}
print(json.dumps(out, indent=1))
