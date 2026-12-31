#!/bin/bash
# Re-export the web build when the project has been quiet for QUIET seconds.
#   start: nohup tools/web_watch.sh >/tmp/mg-web-watch.log 2>&1 &
#   stop:  kill "$(cat /tmp/mg-web-watch.pid)"
# A failed export or smoke check leaves the last good live build in place.
cd "$(dirname "$0")/.."
QUIET="${QUIET:-25}"
MARK=/tmp/mg-web-watch.mark
echo $$ > /tmp/mg-web-watch.pid
[ -f "$MARK" ] || touch "$MARK"
changed() { find . -type f -newer "$MARK" -not -path './.godot/*' -not -name build_stamp.txt -not -name '*.import' -print0 | xargs -0 stat -f %m 2>/dev/null | sort -n | tail -1; }
echo "[$(date +%H:%M:%S)] watching $(pwd), quiet ${QUIET}s, pid $$"
while sleep 5; do
  newest="$(changed)"
  [ -n "$newest" ] || continue
  [ $(( $(date +%s) - newest )) -ge "$QUIET" ] || continue
  touch "$MARK"   # edits made during the build trigger the next one
  echo "[$(date +%H:%M:%S)] change seen, exporting"
  tools/web_export.sh || echo "[$(date +%H:%M:%S)] export failed, previous build kept"
done
