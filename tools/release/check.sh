#!/usr/bin/env bash
# Run in a fresh checkout. Full always starts with no Godot directory.
set -euo pipefail
suite=${1:?quick or full}
sha=${2:?exact checkout SHA}
[[ $suite == quick || $suite == full ]]
[[ $sha =~ ^[0-9a-f]{40}$ && $(git rev-parse HEAD) == "$sha" ]]
mkdir -p build/qa
touch build/.gdignore
test ! -e build/qa/steps.tsv
printf 'name\texit\tseconds\tstatus\n' >build/qa/steps.tsv
printf '%s\n' "$sha" >build/qa/REVISION
echo "suite=$suite sha=$sha run=${GITHUB_RUN_ID:-local} attempt=${GITHUB_RUN_ATTEMPT:-1}" | tee build/qa/run.txt
step() {
  local name=$1 marker=$2 log="build/qa/$1.log" begin=$SECONDS code=0 state=PASS
  shift 2
  echo "::group::$name"
  "$@" >"$log" 2>&1 || code=$?
  if (( code != 0 )) || ! grep -Fq -- "$marker" "$log" || grep -Eiq 'SCRIPT ERROR|^ERROR:|SHADER ERROR|^PARSE ERROR:' "$log"; then state=FAIL; fi
  printf '%s\t%d\t%d\t%s\n' "$name" "$code" "$((SECONDS-begin))" "$state" | tee -a build/qa/steps.tsv
  tail -c 2000 "$log"
  echo "::endgroup::"
  [[ $state == PASS ]]
}
negative() {
  local code=0
  printf '%s' '{"version":1,"sector":"morozov_north_004","events":[],"states":{"wall":{"health":[]}}}' >build/invalid.json
  python3 tools/release/gate.py quick --only '^slots$' --out build/qa/negative --fixture build/invalid.json || code=$?
  [[ $code == 1 ]] || return 1
  grep -Fx 'CHECK supplied fixture load false' build/qa/negative/quick/slots.log || return 1
  python3 -c 'import json,sys; row,=json.load(open("build/qa/negative/quick/report.json"))["results"]; sys.exit((row["status"],row["exit"])!=("exit",1))' || return 1
  echo "PASS corrupt input rejected exit=$code"
}
gate=(python3 tools/release/gate.py)
if [[ $suite == full ]]; then
  [[ ! -e .godot ]] || { echo 'Cold import requires an empty checkout' >&2; exit 1; }
  step cold 'import pass 0' "${gate[@]}" import --out build/qa/cold
  test -d .godot/imported
  sha256sum .godot/imported/*.md5 >build/qa/imported.sha256
  test -s build/qa/imported.sha256
  step warm 'import pass 0' "${gate[@]}" import --out build/qa/warm
  sha256sum -c --quiet build/qa/imported.sha256
else
  step revalidate 'import pass 0' "${gate[@]}" import
fi
step references 'OK' python3 -m unittest discover -s tools/release -p test_references.py
step import-policy 'OK' python3 -m unittest discover -s tools/release -p test_iphone_cache.py
step audit 'PASS resource' python3 tools/release/audit.py
step legacy 'PASS historical migrations' python3 tools/release/legacy.py
step negative 'PASS corrupt input rejected' negative
step quick 'slots pass 0' "${gate[@]}" quick
step interruption 'PASS 12 interrupted' python3 tools/release/interruption.py
if [[ $suite == full ]]; then
  step routes 'revisit pass 0' "${gate[@]}" routes
  step full 'revisit pass 0' "${gate[@]}" full
  step soak 'soak pass 0' "${gate[@]}" soak
  step telemetry 'PASS stress' python3 tools/release/stress.py
  step seams 'MEASURE_DONE 9' python3 tools/release/measure.py . build/qa/seams s0 s8 s9 --require-stable
  step packages 'PASS four unsigned exports' bash tools/release/build.sh
  (cd build/packages && sha256sum -c SHA256SUMS)
fi
echo "PASS suite=$suite sha=$sha"
