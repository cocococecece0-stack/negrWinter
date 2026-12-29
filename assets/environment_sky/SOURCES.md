# Coastal daylight

[Kloofendal 48d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky), Greg Zaal (original), Jarod Guest (sky edits), published 2022-11-19. [Poly Haven CC0](https://polyhaven.com/license).

[Original 2K HDR](https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/kloofendal_48d_partly_cloudy_puresky_2k.hdr) · 5,451,493 bytes · [catalogue](https://api.polyhaven.com/files/kloofendal_48d_partly_cloudy_puresky)

- Provider MD5 `2eba3a4d7eeb23cbfbeca364c97e7980`
- Source SHA-256 `5244534e9cf5b606f2ff513aa00ddb161b0a4826ffd88a0d3bd03ac29247d198`
- Output SHA-256 `5839913b07b198a0cdf02e566a8f30d55c533755c0ed1179122e20fe083541d9`

Blender 5.3.1 [bake](../../tools/environment/coastal_sky.py). Downsample the linear HDR, compress the solar peak and reduce chroma for per-preset tint. Store a 1024 × 512 RGB sky layer, mipmapped ASTC / BPTC. The procedural sky retains its directional light. Overcast and evening profiles retain the [existing sky](../morozov_winter/README.md).
