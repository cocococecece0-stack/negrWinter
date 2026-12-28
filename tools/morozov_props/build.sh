#!/usr/bin/env bash
# Usage: bash tools/morozov_props/build.sh /path/to/PR46 /absolute/work/output
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
infra="$(cd "$1" && pwd)"
mkdir -p "$2"
out="$(cd "$2" && pwd)"
test "$(git -C "$infra" rev-parse HEAD)" = 307e420fb37884ae3ef08ab542462d673dfc3b7a
cd "$infra"
bash tools/blender/cloud.sh run "$here/build.py" -- "$out"
for profile in mobile pc mobile_far; do
    bash tools/blender/cloud.sh export "$out/$profile.blend" "$out/$profile.glb" --profile "$profile" --ratio 1.0
done
python3 "$here/obj.py" "$out" "$here/../../assets/morozov_props"
