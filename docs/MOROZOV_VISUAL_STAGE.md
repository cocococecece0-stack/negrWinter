# Morozov · visual and input integration stage

Target: a visual-first iPhone 11 Pro vertical slice. This changes the standalone
Morozov scene, not the original Tide campaign entry point or its touring coupe.

- Five winter parked cars use original Pacific GT body curves, lower-resolution
  wheels and cabin, opaque glass, snow caps and shared baked mesh data, with
  independent paint overrides and static collision. Local headless mesh inventory:
  7,192 triangles per car; this is not the visible frame count.
- Fourteen lamp instances use the already-credited Poly Haven CC0 street lamp.
  Lamp emission/light energy track the three weather presets. The shared sky
  provides approximate environment reflections without screen-space reflections.
- Sixteen firs use the original project's two detailed branch meshes, two LOD
  tiers, and CC0 photo-based bark and needles with a restrained frost shader.
  Photo-based asphalt and plaster normals/albedo replace procedural placeholders;
  snow retains the deterministic procedural map.
- First-person winter sleeves, glove fingers and a wrist instrument use a baked
  mesh per arm, locomotion sway, air/landing motion, and interact/break/rewind
  gestures. These are original procedural animations, not motion capture.
- Native touch events own individual fingers: analog left stick, independent
  drag-to-look, run, jump, interact, damage, rewind. Focus loss clears held
  controls. Desktop keys still work; F6 cycles weather, F7 toggles debug text.
- The Mobile profile uses 85% bilinear 3D scaling rather than Forward+-specific
  FSR; the --touch option emulates the UI and profile on desktop but cannot
  reproduce iPhone GPU throughput, drivers, thermal behaviour or actual touches.

Verification: import the whole project, then run the two existing Morozov/world
tests and `native/tests/test_morozov_presentation.gd`. The latter asserts real
asset import, model budgets, lighting, animation, independent synthetic touch
events, and actual player physics movement. CI also attempts four real desktop
Godot frames (blue hour, night, blizzard, car closeup); these are not iOS captures.
Physical A13 frame pacing, thermal load, battery use and graphical acceptance
remain unverified. Existing resources retain their original credits in
`assets/CREDITS.txt`; no external game assets were copied.
