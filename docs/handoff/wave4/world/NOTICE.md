# Attribution for redistributed meshes

NVIDIA, [SimReady assets](https://huggingface.co/datasets/nvidia/simready-assets/tree/c87614185fef57102b9c9dc1d44b5fa7a2a5d844), [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/). Retain this notice and [the recorded source URLs and hashes](SimReady.json) when redistributing the adapted meshes. NVIDIA does not endorse this adaptation.

|Source geometry | Local mesh | Triangles L0 / L1 | Use |
|---|---|---:|---|
|cleaning_bucket_iron_a01|Pail|1480 / 252|Service counter |
|container_bottle_clay_a01|Clay|924 / 184|Pottery on active desk |
|crate_plywood_a04|Plywood|1780 / 338|Supply yards |

Each object has its own .metadata/LICENSE.txt, verified before conversion. Only the geometry payload was imported. No NVIDIA images, material graphs, media, physics, mass or scripts are shipped. Blender 5.3.1 applied transforms, recentred the floor pivot, reduced and triangulated both LODs, split normals at 38°, weighted retained edges, projected metre UVs and assigned UV2 to existing city finish plates. Z-up metres convert to glTF Y-up. All three are static decorations. No new dynamics or inventory. The runtime GLB includes both tiers. No material licenses are inherited from the USD layer.

To rebuild, place each of the three files listed in SimReady.json under a local directory named for its asset_id, preserving the basenames LICENSE.txt, base.usda and geometries.usd. Run the PR46 cloud.sh helper with `run "$PWD/tools/qa/wave4_world/simready.py" -- /absolute/input "$PWD"` and import the project. No dataset clone is needed.

Street meshes and lettering in world_detail_v4 are project-authored, selectively copied from #125 at 7096a1c88bb317e169bb7e6e38c755f5241dce17 with their generators. The signs use rasterized DejaVu Sans Bold glyphs, no font binaries. New profiles use tools/architecture_identity/build.py. PBR inputs are existing city colour / NormalGL / ORM plates in [street_sources.json](../../../../assets/architecture_identity/street_sources.json) and the existing refinement materials. No new texture sets, third-party logos or private references are distributed.
