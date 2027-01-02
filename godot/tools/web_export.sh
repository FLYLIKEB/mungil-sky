#!/bin/bash
# Web export into a served folder without ever showing a half-written build.
#   tools/web_export.sh [live dir] [--full]
# First run (or --full): engine files mungil-eHHMMSS.js/.wasm/... + pck. Later runs: only a
# new pck (mungil-<stamp>.pck); index.html is rewritten last, by rename.
# A headless smoke load must pass (no SCRIPT ERROR) or the live folder is left alone.
set -euo pipefail
cd "$(dirname "$0")/.."
LIVE="${1:-/Users/jwp/Developer-Previews/mungil-godot/live}"
FULL="${2:-}"
STAMP="$(date +%H%M%S)"
LOCK=/tmp/mg-web-export.lock
mkdir "$LOCK" 2>/dev/null || { echo "another export is running ($LOCK)"; exit 1; }
BUILD="$(mktemp -d /tmp/mg-web-build.XXXXXX)"
trap 'rm -rf "$BUILD" "$LOCK"' EXIT
date +%H:%M > build_stamp.txt
# actor-studio: the 인물관's saved corrections (studio-data/actors, read only) into the build as data/actors/fix. The game
# next to the studio server reads them live anyway; this copy is for a build away from it (web/ on :8000, the mac app).
ACT="$(dirname "$LIVE")/studio-data/actors"
rm -rf data/actors/fix
if ls "$ACT"/*.json >/dev/null 2>&1; then mkdir -p data/actors/fix && cp "$ACT"/*.json data/actors/fix/; fi
log() { echo "[$(date +%H:%M:%S)] $*"; }

# 1. smoke: the game scene loads and runs a few frames without script errors.
if ! timeout 600 godot --headless --path . --import >/dev/null 2>&1; then log "import failed"; exit 1; fi
SMOKE="$(timeout 300 godot --headless --path . res://game/soljae.tscn --quit-after 30 2>&1 || true)"
if echo "$SMOKE" | grep -q "SCRIPT ERROR\|Parse Error\|Failed to load"; then
  log "smoke failed, live kept"; echo "$SMOKE" | grep -m5 "ERROR"; exit 1
fi

mkdir -p "$LIVE"
# Engine files get a versioned name (mungil-eHHMMSS.*) because the server caches
# everything except index.html for a day; .engine records the current name.
if [ "$FULL" = "--full" ] || [ ! -f "$LIVE/.engine" ]; then
  timeout 600 godot --headless --path . --export-release "Web" "$BUILD/mungil.html" >"$BUILD/export.log" 2>&1 || { log "export failed"; tail -5 "$BUILD/export.log"; exit 1; }
  ENG="mungil-e$STAMP"
  for f in "$BUILD"/mungil.*; do
    ext="${f#$BUILD/mungil.}"
    case "$ext" in html|pck) ;; *) cp "$f" "$LIVE/.tmp.$ENG.$ext" && mv "$LIVE/.tmp.$ENG.$ext" "$LIVE/$ENG.$ext";; esac
  done
  cp "$BUILD/mungil.html" "$LIVE/.shell.html"
  echo "$ENG" > "$LIVE/.engine"
else
  timeout 600 godot --headless --path . --export-pack "Web" "$BUILD/mungil.pck" >"$BUILD/export.log" 2>&1 || { log "pack failed"; tail -5 "$BUILD/export.log"; exit 1; }
fi
PCK="mungil-$STAMP.pck"
cp "$BUILD/mungil.pck" "$LIVE/.tmp.$PCK" && mv "$LIVE/.tmp.$PCK" "$LIVE/$PCK"
SIZE=$(stat -f %z "$LIVE/$PCK")
# index.html = the engine shell pointing at this pck.
python3 - "$LIVE" "$PCK" "$SIZE" "$(cat "$LIVE/.engine")" <<'PY'
import re, sys
live, pck, size, eng = sys.argv[1:5]
h = open(live + '/.shell.html').read()
h = re.sub(r'"mungil\.pck":\d+', '"%s":%s' % (pck, size), h)
h = h.replace('"executable":"mungil"', '"executable":"%s","mainPack":"%s"' % (eng, pck), 1)
h = h.replace('"mungil.wasm":', '"%s.wasm":' % eng)
h = h.replace('src="mungil.js"', 'src="%s.js"' % eng)
open(live + '/.tmp.index.html', 'w').write(h)
PY
mv "$LIVE/.tmp.index.html" "$LIVE/index.html"
# drop engine files of other versions, and keep the current and previous pck.
for f in "$LIVE"/mungil.* "$LIVE"/mungil-e*.*; do case "$f" in "$LIVE/$(cat "$LIVE/.engine")".*|"$LIVE"/mungil.*.png|"$LIVE"/mungil.png) ;; *) [ -e "$f" ] && rm -f "$f";; esac; done
ls -t "$LIVE"/mungil-*.pck 2>/dev/null | tail -n +3 | xargs rm -f
log "live updated: $PCK ($(cat build_stamp.txt))"
# studio 도감 (bundles/studio-gallery): every person, animal and fish of this build, pictured for studio.html.
# In the background once the game is live (the export returns at once); skipped when its inputs are unchanged,
# and a run still going keeps the next one out. Log: /tmp/mg-gallery.log. A failure keeps the old pictures.
find /tmp/mg-gallery.lock -maxdepth 0 -mmin +20 -exec rm -rf {} + 2>/dev/null || true  # a killed run's lock
if mkdir /tmp/mg-gallery.lock 2>/dev/null; then
  nohup bash -c 'bash tools/gallery.sh "$1"; rm -rf /tmp/mg-gallery.lock' _ "$LIVE" > /tmp/mg-gallery.log 2>&1 &
  log "gallery: in the background (/tmp/mg-gallery.log)"
else log "gallery: a run is still going, skipped"; fi
