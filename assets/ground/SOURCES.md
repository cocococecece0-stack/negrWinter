# Morozov ground sources

The scans below are [Poly Haven CC0](https://polyhaven.com/license).
[CC0 1.0 legal text](https://creativecommons.org/publicdomain/zero/1.0/legalcode).
Each input is a 1024² JPEG. The filenames and SHA-256 digests are pinned in
[the input manifest](../../tools/morozov_ground/sources.json).

| Cell (x, y) | Surface | Author | Measured repeat |
|---|---|---|---|
| 0, 0 | [Asphalt Snow](https://polyhaven.com/a/asphalt_snow) | eye-candy.xyz | 2 m |
| 1, 0 | [Concrete Pavers](https://polyhaven.com/a/concrete_pavers) | Amal Kumar | 1.92 m |
| 0, 1 | [Cracked Concrete](https://polyhaven.com/a/cracked_concrete) | Dimitrios Savva | 2 m |
| 1, 1 | [Snow 01](https://polyhaven.com/a/snow_01) | Rob Tuytel | 2 m |

The two 1536² atlases contain 736² samples per surface plus a 16 px periodic
gutter per side. `ground_ch.png` stores sRGB base colour and linear displacement
in alpha. `ground_xyar.png` stores the linear OpenGL normal XY, ambient occlusion
and roughness. These surfaces are dielectric. Both textures use independently
packed channels, mipmaps, ASTC on iOS and BPTC on desktop.

The base road uses the existing [Asphalt 02](https://polyhaven.com/a/asphalt_02)
by Rob Tuytel at 3 m. The raised walkway still uses [Snow 02](https://polyhaven.com/a/snow_02)
by Rob Tuytel at 2 m. Both are CC0. The project's existing windcrust remains
the untracked snow surface.

`winter_press.png` is original game art. Its four source meshes are authored
in [press.py](../../tools/morozov_ground/press.py). RG encode slopes of
compressed snow, B the depression and A the displaced lip. Each cell represents
512 mm and has eight wrapped pixels on each side. The game loads the 1024²
bake, without the four moulds or per-footstep meshes.

## Rebuild from the game checkout

Set BLENDER_CLOUD to the absolute path of tools/blender/cloud.sh in an isolated
checkout of PR 46 at 307e420fb37884ae3ef08ab542462d673dfc3b7a.
Use a scratch directory outside the game. Omit --download for a prefilled cache.

```bash
tmp=$(mktemp -d)
bash "$BLENDER_CLOUD" run "$PWD/tools/morozov_ground/pack.py" -- "$tmp/scans" "$tmp" --download
bash "$BLENDER_CLOUD" run "$PWD/tools/morozov_ground/press.py" -- "$tmp"
for profile in mobile mobile_far pc; do
  bash "$BLENDER_CLOUD" export "$tmp/moulds.blend" "$tmp/$profile.glb" --profile "$profile"
done
```

The checked-in PNGs were built with Blender 4.3.2 in background mode.
Equivalent local invocation for either of the two authoring scripts:

```bash
blender -b -t 2 --factory-startup --disable-autoexec --python-exit-code 1 \
  --python tools/morozov_ground/pack.py -- "$tmp/scans" "$tmp" --download
```

## Roadside plough cut

[berm.py](../../tools/morozov_ground/berm.py) authors the original ten-metre
mesh from 22 transverse sections in Blender. The shipped mobile export
`plough.glb` has one surface and 336 triangles, with no collision. Its
world-space material shares the city scans. The validated mobile_far export
has 67 triangles. It stays outside the game, which sinks and culls the
entire bank at distance instead of swapping its silhouette.

```bash
bash "$BLENDER_CLOUD" run "$PWD/tools/morozov_ground/berm.py" -- "$tmp"
bash "$BLENDER_CLOUD" export "$tmp/berm.blend" "$tmp/plough.glb" --profile mobile
```
