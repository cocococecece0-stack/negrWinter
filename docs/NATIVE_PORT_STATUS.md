# Native-only milestone
- Current project runtime is GDScript and Godot resources only. Previous browser files remain in Git history, not the active project.
- Native campaign: eight stages, three endings, atlas, save/restore from existing port. Native driving, wall traversal, follow camera, gliding, sauna, mirror and multi-touch added.
- The original browser prologue and all optional side locations are not yet guaranteed to match one-for-one. Four-season parity and further art/animation polish remain future milestones.
- City artwork uses six verified 2K CC0 PBR images (see assets/detail/SOURCES.json) and five native GLB scans based on the already credited assets; imported LODs and native shaders.
- Native health checks run locally on Godot 4.8; CI targets 4.7.2. Local headless tests cannot establish real visual quality or device FPS. CI real-screen OpenGL capture and iOS arm64 export remain pending until push; physical iPhone testing and Apple signing remain unverified.
