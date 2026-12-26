#!/usr/bin/env bash
set -euo pipefail
[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 ]] || { echo "Linux x86_64 only"; exit 1; }
for c in curl unzip sha256sum install; do command -v "$c" >/dev/null || { echo "Missing $c"; exit 1; }; done
version=4.7.2
url="https://github.com/godotengine/godot-builds/releases/download/${version}-stable/Godot_v${version}-stable"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
curl -fsSL --retry 3 "${url}_linux.x86_64.zip" -o "$tmp/editor.zip"
curl -fsSL --retry 3 "${url}_export_templates.tpz" -o "$tmp/templates.zip"
echo "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  $tmp/editor.zip" | sha256sum -c -
echo "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  $tmp/templates.zip" | sha256sum -c -
unzip -q "$tmp/editor.zip" -d "$tmp"
dest="$HOME/.local/bin"
templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${version}.stable"
mkdir -p "$dest" "$templates"
if [[ -e "$dest/godot" ]]; then echo "Existing $dest/godot preserved; install versioned binary"; fi
install -m 755 "$tmp/Godot_v${version}-stable_linux.x86_64" "$dest/godot-${version}"
if [[ ! -e "$dest/godot" && ! -L "$dest/godot" ]]; then ln -s "godot-${version}" "$dest/godot"; fi
unzip -jn "$tmp/templates.zip" templates/linux_release.x86_64 templates/windows_release_x86_64.exe -d "$templates"
"$dest/godot-${version}" --version
echo "Use $dest/godot-${version}; add $dest to PATH. No Git changes made."
