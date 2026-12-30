# Street kits v3

The negrWinter project dedicates the nine original Blender modules and their nine
paired shells in `street_*.glb` to the public domain under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/), following the
[existing orders](README.md). They were authored from measured game bays for
this change. The GLBs contain geometry and UV attributes only. The runtime
register, arcades, coping, counters and roof profiles use original geometry.

The material sources are [Poly Haven, CC0](https://polyhaven.com/license).
The [manifest](street_sources.json) credits the artists and pins the four
files, construction scripts, material sheets and the individual source records
with SHA-256. In the `files` arrays the last segment of each reference is the
filename prefix. [Room sources](../../tools/facades/glazing.json) record the
HDRIs used by the existing glazing. There are no new photographs, textures,
third-party meshes, signs copied from references or new trademark assets.

* Orders share the existing 1K masonry and oxidised sheet plate.
* Morozov uses Snow 01 on caps and cleared shoulders. Aurelia shares Blue
  Metal Plate. The [canal plate](../pbr_refinement/README.md) supplies fired
  tiles, wood, brick and profiled steel. Noctis uses the slate and metal cells
  of the guild plate. Maps retain the source albedo in sRGB, +Y normals and
  linear occlusion, roughness and metallic data in R, G and B.
* Blender 5.3.1 runs in background through PR46. From the game root run
  `BLENDER_CLOUD=/absolute/path/to/tools/blender/cloud.sh bash tools/urban_final/build.sh`
  with Godot 4.7.2 on PATH. The optional last argument selects one city.
  The stage reuses the order exporter and imports the paired models with
  automatic mesh LOD generation disabled. Refresh the manifest with
  `python3 tools/urban_final/sources.py`. The pinned revision identifies
  the original street asset sources. The hashes describe the submitted files.
