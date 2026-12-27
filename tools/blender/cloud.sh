#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
CACHE="${NEGR_BLENDER_CACHE:-$HERE/.cache}"
OUT="${NEGR_BLENDER_OUT:-$HERE/out}"
BLENDER_V=5.3.1
BLENDER_ARCHIVE="blender-$BLENDER_V-linux-x64.tar.xz"
BLENDER_SHA=32949925325bb85ee4273ea4c05841aa7abad81c5549c1543409f6824bc182fe
GODOT_V=4.7.2
GODOT_ARCHIVE="Godot_v${GODOT_V}-stable_linux.x86_64.zip"
GODOT_SHA=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
BLENDER="$CACHE/blender-$BLENDER_V-linux-x64/blender"
GODOT="$CACHE/godot-$GODOT_V/godot"
mkdir -p "$CACHE" "$OUT" "$CACHE/downloads" "$CACHE/runtime"
CACHE="$(cd "$CACHE" && pwd)"
OUT="$(cd "$OUT" && pwd)"
BLENDER="$CACHE/blender-$BLENDER_V-linux-x64/blender"
GODOT="$CACHE/godot-$GODOT_V/godot"
export XDG_CACHE_HOME="$CACHE/runtime/cache"
export XDG_CONFIG_HOME="$CACHE/runtime/config"
export XDG_DATA_HOME="$CACHE/runtime/data"
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
download() {
  local url="$1" file="$2" digest="$3"
  if [[ -f "$file" ]] && printf '%s  %s\n' "$digest" "$file" | sha256sum -c --status; then
    echo "Verified cached: $(basename "$file")"
    return
  fi
  rm -f -- "$file.part"
  curl --fail --location --retry 3 --connect-timeout 30 --max-time 900 "$url" -o "$file.part"
  printf '%s  %s\n' "$digest" "$file.part" | sha256sum -c -
  mv -- "$file.part" "$file"
}
install_tools() {
  [[ "$(uname -s):$(uname -m)" == Linux:x86_64 ]] || { echo 'Supported target: Linux x86_64' >&2; return 2; }
  for x in curl tar xz unzip sha256sum python3; do command -v "$x" >/dev/null || { echo "Missing dependency: $x" >&2; return 2; }; done
  if [[ ! -x "$BLENDER" ]]; then
    download "https://download.blender.org/release/Blender5.3/$BLENDER_ARCHIVE" "$CACHE/downloads/$BLENDER_ARCHIVE" "$BLENDER_SHA"
    tar -xJf "$CACHE/downloads/$BLENDER_ARCHIVE" -C "$CACHE"
  fi
  if [[ ! -x "$GODOT" ]]; then
    download "https://github.com/godotengine/godot-builds/releases/download/$GODOT_V-stable/$GODOT_ARCHIVE" "$CACHE/downloads/$GODOT_ARCHIVE" "$GODOT_SHA"
    mkdir -p "$CACHE/godot-$GODOT_V"
    unzip -oq "$CACHE/downloads/$GODOT_ARCHIVE" -d "$CACHE/godot-$GODOT_V"
    mv "$CACHE/godot-$GODOT_V/Godot_v$GODOT_V-stable_linux.x86_64" "$GODOT"
    chmod +x "$GODOT"
  fi
  "$BLENDER" --version | head -n 1
  "$GODOT" --version
}
run_blender() { "$BLENDER" --background --factory-startup --disable-autoexec --python-exit-code 1 --python "$@"; }
doctor() {
  printf 'OS: '; uname -srm
  printf 'Visible CPU cores: '; nproc
  free -h || true
  df -h "$CACHE" "$OUT" || true
  if command -v nvidia-smi >/dev/null; then nvidia-smi -L || true; else echo "No nvidia-smi available"; fi
  if [[ -d /dev/dri ]]; then ls -l /dev/dri; else echo "No /dev/dri GPU device exposed"; fi
  if [[ -x "$BLENDER" ]]; then
    "$BLENDER" --version | head -n 1
    "$BLENDER" -b --factory-startup --disable-autoexec --python-exit-code 1 --python-expr 'import bpy,sys; print("BPY_OK",bpy.app.version_string,sys.version.split()[0]); print("Render engine:",bpy.context.scene.render.engine)'
  else echo "Pinned Blender not installed"; fi
  if [[ -x "$GODOT" ]]; then "$GODOT" --version; else echo "Pinned Godot not installed"; fi
}
smoke() {
  install_tools
  mkdir -p "$OUT/godot"
  run_blender "$HERE/demo.py" -- "$OUT"
  for profile in mobile pc mobile_far; do
    run_blender "$HERE/export_asset.py" -- "$OUT/demo.blend" "$OUT/godot/$profile.glb" --profile "$profile"
  done
  run_blender "$HERE/export_asset.py" -- "$OUT/godot/mobile.glb" "$OUT/roundtrip.glb" --profile pc --ratio 1.0
  python3 "$HERE/verify_glb.py" "$OUT/godot"
  cp "$HERE/godot/project.godot" "$HERE/godot/verify.gd" "$HERE/godot/preview.gd" "$OUT/godot/"
  "$GODOT" --headless --path "$OUT/godot" --editor --import --quit
  "$GODOT" --headless --path "$OUT/godot" --script res://verify.gd
  echo "BLENDER_GODOT_SMOKE_PASS $OUT"
}
case "${1:-smoke}" in
  install) install_tools ;;
  doctor) doctor ;;
  smoke|demo) smoke ;;
  run) shift; [[ $# -ge 1 ]] || exit 2; install_tools; run_blender "$@" ;;
  export) shift; [[ $# -ge 2 ]] || exit 2; install_tools; run_blender "$HERE/export_asset.py" -- "$@" ;;
  preview)
    install_tools
    command -v xvfb-run >/dev/null || { echo "Preview requires xvfb-run and a Mesa driver" >&2; exit 2; }
    test -f "$OUT/godot/mobile.glb"
    export LIBGL_ALWAYS_SOFTWARE=1
    export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-$(find /usr/share/vulkan/icd.d -name 'lvp_icd*.json' -print -quit)}"
    test -s "$VK_ICD_FILENAMES"
    xvfb-run -a "$GODOT" --path "$OUT/godot" --audio-driver Dummy --display-driver x11 --rendering-method mobile --resolution 960x640 --script res://preview.gd
    ;;
  mcp) exec python3 "$HERE/mcp_server.py" ;;
  mcp-test) shift; exec python3 "$HERE/mcp_smoke.py" "$@" ;;
  *) echo "Usage: $0 {install|doctor|smoke|preview|run SCRIPT [-- ARGS]|export INPUT OUTPUT [--profile mobile|pc|mobile_far]|mcp|mcp-test}" >&2; exit 2 ;;
esac
