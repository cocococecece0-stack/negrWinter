#!/usr/bin/env bash
# Pack the original hm08 eye paintings, leaving their UV layout intact.
set -eu
folder="$1/eyes/materials"
montage "$folder"/{brown,grey,green,brownlight}_eye.png -background '#a6a39e' -alpha remove -alpha off -tile 2x2 -geometry '512x512+0+0' -quality 97 assets/people_v4/irises.jpg
