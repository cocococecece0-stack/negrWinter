# Expedition portraits and gestures

This directory holds the 34 fitted near GLBs, one eye atlas and four upper-body actions used by the existing Walker. The 17 distant GLBs, two first-person glove sets, UV bands, original animation library and costume maps remain in the PR88 directories. The wardrobe selects a single mesh and shared material for each active profile.

## Sources and redistribution

All model and animation inputs listed below carry [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The runtime does not need downloads.

* [MakeHuman additions](sources.json) include the per-file URL and SHA-256 for 29 targets at revision `a8bc2d54ff0ac92e78ff71431b1023eda42bf482`, the source archive and the four original iris paintings. The target files credit Data Collection AB, Joel Palmius, Jonas Hauquier and Manuel Bastioni. [PR88 manifest](../human_v3/provenance.json) identifies the unchanged hm08 topology, rig, weights, adult targets, hair, brows, eyes, MakeHuman system artists, Margaret Toigo's suits and AEthelraed_Unraed's cloche.
* [Quaternius with Gonzalo Furnier](../animations/LICENSE.txt) authored Universal Animation Library 1 and 2 Standard. [Clip ledger](motion.json) gives mirror releases, GLB digests, the UAL2 archive digest and source take names. Only upper tracks of `Fixing_Kneeling`, `Idle_No_Loop`, `Idle_Rail_Call` and `Idle_Rail_Loop` drive the new gestures. Physics owns world motion.
* [Existing Poly Haven denim by Rob Tuytel](../human_v3/trim.json) supplies the shared trim and glove detail. [PR88 material preparation](../human_v3/README.md) documents the source-derived channels. No new skin scan, audio sample, music or generated noise was added.
* The project-specific contributions are portrait weights, card fitting, eye preparation, localized motion encoding, retargeting and runtime logic. The skin, hair and cloth maps retain their original UVs. The expressions use the spare TEXCOORD_1 channel. This is a skinned mesh without a lightmap. In Godot the band in UV0 selects a surface type, UV2 contains vertical/depth motion for either the blink or the jaw. The opaque shader supplies corneal specular. A single surface avoids a second blend pass.

## Rebuild outside the game checkout

Use the absolute paths and raw folder convention from [PR88](../human_v3/README.md). Include the extra targets by basename from [sources.json](sources.json). Keep the two original UAL GLBs in RAW and extract the three CC0 packs under KIT. Use a fresh TEMP folder, separate from a PR88 build. Dependencies include Python 3, NumPy, SciPy, ImageMagick montage and the PR46 Blender cloud wrapper. Run from the project root.

```bash
set -eu
export OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
C="$B/tools/blender/cloud.sh"
T="$PWD/tools/human_v3"
V="$PWD/tools/people_v4"
OUT="$PWD/assets/people_v4"
bash "$C" doctor
bash "$C" smoke
python3 "$T/patterns.py" "$RAW" "$KIT" "$TEMP" --portraits
bash "$V/atlas.sh" "$KIT"
python3 "$V/motion.py" "$RAW"
for profile in mobile pc; do
  bash "$C" run "$T/tailor.py" -- "$TEMP" "$BUILD" "$profile"
  for id in {00..16}; do
    bash "$C" export "$BUILD/$profile/$id.blend" "$OUT/$profile/$id.glb" --profile "$profile"
  done
done
godot --headless --editor --import --quit
python3 "$V/audit.py" "$RAW" "$KIT" "$TEMP"
```

Run `python3 tools/people_v4/audit.py` without paths for the committed export and import settings checks alone. [Acceptance notes and in-game viewpoints](../../docs/handoff/PEOPLE_GAME_FEEL_V4.md) cover the production tests and cost comparison.
