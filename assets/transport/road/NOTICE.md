# CARLA road vehicles

CARLA Team, Computer Vision Center. CARLA 0.9.16, [project and licence](https://github.com/carla-simulator/carla), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Dosovitskiy et al., “CARLA: An Open Urban Driving Simulator”, CoRL 2017. USD conversion from Unreal Engine 4.26 by NEWSLab, National Taiwan University, October 2026, [dataset](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/tree/38347e26ab35c223492235de06234b614430f664), same licence. No endorsement. Marks on vehicles belong to their owners and are outside this licence.

Each source URL is the following prefix followed by its literal path in [sources.sha256](sources.sha256). This covers all 15 vehicles, geometry payloads, wheel placements, the 39 texture maps and the source notice. Pacific GT has a separate notice one directory above in pacific.

    https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/resolve/38347e26ab35c223492235de06234b614430f664/

Modifications for negrWinter include chassis alignment, panel selection, weld and split normals, omission of licence plates and selected badges, new steering pivots, simplified meshes, UV2 traffic tags, repacking source textures, dropping height and flipping the green channel of normals on Godot import. Original albedo, normal and packed AO/roughness/metal inputs are used where available. Older traffic vehicles use separate shader finishes. See tools/mobility/prepare.py for the per-model source mapping and tools/mobility/assemble.py for Blender export.
