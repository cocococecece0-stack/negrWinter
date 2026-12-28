#!/usr/bin/env bash
# Repack source channels without generating diffuse or normals.
set -euo pipefail
out="$(git rev-parse --show-toplevel)/assets/pbr_library"
mkdir -p "$1"
cd "$1"
archive=Snow006_1K-JPG.zip
if [[ ! -f "$archive" ]]; then
    curl -fLSs "https://ambientcg.com/get?file=$archive" -o "$archive"
fi
echo "442ff74e547014523aaa7a4579ba6bf3e61992644e44a8cb539dd430cda1a321  $archive" | sha256sum -c -
unzip -qo "$archive" '*.jpg'
cp Snow006_1K-JPG_Color.jpg "$out/ice_diff_1k.jpg"
cp Snow006_1K-JPG_NormalGL.jpg "$out/ice_nor_gl_1k.jpg"
# Frozen water has zero metallic response. Keep AO and roughness linear.
magick Snow006_1K-JPG_AmbientOcclusion.jpg Snow006_1K-JPG_Roughness.jpg \( Snow006_1K-JPG_Roughness.jpg -evaluate set 0 \) \
    -set colorspace sRGB -combine -depth 8 -strip "PNG24:$out/ice_arm_1k.png"
