#!/usr/bin/env bash
# Run after import, in the project root. Never reuse a player's profile.
set -euo pipefail
profile=
sandbox=$(mktemp -d)
echo "QA data and logs: $sandbox"

check() {
  local name=$1 marker=$2
  shift 2
  local log="$sandbox/$name.log"
  echo "Checking $name"
  XDG_DATA_HOME="${profile:-$(mktemp -d "$sandbox/data.XXXXXX")}" timeout -k 5 180 "$@" 2>&1 | tee "$log"
  grep -Fq "$marker" "$log"
  if grep -E 'SCRIPT ERROR:|SHADER ERROR:|^ERROR:' "$log"; then exit 1; fi
}

headless=(godot --headless --fixed-fps 60 --script)
for spec in native/tests/test_*.gd; do
  name=${spec##*/}
  case "$name" in
    test_morozov_atlas.gd)
      check "$name" 'PASS:' godot --headless --max-fps 60 --script "$spec" -- --touch --atlas-test ;;
    test_city_art.gd)
      check "$name" 'CITY ART:' "${headless[@]}" "$spec" -- --touch ;;
    *)
      check "$name" 'PASS:' "${headless[@]}" "$spec" -- --touch ;;
  esac
done
check retention 'PASS: retired tiles' "${headless[@]}" tools/four_city_qa/retention.gd -- --touch
check light 'PASS: Noctis geometry' "${headless[@]}" tools/noctis/check_city.gd -- --touch
check film 'pc samples=' "${headless[@]}" tools/aurelia_art/film.gd
for mode in touch pc; do
  check "audit-$mode" 'PASS: all streamed tiles' "${headless[@]}" tools/aurelia_art/audit.gd -- "--$mode"
  check "entry-$mode" 'WINTER PASS' godot --headless --quit-after 420 -- "--$mode" --smoke
done

# The writer must run against the actual #67 serializer, not today's class.
legacy="$sandbox/legacy"
mkdir -p "$legacy/native"
base=9696096cd98c40b00bc033269a9e2faa22e603ac
for path in project.godot native/world_state.gd; do
  git show "$base:$path" > "$legacy/$path"
done
profile=$(mktemp -d "$sandbox/save.XXXXXX")
check write 'PASS: Wrote old' godot --headless --path "$legacy" --script "$PWD/tools/noctis_resume.gd" -- --write-fixture
check resume 'PASS: Noctis old save' "${headless[@]}" tools/noctis_resume.gd -- --touch
