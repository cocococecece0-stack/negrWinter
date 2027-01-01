#!/usr/bin/env bash
# Imported checkout required. No exports or captures. Read-only reference tree optional.
set -euo pipefail
cd "$(dirname "$0")/../../.."
engine=${GODOT:-godot}
"$engine" --version | grep -F '4.7.2.stable.official.ed1daf0bf'
tools=tools/qa/wave7_world
logs=$(mktemp -d "${TMPDIR:-/tmp}/w4-fixture-wave7-XXXXXXXX")
printf 'QA output in %s\n' "$logs"
export XDG_CONFIG_HOME="$logs/config" XDG_CACHE_HOME="${XDG_CACHE_HOME:-$logs/cache}"
unset OUT W4_SHOTS NW_FRAMES NW_LIVING_MEDIA
run() {
    local label=$1 sentinel=$2
    shift 2
    export XDG_DATA_HOME="$logs/$label-profile"
    mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME"
    if ! timeout 1100 "$@" >"$logs/$label.log" 2>&1 ||
       grep -Eq 'ERROR|FAIL|leaked|still in use' "$logs/$label.log" ||
       ! grep -Fq "$sentinel" "$logs/$label.log"; then
        tail -n 30 "$logs/$label.log" >&2
        exit 1
    fi
    grep -F "$sentinel" "$logs/$label.log"
}
headless() {
    local script=$1 label=$2 sentinel=$3 rate=$4
    shift 4
    run "$label" "$sentinel" "$engine" --headless --rendering-method mobile --fixed-fps "$rate" --script "$script" -- --touch --disposable "$@"
}
case "${1:-routes}" in
routes)
    headless "$tools/routes.gd" bindings BOUND_PASS 60 --bindings
    python3 "$tools/maps.py" "$logs/bindings.log" >"$logs/maps.tsv"
    headless tools/qa/wave6_world/census.gd census CENSUS_PASS 60
    headless tools/qa/wave6_world/landing.gd pier LANDING_PASS 60
    for rate in 30 60; do
        opts=()
        if [[ $rate == 30 ]]; then opts+=(--30); fi
        headless tools/qa/world_detail_v4/routes.gd "foot$rate" 'V4_PASS 6' "$rate" "${opts[@]}" north mill pier cafe canal stalls
        headless "$tools/routes.gd" "flight$rate" "STREET_MOTION_PASS $rate" "$rate" "${opts[@]}"
        test "$(grep -c '^FLIGHT ' "$logs/flight$rate.log")" = 6
        headless "$tools/routes.gd" "slips$rate" SLIPS_PASS "$rate" "${opts[@]}" --shore
        headless "$tools/routes.gd" "drive$rate" "ROAD_UI_PASS $rate" "$rate" "${opts[@]}" --drive
    done
    ;;
country)
    headless "$tools/clearance.gd" clearance ROAD_SURVEY_PASS 60
    if [[ -n ${BASE_DIR:-} ]]; then
        run original ROAD_SURVEY_PASS "$engine" --headless --path "$BASE_DIR" --script "$PWD/$tools/clearance.gd" -- --original
        diff <(grep '^STRIP ' "$logs/original.log") <(grep '^STRIP ' "$logs/clearance.log")
    fi
    headless tools/country/network.gd gps 'GRAPH PASS' 60
    headless tools/country/ecosystems.gd roots 'HABITAT PASS' 60
    headless tools/country/bedrock.gd rocks 'BEDROCK LOD' 60
    headless tools/country/continuity.gd rim 'CONTINUITY PASS' 60
    headless tools/country/motorway.gd crossing 'STREAM PASS' 60
    ;;
matrix)
    headless "$tools/measure.gd" mobile 'STREET_RUN count=27 failed=false' 60 --all
    run pc 'STREET_RUN count=27 failed=false' "$engine" --headless --rendering-method forward_plus --fixed-fps 60 --script "$tools/measure.gd" -- --all
    ;;
render|vulkan)
    : "${BASE_DIR:?Absolute path to an imported base checkout required}"
    points=(north-courtyard-east station-side-street relay-long-axis exchange-other-avenue glass-city-panorama quay xinhai-east-bank canal-air m1 m2 r3)
    compare=()
    render=(--rendering-method gl_compatibility)
    if [[ $1 == vulkan ]]; then
        render=(--rendering-method mobile --rendering-driver vulkan)
        points=(north-courtyard-east exchange-other-avenue quay xinhai-east-bank m1)
        compare+=(--mobile)
    fi
    for version in base candidate; do
        path=$PWD
        if [[ $version == base ]]; then path=$BASE_DIR; fi
        run "$version" "STREET_RUN count=${#points[@]} failed=false" xvfb-run -a "$engine" --path "$path" --audio-driver Dummy \
            "${render[@]}" --disable-render-loop --disable-vsync --resolution 480x270 \
            --fixed-fps 60 --script "$PWD/$tools/measure.gd" -- --touch "${points[@]}"
    done
    python3 "$tools/compare.py" "$logs/base.log" "$logs/candidate.log" "${compare[@]}" >"$logs/pairs.tsv"
    ;;
*) echo "Use routes, country, matrix, render or vulkan" >&2; exit 2;;
esac
