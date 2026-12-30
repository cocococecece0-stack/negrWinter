#!/usr/bin/env bash
# Run in the game tree. The original order exporter is unmodified.
set -euo pipefail
: "${BLENDER_CLOUD:?Set BLENDER_CLOUD to PR46 tools/blender/cloud.sh}"
cd "$(dirname "$0")"/../..
root=$PWD
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
kit=assets/architecture_identity
mkdir -p "$stage/$kit" "$stage/tools/architecture_identity"
cp tools/architecture_identity/build.py "$stage/tools/architecture_identity/"
sed '/run\/main_scene/d' project.godot >"$stage/project.godot"
if (($#==0)); then set -- morozov aurelia xinhai noctis; fi
for city; do
    name="street_$city"
    cat tools/urban_final/forge/{common,"$city"}.py >"$stage/tools/architecture_identity/$name.py"
    bash "$BLENDER_CLOUD" run "$stage/tools/architecture_identity/build.py" -- "$name"
    cd "$root"
    src="$kit/$name.glb.import"
    if [[ -f $src ]]; then cp "$src" "$stage/$src"; else
        # Preserve importer settings but let Godot assign the new asset UID.
        sed -e '/^uid=/d' -e '/^path=/d' -e '/^dest_files=/d' -e '/^source_file=/d' \
            -e 's/^meshes\/generate_lods=.*/meshes\/generate_lods=false/' "$kit/streetworks.glb.import" >"$stage/$src"
    fi
done
godot --headless --path "$stage" --import
for city; do
    name="street_$city"
    test -s "$stage/$kit/$name.glb"
    grep -q '^uid=' "$stage/$kit/$name.glb.import"
    cp "$stage/$kit/$name.glb"{,.import} "$kit/"
    if [[ -d .godot/imported ]]; then
        cp "$stage"/.godot/imported/"$name".glb-* .godot/imported/
    fi
done
# The complete checkout can then be imported normally by editor or CI.
