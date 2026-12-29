# Expedition cast · PR #88

[PR #88](https://github.com/cocococece0-stack/negrWinter/pull/88) targets PR #85 at `8649ecf9af331da1a7ee3b21f82ec7ab17cc1f93`. The existing actor slots own routes and interactions. The visual rig consumes distance and never writes capsule transforms. X or ВИД retains the swept shoulder camera and the eye interaction ray.

| IDs | In game | Behaviour |
| --- | --- | --- |
| 00–03 | Morozov relay sidewalks | Two reused walkers, local route memory, player detour, weather and turn pauses |
| 04–07 | Aurelia commuters and venue visitors, canal visitors | Casual and formal gait, display stop, plaza pose history on the flow cursor |
| 08–11 | Xinhai quay, market and yard | Timetable pause, boarding lane clearance, inspection and handling, passenger sit and rise on the existing seat path |
| 12–15 | Noctis workshops and courts | Aprons, wraps and harnesses, job pauses, yielding and turning to the speaker |
| 16 | Courier in all four cities | Shoulder rig, satchel, gloves, jacket and separate first-person sleeves and hands |

The 16 residents use 4 wardrobe families, 9 source garments, 8 hairstyles, 4 footwear patterns, 6 complexion maps and adult target blends. These are reusable looks. Several slots may share one. The two winter slots remain pooled outside Morozov. Appearance is deterministic across visits. Route memory is local to a running session. No save keys or timeline events were added.

## Source and build

* [MakeHuman source manifest](provenance.json) lists the pinned data revision, selected pack paths, authors, upstream URLs and SHA-256 values. It covers the hm08 topology, rig weights, 12 adult targets, eyes and brows, the system asset pack, Margaret Toigo's tailoring and AEthelraed_Unraed's cloche. Only the listed CC0 inputs are used. Garment fitting, masks, wraps, apron construction and rig reduction live in [tools/human_v3](../../tools/human_v3).
* [Poly Haven denim](trim.json) by Rob Tuytel supplies the 512 trim and glove detail from the existing CC0 maps. [Quaternius and Gonzalo Furnier](../animations/LICENSE.txt) supply the Universal Animation Libraries under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). [Motion inputs](motion.json) pin both files and the ten extra take names. Seven existing takes supply idle, walk, jog, sprint, takeoff, air and landing. Starts and stops mix clips by velocity. Steps and turns use runtime foot constraints. No facial rig or general prop hand IK is included.
* Near materials use colour, tangent +Y normal and linear ORM maps. Where source channels are missing, local relief, occlusion and roughness are estimated from the original images. Skin colour is masked to exposed UV islands. The distant 1K sheet carries colour and cutout alpha with simplified response. Desktop close clothing maps stay off the mobile path. Retain the tracked Godot import settings for mipmaps and ASTC.

Use Python 3 with NumPy, SciPy and Pillow. Keep raw inputs and Blender intermediates outside the Godot tree. Set absolute paths in `RAW`, `KIT`, `TEMP`, `BUILD` and `B` (PR46 checkout at `307e420`). In RAW place base.obj, default_weights.mhw, default.mhskel renamed rig.json, the listed .target files and both UAL GLBs (UAL2 from the Unreal-Godot package). Lay out KIT as the manifest paths, starting with clothes, hair, skins, eyes and eyebrows. Check the upstream hashes before rebuilding. From the game root with Blender 5.3.1 run

```bash
set -eu
T="$PWD/tools/human_v3"
OUT="$PWD/assets/human_v3"
C="$B/tools/blender/cloud.sh"
for step in patterns materials; do
  python3 "$T/$step.py" "$RAW" "$KIT" "$TEMP"
done
python3 "$T/weave.py"
python3 "$T/distance.py"
python3 "$T/motion.py" "$RAW"
for profile in mobile pc mobile_far; do
  bash "$C" run "$T/tailor.py" -- "$TEMP" "$BUILD" "$profile"
  for id in {00..16}; do
    bash "$C" export "$BUILD/$profile/$id.blend" "$OUT/$profile/$id.glb" --profile "$profile"
  done
  if [[ "$profile" != mobile_far ]]; then
    bash "$C" run "$T/gloves.py" -- "$RAW" "$TEMP" "$BUILD/$profile/palms.blend" "$profile"
    bash "$C" export "$BUILD/$profile/palms.blend" "$OUT/$profile/palms.glb" --profile "$profile" --ratio 1
  fi
done
godot --headless --import
```

## Godot 4.7.2 checks

Each body GLB imports as one skinned surface. Mobile has 8,715–9,547 triangles and PC has 18,482–23,692. Both use 13 bones. Beyond 25 m, 11 bones and 1,694–2,151 triangles remain. The return threshold is 22 m. Near IK samples two soles at up to 30 Hz within 6.5 m. The mesh cache holds four recent entries plus active references. A 160 mm split step measured 160 mm. Peak measured drift during the tested flat stance window was 0.58 mm at 30 Hz and 0.45 mm at 60 Hz.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
for check in validate grasp steps layers visits stress; do
  godot --headless --fixed-fps 60 --script "tools/human_v3/$check.gd" -- --touch
done
```

## Paired measurements

PR85 `8649ecf` → runtime `d61943f`. Godot Mobile, Linux Vulkan llvmpipe, 640×360, `--touch`, fixed 60 Hz. Same [four camera script](../../tools/living/budget.gd), in the order shown. `LP_NO_RAST=1` and `GALLIVM_PERF=nopt` were used for workload counters only. Static is the Godot allocator, video is the renderer estimate. These are samples, with no device frame rate or thermal conclusion.

| Camera | Draws both | Primitives | Static MiB | Video MiB |
| --- | ---: | ---: | ---: | ---: |
| Aurelia | 41 | 72,460 → 74,087 | 100.5 → 101.1 | 497.1 → 492.2 |
| Xinhai | 71 | 121,943 → 123,146 | 100.6 → 101.5 | 564.7 → 560.3 |
| Noctis | 12 | 26,868 → 26,860 | 96.0 → 96.7 | 543.9 → 538.6 |
| Morozov | 100 | 112,009 → 112,690 | 96.7 → 97.1 | 581.6 → 576.1 |

[Stress](../../tools/human_v3/stress.gd) puts 32 residents in front of the camera, eight at far LOD. It costs 32 draws in both builds, 63,386 → 89,554 primitives and 44.6 → 65.7 MiB video. The extra cost is concentrated in a crowd with several near outfits loaded at once.

Headless pose CPU in microseconds per simulation step, median of three alternating runs of each checkout. [24 walkers](../../tools/living/cast_cost.gd) with 12 behind the camera took 43.2 → 45.7 µs. One new-build run was an outlier at 139.1 µs. For 32 in front the median was 156.9 → 174.2 µs. This times pose calls only and excludes navigation, rendering and frame presentation. Use absolute paths to the same two test scripts for both checkouts.
