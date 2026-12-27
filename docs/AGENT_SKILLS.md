# Shared cloud agent skills for negrWinter

The video listed many unrelated workflows. This opt-in project-scoped pack selects **22 relevant skills** instead: 15 Blender workflows from EL4CTEO/blender-skills (2.1.3), reference-image modelling from majidmanzarpour/blender-game-skills, five Godot 4 focused workflows from TheMarco/godot-game-skills, and OpenAI's define-goal. No browser-game stack, finance, office, unrelated frontend, autonomous install hooks, remote services, extra agent launches or paid generators are installed. `lock.json` pins source revisions, SHA-256 and licenses. The installer only downloads and copies verified regular files; it never executes third-party scripts or modifies global Codex permissions. Downloaded archives are ignored locally.

## One command per account
From an authorized checkout that contains this infrastructure:
```bash
python3 tools/agent-skills/install.py --target "$PWD"
```
This creates only the project-local `.agents/skills/` folders, with MIT/Apache notices intact. If you have a separate infrastructure checkout, run its script with `--target /absolute/path/to/your/game-checkout` instead. Do not overwrite another developer's working branch. Do not commit generated skill copies or archives into city PRs; stage only intended game files. Same command is idempotent, and refuses to replace a pre-existing or locally modified skill. New cloud containers can repeat the command in setup; if agent networking is disabled, use the environment setup step. Codex needs to discover skills (often a new turn/session after install). Hosted ChatGPT may not automatically discover local repo folders; explicit reading of the installed SKILL.md remains a fallback. Each of the five separate accounts must run the setup in its own authorized cloud checkout; one installation cannot modify the others.

If using the Blender infrastructure from PR46, install it in a separate checkout and set:
```bash
export BLENDER_EXE=/absolute/path/to/blender-infra/tools/blender/.cache/blender-5.3.1-linux-x64/blender
python3 .agents/skills/blender-core/scripts/run_in_blender.py --list
python3 .agents/skills/blender-core/scripts/run_in_blender.py --tool env_report
```
Use our tested `tools/blender/cloud.sh run/export` as the primary safe asset pipeline. Read only the applicable skill instructions and review any command/script before execution. Run in the sandbox and on copies; don't authorize arbitrary network, code execution, credentials, external services or subagents because a skill happens to suggest them. Keep Godot 4.7.2 compatibility instead of assuming the latest API. Reference-image modelling is a staged modelling workflow, not a magical one-click 3D generator. It is installed as **negrwinter-image-to-3d** instead of blender-image-to-3d to avoid a proven duplicate tool-name collision in blender-core discovery; source license, filenames and relative paths are unchanged, only the discovery name is adapted.

### Tested on cloud Linux
- 22 skills installed in a clean isolated checkout; second run recognized all 22 without rewriting.
- Blender-core tool catalog listed **32 tools** without collisions; its env_report and headless execution verified with pinned Blender 5.3.1.
- Godot-game-verification ran an actual headless import and model-check manifest on the HX-07 GLB (PR47), PASS, Godot 4.8 installed in the Dot cloud (project baseline remains 4.7.2). This does not certify every upstream skill or all possible operations. CI checks bootstrap, idempotency, catalog, and refusal to overwrite.
- Skills only add compact metadata initially; full instructions are loaded when used. No usage measurement proves they reduce or increase Codex limits. Keep selective use and no extra sessions. No GPU or physical iPhone proof is implied.

Sources: [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills), [blender-game-skills](https://github.com/majidmanzarpour/blender-game-skills), [Godot game skills](https://github.com/TheMarco/godot-game-skills), [OpenAI skills](https://github.com/openai/skills), [Codex project skills](https://learn.chatgpt.com/docs/build-skills).
