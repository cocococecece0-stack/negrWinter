# Street assets

Poly Haven publishes the source assets under [CC0 1.0](https://polyhaven.com/license). The [manifest](SOURCES.json) records the original glTF, buffers, maps, SHA-256 digests and derived files. No audio is included.

The models were prepared in Blender 4.3.2 at their authored scale. Static parts use a joined mesh with applied transforms and evaluated rigs. The power cabinet keeps the original pivot and a separate door. The cabinet body was reduced to 6,600 triangles and the metal toolbox to 3,500 using collapse decimation. Godot generates mesh LODs on import. The original 1K colour, OpenGL normal and packed occlusion/roughness/metallic maps use mipmaps and high-quality VRAM compression (ASTC on iOS, BPTC on desktop).

The Morozov workbench uses the [bench vice](https://polyhaven.com/a/bench_vice_01) and [metal toolbox](https://polyhaven.com/a/metal_toolbox). The working [power box](https://polyhaven.com/a/power_box_01) is mounted on an original stand. The gameplay collision and save data stay independent of the meshes.

Morozov uses [Snow 05](https://polyhaven.com/a/snow_05) at 3 m per repeat, with a pair of tyre tracks in each lane, and [Snow 01](https://polyhaven.com/a/snow_01) at 2 m on pedestrian surfaces. [Concrete Slab Wall 02](https://polyhaven.com/a/concrete_slab_wall_02) covers 2.1023 m of weathered precast concrete. The manifest includes physical measurements from the Poly Haven asset catalogue and the three unmodified 1K JPEGs per surface. Diffuse is sRGB. Tangent normals and packed AO, roughness and metalness are linear.

Aurelia's Copper Quarter uses [Factory Brick](https://polyhaven.com/a/factory_brick) on its walls at 1.5 m per repeat. The four venues share [Marble 01](https://polyhaven.com/a/marble_01) at 1.5 m with independent brass inlays. The tangent frame follows the slab. Only the inlay follows the venue layout.

Xinhai uses [Stone Pavers](https://polyhaven.com/a/stone_pavers) on canal crossings and quays and [Dark Wood](https://polyhaven.com/a/dark_wood) for teak joinery and ferry planks. Both cover 2 m. The paving scan supplies actual joints. Its occlusion map controls where the rain film fills low spots.

## Xinhai lantern hall

[Chinese Commode](https://polyhaven.com/a/chinese_commode) by Kirill Sannikov, Poly Haven CC0. In Blender 4.3.2 the three drawers were joined with the cabinet and decimated to 2,450 triangles. The original UV layout, 1K diffuse, OpenGL normal and ORM are retained. Each pair fits the existing 4 m display, with a second pair facing the opposite aisle. Bounds and material residency follow the streamed hall. The publisher does not specify the capture method.

[Chinese Screen Panels](https://polyhaven.com/a/chinese_screen_panels) by Kirill Sannikov, Poly Haven CC0. Both original leaf meshes (420 and 364 triangles) share the unaltered 1K maps. The two leaf types are instanced separately with a shallow fold to cover the ten bays of the lantern hall. The original ferry frontage is the distant proxy beyond 44 m. No new collision surfaces or light sources. The source catalogue specifies wood, wear and dimensions but does not confirm photogrammetry.
