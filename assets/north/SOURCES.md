# Severny

CC0 1.0 photos, https://polyhaven.com/license. Original 1K JPEGs, OpenGL normals,
ARM = ambient occlusion, roughness, metalness. Upstream filename is the local
stem plus `_1k.jpg`. No reference pictures are bundled.

* [Snow 02](https://polyhaven.com/a/snow_02), Rob Tuytel, 2 m
* [Asphalt Snow](https://polyhaven.com/a/asphalt_snow), eye-candy.xyz, 2 m
* [Concrete Tile Facade](https://polyhaven.com/a/concrete_tile_facade), Charlotte Baglioni, 2.09 m, ARM. Albedo and normal already in assets.
* Existing grey plaster (1 m), blue metal plate (2.5 m), both Rob Tuytel. See ../CREDITS.txt.

Original GLBs by tools/north_block.py. Metre UVs and per-face finish data
in TEXCOORD_1. Use cloud.sh run with -- /tmp/north and cloud.sh export on
each resulting blend with its matching --profile and --ratio 1.0. Each
distance variant already has authored omissions, do not decimate it twice.
