# HX-07 · Xinhai shipyard

Original model and Blender source for negrWinter. No third-party geometry, audio or fonts. The in-game coating reuses the existing 1K [blue_metal_plate](https://polyhaven.com/a/blue_metal_plate) by Rob Tuytel, Poly Haven [CC0](https://polyhaven.com/license). See `assets/architecture/SOURCES.json` for the plate provenance. No texture copies are embedded. Blender uses a single vertex-painted Principled material. Godot reads the integer U tile to select painted steel, hardware, rubber, meter glass or lit lenses and samples the existing diffuse, normal and packed AO/roughness/metal maps at 2.5 metres per tile.

## Rebuild

Use a separate checkout of `work/blender-cloud-infrastructure` at `307e420fb37884ae3ef08ab542462d673dfc3b7a`. From the gameplay root, set `AUTHOR` to the absolute path of that checkout.

```bash
bash "$AUTHOR/tools/blender/cloud.sh" install
bash "$AUTHOR/tools/blender/cloud.sh" run "$PWD/tools/shipyard/hx07.py" -- /tmp/hx07.blend
bash "$AUTHOR/tools/blender/cloud.sh" export /tmp/hx07.blend /tmp/hx07.glb --profile mobile --ratio 1.0
```

[Blender 5.3.1 build](https://github.com/cocococecece0-stack/negrWinter/actions/runs/52170019199) and [temporary .blend, .glb and export report](https://github.com/cocococecece0-stack/negrWinter/actions/runs/52170019199/artifacts/17999602890). The editable source of record is `tools/shipyard/hx07.py`. The hand-budgeted export keeps the physical needles, switches and strain reliefs. Both desktop and mobile use `assets/shipyard/hx07.glb`, one mesh, 6,212 triangles, 546,548 bytes. SHA-256 `7f1f7ebcc2f16b0e78f47ce928973ebf99cf8e9efa22571e1187544d22a4be84`. Model axes in Godot are +Y up, +Z toward the operator. The visual cable extends beyond the housing. No generated collisions.
