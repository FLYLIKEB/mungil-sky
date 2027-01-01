#!/bin/sh
# Tripo GLB -> hero_tripo.glb/.blend. Usage: run.sh <tripo.glb> <work dir> <body0.json> <body1.json>
# body*.json: hero_face_shots.gd --dump=<file> --outfit=0 (today) / --outfit=1 (hand-made outfit on).
set -e
BL=${BLENDER:-/Users/jwp/Applications/Blender.app/Contents/MacOS/Blender}
HERE=$(cd "$(dirname "$0")" && pwd)
W=$2; mkdir -p "$W"
[ -f "$W/t.npz" ] || "$BL" -b --factory-startup --python "$HERE/tripo_reduce.py" -- "$1" "$W"
python3 "$HERE/labels.py" "$W/t.npz" "$W/lab.npy"
"$BL" -b --factory-startup --python "$HERE/split_parts.py" -- "$W/t.npz" "$W/lab.npy" "$W/parts_src.npz"
python3 "$HERE/fit.py" "$W/parts_src.npz" "$3" "$4" "$W/fit.npz" "$W"
"$BL" -b --factory-startup --python "$HERE/export_glb.py" -- "$W/fit.npz" "$W/hero_tripo"
