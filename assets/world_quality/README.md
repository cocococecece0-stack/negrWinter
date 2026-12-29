# Fitted interiors and public transport

Original negrWinter hard-surface models, authored in metres in Blender. Rebuild with the scripts under tools/world_quality. No third-party meshes are embedded. One opaque surface uses metric UV0, indexed UV2.x, local ray cast occlusion in UV2.y, sRGB tints and the existing 1024×1024 diffuse, OpenGL normal and ARM atlas in assets/interior_world. The Poly Haven CC0 source files, hashes, authors and licenses are listed in [SOURCES.json](../interior_world/SOURCES.json). Reuse these maps without another texture allocation.

The room origin sits under the drawer. +Z faces the aisle, Y is up. One address streams one body and its side unit, replacing the old static bureau. The separate lamp, sliding drawer, cupboard door, examination sample and chair stay at their original pivots. Each body has a companion Far mesh. Import with Godot 4.7.2 using the tracked recipes.
