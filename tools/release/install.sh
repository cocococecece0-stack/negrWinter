#!/usr/bin/env bash
# GitHub-hosted runner only. Verify upstream archives before unpacking.
set -euo pipefail
base=https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable
out=$(mktemp -d "$RUNNER_TEMP/winter.XXXXXXXX")
cd "$out"
case "$RUNNER_OS" in
  Linux)
    platform=linux.x86_64
    digest=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
    ;;
  macOS)
    platform=macos.universal
    digest=c58a24e31d720be9d62f60cb5627c4e695fb72f21b0cfe1bc9ccaa9a3b3ba63e
    ;;
  *) exit 1 ;;
esac
curl -fsSL --retry 3 --max-time 420 "${base}_$platform.zip" -o editor.zip
echo "$digest  editor.zip" | shasum -a 256 -c -
if [[ $RUNNER_OS == macOS ]]; then
  ditto -xk editor.zip "$out/editor"
  ln -s "$out/editor/Godot.app/Contents/MacOS/Godot" godot
else
  unzip -q editor.zip
  install -m 755 "Godot_v4.7.2-stable_linux.x86_64" godot
fi
echo "$out" >> "$GITHUB_PATH"
./godot --version | grep -Fx 4.7.2.stable.official.ed1daf0bf
if [[ $1 == quick ]]; then exit 0; fi
curl -fsSL --retry 3 --max-time 900 "${base}_export_templates.tpz" -o templates.zip
echo 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  templates.zip' | shasum -a 256 -c -
templates="$out/data/godot/export_templates/4.7.2.stable"
mkdir -p "$templates"
unzip -jq templates.zip templates/{linux_release.x86_64,windows_release_x86_64.exe,ios.zip,macos.zip,version.txt} -d "$templates"
echo "XDG_DATA_HOME=$out/data" >> "$GITHUB_ENV"
cd "$templates"
shasum -a 256 -c "$GITHUB_WORKSPACE/tools/release/templates.sha256"
