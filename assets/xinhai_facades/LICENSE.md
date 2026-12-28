# Exterior surfaces of Xinhai

The elevation modules, layouts, palettes, masks derived from the scans and
shading code are original work for negrWinter. The underlying material
sources listed here are CC0 1.0. Direct source URLs, authors, dimensions and
input SHA-256 digests are recorded in [sources.json](../../tools/facades/sources.json).
The scans are reused across the district, independent of the number of lots.

| Layer | Material | Source | Author | Period |
| --- | --- | --- | --- | --- |
| 0 | Grey masonry | [Brick Wall 08](https://polyhaven.com/a/brick_wall_08) | Amal Kumar | 1.90 m |
| 1 | Glazed strips | [Long White Tiles](https://polyhaven.com/a/long_white_tiles) | Sergej Majboroda, Jenelle van Heerden | 1.27 m |
| 2 | Lime render | [White Plaster 02](https://polyhaven.com/a/white_plaster_02) | Rob Tuytel | 1.00 m |
| 3 | Cut stone | [Stone Tile Wall](https://polyhaven.com/a/stone_tile_wall) | Charlotte Baglioni | 2.00 m |
| 4 | Red hardwood | [Rosewood Veneer 1](https://polyhaven.com/a/rosewood_veneer1) | Jenelle van Heerden | 2.43 m |
| 5 | Roof ceramics | [Grey Roof Tiles](https://polyhaven.com/a/grey_roof_tiles) | Rob Tuytel | 3.00 m |
| 6 | Anodised aluminium | [Metal050A](https://ambientcg.com/view?id=Metal050A) with layer 7 water marks | Lennart Demes | 1.20 m* |
| 7 | Glass deposits | [SurfaceImperfections011](https://ambientcg.com/view?id=SurfaceImperfections011) | Lennart Demes | 1.70 m* |

[Poly Haven licence](https://polyhaven.com/license) · [ambientCG licence](https://docs.ambientcg.com/license/) · [CC0 legal text](https://creativecommons.org/publicdomain/zero/1.0/legalcode)

\* The two ambientCG records have no measured footprint. The artist chose the
period for those layers. Metal050A is a procedural substrate. The glass uses
the photographed stain pattern and its derived normal for imperfections, with
view-dependent reflections, a separate roughness response and room lighting
computed in Godot. The source catalogue classifies the marks as PBRApproximated.

Four panoramas from Poly Haven informed the work. These CC0 references are
not distributed in the game. They are [Xiequ Yuan](https://polyhaven.com/a/xiequ_yuan),
[Zhengyang Gate](https://polyhaven.com/a/zhengyang_gate) and
[Shanghai Bund](https://polyhaven.com/a/shanghai_bund) by Greg Zaal, and
[Shanghai Riverside](https://polyhaven.com/a/shanghai_riverside) by Alex Radosnov.

Run `python3 tools/facades/pack.py /absolute/path/to/cache` from the repository
root with Pillow and NumPy. Only the supplied 2048² plates are used. The
mobile layers are downsampled to 1024². Each 4 by 2 sheet imports as an
eight-layer Texture2DArray so filtering and mip generation never mix edges
of adjacent plates. The colour array holds sRGB colour and linear AO in A.
The surface array holds OpenGL tangent XY and linear roughness in RGB.
Metallic response is determined by the exposed finish and lacquer coverage.
