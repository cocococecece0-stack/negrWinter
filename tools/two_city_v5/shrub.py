"""Blender background. Recenter the actual CC0 shrub, keep source UV islands."""
import bpy, sys, math
from pathlib import Path
from mathutils import Vector
directory = Path(sys.argv[sys.argv.index('--')+1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(directory/'shrub_02.gltf'))
plant = bpy.data.objects['shrub_02_d']
for obj in list(bpy.context.scene.objects):
    if obj != plant:
        bpy.data.objects.remove(obj, do_unlink=True)
# Flatten just the rotation. Poly Haven placed its four specimens side by side.
mesh = plant.data
mesh.transform(plant.matrix_world.to_3x3().to_4x4())
plant.matrix_world.identity()
mesh.materials.clear()
plant.name = 'RiverMyrtle'
low = min(v.co.z for v in mesh.vertices)
for v in mesh.vertices:
    v.co.z -= low
# Check the UVs and the projected extent in twelve directions without a render.
assert mesh.uv_layers.active and min(v.co.z for v in mesh.vertices) >= -.0001
widths = []
for i in range(12):
    a = i*math.pi/12
    points = [v.co.dot(Vector((math.sin(a), math.cos(a), 0))) for v in mesh.vertices]
    widths.append(max(points)-min(points))
print('Shrub extents', min(widths), max(widths), max(v.co.z for v in mesh.vertices))
assert .65 < min(widths) <= max(widths) < 1.8
bpy.ops.wm.save_as_mainfile(filepath=str(directory/'shrub.blend'))
