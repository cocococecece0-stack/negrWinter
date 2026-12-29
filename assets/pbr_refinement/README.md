# PBR finish sources

All photographic channels are [Poly Haven CC0](https://polyhaven.com/license).
All references are for visual comparison only. The original assets and
attribution remain in the project. No image synthesis or noise.

The canal triplet is rebuilt with `python3 tools/pbr_refinement/river.py`.
1024², 2×2 cells with a 16 px wrapped margin. Plates in reading order
are [grey roof tiles](https://polyhaven.com/a/grey_roof_tiles) 3 m,
[dark wood](https://polyhaven.com/a/dark_wood) 2 m,
[brick wall 12](https://polyhaven.com/a/brick_wall_12) 1.9 m and
[box profile sheet](https://polyhaven.com/a/box_profile_metal_sheet) 2 m.
Originals in [facades](../morozov/facades/SOURCES.json) and
[streets](../streets/SOURCES.json). A red lacquer over wood and a glazed
tile finish are game material choices. The shipyard keeps painted metal.

Other districts share existing maps in memory. Northern caps sample
[snow 01](https://polyhaven.com/a/snow_01) 2 m. Metalwork in Aurelia
samples [blue metal plate](https://polyhaven.com/a/blue_metal_plate)
2.5 m with the [matching ARM](../architecture/SOURCES.json). Noctis
uses the roof and iron cells of the existing [guild plate](../noctis/).

## Street and wall plates

Run `python3 tools/pbr_refinement/condition.py` with Pillow, NumPy and SciPy
from the repository root. This conditions original photographs in linear
light, with wrapped filters, and renormalizes the tangent-space vectors.

* [Precast Stone Paving](https://polyhaven.com/a/precast_stone_paving),
  Dimitrios Savva, 2.24 m. [Source](../two_city_v5/SOURCES.md).
  The four 560 mm courses are unchanged. Sample the wide grout through a
  narrower profile, including photographed chips and displaced bed height.
  RGB, NormalGL, ORM and height use the same remap. A retains displacement.
* [Castle Wall Slates](https://polyhaven.com/a/castle_wall_slates), Rob
  Tuytel, 2.5 m. Recover the midtones of the wide courses while retaining
  mortar and mineral variation. Reuse the exact [original ARM](../noctis/SOURCES.json)
  because its red and green channels also control drainage on the floor.
* [Asphalt 05](https://polyhaven.com/a/asphalt_05) by Amal Kumar, 2 m,
  [Concrete Pavement 02](https://polyhaven.com/a/concrete_pavement_02)
  by Charlotte Baglioni, 1.8 m. Separate exposed aggregate from binder
  using source AO and local reflectance, and resolve concrete pores on
  the 450 mm squares. [Original ARM and provenance](../aurelia_art/sources.json)
  remain unchanged, including both film profiles.
