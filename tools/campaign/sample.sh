#!/usr/bin/env bash
# Use the v3 measurement script on the unmodified native sources at each revision.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
rev=$(git rev-parse --verify "${1:-HEAD}^{commit}")
mkdir -p build/campaign
touch build/.gdignore
work=$(mktemp -d "$PWD/build/campaign/campaign-profile-XXXX")
trap 'python3 -c "import sys,shutil;shutil.rmtree(sys.argv[1])" "$work"' EXIT
git archive "$rev" native project.godot tools/campaign | tar -C "$work" -x
cp tools/campaign/sample.gd "$work/tools/campaign/"
mkdir -p "$work/.godot"
ln -s "$PWD/assets" "$work/assets"
ln -s "$PWD/.godot/imported" "$work/.godot/imported"
cp .godot/uid_cache.bin "$work/.godot/"
export XDG_DATA_HOME=$work/data XDG_CONFIG_HOME=$work/config MALLOC_ARENA_MAX=2
for act in spool reader lantern press; do
    log="build/campaign/${rev:0:8}-$act.log"
    timeout 210 xvfb-run -a godot --path "$work" --rendering-method mobile --fixed-fps 30 --audio-driver Dummy --disable-vsync --disable-render-loop --resolution 480x270 --script tools/campaign/sample.gd -- --touch --story-test --hz30 --draw-live --together --split >"$log" 2>&1 || { tail -20 "$log"; exit 1; }
    if grep -E 'ERROR:|SCRIPT ERROR|SHADER ERROR|Assertion failed|leaked at exit' "$log"; then exit 1; fi
    grep '^LIVE ' "$log"
    grep "^PASS act $act " "$log"
done
