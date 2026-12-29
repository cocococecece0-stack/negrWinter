# Licence and attribution

The content of this dataset is CARLA 0.9.16's assets (towns, vehicles, props, walkers),
converted to USD. CARLA's assets are licensed under the Creative Commons Attribution 4.0
International licence (CC BY 4.0), https://creativecommons.org/licenses/by/4.0/legalcode,
by the CARLA team (Computer Vision Center, https://github.com/carla-simulator/carla).

Changes made: exported from CARLA's Unreal Engine 4.26 editor with NVIDIA's SimReady
converter, re-packaged per town and per actor, with a physics layer per town
(`<Town>_physics.usda`) and catalogue files (`vehicles.json`, `props/props.json`,
`walkers/walkers.json`) added by NEWSLab, National Taiwan University, 2026-10. The added files
are offered under the same licence.

If you use it, credit CARLA (Dosovitskiy et al., "CARLA: An Open Urban Driving Simulator",
CoRL 2017) and link this dataset.

Vehicle makes and model names, logos and badges on the models are trademarks of their
owners. The licence covers the 3D content, not those marks.

## Pacific adaptation for negrWinter

CARLA team, Dosovitskiy et al., *CARLA: An Open Urban Driving Simulator*, CoRL 2017. [NEWSLab NTU USD conversion and exact vehicle files](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/tree/38347e26ab35c223492235de06234b614430f664/vehicles/vehicle.mercedes.coupe_2020), [source notice](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/raw/38347e26ab35c223492235de06234b614430f664/NOTICE.md), [catalogue](https://carla.readthedocs.io/en/latest/catalogue_vehicles/). Derived geometry and liner maps here remain under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). No endorsement is implied.

The supplied archive matched the upstream revision's blob/LFS hashes. Only the mesh and M_Interior_d, M_Interior_n and M_Interior_ormh are adapted. Changes include removing grille, steering, hub and rear emblems, neutralising badge UVs and registration plates, retaining outer glass, remapping axes, fitting chassis, splitting steering and door groups, reusing wheel resources, reducing topology, resizing maps and converting the UE normal Y channel on Godot import. Imported liner size is 1024 square. No original trademarks, exporter libraries, vendor code or default textures are required at runtime.

From the unpacked source directory containing vehicles/, set T to the absolute tools/playability/fleet directory and OUT to the absolute assets/transport/pacific directory.

```sh
python3 "$T/source.py"
bash "$T/finish.sh" "$OUT"
blender -b -t 2 --python-exit-code 1 -P "$T/coupe.py" -- "$OUT"
```

OpenUSD 26.11, ImageMagick and Blender 4.3.2. SHA-256 input manifest in tools/playability/fleet/coupe.sha256. Keep the Godot import settings. After import run `godot --headless -s tools/playability/fleet/audit.gd` at the project root.
