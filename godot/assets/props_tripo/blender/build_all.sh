#!/bin/sh
# Rebuild every prop from its Tripo glb (../tripo/) into ../blender/<name>/ and ../files/assets/ (the patch's copies).
#   sh build_all.sh [name ...]      (Blender runs one at a time through run-slot.sh)
set -e
cd "$(dirname "$0")/.."
BL=/Users/jwp/Applications/Blender.app/Contents/MacOS/Blender
S=/Users/jwp/.orca/bots/bot/skills/mungil-polish-loop/run-slot.sh
R="$S $BL -b --python scripts/refine.py --"
ALL="$*"
one() { [ -z "$ALL" ] || echo " $ALL " | grep -q " $1 "; }
mkdir -p files/assets/props_tripo files/assets/tea_tools
if one stone_lantern; then mkdir -p blender/stone_lantern
  $R tripo/stone_lantern.glb blender/stone_lantern/prop_stone_lantern.glb --name stone_lantern --height 1.32 --tris 6000 --lum 0.42 --sat 0.75 --warm 0.8 --flat 6 --olive 0.8 --dark 0.49 0.66 0.75 --bands 3 --smooth 30 --preview blender/stone_lantern/preview.png | grep RESULT
  cp blender/stone_lantern/prop_stone_lantern.glb files/assets/props_tripo/; fi
if one hearth_kama; then mkdir -p blender/hearth_kama
  $R tripo/hearth_kama.glb blender/hearth_kama/prop_hearth_kama.glb --name hearth_kama --height 0.62 --tris 2600 --lum 0.11 --sat 0.2 --warm -0.2 --flat 4 --remesh 0.01 --relax 8 --smooth 50 --tex 64 --preview blender/hearth_kama/preview.png | grep RESULT
  $S $BL -b --python scripts/gotoku.py -- blender/hearth_kama/prop_gotoku.glb --kama blender/hearth_kama/prop_hearth_kama.glb --lift 0.45 | grep -E "GOTOKU|Error"
  cp blender/hearth_kama/prop_hearth_kama.glb blender/hearth_kama/prop_gotoku.glb files/assets/props_tripo/; fi
if one brazier; then mkdir -p blender/brazier
  $R tripo/brazier.glb blender/brazier/prop_brazier.glb --name brazier --height 0.30 --tris 2400 --lum 0.42 --flat 3 --rotz -90 --remesh 0.006 --relax 4 --smooth 50 --preview blender/brazier/preview.png | grep RESULT
  cp blender/brazier/prop_brazier.glb files/assets/tea_tools/tool_brazier.glb; fi
if one iron_kettle; then mkdir -p blender/iron_kettle
  $R tripo/iron_kettle.glb blender/iron_kettle/prop_iron_kettle.glb --name iron_kettle --height 0.16 --tris 2400 --lum 0.22 --sat 0.5 --flat 6 --bands 3 --remesh 0.012 --relax 12 --smooth 32 --tex 48 --preview blender/iron_kettle/preview.png | grep RESULT
  $S $BL -b --python scripts/kettle_finish.py -- blender/iron_kettle/prop_iron_kettle.blend blender/iron_kettle/tool_kettle.glb --preview blender/iron_kettle/preview-bail.png | grep -E "KETTLE|BAIL"
  cp blender/iron_kettle/tool_kettle.glb files/assets/tea_tools/tool_kettle.glb; fi
if one bucket; then mkdir -p blender/bucket
  $R tripo/bucket.glb blender/bucket/prop_bucket.glb --name bucket --height 0.35 --tris 2800 --lum 0.36 --sat 1.25 --warm 0.9 --flat 2 --preview blender/bucket/preview.png | grep RESULT
  $S $BL -b --python scripts/bucket_finish.py -- blender/bucket/prop_bucket.blend blender/bucket/tool_bucket.glb | grep BUCKET
  cp blender/bucket/tool_bucket.glb files/assets/tea_tools/tool_bucket.glb; fi
if one lantern_post; then mkdir -p blender/lantern_post
  $S $BL -b --python scripts/lantern_post.py -- blender/lantern_post/prop_lantern_post.glb --preview blender/lantern_post/preview.png | grep -E "POST|Error"
  cp blender/lantern_post/prop_lantern_post.glb files/assets/props_tripo/; fi
echo built
