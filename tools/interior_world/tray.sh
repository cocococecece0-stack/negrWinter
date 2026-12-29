#!/bin/bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dest="$(cd "$here/../../assets/interior_world" && pwd)"
mkdir -p "$2"
out="$(cd "$2" && pwd)"
cd "$1"
test "$(git rev-parse HEAD)" = 307e420fb37884ae3ef08ab542462d673dfc3b7a
test -s "$out/models.json" || curl -fsSL 'https://api.polyhaven.com/assets?t=models' -o "$out/models.json"
for id in croissant binder_notebook vintage_hand_drill seadogs_compass; do
    test -s "$out/$id.files" || curl -fsSL "https://api.polyhaven.com/files/$id" -o "$out/$id.files"
done
python3 "$here/samples.py" "$out"
bash tools/blender/cloud.sh run "$here/samples.py" -- "$out"
for tier in mobile pc mobile_far; do
    stem="$out/tray_$tier"
    bash tools/blender/cloud.sh run "$here/../../.agents/skills/negrwinter-image-to-3d/scripts/validate.py" -- \
        --blend "$stem.blend" --collections LOW --require-uv --budget-tris 25000 --out "$stem.validate.json"
    python3 -c 'import json,sys; report=json.load(open(sys.argv[1]))["summary"]; print(report); assert 0<report["tris_by_lod"]["0"]<=25000 and not report["fail"] and not report["warn"]' "$stem.validate.json"
    bash tools/blender/cloud.sh export "$stem.blend" "$stem.glb" --profile "$tier" --ratio 1.0
    cp "$stem.glb" "$dest/"
done
