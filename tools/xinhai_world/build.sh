#!/usr/bin/env bash
# Pass an absolute PR #46 checkout, a scratch directory and one or more families.
set -euo pipefail
cloud="$(realpath "$1")/tools/blender/cloud.sh"
scratch="$(realpath -m "$2")"
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/../../assets/xinhai_world"
shift 2
mkdir -p "$scratch" "$out"
for family in "${@:-lanterns}"; do
  for p in mobile pc mobile_far; do
    stem="${family}_$p"
    bash "$cloud" run "$here/workshop.py" -- "$family" "$p" "$scratch/$stem.blend"
    # Profiles already have independent loops and detail geometry.
    bash "$cloud" export "$scratch/$stem.blend" "$scratch/$stem.glb" --profile "$p" --ratio 1
    cp "$scratch/$stem.glb" "$out/"
  done
done
