#!/usr/bin/env bash
# From the checkout root after a successful import. No signing or publishing.
set -euo pipefail
editor=$(command -v "${GODOT:-godot}")
[[ $("$editor" --version) == 4.7.2.stable.official.ed1daf0bf ]]
templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.7.2.stable"
mkdir -p build/{qa,packages}
touch build/.gdignore
sha256sum -c tools/release/sfx.sha256 >build/qa/sfx.log
manifest="$PWD/tools/release/templates.sha256"
(cd "$templates" && sha256sum -c "$manifest") | tee build/qa/templates.log
out=$(mktemp -d "$PWD/build/export.XXXXXX")
trap 'rm -rf -- "$out"' EXIT
mkdir "$out/packages"
git rev-parse HEAD >"$out/packages/REVISION"
export_target() {
  local name=$1 dest=$2 log=build/qa/export-$1.log
  local archive="$out/packages/$name.zip"
  mkdir "$out/$name"
  python3 tools/release/export.py "$name" "$out/$name/$dest" "$templates"
  local opts=()
  if [[ $name == iOS ]]; then opts+=(--ios); fi
  mapfile -d '' -t packs < <(find "$out/$name" -name '*.pck' -print0)
  [[ ${#packs[@]} == 1 ]]
  python3 tools/release/package.py "${packs[0]}" "${opts[@]}" --inventory "$out/packages/$name.pck.txt" 2>&1 | tee -a "$log"
  cp assets/CREDITS.txt docs/release/{INSTALL,CANDIDATE}.md "$out/$name/"
  cp "$out/packages/REVISION" "$out/$name/"
  mkdir "$out/$name/licenses"
  (cd assets && cp --parents transport/{README.md,pacific/NOTICE.md,mobility/SOUND.md} environment_sfx/credits.json animations/LICENSE.txt "$out/$name/licenses/")
  (cd "$out" && zip -q -X -r "$archive" "$name")
  unzip -tq "$archive" >>"$log" 2>&1
  unzip -Z1 "$archive" > "$out/packages/$name.files.txt"
  if grep -Ei '\.(ipa|p12|p8|pem|key|jks|keystore|mobileprovision|provisionprofile|mp3)$|/\.env($|\.)|/\.git/' "$out/packages/$name.files.txt"; then exit 1; fi
  [[ $(stat -c%s "$archive") -le 1610612736 ]]
}
export_target Linux negrWinter.x86_64
unzip -q "$out/packages/Linux.zip" -d "$out/test"
for mode in pc touch; do
  log="$PWD/build/qa/binary-$mode.log"
  home="$out/user-$mode"
  mkdir "$home"
  python3 - "$out/test/Linux" "$mode" "$home" "$log" <<'PYTHON'
import json, os, sys
from pathlib import Path
sys.path.insert(0,'tools/release')
from gate import isolated,run
folder,mode,home,log=sys.argv[1:]
os.chdir(folder)
result=run(['./negrWinter.x86_64','--headless','--max-fps','60','--quit-after','480','--','--'+mode,'--smoke'],
           Path(log),isolated(home),100,'WINTER PASS')
Path(log).with_suffix('.json').write_text(json.dumps(result,indent=2)+'\n')
sys.exit(result['status']!='pass')
PYTHON
  grep -Fxq "WINTER PASS" "$log"
  if grep -Ei '^(SCRIPT ERROR|ERROR|SHADER ERROR)|leaked|still in use' "$log"; then exit 1; fi
done
export_target Windows negrWinter.exe
export_target macOS negrWinter.app
export_target iOS negrWinter.ipa
(cd "$out/packages" && sha256sum ./*.zip ./*.txt REVISION >SHA256SUMS && sha256sum -c SHA256SUMS)
[[ $(du -sb "$out/packages" | cut -f1) -le 4294967296 ]]
cp "$out/packages/SHA256SUMS" build/qa/packages.sha256
(cd "$out/packages" && stat -c '%n %s' ./*.zip) >build/qa/package-sizes.txt
mv "$out/packages/"* build/packages/
echo "PASS four unsigned exports and Linux PC/touch smoke"
