#!/usr/bin/env bash
# Run from a staged checkout only. CAPTURE=1 explicitly enables a short editor clip.
set -eu
: "${W4_SHOTS:?absolute output directory}"
mkdir -p "$W4_SHOTS"
failed=0
for name in "${@}"; do
    flags=()
    if [[ "$name" = seam ]]; then
        [[ "${CAPTURE:-0}" = 1 ]] || exit 2
        flags=(--write-movie "$W4_SHOTS/seam.avi" --fixed-fps 12)
    fi
    home=$(mktemp -d -t w4-fixture-XXXXXX)
    XDG_DATA_HOME="$home" XDG_CONFIG_HOME="$home" W4_FRAME="$name" timeout -k 5 230 godot --display-driver x11 --rendering-method mobile --rendering-driver vulkan --disable-vsync --resolution 480x270 --audio-driver Dummy "${flags[@]}" --script tools/build_audit/proof.gd -- --touch --release-qa >"$W4_SHOTS/$name.log" 2>&1 || { tail -10 "$W4_SHOTS/$name.log"; failed=1; }
    rm -rf -- "$home"
    if grep -Eq 'ERROR:|SCRIPT ERROR|instances were leaked' "$W4_SHOTS/$name.log" || ! grep -q 'SHOT ' "$W4_SHOTS/$name.log"; then failed=1; fi
    grep 'SHOT ' "$W4_SHOTS/$name.log" || true
done
exit "$failed"
