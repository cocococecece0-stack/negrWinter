#!/usr/bin/env bash
# Read the real writer from git. Neither checkout nor user's files are modified.
set -eu
cd "$(git rev-parse --show-toplevel)"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/campaign-legacy-XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/old/native" "$tmp/old/tools/campaign"
cp tools/campaign/{journey,legacy}.gd "$tmp/old/tools/campaign/"
for tag in 92 99; do
    if [[ "$tag" == 92 ]]; then rev=d41a5850714825d03b82502f1ef1884379f2a01f
    else rev=587f600568607740597d1d82ce37dadb12378cb4
    fi
    git show "$rev:native/world_state.gd" > "$tmp/old/native/world_state.gd"
    git show "$rev:project.godot" | sed '/^\[display\]/,$d' > "$tmp/old/project.godot"
    export XDG_DATA_HOME="$tmp/save-$tag"
    args=(--headless --fixed-fps 60 -s res://tools/campaign/legacy.gd -- --touch --story-test "--pr$tag")
    timeout 30 godot --path "$tmp/old" "${args[@]}" --write-fixture
    timeout 90 godot "${args[@]}"
done
