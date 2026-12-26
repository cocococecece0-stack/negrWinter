# Native city art

The runtime loads Godot imported meshes and textures; it never rebuilds vertex data from JavaScript or JSON.

- **Quayside**: the fourteen avenue buildings carry their own independent, distance-culled detailing: recessed doors, glazing, brass transoms and door pulls, paired lanterns, canopies, projected balconies, balusters, stringcourses, parapets, rooftop louvres and a signed shop fascia. Materials and meshes are shared. The front follows its parent, so gameplay can remove/restore a building without leaving floating shop windows.
- **Districts**: static façades, trim and forest props are instanced per material in 192 m cells. The stone façade uses world-space grain and anti-aliased apertures with an area-averaged far pattern. Its opaque windows reflect the scene environment; simulated interiors use a view vector in wall space, not screen coordinates.
- **Scan sources**: the five credited Poly Haven objects in `assets/scans` are GLBs of the project's original 41,551 triangles total. Godot's scene importer generates tangents, shadow meshes and distance LODs. Textures stay external/shared. This avoids gameplay-thread base64 and tangent generation on startup.
- **Close ground and sandstone**: two real 2048² material sets, each with albedo, OpenGL normal and linear AO / roughness / metallic (ARM). See `assets/detail/SOURCES.json` for Poly Haven source URLs, license and SHA-256s. Original input size for these six files: 9,816,105 bytes. These are new 2K downloads, not upscales. Each import enables mipmaps and GPU compression for ETC2 (mobile) and S3TC (desktop). The ARM roughness mip chain is informed by its normal map; materials request anisotropic filtering. Other scans intentionally keep their existing 1K maps.
- **Light and water**: the photographed HDR panorama keeps directional colour through weather changes. Solid stone has nonmetallic wet patches with smoother specular highlights; fine rain ripples fade below pixel size, avoiding screen-space reflection history or fluorescent puddles. Groundwater does not move the rocks. Snow is a pale, rough surface deposited on the cold shore.
- **Regression check**: after Godot import, run `godot --headless --path . --script res://native/tests/test_city_art.gd`. It validates all six 2K inputs, five imported meshes and tangent streams, the fourteen parented fronts and six retained gates. Headless checks are not evidence of iPhone frame rate or final GPU output.

## Environmental art revision

The forest no longer uses spheres, truncated cones or stacked boxes for trunks.
Eight baked, original tree GLBs model tapering trunks and roots, forked limbs and
tens to hundreds of leafy branch cards. Their silhouettes use genuine Poly Haven
photographs of leaves and fir needles, with alpha masks recombined into 1024×512
atlases. Bark and forest ground use full-color photographs and normal maps.
There are two species, each with two independently varied branch structures,
each at near and far mesh complexity:
- Broadleaf: 5,564 near / 1,222 far triangles per tree.
- Silver fir: 6,070 near / 994 far triangles per tree.
The full original Poly Haven tree meshes would add hundreds of megabytes of
geometry. Instead the textures are CC0 inputs to original optimized geometry,
not claims to have imported their full models.

The engine batches trees and grass into spatial cells with native MultiMesh,
explicit near/far distance ranges and distant shadow exclusion. The avenue now
has raised concrete sidewalks, limestone curbs, tree beds and plants, and
the observatory has natural forest framing and path detail. Four material layers
on buildings include weathered red brick, sandstone, plaster and dark dielectric
glass. Storefronts now have shallow room geometry, transparent glazing, shelving,
books/café/cinema display details, differentiated awnings and fixtures. 
The existing building roots and original collision envelopes remain unchanged.

These are actual native assets. See `assets/environment/SOURCES.json` for CC0
photo provenance and `tools/build_woodlands.py` for original offline mesh generation.
The game never requires the authoring tool. Material imports are mipmapped and
VRAM-compressed, with alpha coverage in foliage mips. Completed end-to-end
rendering still requires the GPU screenshot/physical device acceptance checks.

## Streetscape art revision

After inspecting the Vulkan screenshots, the city gains 34 original cast-iron
Poly Haven street lamps with glass and distinct bulb materials, eight real
outdoor table/chair sets, and 259 real architectural module instances on
five heritage facades. Geometry and PBR images are sourced from three original
CC0 glTF assets (street_lamp_01 by Josh Dean; outdoor_table_chair_set_01 and
modular_urban_apartments_facade by James Ray Cock), credited with download
provenance in assets/streetscape/SOURCES.json. The apartment source was
losslessly subset to six chosen mesh modules, with the original vertex buffers,
UVs and materials. The existing road-facing building dimensions/collisions
and 14 parented shopfronts remain unchanged. Left and right streets now have
distinct architectural styles. The cobblestone UV frequency is increased
from .36 to .67 cycles/m, yielding smaller, physically more plausible setts.

Street bulbs, their local lights, and façade interior illumination have
independent day/night controls rather than borrowing the story's emissive
effects. city.set_daylight(true) disables local street lights and dims visible
bulbs, shop fixtures and procedural windows.

Native scene acceptance check: STREETSCAPE: 34 real lamps · 8 real cafe sets ·
259 facade modules, and daylight toggles verify that the imported bulb
material is affected and story emission is untouched. See MESH_INVENTORY.md
for actual triangle counts and their limitations.
