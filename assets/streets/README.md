# Street assets

Poly Haven publishes the source assets under [CC0 1.0](https://polyhaven.com/license). The [manifest](SOURCES.json) records the original glTF, buffers, maps, SHA-256 digests and derived files. No audio is included.

The models were prepared in Blender 4.3.2 at their authored scale. Static parts use a joined mesh with applied transforms and evaluated rigs. The power cabinet keeps the original pivot and a separate door. The cabinet body was reduced to 6,600 triangles and the metal toolbox to 3,500 using collapse decimation. Godot generates mesh LODs on import. The original 1K colour, OpenGL normal and packed occlusion/roughness/metallic maps use mipmaps and high-quality VRAM compression (ASTC on iOS, BPTC on desktop).

The Morozov workbench uses the [bench vice](https://polyhaven.com/a/bench_vice_01) and [metal toolbox](https://polyhaven.com/a/metal_toolbox). The working [power box](https://polyhaven.com/a/power_box_01) is mounted on an original stand. The gameplay collision and save data stay independent of the meshes.
