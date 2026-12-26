# Native courier motion

Eight selected movement clips are from the free Standard releases of the
Universal Animation Library 1 & 2 by Quaternius (CC0 1.0; animation assistance
by Gonzalo Furnier). Source, exact hashes, selected clip names and license
are in assets/animations/.

The files ual1_motion_source.glb and ual2_motion_source.glb preserve the original
selected animation channels and their binary accessors. Unrelated clips,
accessors and buffers are stripped. They import directly into Godot and
can be previewed on their source mannequin. The game's courier uses its
own shaped textile and gear model, not that mannequin.

courier_motion.tres is an ordinary Godot AnimationLibrary. It contains
the source animations retargeted at 30 Hz to 13 rotating joints and
pelvis position. The converter applies the mannequin-to-courier axis
change, preserves segment direction and twist, and maps rotations into
the target parent coordinate systems. Runtime blends the genuine clips
by local movement speed and synchronizes their stride phase. Physics
owns root translation; neither downloaded nor retargeted animations move
the world actor. A small sole-height correction prevents visible
penetration of the walking surface. On air and landing transitions the
native animation controller selects the source takeoff/loop/landing.
During wall traversal the authored ClimbUp_1m clip supplies the pull
movement; wing deployment and web swing are separate blended gameplay poses.

## Rebuilding

Python 3, NumPy and SciPy are only build-time tools for regenerating the
retargeted resource. They are not runtime or export dependencies.

    python tools/retarget_quaternius.py assets/animations/ual1_motion_source.glb assets/animations/ual2_motion_source.glb --out /tmp/courier-motion-check
    sha256sum /tmp/courier-motion-check/courier_motion.tres assets/animations/courier_motion.tres
    godot --headless --import
    godot --headless --script native/tests/motion_checks.gd

The generator accepts only the pinned original or pinned movement-subset
SHA-256 inputs. Regenerating from the retained source subsets yielded a
byte-identical native library. Tests verify the source GLBs' imported
animations, resource hashes, track counts, actual changing courier poses,
skinned bone synchronization, native wall traversal state, flight/web
blend-out and boot contact at several gameplay speeds.

These are genuine authored animations, not a motion-capture claim.
A physical iPhone and GPU-rendered animation review remain required
to judge perceived realism and frame rate.
