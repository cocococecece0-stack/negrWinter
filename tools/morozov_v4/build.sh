#!/bin/bash
# bash tools/morozov_v4/build.sh /absolute/PR46 /absolute/scratch
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
assets="$(cd "$here/../../assets" && pwd)"
mkdir -p "$2" "$assets/morozov_v4"
out="$(cd "$2" && pwd)"
cd "$1"
test "$(git rev-parse HEAD)" = 307e420fb37884ae3ef08ab542462d673dfc3b7a
bash tools/blender/cloud.sh run "$here/fleet.py" -- "$out"
for tier in mobile pc mobile_far; do
    for group in LOW ESTATE; do
        bash tools/blender/cloud.sh run "$here/../../.agents/skills/negrwinter-image-to-3d/scripts/validate.py" -- \
            --blend "$out/$tier.blend" --collections "$group" --require-uv --budget-tris 25000 --out "$out/$tier.$group.json"
        python3 -c 'import json,sys; report=json.load(open(sys.argv[1]))["summary"]; assert 0<report["tris_by_lod"]["0"]<=25000 and not report["fail"] and not report["warn"]' "$out/$tier.$group.json"
    done
    bash tools/blender/cloud.sh export "$out/$tier.blend" "$out/$tier.glb" --profile "$tier" --ratio 1.0
done
python3 "$here/../morozov_props/obj.py" "$out" "$assets/morozov_props"
if [[ ! -s "$out/AO.png" || ! -s "$out/NORMAL.png" ]]; then
    bash tools/blender/cloud.sh run "$here/press.py" -- "$out"
fi
cp "$out/NORMAL.png" "$assets/morozov_v4/louvres_gl.png"
convert "$out/AO.png" -channel R -separate "$out/occlusion.png"
convert "$assets/architecture/blue_metal_plate_arm_1k.jpg" -resize 512x512 -separate "$out/metal%d.png"
convert "$out/occlusion.png" "$out/metal1.png" "$out/metal2.png" -set colorspace sRGB -combine -strip "$assets/morozov_v4/louvres_orm.png"
