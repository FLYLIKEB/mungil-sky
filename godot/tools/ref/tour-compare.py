# python3 tools/ref/tour-compare.py <dir>   (dir has original-<S>.json from
# tour-record.cjs trace.json and godot-<S>.json from soljae --track, S=1280|390)
# Labels per tick, and the window where positions agree within 1 mm.
import json, sys
d = sys.argv[1] if len(sys.argv) > 1 else '.'
for S in ['1280', '390']:
    o = json.load(open(f'{d}/original-{S}.json')); g = json.load(open(f'{d}/godot-{S}.json'))
    n = len(g)
    labels = sum(1 for i, r in enumerate(g) if o[i + 1][4] == r[7])
    pos = [max(abs(o[i + 1][c] - r[c]) for c in (1, 2, 3)) for i, r in enumerate(g)]
    cam = [max(abs(o[i + 1][6 + c] - r[4 + c]) for c in range(3)) for i, r in enumerate(g)]
    first = next((i + 1 for i, x in enumerate(pos) if x > 1e-3), None)
    w = first - 1 if first else n
    print(json.dumps({'size': S, 'ticks': n, 'labels_same': f'{labels}/{n}', 'exact_until_tick': w,
                      'max_pos_diff_m_until': max(pos[:w]), 'max_cam_diff_m_until': max(cam[:w]),
                      'max_pos_diff_m_all': max(pos), 'godot_presses': [(i + 1, r[8]) for i, r in enumerate(g) if r[8]]}))
