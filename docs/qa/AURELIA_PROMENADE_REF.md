# Aurelia waterfront reference pass

A local refinement of the existing streamed `pier` and `cafe` sectors from
`54f6863313d749dbe515cf8ea35e406c250dd7bc`. No new playable map or location.
The original paths, road and rail graphs, existing furniture, destructible
lamps, NPCs, door interactions, saved identifiers and game entry remain
the owners of their respective gameplay.

- Original opaque mesh additions: canvas umbrellas over the actual Bistro
  tables, weathered low masonry/coping in the real Granite run (street
  openings retained), four water-facing benches outside the middle
  promenade lane, inset facings on surveyed **solid** west-side building
  lots, and at most four modest static boats at validated sea depths.
- The boats are only emitted at actual water locations where the surveyed
  terrain and roadway deck both clear the hull; no painted water,
  teleportation, route or collision alteration.
- The local opaque material uses existing scanned surfaces, a world-positioned
  retained rain film, rough dry stone/cloth, and more reflective wet stone.
  Three nearby shade lamps per pier or two on the existing cafe tables are
  unshadowed and distance-faded. No reflection camera, custom global
  parameters, large model, audio or downloaded artwork.
- At the western edge the original Aurelia-only skyline proxy loop instantiated
  office towers far outside the registered chart, apparently floating in the
  bay. Its render-only cell selection now uses the exact same metric chart
  margin as the live city tile builder. No occupied lot, geography or
  collision is removed.
- No second lighthouse is added: the surveyed lighthouse is at (1059, -23,
  8180) in the global chart, about 4.7 km east of this western waterfront,
  beyond the current scene's sight range. The representation is not moved
  or faked.
- The existing HomeLife places named studio and bay derive their room keys
  from the cafe/weather-station venue stream. A dedicated physical bathroom
  does not yet exist at these addresses. This pass does not fabricate a
  bathroom or modify the shared interior/simulation system.

## Asset provenance

All added geometry is authored here by `architecture_mesh.gd` and
`native/aurelia_art/promenade.gd`. Texture references only:
`assets/streets/concrete_slab_wall_02_*` and `assets/streets/stone_pavers_*`.
The repository's `assets/streets/SOURCES.json` records both Amal Kumar
Poly Haven scans under CC0-1.0. No reference JPEG or PDF image is used
as scene art. No external source or protected file is added.

## Verification

From an imported Godot 4.7.2 project, fresh disposable XDG profile and display,
run `tools/aurelia_art/reference_prom.gd -- --interactive --disposable --touch`
with V4_CAPTURES naming an existing output directory. The test uses the real
title/start/expedition/transit path; captures FOV 55, fixed eye and look
coordinates, 17.9 h with a cleared rain front and retained coast film.
Compare the original commit and the new one using the same camera, output
resolution, renderer and test script. The software-rendered image and counters
are not iPhone performance measurements. Run the existing pier/cafe
walk test `tools/qa/world_detail_v4/routes.gd -- pier cafe` after modification.
