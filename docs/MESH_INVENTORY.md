# Native geometry inventory

Run after an editor import:

    godot --headless --path . --script res://native/tests/mesh_inventory.gd

The counter walks actual Godot scene-tree MeshInstance3D and MultiMeshInstance3D
objects, counts Mesh.get_faces()/3, and multiplies by the instantiated mesh count.
It separately reports particle draw-mesh capacity. It counts distinct Mesh
resources once in the unique inventory. It does not measure submitted/rendered
triangles per frame (headless rendering does not reproduce frustum/occlusion
culling, automatically selected mesh LOD, shadow passes or actual hardware).

## Baseline before streetscape revision (e162a670cd95be94a773f47238ae4d16ff511772)

Measured with Godot 4.8 immediately after full native scene construction, excluding
particle draw capacity:

| Category | Instanced triangles |
|---|---:|
| Static city, scanned rocks, spire, details | 5,938,778 |
| Near tree tier (1,234 trees) | 7,059,268 |
| Far tree tier (1,234 alternative instances) | 1,420,852 |
| Grass | 263,568 |
| Courier (all forms, including currently hidden geometry) | 39,628 |
| Coupe | 85,164 |
| Leviathan | 39,808 |
| Retreat | 2,186 |
| Other | 11,608 |
| **Both alternative tree tiers** | **14,860,860** |

One alternative per tree changes the theoretical full-map inventory to
**7,801,592–13,440,008** triangles before camera culling. Distinct resources:
436, containing 287,834 triangles including standalone particle draw meshes.
Particle geometry capacity: 7,296 additional triangles.

## Streetscape revision (measured with unchanged baseline actors)

Static category now contains 7,568,034 triangles. Total instanced inventory
including both alternative tree tiers: **16,490,116 triangles**. Theoretical
full-map one-tier interval: **9,430,848–15,069,264 triangles**. Distinct resources:
445, containing 337,778 triangles including particle draw meshes.
These numbers will change with the separately implemented actor/vehicle model and
scene revisions; rerun the counter against the integrated release.

A visually convincing image is not guaranteed simply by increasing these sums.
Material accuracy, shape/design, physically plausible light, coherent scales and
effective GPU visibility management are more important than the inventory alone.

### Concurrent city-detail integration
The 960 extra batched cubic detail instances from main commit d6277178 were
preserved; their two ambiguous local variable types were made explicit.
Final integrated inventory: 16,501,636 instantiated triangles including both
tree LOD tiers (9,442,368–15,080,784 with one tier selected per tree; before
camera and mesh LOD culling), excluding particle capacity. Unique resources:
445 meshes, 337,778 triangles. Native import and all seven test scripts plus
touch campaign smoke passed after integration.
