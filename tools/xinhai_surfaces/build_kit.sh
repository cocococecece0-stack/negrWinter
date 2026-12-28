#!/usr/bin/env bash
# Run from the game checkout. Keep all GLBs and image outputs outside it.
set -euo pipefail
author="$(cd "${1:?Blender PR46 worktree}" && pwd)"
out="${2:?new external output directory}"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
test "$(git -C "$author" rev-parse HEAD)" = 307e420fb37884ae3ef08ab542462d673dfc3b7a
mkdir -p "$out"
out="$(cd "$out" && pwd)"
if [[ -n "$(ls -A "$out")" ]]; then
    echo "Use an empty output directory" >&2
    exit 2
fi
cloud="$author/tools/blender/cloud.sh"
mkdir "$out/godot"
for profile in pc mobile mobile_far; do
    bash "$cloud" run "$here/blender_kit.py" -- "$out/$profile" --profile "$profile"
    # Three distinct topologies with their own bakes. Automatic decimation
    # after packing UV charts breaks the thin ribs and the narrow UV islands.
    bash "$cloud" export "$out/$profile/QuayDatum.blend" "$out/godot/$profile.glb" \
      --profile "$profile" --ratio 1
done
python3 "$here/verify_kit.py" "$out/godot"
cp "$here/kit_check.gd" "$out/godot"
cat > "$out/godot/project.godot" <<'PROJECT'
config_version=5
[application]
config/name="Xinhai materials"
[rendering]
renderer/rendering_method="mobile"
textures/vram_compression/import_etc2_astc=true
PROJECT
godot --headless --path "$out/godot" --editor --import --quit
godot --headless --path "$out/godot" --script res://kit_check.gd | tee "$out/check.log"
grep -q 'PASS: Xinhai GLB imports' "$out/check.log"
