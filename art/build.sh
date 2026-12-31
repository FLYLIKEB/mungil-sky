#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
blender="${BLENDER:-$HOME/Applications/Blender.app/Contents/MacOS/Blender}"
"$blender" -b --factory-startup art/Soljae.blend -t 2 --python-exit-code 1 -P art/export.py
"$blender" -b --factory-startup -t 2 --python-exit-code 1 -P art/greeting/convert.py
MUNGIL_OUTPUT=Mungil-Tea.html node build.cjs
tmp=$(mktemp ./v2-captures/soljae.XXXXXX)
cp Mungil-Tea.html "$tmp"
chmod 644 "$tmp"
mv "$tmp" Mungil-Preview.html
