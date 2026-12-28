"""Called inside the pinned Blender. Each named object is a reusable prop."""
import importlib
import sys
from pathlib import Path

import bpy
sys.path.insert(0, str(Path(__file__).resolve().parent))
family, profile, target = sys.argv[sys.argv.index('--')+1:]
assert bpy.app.version[:3] == (5,3,1)
assert profile in ('mobile','pc','mobile_far')
assert family in ('lanterns','instruments','counters','station','express','tea','market')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system = 'METRIC'
bpy.context.preferences.filepaths.save_version = 0
importlib.import_module(family).build(profile)
assert bpy.context.scene.objects
bpy.ops.wm.save_as_mainfile(filepath=target,compress=True)
