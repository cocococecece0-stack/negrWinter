#!/usr/bin/env bash
# Stage Blender output outside the checkout. Keep project importer paths and UIDs.
set -euo pipefail
cd "$(dirname "$0")"/../../..
root=$PWD
q=tools/qa/world_detail_v4
dst=assets/props/world_detail_v4
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/$dst" "$tmp/tools/architecture_identity" "$tmp/assets/architecture_identity" "$dst"
cp tools/architecture_identity/build.py "$tmp/tools/architecture_identity/"
sed '/run\/main_scene/d' project.godot >"$tmp/project.godot"
if (($#==0)); then set -- winter exchange lock tower wayside contact frontage restoration; fi
for group; do
    src="v4_$group"
    cat tools/urban_final/forge/common.py "$q/common.py" "$q/$group.py" >"$tmp/tools/architecture_identity/$src.py"
    bash "${BLENDER_CLOUD:?PR46 tools/blender/cloud.sh required}" run "$tmp/tools/architecture_identity/build.py" -- "$src"
    cd "$root"
    mv "$tmp/assets/architecture_identity/$src.glb" "$tmp/$dst/"
    imp="$dst/$src.glb.import"
    if [[ -f "$imp" ]]; then cp "$imp" "$tmp/$imp"; else
        sed -e '/^uid=/d' -e '/^path=/d' -e '/^dest_files=/d' -e '/^source_file=/d' assets/architecture_identity/streetworks.glb.import >"$tmp/$imp"
    fi
done
if [[ ! -e "$dst/letters.png" || "$q/posters.py" -nt "$dst/letters.png" ]]; then
python3 "$q/posters.py" "$tmp/$dst/letters.png"
if test -f "$dst/letters.png.import";then cp "$dst/letters.png.import" "$tmp/$dst/";else
    sed -e '/^uid=/d' -e '/^path/d' -e '/^dest_files=/d' -e '/^source_file=/d' assets/architecture_identity/orders_diff.jpg.import >"$tmp/$dst/letters.png.import"
fi
fi
godot --headless --path "$tmp" --import >"$tmp/import.log" 2>&1
if grep -E 'ERROR:|SCRIPT ERROR' "$tmp/import.log"; then exit 1;fi
cp "$tmp/$dst/"* "$dst/"
if [[ -d .godot/imported ]]; then cp "$tmp/.godot/imported/"* .godot/imported/; fi
