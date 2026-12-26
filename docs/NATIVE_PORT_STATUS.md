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
