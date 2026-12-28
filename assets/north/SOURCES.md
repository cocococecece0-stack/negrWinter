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
* Brick Wall 006, Jan Burghardt (3 m), silver fir textures by Rico Cilliers
  and Rob Tuytel, Street Lamp 01 by Josh Dean. See ../CREDITS.txt.

[ambientCG](https://docs.ambientcg.com/license/), CC0 1.0, 1K-JPG packages:

* [CorrugatedSteel009](https://ambientcg.com/a/CorrugatedSteel009), photogrammetry.
  Color and NormalGL, and AO / roughness / metalness packed into steel_arm.png.
  Authored repeat on the shelter is 2 x 1 m, not a published scan dimension.
* [SurfaceImperfections011](https://ambientcg.com/a/SurfaceImperfections011).
  Opacity drives water marks and glazing roughness (repeat 1.25 m).
  ambientCG labels this PBRApproximated. Glass itself is shader-based,
  not claimed as photographic glass or a reflection of the live world.

SHA-256 for new source maps as shipped:

```
22b3cf34d5205aa9727132fe2473b41358d7ef998f07fa4cde5a9f0ac1385969  asphalt_snow_arm.jpg
07ca86302150f68f3cf72735fb3d0eb5657d180cc53cfaf48aae9c36305def84  asphalt_snow_diff.jpg
0ad8a2f05611f68e78e9a3bc5f117b6998ee796867fef1b077f23bfb2069ebfa  asphalt_snow_nor_gl.jpg
e9a0f6af13184acd225feb93f6e923dcb37248fcbfc176ac1388d873fa920854  concrete_tile_facade_arm.jpg
1bf5380767702c1ea758f60585c1db1d655d99a2468d359b55d654e6272cc633  snow_02_arm.jpg
523a4e69c90b96d787dd69b897f29a2b3761a017024405c60aa630d1e8e9009a  snow_02_diff.jpg
9495ec680616b8340e2cbecbd151bff84c690cfad4209e90cc98d2d0ba81f810  snow_02_nor_gl.jpg
d873459d9752377688fd14e0e4f4b813fc787e66880ce7d06ada07831be048f0  steel_diff.jpg
0682a09b02db4bd964e0297126355e7d95ebfeb31aa9c8e9835297cdc46d396a  steel_nor_gl.jpg
a593cb938647b2e3b95103f362f577b61b9834e7c6535b1807a85d46073ccf59  water_spots.jpg
6604595a1846e4c018acf4bb2cd744d97ac66343d42300080e2a42751db35092  steel_arm.png
```

Painted Wooden Bench by Kirill Sannikov (Poly Haven CC0), reused from
assets/scans. The original Steel ARM packing takes the red channel from
each upstream map in AmbientOcclusion, Roughness, Metalness order.
