# Articulated fleet V3

CARLA Team, Computer Vision Center, CARLA 0.9.16. Dosovitskiy et al.,
*CARLA: An Open Urban Driving Simulator*, CoRL 2017. UE 4.26 to USD by
NEWSLab, National Taiwan University, October 2026. All twelve GLBs in these
four folders are adaptations under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
[Original project](https://github.com/carla-simulator/carla) ·
[dataset](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/tree/38347e26ab35c223492235de06234b614430f664)
· [source licence](https://huggingface.co/datasets/jerry73204/carla-0.9.16-isaac-usd/blob/38347e26ab35c223492235de06234b614430f664/NOTICE.md).
No endorsement or licence for trademarks. Original plates and identified
emblems excluded. Names below are fictional.

| Directory, mobile / pc / far | Source under vehicles/ | Work on the mesh and materials |
|---|---|---|
| swiftlet, Swiftlet 16 | vehicle.nissan.micra | Reparent door shells, pulls, mirrors and headlights. Separate steering and interior cards. Shared detail and cabin tiles 0–1. |
| livery, Lantern L8 | vehicle.ford.crown | Remove duplicate panes, separate steering wheel, fix rear closures to body, preserve hinged front doors and roof sign. Tile 4. |
| porter, Porter 8 | vehicle.volkswagen.t2 | Bisect two door apertures, split mirrors, panes, seats and wheel covers. Metre UV projections and fittings shader, no original texture kit. |
| vector, Vector E6 | vehicle.audi.etron | Separate swept frame, glass, mirrors, door pulls and skirt islands. Wheel and detail tiles 7 and 6. |

See [parent notice](../NOTICE.md) for the precise source URL prefix and
[sources.sha256](../sources.sha256) for each literal path, source hash and
NOTICE. All four variants use metric alignment, merged coincident vertices,
sharp edges, weighted normals, articulated donor wheels, donor seating and
calibrated steering axes. The cab electronics, calipers, projectors, wipers
and pedal rigs use the existing fittings library. No new texture downloads at
runtime. The existing street/liner, liner_gl and liner_orm plates use CARLA
CC BY 4.0 with Y inversion on normal import. The existing fittings atlas
uses [CC0 sources](../../../interior_world/SOURCES.json).

From the game root with Python, usd-core 26.11, scipy, numpy and the PR46
Blender 5.3.1 wrapper. Populate RAW with NOTICE.md and the four source
directories above, preserving hierarchy, with only the files listed in
the parent manifest. Use a fresh empty scratch directory. No collision
payload is required. Godot uses its own body sweeps.

```sh
python3 tools/mobility/prepare_v3.py "$RAW" "$SCRATCH"
bash "$BLENDER46/tools/blender/cloud.sh" run "$PWD/tools/mobility/assemble.py" -- "$SCRATCH" "$PWD/assets/transport/road/v3"
godot --headless --editor --import --quit
(cd assets/transport/road/v3 && sha256sum -c outputs.sha256)
```

The checksums identify the shipped files. Blender export ordering and the
decimator can vary across builds. Verify a rebuild with imports.gd, glazing.gd,
cabin.gd and garage.gd before regenerating the checksum list.

## Original voyage kit

The voyage pair is original negrWinter geometry authored with Blender
5.3.1. Neither file contains a CARLA mesh or an embedded texture. Both
reuse the project fittings atlas described above. Metric UV0 and finish
indices in UV2 are supplied by the same bevel and sharp-edge export as
the passenger handrails. Build the kit separately from the four donors
before checking outputs.sha256.

```sh
bash "$BLENDER46/tools/blender/cloud.sh" run "$PWD/tools/mobility/assemble.py" -- --voyage "$PWD/assets/transport/road/v3/voyage"
```
