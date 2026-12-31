#!/bin/bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$(realpath -m "${1:?outside-project output dir}")
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
for sha in 7ec51e745f0c3b53ff49ab455470ae35d787bffb 4e71056810fe7dc51cf7273a1d3f9ab85b13d307; do
  mkdir "$tmp/$sha"
  git archive "$sha" native project.godot assets/pbr_library/catalog.gd | tar -xC "$tmp/$sha"
  cp "$here/seams.gd" "$tmp/$sha"
  flags=()
  if [[ $sha == 4e71* ]]; then flags=(--stitched); fi
  log="$out/${sha:0:8}.log"
  XDG_DATA_HOME="$tmp/data" timeout 60 "${GODOT:-godot}" --headless --path "$tmp/$sha" --script seams.gd -- "${flags[@]}" >"$log" 2>&1
  grep -E 'EDGE_TOTAL|PASS terrain' "$log"
  ! grep -E 'ERROR:|SCRIPT ERROR' "$log" || exit 1
  grep -q 'PASS terrain samples' "$log"
done
