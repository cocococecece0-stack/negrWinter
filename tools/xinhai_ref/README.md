# Xinhai · local canal art pass

Base: `54f6863313d749dbe515cf8ea35e406c250dd7bc`.

Only the **existing central lock district** is art-directed here. The canal
remains the same navigable space: old paths, bridge, ferry, tables, shape
owners, hall entries and all save/interaction owners are untouched.
- Historic timber mullions over the existing shop windows, local ceramic
  eaves, muted paper lanterns and Russian shop signs. The actual room-atlas
  glass and rain/stone surface remain in place.
- Two noodle servings on the two previously unserved, collision-backed
  tables, two covered umbrellas above head height, one eight-particle
  near-only steam plume; no new restaurant gameplay.
- Two narrow, open-sided sampans moored within the **already fenced** water
  margin, away from ferry and bridge lanes. Decorative only; not a new
  playable boat. Individual dressed stone step faces on the existing bank
  profile; no fake accessible route or altered collision.
- The old steel tied arch keeps its real shape and span; muted bronze and
  small intermittent lights replace its continuous bright side strip.

Rights: all new geometry is original procedural joinery in
`native/xinhai_quay_ref.gd`; it uses the repository's existing
`xinhai_trim.tres`/scanned material library and the original model/texture
licenses. No downloaded or paid assets, no copied photo textures, no new
audio, no external reference raster bundled with the game.

The PDF's separate romantic flat above the canal is **not** a new room in
this patch: the current HomeLife "canal" record points to the existing
TeaCourt at the northern station. Its residential layout, wet window,
seating/household animation and an actual canal view require a dedicated
interior pass rather than moving the room or inventing residents.

## QA
Use the same absolute `tools/xinhai_ref/qa.gd` script in base and candidate
on Godot 4.7.2, separate disposable XDG roots. `--reference-before` and
`--reference-after` check the old/new nodes and report shape-owner count
through the actual expedition entrance. Set `XH_REF_OUT` to an existing
output directory to capture real renderer frames. The script positions only
the QA camera at 52° and 1.50 m, with identical rain/night presets and seed.
GPU-derived counters are cloud observations, not iPhone device benchmarks.
