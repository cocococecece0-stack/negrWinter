#!/usr/bin/env bash
# Run from an imported checkout. Never apply the patch to the caller's tree.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
test -d "$root/.godot/imported"
sandbox=$(mktemp -d)
trap 'rm -rf -- "$sandbox"' EXIT
cd "$sandbox"
cp -a "$root/native" "$root/scripts" "$root/project.godot" .
for name in .godot tools assets; do ln -s "$root/$name" "$name"; done
git apply --check "$root/docs/handoff/assets_v4/coach.patch"
git apply "$root/docs/handoff/assets_v4/coach.patch"
src=tools/asset_quality_v4
export XDG_DATA_HOME="$sandbox/profile"
# The production test opens spec.root directly. Change only its data path
# in a private copy so both tiers are tested against the actual candidates.
sed 's#spec.root+tier#"res://assets/vehicles/hero_v4/"+spec.key+"/"+tier#' tools/mobility/glazing.gd >glass.gd
runner() {
    local file=$1
    shift
    local log="$sandbox/$(basename "$file").log"
    timeout 150 godot --headless --rendering-method "$method" --fixed-fps 60 --script "$file" -- "$@" 2>&1 | tee "$log"
    if grep -Eq 'SCRIPT ERROR|^ERROR:' "$log"; then exit 1; fi
}
if [[ ${1:-} == studio ]]; then
    shift
    godot --rendering-method "${V4_RENDERER:-mobile}" "$src/studio.tscn" -- "$@"
    exit 0
fi
method=mobile
runner "$src/inspect.gd" --touch
runner "$src/poses.gd" --touch
runner "$src/mechanics.gd" --touch
runner glass.gd --touch
for method in mobile forward_plus; do
    flags=(--touch --tier=mobile)
    if [[ $method == forward_plus ]]; then flags=(--tier=pc); fi
    for file in "$src/smoke.gd" tools/mobility/cabin.gd tools/mobility/garage.gd; do
        export XDG_DATA_HOME="$sandbox/$method-$(basename "$file")"
        runner "$file" "${flags[@]}"
    done
done
