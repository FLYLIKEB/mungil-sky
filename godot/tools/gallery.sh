#!/bin/bash
# studio-gallery: the studio's 도감 pictures for the current build.
#   tools/gallery.sh [live dir]   ->  <live>/gallery/{gallery.json, <id>-body.jpg, <id>-face.jpg}
# Uses the studio's default template (studio-data/templates/_설정.json default) so the ink line, toon and
# 문길's face are as in play. A window run (godot_quiet.sh keeps it off the owner's front window), ~1 min.
# Written into a temp folder first and swapped in, so the studio never sees half a gallery.
set -euo pipefail
cd "$(dirname "$0")/.."
LIVE="${1:-/Users/jwp/Developer-Previews/mungil-godot/live}"
DATA="$(dirname "$LIVE")/studio-data/templates"
QUIET="${GODOT_QUIET:-/Users/jwp/Developer-Previews/mungil-godot/tools/godot_quiet.sh}"
TMP="$(mktemp -d /tmp/mg-gallery.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT
python3 - "$DATA" "$TMP/tune.json" <<'PY'
import json, os, sys
d, out = sys.argv[1:3]
v = {}
try:
    name = json.load(open(os.path.join(d, "_설정.json"))).get("default", "내 기본")
    v = json.load(open(os.path.join(d, name + ".json"))).get("values", {})
except Exception as e:
    print("gallery: no studio template, game defaults (%s)" % e)
v.pop("goto", None)
json.dump(v, open(out, "w"))
PY
# A script error would leave the window open until the timeout: check the script first.
CHECK="$(timeout 120 godot --headless --path . --check-only --script res://tools/gallery_shots.gd 2>&1 || true)"  # no autoloads here: only parse errors count
if echo "$CHECK" | grep -q "Parse Error"; then echo "gallery: script error, live kept"; echo "$CHECK" | grep -m3 "Parse Error"; exit 1; fi
# 지우 is only in a two-player bake of the original (bake.cjs DUO=1, ~25 s, Chrome); without it she shows as missing.
DUO=""
if grep -q 'process.env.DUO' tools/ref/bake.cjs && DUO=1 timeout 300 node tools/ref/bake.cjs play "$TMP/duo" > "$TMP/duo.log" 2>&1; then DUO="--duo=$TMP/duo"; else echo "gallery: no two-player bake, 지우 left empty"; fi
timeout 600 "$QUIET" --path . --resolution 640x640 res://tools/gallery_shots.tscn -- --tune="$TMP/tune.json" --out="$TMP/gallery" $DUO > "$TMP/log" 2>&1 || true
if ! grep -q "GALLERY DONE" "$TMP/log" || grep -q "SCRIPT ERROR" "$TMP/log"; then
  echo "gallery failed, live kept"; grep -m5 "ERROR" "$TMP/log" || tail -5 "$TMP/log"; exit 1
fi
rm -rf "$LIVE/.gallery.old"; mkdir -p "$LIVE"
cp -R "$TMP/gallery" "$LIVE/.gallery.new"
[ -d "$LIVE/gallery" ] && mv "$LIVE/gallery" "$LIVE/.gallery.old"
mv "$LIVE/.gallery.new" "$LIVE/gallery"; rm -rf "$LIVE/.gallery.old"
echo "gallery: $(python3 -c 'import json,sys; print(len(json.load(open(sys.argv[1]))["items"]))' "$LIVE/gallery/gallery.json") entries -> $LIVE/gallery"
