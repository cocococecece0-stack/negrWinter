#!/usr/bin/env bash
# Only the unsigned device workflow invokes this on a clean macOS runner.
set -euo pipefail
[[ $(uname -s) == Darwin && $(git rev-parse HEAD) == "${1:?exact SHA}" ]]
mkdir -p build/qa
touch build/.gdignore
project="$PWD/build/ios"
out="$PWD/build/device"
mkdir "$project" "$out"
git rev-parse HEAD | tee "$out/REVISION" >build/qa/REVISION
{ sw_vers; uname -m; xcodebuild -version; xcrun --sdk iphoneos --show-sdk-version; godot --version; } | tee build/qa/toolchain.txt
grep -Fxq 'Xcode 26.3' build/qa/toolchain.txt
grep -Fxq 'Build version 17C529' build/qa/toolchain.txt
test ! -e .godot && test ! -L .godot || exit 1
if [[ -n ${CACHE_KEY:-} && ${WARM_TRUSTED:-} == true ]]; then
  python3 tools/release/iphone_cache.py run
else
  python3 tools/release/gate.py import
  python3 tools/release/audit.py
fi
templates="$XDG_DATA_HOME/godot/export_templates/4.7.2.stable"
python3 tools/release/export.py iOS "$project/negrWinter.ipa" "$templates"
test ! -e "$project/negrWinter.ipa"
python3 tools/release/package.py "$project/negrWinter.pck" --ios --inventory "$out/iOS.pck.txt"
# No archive, -allowProvisioningUpdates, signing, keychain or developer team.
derived="$RUNNER_TEMP/Device"
log=build/qa/xcode.log
code=0
xcodebuild -project "$project/negrWinter.xcodeproj" -scheme negrWinter -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$derived" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  AD_HOC_CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY='' DEVELOPMENT_TEAM='' \
  PROVISIONING_PROFILE='' PROVISIONING_PROFILE_SPECIFIER='' build >"$log" 2>&1 || code=$?
echo "xcodebuild exit=$code" | tee -a "$log"
[[ $code == 0 ]]
grep -Fq "** BUILD SUCCEEDED **" "$log"
app="$derived/Build/Products/Release-iphoneos/negrWinter.app"
test -x "$app/negrWinter" && test -s "$app/negrWinter.pck"
stage=$(mktemp -d "$RUNNER_TEMP/phone.XXXXXX")
mkdir "$stage/Payload"
ditto --norsrc "$app" "$stage/Payload/negrWinter.app"
cp "$out/REVISION" "$stage/Payload/negrWinter.app/"
ipa="$out/negrWinter-unsigned.ipa"
(cd "$stage" && ditto -c -k --norsrc --keepParent Payload "$ipa")
python3 tools/release/ipa.py "$ipa" "$project/negrWinter.pck" "$out" | tee build/qa/device.log
grep -Fxq 'PASS unsigned iphoneos arm64' build/qa/device.log
cp assets/CREDITS.txt docs/release/{INSTALL,CANDIDATE}.md "$out/"
mkdir "$out/licenses"
cp assets/transport/{README.md,pacific/NOTICE.md,mobility/SOUND.md} assets/environment_sfx/credits.json assets/animations/LICENSE.txt "$out/licenses/"
(cd "$out" && shasum -a 256 negrWinter-unsigned.ipa REVISION device.json contents.txt iOS.pck.txt CREDITS.txt INSTALL.md CANDIDATE.md licenses/* >SHA256SUMS && shasum -a 256 -c SHA256SUMS)
