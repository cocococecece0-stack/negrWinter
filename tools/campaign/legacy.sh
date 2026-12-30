#!/usr/bin/env bash
# Read the real writer from git. Neither checkout nor user's files are modified.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/campaign-legacy-XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/old/native" "$tmp/old/tools/campaign"
cp tools/campaign/{journey,legacy}.gd "$tmp/old/tools/campaign/"
check() {
    local proof="$1"
    shift
    "$@" 2>&1 | tee "$tmp/result.log"
    grep -Fq "$proof" "$tmp/result.log"
    ! grep -Ei 'ERROR:|SCRIPT ERROR|still in use|leaked at exit' "$tmp/result.log" || exit 1
}
for tag in 92 99; do
    if [[ "$tag" == 92 ]]; then rev=d41a5850714825d03b82502f1ef1884379f2a01f
    else rev=587f600568607740597d1d82ce37dadb12378cb4
    fi
    git show "$rev:native/world_state.gd" > "$tmp/old/native/world_state.gd"
    git show "$rev:project.godot" | sed '/^\[display\]/,$d' > "$tmp/old/project.godot"
    export XDG_DATA_HOME="$tmp/save-$tag"
    args=(--headless --fixed-fps 60 -s res://tools/campaign/legacy.gd -- --touch --story-test "--pr$tag")
    check "WROTE PR$tag" timeout 30 godot --path "$tmp/old" "${args[@]}" --write-fixture
    check "PASS PR$tag preserved" timeout 90 godot "${args[@]}"
done

# Produce a genuine old journal by completing the unmodified parent through
# its main scene. PR92/99 above are serializer fixtures only.
rev=0d1f5cd623a85e6f2dbc17aa0c35ae611339539b
git diff --quiet "$rev" -- assets || { echo "PR102 requires its matching assets"; exit 1; }
mkdir -p "$tmp/story/.godot"
git archive "$rev" native project.godot tools/campaign | tar -C "$tmp/story" -x
ln -s "$PWD/assets" "$tmp/story/assets"
ln -s "$PWD/.godot/imported" "$tmp/story/.godot/imported"
cp .godot/uid_cache.bin "$tmp/story/.godot/"
export XDG_DATA_HOME="$tmp/save-102"
args=(--headless --rendering-method mobile --fixed-fps 30)
check 'PASS main.tscn chorus' timeout 180 godot --path "$tmp/story" "${args[@]}" -s res://tools/campaign/journey.gd -- --touch --story-test --hz30 --together
check 'PASS PR102 original journal' timeout 90 godot "${args[@]}" -s res://tools/campaign/legacy.gd -- --touch --story-test --hz30 --pr102
