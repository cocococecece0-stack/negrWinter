# Native-only milestone
- Current project runtime is GDScript and Godot resources only. Previous browser files remain in Git history, not the active project.
- Native campaign: eight stages, three endings, atlas, save/restore from existing port. Native driving, wall traversal, follow camera, gliding, sauna, mirror and multi-touch added.
- The original browser prologue and all optional side locations are not yet guaranteed to match one-for-one. Four-season parity and further art/animation polish remain future milestones.
- City artwork uses six verified 2K CC0 PBR images (see assets/detail/SOURCES.json) and five native GLB scans based on the already credited assets; imported LODs and native shaders.
- Native health checks run locally on Godot 4.8; CI targets 4.7.2. Local headless tests cannot establish real visual quality or device FPS. CI real-screen OpenGL capture and iOS arm64 export remain pending until push; physical iPhone testing and Apple signing remain unverified.

## Second art pass
- Replaced primitive spherical tree canopies with 1,234 original branched near/far instances using licensed CC0 photo foliage; 4,624 grass patches. Detailed foliage geometry is native GLB and uses level-of-detail tiers.
- More varied facades, brickwork, glass storefronts and actual interior geometry. Curved coupe with transparent glass and detailed interior, reworked pilot suit and folding wings, smaller mobile HUD with unchanged touch hit regions.
- Atmospheric sky, separate weather cloud layers, rain quads with feathered transparency, revised lights and haze; Desktop Ultra enables SSR and volumetric fog, Mobile remains lightweight.
- Five native test scripts and mobile campaign smoke passed locally. New OpenGL, Mobile and Forward+ screenshots in CI are needed to judge the actual appearance. No physical device FPS claim.

## Authentic animation and street art pass
- Eight licensed Quaternius CC0 movement clips retargeted to the courier by a reproducible conversion pipeline; source GLB subsets and SHA-256 manifests retained in repository. Export uses the native compact AnimationLibrary, no source GLB needed at runtime. These are hand-authored clips, not claimed motion capture. See ANIMATION_PIPELINE.md.
- Imported CC0 Poly Haven street lamps, cafe furniture and architectural facade modules. Day/night lamp state separate from story glow. Corrected Vulkan skin material color and overall image exposure.
- Mesh inventory: 16,490,116 instanced triangles counting both tree tiers, excluding particle capacity. 7 native test scripts and mobile campaign smoke PASS. 9,430,848–15,069,264 triangles theoretical single tier per tree before frustum/mesh LOD. See MESH_INVENTORY.md.
- CI saves actual renderer counter JSON per captured frame, optional silent native locomotion MP4 and desktop Forward+ 3840×2160 PNG. These are render QA, not a physical iPhone benchmark.


## Four-city street architecture · 2026-12-27

[PR #26](https://github.com/cocococecece0-stack/negrWinter/pull/26) merged as `004dec7b3fb352808db0e2df468644cca66e3701` after gameplay tests, software Vulkan Mobile and OpenGL checks, desktop exports and unsigned arm64 compilation. New street-corner meshes, weathered surfaces and city-specific silhouettes preserve the existing routes and save format. The courtyard test dropped from 309 to 96 visible draw calls. Software frame times rose in all five samples. The [handoff](handoff/CURRENT_STATE.md) records the exact views, costs and limits. Physical iPhone performance remains unverified.

## 2026-12-27 — Photographic street surfaces, PR #37

Open [PR #37](https://github.com/cocococece0-stack/negrWinter/pull/37) builds on `76ea81c`. Gameplay revision `c3dab7e` adds three CC0 models and seven 1K PBR surface sets. The electrical cabinet keeps its interactive ID, pivot and restoration state. Snow tracks, precast panels, Copper Quarter brick, venue marble, quay pavers and ferry wood use physical scale. No Noctis files, map extents, music, controls or save schemas changed. [Paired Mobile and GL measurements, CI runs and limitations](PHOTOGRAPHIC_STREETS.md) include additional memory, the café outlier and the intermediate macOS resource warning. Physical iPhone performance and independent acceptance remain open.
