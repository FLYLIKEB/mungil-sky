#!/usr/bin/env python3
"""systems/biomes: draws the first terrain-kind map (biome_map.png, 1 px = 1 m) and a top-down preview.
  python3 tools/biome_map.py [godot dir] [preview.png]
Regions are nearest-seed cells on domain-warped coordinates (wide, ragged, not round blobs).
The owner may repaint biome_map.png by hand with the colours in biomes.json ("map"); this script
is only the first draft. The preview lays the kinds over the ground colour (grass/ground.png)."""
import json, math, sys
import numpy as np
from PIL import Image

root = sys.argv[1] if len(sys.argv) > 1 else "."
cfg = json.load(open(f"{root}/systems/biomes/biomes.json"))
ox, oz = cfg["origin"]
W, H = 180, 245  # the grass map's extent (-100..80, -200..45) at 1 m
# world x, z, kind. 솔재 centre (start, fire, tea) stays as it is.
SEEDS = [
    (2, 2, "none"), (-6, 8, "none"), (36, 0, "none"),
    (-26, 18, "flower"), (-36, 4, "flower"), (-8, -44, "flower"), (48, 12, "flower"), (-14, -30, "flower"),
    (18, -14, "forest"), (10, 22, "forest"), (8, -150, "forest"), (24, -140, "forest"), (-6, -126, "forest"),
    (26, -84, "wheat"), (22, -100, "wheat"), (40, -78, "wheat"), (6, -52, "wheat"), (54, -4, "wheat"),
    (-40, -92, "snow"), (-24, -100, "snow"), (-22, -156, "snow"), (-34, -140, "snow"),
]


def noise(x, z, f, seed):
    # smooth value noise from a few sines (no extra package)
    r = np.random.default_rng(seed)
    out = np.zeros_like(x)
    for _ in range(6):
        a = r.uniform(0, math.pi * 2)
        k = f * r.uniform(0.7, 1.4)
        out += np.sin((x * math.cos(a) + z * math.sin(a)) * k + r.uniform(0, 6.3))
    return out / 6 ** 0.5


zz, xx = np.mgrid[0:H, 0:W].astype(np.float64)
x = ox + xx + 0.5
z = oz + zz + 0.5
wx = x + 14 * noise(x, z, 0.06, 1) + 5 * noise(x, z, 0.19, 2)
wz = z + 14 * noise(x, z, 0.06, 3) + 5 * noise(x, z, 0.19, 4)
kinds = list(cfg["kinds"].keys())
best = np.full(x.shape, 1e9)
idx = np.zeros(x.shape, np.int32)
for sx, sz, k in SEEDS:
    d = (wx - sx) ** 2 + (wz - sz) ** 2
    m = d < best
    best[m] = d[m]
    idx[m] = kinds.index(k)
pal = np.array([[int(cfg["kinds"][k]["map"][i:i + 2], 16) for i in (0, 2, 4)] for k in kinds], np.uint8)
Image.fromarray(pal[idx]).save(f"{root}/systems/biomes/biome_map.png")
print("biome_map.png", W, H, {k: int((idx == i).sum()) for i, k in enumerate(kinds)})

if len(sys.argv) > 2:
    g = np.asarray(Image.open(f"{root}/systems/grass/ground.png").convert("RGB")).astype(np.float64)
    land = g.sum(axis=2) > 10
    g2 = g[::2, ::2][:H, :W] if g.shape[0] >= 2 * H else g  # ground.png is 0.5 m
    land2 = land[::2, ::2][:H, :W]
    col = pal[idx].astype(np.float64)
    view = np.where(land2[..., None], 0.45 * g2 + 0.55 * col, col * 0.22 + 18)
    img = Image.fromarray(view.clip(0, 255).astype(np.uint8)).resize((W * 4, H * 4), Image.NEAREST)
    img.save(sys.argv[2])
    print("preview", sys.argv[2])
