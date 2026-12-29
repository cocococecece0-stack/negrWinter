#!/usr/bin/env bash
# Convert only the packed cabin atlas. Recessed badge and nameplate UV islands
# are neutralized on all channels; the original plate texture is never used.
set -euo pipefail
d=vehicles/vehicle.mercedes.coupe_2020/Materials/Textures
out=${1:?target directory}
for code in d n ormh; do
  case "$code" in
    d)    filename=liner; paint='#343437';;
    n)    filename=liner_gl; paint='#8080ff';;
    ormh) filename=liner_orm; paint='#f59d21';;
  esac
  convert "$d/M_Interior_$code.png" -alpha off -fill "$paint" \
    -draw 'rectangle 1573,256 1673,384 rectangle 41,1524 189,1610' \
    -filter Lanczos -resize 1024x1024 -strip "PNG24:$out/$filename.png"
done
