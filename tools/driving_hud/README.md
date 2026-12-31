# Driving HUD · reference 6

Base: 7d2b5ed810a3d63a571a3ec716bb3c6da289c6bd. Both existing vehicle owners use one drawing + hit-test layout; their physics, collision checks, camera models, steering curves, transport persistence and shared navigation are unchanged.

- Genuine GPS mini-map with compass and route at bottom left; arrow steering above it, optionally the existing analog preference. Mirroring preserves intuitive left/right directions.
- Three labelled top-right controls: camera, radio (existing audio owner) and exit (existing stopped/clearance guards). A small matte status card stays legible over bright sky. Original phone/pause, reverse direction, Atlas rear view/headlamps/horn/parking/handbrake and road boost remain available in the compact utility group.
- Separate gas and brake touch capture. The country vehicle uses exactly the existing player axes, JUMP brake and RUN boost; no new physical simulation. Independent release/cancel, modal reset and focus-out behavior are preserved. Both camera views share the same composition.
- Speed and arc are actual velocity in km/h, not invented RPM. D/R is explicitly direction selection because the current Coupe/GT does not provide physical RPM or numbered gearbox gear. No fake station or stats.
- Existing 75% HUD opacity, mirror, analog, button scale and layout options are honored. Physical safe-area insets are provided by the existing Glass.bounds/DisplayServer path. No permanent crosshair, no duplicate GPS distance or narrative card obstructing the windshield.

## QA (Godot 4.7.2)

Run `res://tools/driving_hud/reference.gd` with a disposable clean XDG profile, `--fixed-fps 30 -- --touch --disposable --interactive --driving-after`. Add `--atlas-drive` to exercise the actual older Atlas car, or `--layout-only` for 192 combinations of four logical/physical sizes, both handedness, arrows/analog, both driving owners, three button scales and two lifts. Each assert is recorded and a failing run exits nonzero. The final geometry matrix reports 44,929 passed checks with no violations.

For A/B visual proof, use the same QA script on the exact base without `--driving-after`, then on this branch with the flag. In a real graphical Godot session set `NW_DRIVING_OUT` to an existing directory. The camera uses normal gameplay pose, real car acceleration and a selected stock route; `--high-capture` resizes the actual window to 2436×1125 for another cockpit capture. This tests UI layout in Linux, not iPhone hardware.
