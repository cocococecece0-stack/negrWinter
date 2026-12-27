# Blender в облаке для negrWinter
Infrastructure lives in `tools/blender/`. It changes no production scene or gameplay code. All tests create an **isolated** Godot fixture, not a city.

## One command (Linux x86_64, no sudo)
From the root of the checkout containing this pipeline:
```bash
bash tools/blender/cloud.sh smoke
```
This verifies SHA-256 of the official Blender **5.3.1** and Godot **4.7.2** stable x86_64 archives, installs the pinned binaries in a local ignored cache, runs the original fixture generator with Blender's embedded Python/bpy, bakes UV albedo, renders a CPU preview, exports three GLBs, imports/re-exports GLB, checks embedded texture dimensions, and imports and instantiates the models in a separate Godot project. It never installs packages system-wide. Requires bash, curl, xz, tar, unzip, sha256sum, Python 3, a working Linux glibc environment and required platform libraries. No GPU is required to bake/render the CPU fixture or run the headless import. The first download is about 480 MB, total installed cache about 1.9 GiB; subsequent runs reuse verified downloads and installed binaries. Do not make or share credentials in the cache. A recreated empty container runs the same command, downloading again if no cache is available. On Codex cloud setups with agent networking off, run `bash tools/blender/cloud.sh install` as the environment setup command (network access must allow the two exact official hosts). Use a cache per checkout/account; don't share mutable users' worktrees.
 
Set optional absolute paths `NEGR_BLENDER_CACHE` and `NEGR_BLENDER_OUT` to put scratch data in writable cloud storage. The defaults are `tools/blender/.cache` and `tools/blender/out`, ignored by Git. No binaries or fixture assets are committed. 
```bash
bash tools/blender/cloud.sh doctor
bash tools/blender/cloud.sh run path/to/your_authoring_script.py -- args
bash tools/blender/cloud.sh export model.blend /absolute/path/mobile.glb --profile mobile
bash tools/blender/cloud.sh export model.blend /absolute/path/pc.glb --profile pc
bash tools/blender/cloud.sh export model.blend /absolute/path/mobile_far.glb --profile mobile_far
```
The exporter accepts local trusted .blend/.glb/.gltf/.fbx/.obj and emits a separate GLB and JSON triangle/image stats. The smoke test proves BLEND and GLB export/re-import; FBX/OBJ entrypoints are provided but not covered by that test. Keep licenses/provenance and original assets in the project manifest, use only assets with clear rights (e.g. CC0), do not blindly execute downloaded scripts or use unknown source models. Blender launches with --factory-startup --disable-autoexec; .blend open uses use_scripts=False. The model author can create buildings, transportation, plants, interiors, animation, UVs, materials, bakes using standard bpy; no editor GUI or AI generation is required. **Not** an automatic asset generator for arbitrary requests. Destruction preparation is separate: author intact model, independently named static fragments, convex/simple collision proxies, test fragmentation/gameplay on a separate game branch. The fixture verifies static collision and skeletal animation, not destruction physics or a real city.

## Profiles
The supplied defaults (`profiles.json`) simplify static meshes above a threshold, skip skinned meshes, morphs, existing vertex groups, collision proxies and animated meshes, and cap raster dimensions preserving aspect. Mobile 1024 max and 50% target for expensive static meshes, far 512 and 20%, PC up to 4096/no decimation. Adjust per asset using --ratio; visual inspection is mandatory, this is not production-quality retopology. Keep originals and exported profiles separately. In Godot, configure platform texture import VRAM compressed + ASTC for mobile when available, mipmaps for 3D, normal maps correctly flagged, appropriate LOD distances and simple collision. This pipeline verifies actual GLB texture dimensions, not iOS ASTC encoding, A13 FPS, thermal behavior, or automatic in-game LOD switching. 
The smoke fixture contains beveled geometry, a UV-unwrapped real Cycles-baked albedo, embedded painted-metal trim, high-poly valve, deform bone with an animation clip, Godot collision suffix, three profiles. Headless Godot instantiates all three and checks materials/triangles, skin, animation and collision. The CI additionally attempts a real software Vulkan Mobile screenshot of the fixture; `bash tools/blender/cloud.sh preview` requires xvfb-run, a graphics driver and already generated output. All renders are synthetic proof of toolchain; no physical iPhone test.

## MCP: optional local stdio bridge
```bash
bash tools/blender/cloud.sh mcp-test --build
```
Python stdlib only; JSON-RPC handshake tools/list and tools/call for supported revisions 2024-11-05, 2025-03-26, 2025-06-18. Tests call actual pinned diagnostic and the fixed full demo, reject unknown tools and arguments. The server advertises only `blender_doctor` and `blender_demo`; no arbitrary shell, Python or path input, no open ports, no remote credentials, bounded subprocess output and timeouts. Use normal CLI/bpy authoring for custom work. Do not install a GUI-bound third-party add-on or expose unauthenticated Blender sockets. 

For **a local Codex CLI in the same authorized cloud container**, if custom MCP configs are supported, opt in from the trusted repo:
```bash
codex mcp add negrwinter_blender -- python3 "$(pwd)/tools/blender/mcp_server.py"
codex mcp list
```
Restart/start a separate CLI session as appropriate and confirm the server appears and an actual doctor tool call works. Do not overwrite managed Codex configurations. Hosted Codex and ChatGPT Web do not necessarily load a repository/CLI MCP config; this stdio subprocess verification is **not** evidence of registration in the already-running hosted product. No remote MCP endpoint is published. CLI command works even if hosted registration unavailable. The five accounts each must use their own authorized cloud environment and Git checkout, with the same script; one account's install does not automatically grant MCP access on another. 

## Sources and licenses
- [Blender release directory/checksums](https://download.blender.org/release/Blender5.3/), [Blender license](https://www.blender.org/about/license/), [Blender CLI](https://docs.blender.org/manual/en/latest/advanced/command_line/arguments.html), [bpy API](https://docs.blender.org/api/current/).
- [Godot stable releases](https://github.com/godotengine/godot-builds/releases), [3D import configuration](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/index.html), [Godot MIT license](https://godotengine.org/license/).
- [Codex MCP documentation](https://learn.chatgpt.com/docs/extend/mcp?surface=cli), [Cloud environments](https://learn.chatgpt.com/docs/environments/cloud-environments), [ChatGPT custom MCP](https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt), [MCP 2025-06-18](https://modelcontextprotocol.io/specification/2025-06-18).
- [MCP for Blender](https://github.com/ahujasid/mcp-for-blender): GUI/socket-oriented, not installed here; upstream license and security differ by release. No third-party MCP library is installed.
- Original smoke geometry/materials are generated solely for this project; no external graphical assets are shipped. Blender and Godot binaries remain downloads, under their original licenses.

## Universal prompt for another account
"Clone/open your authorized negrWinter checkout. Obtain the tools/blender/ and docs/BLENDER_CLOUD.md infrastructure from the approved Blender infrastructure PR/commit without merging or overwriting your city branch. Run `bash tools/blender/cloud.sh smoke` (or `install` during environment setup and smoke later), then `doctor`. If possible run `mcp-test`; don't claim hosted MCP registration if tools are not actually visible. For production assets create trusted bpy scripts via `run` and export mobile/PC/far GLB via `export`, preserve originals/licenses and verify real Godot imports. Use the existing city branch, no main edits, no binaries in Git and no additional paid credits. Report actual status and limitations."
