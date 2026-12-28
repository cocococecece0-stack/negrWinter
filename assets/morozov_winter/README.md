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
