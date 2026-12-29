#!/usr/bin/env bash
# From the checkout root after a successful import. No signing or publishing.
set -euo pipefail
godot --version | grep '^4\.7\.2\.stable\.'
mkdir -p build/{qa,packages}
touch build/.gdignore
out=$(mktemp -d "$PWD/build/export.XXXXXX")
export_target() {
  local name=$1 dest=$2 log=build/qa/export-$1.log
  mkdir "$out/$name"
  timeout -k 5 600 godot --headless --export-release "$name" "$out/$name/$dest" >"$log" 2>&1
  if grep -Ei '^(SCRIPT ERROR|ERROR|SHADER ERROR)|compile error' "$log"; then exit 1; fi
  local opts=()
  if [[ $name == iOS ]]; then opts+=(--ios); fi
  mapfile -d '' -t packs < <(find "$out/$name" -name '*.pck' -print0)
  [[ ${#packs[@]} == 1 ]]
  python3 tools/release/package.py "${packs[0]}" "${opts[@]}"
  cp assets/CREDITS.txt "$out/$name/"
  cp docs/release/INSTALL.md "$out/$name/"
  (cd "$out" && zip -qr "$OLDPWD/build/packages/$name.zip" "$name")
  unzip -tq "build/packages/$name.zip"
}
export_target Linux negrWinter.x86_64
for mode in pc touch; do
  log="$PWD/build/qa/binary-$mode.log"
  (cd "$out/Linux" && XDG_DATA_HOME="$(mktemp -d)" timeout 100 ./negrWinter.x86_64 --headless --max-fps 60 --quit-after 480 -- --"$mode" --smoke) >"$log" 2>&1
  grep -Fxq "WINTER PASS" "$log"
  if grep -Ei '^(SCRIPT ERROR|ERROR|SHADER ERROR)|leaked|still in use' "$log"; then exit 1; fi
done
export_target Windows negrWinter.exe
export_target macOS negrWinter.app
export_target iOS negrWinter.ipa
(cd build/packages && sha256sum ./*.zip >SHA256SUMS && sha256sum -c SHA256SUMS)
