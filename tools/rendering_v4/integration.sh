#!/bin/bash
# Run only in a disposable, imported copy with 01e1b7e.patch already applied.
set -euo pipefail
cd -L "$(dirname "$0")/../.."
grep -q 'RenderV4' native/main.gd
grep -q 'RenderV4' native/morozov_destructible_demo.gd
mkdir -p build/rendering_v4
slot=$(mktemp -d "${TMPDIR:-/tmp}/rv4-XXXXXXXX")
trap 'rm -rf -- "$slot"' EXIT
export XDG_DATA_HOME="$slot" XDG_CONFIG_HOME="$slot"
log=build/rendering_v4/continuity.log
timeout -k 5 110 godot --headless --fixed-fps 30 --rendering-method mobile \
  --script tools/rendering_v4/continuity.gd -- --touch 2>&1 | tee "$log"
if grep -E 'ERROR:|Assertion failed|leaked at exit|still in use' "$log"
then exit 1
fi
test "$(grep -c '^FRONT ' "$log")" = 6
grep -q '^CONTINUITY_OK' "$log"
