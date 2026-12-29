# Architectural orders

Original metre-scale meshes authored here in Blender, CC0-1.0. Rebuild from the
repository root with Blender 4.3.2 and Pillow using
`python3 tools/architecture_identity/pack.py` then
`blender -b --factory-startup --python-exit-code 1 -P tools/architecture_identity/build.py -- morozov`.
Godot supplies the single surface material. UV0 is planar per face at real
module scale. UV2.x stores a finish slot, UV2.y stores a recess multiplier.
Far meshes omit the small returns but keep the same origin and structural span.

The 1024 px diffuse (sRGB), nor_gl (+Y) and arm (linear R occlusion,
G roughness, B metallic) plates are repacked from four existing
[Poly Haven CC0](https://polyhaven.com/license) scans in the same order.

* [Concrete Slab Wall 02](https://polyhaven.com/a/concrete_slab_wall_02), 2.1 m repeat
* [Brick Wall 006](https://polyhaven.com/a/brick_wall_006), 3 m
* [Rusty Metal Sheet](https://polyhaven.com/a/rusty_metal_sheet), 2 m
* [White Sandstone Bricks](https://polyhaven.com/a/white_sandstone_bricks), 2 m

The first three come from [masonry and joinery](../morozov/facades/SOURCES.json)
with the original wrap margins. The fourth comes from
`assets/detail/white_sandstone_bricks_*_2k.jpg` with the same 16-pixel borders
added during packing. No reference artwork or illumination is baked into albedo.

Pass `aurelia`, `xinhai` or `noctis` instead of `morozov` to rebuild
the other Blender libraries. Run Godot 4.7.2 import after exporting. Keep
generated mesh LODs disabled since each named solid has a paired `Far` mesh.
The game material uses the photographed oxide colour to limit the exposed
conductor contribution on sheet metal and brass. The baked channel remains
unchanged. Physical dimensions and run results are recorded in the
[architecture handoff](../../docs/handoff/ARCHITECTURE_IDENTITY.md).
