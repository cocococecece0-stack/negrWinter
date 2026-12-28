# Morozov winter materials

[Overcast Soil (Pure Sky)](https://polyhaven.com/a/overcast_soil_puresky)
by Sergej Majboroda and Jarod Guest, [Poly Haven CC0](https://polyhaven.com/license).
[2K Radiance HDR](https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/overcast_soil_puresky_2k.hdr)
MD5 `877caf0680d7269037995f6567a67103` from the provider's files API.
`tools/morozov_winter/clouds.py` derives an achromatic, highlight-compressed
equirectangular layer for the procedural sky and its radiance map. Weather supplies
the colour and exposure. The visual reference images are not game resources.

`rooms.png` is an original 1024 × 512 Cycles bake. Run the self-contained
`tools/morozov_winter/rooms.py` with a PNG output path after `--`. Eight
orthographic cutaways share one sheet. The shader clips the view ray to
each virtual room and shifts the foreground fabric separately. The rooms
contain no imported models, imagery or fonts.

`wheel.glb` is original Blender geometry authored in
`tools/morozov_winter/wheel.py`. Its UV lanes separate tread, turned lip,
cast split spokes and the brake disc in the single parked-wheel material.
The working file is generated outside the game tree. Export via the isolated
PR 46 tool with `--profile mobile --ratio 1` or `--profile pc`. The shipped
18,384 byte GLB contains one 386-triangle mesh reused by both profiles.
The paint and glass share the previously licensed facade panorama and
mineral deposits from [the North kit](../north/SOURCES.md).

`surround.glb` is original mitred joinery, 5,856 bytes and 80 triangles.
No third-party geometry, images or fonts. Run `tools/morozov_winter/surround.py`
under bpy with an output directory after `--`, then PR 46 export of the
generated `surround.blend` with `--profile mobile --ratio 1`. Local export
used Blender 4.3.2. The 2.72 × 2.24 m frame is centred at the aperture.
UV.x selects the casing, bevel and rubber seal. Parts.surround transforms
normals by inverse scale and maps the strips to existing Morozov materials
in the opaque facade batch. The shell underneath keeps its own reveal in
the distant index set. Both device profiles share this GLB.

The GLB SHA-256 is `c21be96ad5d7fcb59509fd2134edae65915a56eb2b3334e4844f975d6dfd722b`.
The plinths, civic tile courses and shelter glass use [existing Poly Haven CC0
records](../morozov/facades/SOURCES.json). Casing, glazing and wet road
response reuse the same imported texture resources. No reference image or
new external photograph is embedded in the geometry.
