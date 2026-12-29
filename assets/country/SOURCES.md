# Watershed

All nine 1024 px JPEGs are original [Poly Haven CC0](https://polyhaven.com/license) maps. The importer stores colour as sRGB, OpenGL +Y normals and AO/roughness/metallic as data. Each download matched the file API MD5 before import. SHA-256 below.

* [Forest Ground 04](https://polyhaven.com/a/forest_ground_04) by Rob Tuytel and Rico Cilliers, 3.15 m
* [Rock Face 03](https://polyhaven.com/a/rock_face_03) by Dario Barresi and Rico Cilliers, 2.70 m
* [Leafy Grass](https://polyhaven.com/a/leafy_grass) by Charlotte Baglioni, 2 m

* [forest_ground_04_diff_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/forest_ground_04/forest_ground_04_diff_1k.jpg) `50a4dda30875020c64385261aa7e00e2155b592302fa6794165f58fae73cbd2c`
* [forest_ground_04_nor_gl_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/forest_ground_04/forest_ground_04_nor_gl_1k.jpg) `9c3a0200e02ce40edffbbf9f5f623ef08ea9b1b7812b556182ec978f88887151`
* [forest_ground_04_arm_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/forest_ground_04/forest_ground_04_arm_1k.jpg) `1dea651a5626530a08544804a616847bfb47b97bb93ecb8c84f13c4f1d498d83`
* [rock_face_03_diff_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face_03/rock_face_03_diff_1k.jpg) `ea48e0e47ad42c8bd312476178b1248ec66f0eb19156a26a1c222f2a40caaf2d`
* [rock_face_03_nor_gl_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face_03/rock_face_03_nor_gl_1k.jpg) `c6423169583f31715cf0636954bad524e806848a5f2861fcea6794275f726ff0`
* [rock_face_03_arm_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rock_face_03/rock_face_03_arm_1k.jpg) `a1f8e60eaf4f119071840e36e165d3a9185be62bd3ac7068ab6d886aa639d29f`
* [leafy_grass_diff_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/leafy_grass/leafy_grass_diff_1k.jpg) `cfa40bc9d9417d1852db8753a8d5917f110c40101179f63543c382e39bc05e4a`
* [leafy_grass_nor_gl_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/leafy_grass/leafy_grass_nor_gl_1k.jpg) `832328216adc0a7e1f70a31d5ee48c9ab7f2152d83816122736cf42ac4b2ebd6`
* [leafy_grass_arm_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/leafy_grass/leafy_grass_arm_1k.jpg) `95432451cb2693794459fe7ea339ea9ffdb5959c40373740f80a4aa1703f089d`

The silhouette textures silver_fir.png and broadleaf.png are orthographic Cycles bakes of the existing silver_fir_0_near and broadleaf_0_near meshes at 13.4 m across. See tools/country/canopy.py, assets/environment/SOURCES.json and assets/two_city_v5/SOURCES.md for the underlying CC0 bark and branch imagery. Generated in Blender 4.3.2. They are distant representations only. Near and middle ranges share the original meshes and wind materials.

All six new GLBs were authored for negrWinter in tools/country/wayside.py and exported by Blender 4.3.2. They contain original geometry and metre UVs. No images or third-party meshes are embedded. Runtime material selection uses the red vertex channel. The shader reuses the repository's CC0 dark_wood, concrete_slab_wall_02, blue_metal_plate and castle_wall_slates scans. The tower uses a steel lantern cage and a single nearby warm light. The UHF mast actuator uses the existing transport switch noise from assets/transport/door.ogg.
