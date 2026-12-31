# Northern street, local visual pass
This addition is original procedural geometry in Godot (frames, snow edge,
cups, price cards, planter, wire and sign), layered only over existing local
art slots. It adds no external files and downloads no source photographs.

Bread is the existing native `assets/interior_world/tray_{mobile,pc}.glb`
Pastry mesh + the associated tray Diffuse/Normal/ARM maps. The original
provenance and terms remain in `assets/interior_world/SOURCES.json`.
All other texture materials are the repository's existing architecture
trim atlas. Their source records remain in the existing project credits
and `assets/pbr_library` / `assets/architecture` provenance manifests.
The supplied Gemini reference image is art direction only; it is not imported.

No new collision shapes, world-state keys, encounter items, schedules or
mechanics. Extra balcony art is a child of the existing destructive
balustrade; street decor follows the Nord sector's resident lifetime;
interior props follow the existing Fittings node's cull, and steam/lights
read the original power/shop-light circuit.
