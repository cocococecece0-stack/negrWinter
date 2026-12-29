#!/bin/bash
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dest="$(cd "$here/../../assets/interior_world" && pwd)"
mkdir -p "$2"
out="$(cd "$2" && pwd)"
cd "$1"
test "$(git rev-parse HEAD)" = 307e420fb37884ae3ef08ab542462d673dfc3b7a
bash tools/blender/cloud.sh run "$here/build.py" -- "$out"
for tier in mobile pc mobile_far; do
    bash tools/blender/cloud.sh run "$here/../../.agents/skills/negrwinter-image-to-3d/scripts/validate.py" -- \
        --blend "$out/$tier.blend" --collections LOW --require-uv --budget-tris 25000 --out "$out/$tier.validate.json"
    python3 -c 'import json,sys; report=json.load(open(sys.argv[1]))["summary"]; print(report); assert 0<report["tris_by_lod"]["0"]<=25000 and not report["fail"] and not report["warn"]' "$out/$tier.validate.json"
    bash tools/blender/cloud.sh export "$out/$tier.blend" "$out/$tier.glb" --profile "$tier" --ratio 1.0
    cp "$out/$tier.glb" "$dest/"
done
