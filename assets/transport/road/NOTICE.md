# CARLA road vehicles

CARLA Team, Computer Vision Center. CARLA 0.9.16, [project and licence](https://github.com/carla-simulator/carla), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Dosovitskiy et al., “CARLA: An Open Urban Driving Simulator”, CoRL 2017. USD conversion from Unreal Engine 4.26 by NEWSLab, National Taiwan University, October 2026, [dataset](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/tree/38347e26ab35c223492235de06234b614430f664), same licence. No endorsement. Marks on vehicles belong to their owners and are outside this licence.

Each source URL is the following prefix followed by its literal path in [sources.sha256](sources.sha256). This covers all 15 vehicles, geometry payloads, wheel placements, the 39 texture maps and the source notice. Pacific GT has a separate notice one directory above in pacific.

    https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/resolve/38347e26ab35c223492235de06234b614430f664/

Modifications for negrWinter include chassis alignment, panel selection, weld and split normals, omission of licence plates and selected badges, new steering pivots, simplified meshes, UV2 traffic tags, repacking source textures, dropping height and flipping the green channel of normals on Godot import. Original albedo, normal and packed AO/roughness/metal inputs are used where available. Older traffic vehicles use separate shader finishes. See tools/mobility/prepare.py for the per-model source mapping and tools/mobility/assemble.py for Blender export.

## Cabin fittings and rear access, 2026-12-30

The original negrWinter hard-surface parts in fittings (including the brake
assembly, instruments, case, webbing and carriage fittings) are generated
from [assemble.py](../../../tools/mobility/assemble.py) in Blender 5.3.1.
No third-party vehicle or logo is embedded in the fittings. Their runtime
material reuses the 1K project atlas diff/nor_gl/arm from
[interior_world](../../interior_world/SOURCES.json) with its published
authors, source hashes, URLs and CC0 terms for dark_wood, metal_plate_02
and denim_fabric. The shader reads the colour plate in sRGB, normal and
ORM as data. The existing engine recording remains CC BY 3.0, see
[transport sources](../../README.md) for qubodup's attribution.

The Courier rear split derives from the CC BY 4.0 CARLA conversion credited
above, [frozen inputs](https://github.com/cocococecece0-stack/negrWinter/tree/163957dee61c2174e14e841580db21e6046eb070/assets/transport/road/courier).
The two original SHA-256 sums for mobile.glb and pc.glb are respectively
`a7b06a1c103e7c2ddae57711fbdf6b8ad0a21eb62bd50cbd94a8fa2bcfa30239`
and `4f8951dbbdc62667136b6c5205056aed1baa6b297bfe1165375538718eabb632`.
The splitter bisects paint, glass and lining at two hinges and the centre
seam. The closed far silhouette remains the original derivative.

Run from the game checkout with CLOUD pointing to PR46 tools/blender/cloud.sh.
The first command produces the three additive LODs. Use the PR103 donor
only for the second operation. The original NPZ workflow is unchanged.

```bash
out="$PWD/assets/transport/road"
script="$PWD/tools/mobility/assemble.py"
bash "$CLOUD" run "$script" -- --fittings "$out/fittings"
scratch=$(mktemp -d)
for level in mobile pc
do
  git show "163957dee61c2174e14e841580db21e6046eb070:assets/transport/road/courier/$level.glb" >"$scratch/$level.glb"
done
bash "$CLOUD" run "$script" -- --gates "$scratch" "$out/courier"
```

The roof input is the existing filtered mono 24 kHz excerpt of
[Rain and Thunder Loop](https://opengameart.org/content/rain-and-thunder-loop)
by DoKashiteru, 2009-06-25, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).
[Source WAV](https://opengameart.org/sites/default/files/rain_thunder_loop.wav)
SHA-256 `a4246483a6f17a63042374212e670cda4ab1f7d7c7fbe6820c520673d99ccbc7`.
[Project conversion](../../environment_sfx/credits.json) roof.ogg SHA-256
`49ebea0335fbd529de57dff851b6c4ebc5212ea171e8b8ed679e61cde93c57df`.
Only gain and placement change at runtime.
