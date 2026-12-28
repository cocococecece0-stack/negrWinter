"""Run in the pinned Blender 5.3.1 background process."""
import sys
from pathlib import Path
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import lamps
import furniture
import relay
import shelter
import cargo

out = Path(sys.argv[sys.argv.index("--")+1]).resolve()
assert bpy.app.version == (5,3,1)
out.mkdir(exist_ok=True,parents=True)
for profile in ("mobile","pc","mobile_far"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = "METRIC"
    bpy.context.scene.unit_settings.scale_length = 1
    bpy.context.preferences.filepaths.save_version = 0
    lamps.build(profile)
    furniture.build(profile)
    relay.build(profile)
    shelter.build(profile)
    cargo.build(profile)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(profile+".blend")))
