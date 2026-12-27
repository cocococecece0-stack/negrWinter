# HX-07 · Xinhai shipyard

Original model, layout, markings and Blender source for negrWinter. Units are metres. In Godot +Y is up and +Z faces the operator. The cabinet uses the original 2 × 1.26 × 0.76 m gameplay box. Handles and the left cable extend beyond it. The pointer and serial are illustrative. Pilot lights use existing power and travel state.

## Sources

Rob Tuytel, Poly Haven, [CC0](https://polyhaven.com/license). [Blue Metal Plate](https://polyhaven.com/a/blue_metal_plate) supplies enamel detail, 2.5 m per tile. The mobile version reuses the existing 1K scan. Desktop uses the original 2K set. [Metal Plate 02](https://polyhaven.com/a/metal_plate_02) supplies worn metal at 1K. New JPGs are unmodified diffuse, OpenGL normal and linear ambient occlusion / roughness / metallic images. Download each at `https://dl.polyhaven.org/file/ph-assets/Textures/jpg/{resolution}/{asset}/{filename}`. The artist reference panoramas [Machine Shop 01](https://polyhaven.com/a/machine_shop_01) and [Industrial Workshop Foundry](https://polyhaven.com/a/industrial_workshop_foundry) are CC0 and are not distributed. The printed labels are rasterized DejaVu Sans Bold, no font binary is included.

## Rebuild

Use a separate worktree of PR #46 at `307e420fb37884ae3ef08ab542462d673dfc3b7a`. From the game checkout set AUTHOR to the absolute path of that worktree and OUT to an empty working directory. Blender 5.3.1 and Godot 4.7.2 are pinned there.

```bash
cloud="$AUTHOR/tools/blender/cloud.sh"
bash "$cloud" smoke
for p in mobile pc mobile_far; do
  bash "$cloud" run "$PWD/tools/shipyard/hx07.py" -- "$OUT/$p.blend" "$p"
  bash "$cloud" export "$OUT/$p.blend" "$OUT/hx07_$p.glb" --profile "$p" --ratio 1
done
cp "$OUT/hx07_mobile.glb" assets/shipyard/hx07.glb
cp "$OUT"/hx07_{pc,mobile_far}.glb assets/shipyard/
python3 - <<'PY'
import cairosvg
for size, suffix in [(1024,''),(2048,'_pc')]:
    cairosvg.svg2png(url='tools/shipyard/hx07_masks.svg',output_width=size,output_height=size,
                     write_to='assets/shipyard/hx07_masks'+suffix+'.png')
PY
godot --headless --import
```

Integer U selects the surface finish. Repeating metric UV tiles share the PBR scan. A short-range ray bake stores contact occlusion in vertex alpha. The separate curved cover is visible inside 9 m. The 9,704 triangle mobile or 18,788 triangle desktop assembly switches to 2,056 triangles past 16 m and back inside 12 m, in addition to automatic Godot index LODs. The models are fitted to the same pivot. The 1K and 2K screen print masks are separate vector rasterizations, with ink, polish and wear in RGB.
