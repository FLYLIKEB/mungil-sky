# python3 tools/ref/combat-compare.py <combat-record dir> <godot track.json> [until_s]
# Original (combat-record.cjs trace.json) vs game/soljae.gd --track: walker, camera
# and the island's foe, tick by tick. Godot row i is the state after frame i+1.
import json, sys
o = json.load(open(sys.argv[1] + '/trace.json')); g = json.load(open(sys.argv[2]))
until = float(sys.argv[3]) if len(sys.argv) > 3 else 1e9
n = min(len(g), len(o) - 1)
worst = {'p': 0, 'cam': 0, 'foe': 0}; first = None; woke = None; last = 0
for i in range(n):
    a, r = o[i + 1], g[i]
    if a['t'] > until: break
    f = a['foe']
    d = {'p': max(abs(a['p'][k] - r[c]) for k, c in (('x', 1), ('y', 2), ('z', 3))),
         'cam': max(abs(a['cam'][k] - r[c]) for k, c in (('x', 4), ('y', 5), ('z', 6))),
         'foe': max(abs(f['x'] - r[9]), abs(f['z'] - r[10]), abs(f['hp'] - r[11]), abs(f.get('wind', 0) - r[12]))}
    for k in d: worst[k] = max(worst[k], d[k])
    if first is None and (d['p'] > 1e-3 or d['cam'] > 1e-3 or d['foe'] > 1e-3 or bool(f.get('active')) != bool(r[13])):
        first = {'tick': i + 1, 't': a['t'], **{k: round(v, 6) for k, v in d.items()}}
    if woke is None and f.get('active'): woke = a['t']
    last = i + 1
print(json.dumps({'ticks': last, 'woke_s': woke, 'first_over_1e-3': first, 'max_m': worst}))
