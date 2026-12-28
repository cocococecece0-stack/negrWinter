# Morozov street kit

The editable source is Python for Blender 5.3.1. Use a detached PR46 worktree
at `307e420fb37884ae3ef08ab542462d673dfc3b7a`, with the normal verified
installation. From the game checkout run the following commands.

```bash
(cd /workspace/blender46 && bash tools/blender/cloud.sh smoke)
bash tools/morozov_props/build.sh /workspace/blender46 /workspace/scratch/models
godot --headless --editor --import --quit
godot --headless -s tools/morozov_props/verify_meshes.gd
godot --headless --fixed-fps 60 -s native/tests/test_morozov_props.gd -- --touch
godot --rendering-method mobile --audio-driver Dummy --fixed-fps 60 --disable-render-loop -s native/tests/test_morozov_props.gd -- --touch
```

Each profile has hand-adjusted geometry. Use `--ratio 1.0` in the export step
to preserve small parts. The reproducible intermediate blend and GLB files
remain outside the repository. The engine consumes one text Wavefront OBJ
per model per profile, extracted from the exported GLBs. One metre is one
unit. Model space has +Y up, street lamp arms project toward +X, and the
origin is at ground contact. Each mesh uses one surface. Tiling UVs in metres
are intentionally shared across components. The importer generates tangents.
Keep `force_disable_mesh_compression=true` for these OBJ files. Quantization of
the 32 m UV strips otherwise collapses the smallest UV islands. This setting
only concerns mesh attributes. It has no effect on VRAM texture compression.

The generator emits four boxes per lamp in a common batch. The zone adapter
checks for a complete set of the expected records, copies all unrelated rows
unchanged and sets the visible count once on tile entry. No extra draw calls
for sub-parts or real-time lights. The active camera selects two grouped
distance tiers per visible district. The renderer test verifies that the
original parts are actually retired, a check the dummy rendering driver
cannot perform. A partial match leaves the old visual in place.
