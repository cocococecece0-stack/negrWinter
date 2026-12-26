# Morozov — interactive destruction vertical slice

Open `res://native/morozov_destructible_demo.tscn` in Godot 4. The demo is **not** the production city scene.

## Controls
- **Tab**: cycle through building sections.
- **D**: damage the selected section. Removing a lower support collapses the sections above it.
- **R**: rewind the last event affecting the selected section.
- **G**: rewind the sector event log.
- **Q**: select an interior device (door, light or main power switch).
- **E**: toggle the selected device; power switch affects all lights.
- **C**: create a persistent checkpoint (replaces the current event baseline).
- **V**: restore the checkpoint.
- **F5**: save explicitly. All state changes also autosave.

## Architecture
- `world_state.gd`: sector state, event log, checkpoint, disk persistence.
- `morozov_structure.gd`: 15 collision-enabled sections, simple vertical support dependency, bounded rigid debris.
- `morozov_interiors.gd`: four modular rooms, persistent doors, lamps and power switch.
- `morozov_destructible_demo.gd`: standalone integration and debug HUD.
- `tests/`: headless regression and integration tests.

## Known limitations
- Structural collapse uses a **vertical dependency chain**, not real engineering load redistribution.
- Debris is transient. Its final transforms are not persisted; the permanent state of destroyed sections is.
- Rewind restores state instantly; cinematic reverse-assembly is not yet implemented.
- Sector history is capped. A checkpoint defines the durable restore baseline; older events compact into it.
- Save files are version 1 JSON with a backup. Corrupt primary save recovery and migrations remain future work.
- The rooms are procedural blockouts, not production-quality furnished interiors.
- The demo is a separate scene and does not replace `native/main.tscn`.

## Automated tests
```sh
godot --headless --editor --path . --quit
godot --headless --path . --script res://native/tests/test_world_state.gd
godot --headless --path . --script res://native/tests/test_morozov_scene.gd
```

## Next production milestones
1. Make interactions proximity-based with a controllable first-person character.
2. Integrate the state manager into city streaming and give each generated object a stable ID.
3. Add structural connections with multiple load paths and delayed collapses.
4. Add fractured mesh assets, reverse-assembly animation, sound and particles.
5. Persist multi-sector checkpoint manifests with safe save recovery.
6. Profile performance and memory on target desktop and mobile devices.

## Four-stage structural pass (December 2026)
1. `morozov_structural_kit.gd` replaces filled cubes with beams, slabs, and collidable wall strips. The ground-floor central bay has front and rear openings.
2. `morozov_facades.gd` uses an open frame rather than covering the doorway with an opaque wall.
3. `morozov_stairwell.gd` includes eight inclined collision ramps underneath 72 visual steps. **Traversal still requires an in-game walkthrough**; this test checks generated geometry, not a pathfinding proof.
4. `world_state.gd` validates primary save JSON and falls back to the existing `.bak` file when corrupt; regression tests exercise the fallback.

**Not finished:** wall-by-wall persistent destruction, proper load-bearing redistribution, realistic meshes/textures, player animations, and verified end-to-end apartment access. The demo remains a separate scene. The four-stage pass is an engineering blockout, not a production-ready level.
