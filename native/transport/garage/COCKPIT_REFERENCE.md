# Meridian S / Pacific GT cockpit finish
The two authored **saloon** and **pacific** cockpit meshes, source UVs, doors,
steering and clearance are retained. The former generic rubber override
discarded the wheel's own liner textures. The new single trim shader samples
the existing albedo/normal/ORM maps on the actual interior and wheel. It adds
derivative-filtered procedural grain, a local sewn seam on the Pacific dash,
live speed and fuel display faces on the measured gauge UV islands, and
material-specific dielectric roughness. No new imported model or image is
required, and no extra world rendering path is introduced.

The existing centre-stack fitting, calibrated physical blades, rain/frost
mask, cup, steam, vehicle registry and suspension are retained. The modern
readout reports speed, not a fictional route. The existing navigation app
remains in PhoneOS; neither coupe receives a fake navigation screenshot.
Neutral camera eye remains the measured donor eye; cockpit FOV is 62° for
Meridian and 60° for Pacific; other vehicles and third-person touring are
unchanged. Atlas restores the previous lens on exit.

The CARLA-derived geometry and existing liner maps are CC BY 4.0. See the
existing notices assets/transport/pacific/NOTICE.md and
assets/transport/road/NOTICE.md for exact source files, transformations and
author credit. All new analytic shader expressions and tests are original
project code; reference images are not embedded. Test under Godot 4.7.2:
godot --headless --script res://tools/mobility/cabin_reference.gd -- --touch --disposable
with a clean disposable XDG save. Renderer captures and iPhone performance
are separate acceptance steps.
