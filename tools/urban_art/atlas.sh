#!/bin/bash
# Input is the verified 1K source tree listed in SOURCES.json.
set -eu
root=$1
out=$2
for channel in diff nor_gl arm; do
 paths=()
 for slot in painted_wooden_bench outdoor_table_chair_set_01:table outdoor_table_chair_set_01:chair planter_box_01 fire_hydrant metal_grate_rusty; do
  paths+=("$root/${slot%:*}/textures/${slot/:/_}_${channel}_1k.jpg")
 done
 montage "${paths[@]}" -tile 3x2 -geometry '498x498!+0+0' -background black miff:- |
   convert - -crop 498x498 +repage -virtual-pixel edge -set option:distort:viewport 512x512-7-7 -distort SRT 0 +repage miff:- |
   montage - -tile 3x2 -geometry '+0+0' -depth 8 -quality 97 -sampling-factor 4:4:4 "$out/$channel.jpg"
done
