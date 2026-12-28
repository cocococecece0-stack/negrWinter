"""Cycles transfer for the 800 mm die-pressed motor access plate. PR46 Blender."""
from pathlib import Path
import sys
import bpy
from math import radians

out = Path(sys.argv[sys.argv.index("--")+1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.render.engine = 'CYCLES'
scene.cycles.samples = 6
scene.render.bake.margin = 6
scene.render.bake.use_selected_to_active = True
scene.render.bake.cage_extrusion = .042
scene.render.bake.max_ray_distance = .061
scene.render.bake.normal_space = 'TANGENT'
scene.render.bake.normal_g = 'POS_Y'
scene.view_settings.view_transform = 'Raw'
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGB'

def stamp(x,y,z,w,h,d,r,tilt=0,bolt=False):
    if bolt:
        bpy.ops.mesh.primitive_cylinder_add(vertices=8,radius=w/2,depth=d,location=(x,y,z))
    else:
        bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    obj = bpy.context.object
    obj.dimensions = w,h,d
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mod = obj.modifiers.new('Rolled edge','BEVEL')
    mod.width = r
    mod.segments = 4
    mod.harden_normals = True
    obj.modifiers.new('Area normals','WEIGHTED_NORMAL')
    obj.rotation_euler.x = radians(tilt)

stamp(0,0,-.004,.8,.8,.012,.004)
for k in (-1,1):
    stamp(.373*k,0,.003,.009,.756,.008,.003)
    stamp(0,.373*k,.003,.746,.009,.008,.003)
    for y in [-.339,0,.339]:
        stamp(.34*k,y,.006,.021,.021,.012,.002,bolt=True)
    for row in range(12):
        stamp(k*.152,(row-5.5)*.053,.01,.279,.042,.014,.006,23)
high = list(scene.objects)
bpy.ops.mesh.primitive_plane_add(size=.8)
low = bpy.context.object
low.name = 'Access'
mat = bpy.data.materials.new('Receiver')
mat.use_nodes = True
low.data.materials.append(mat)
target = mat.node_tree.nodes.new('ShaderNodeTexImage')
mat.node_tree.nodes.active = target
for piece in high:
    piece.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'die.blend'))
for kind in ['NORMAL','AO']:
    image = bpy.data.images.new(kind,512,512,alpha=False,is_data=True)
    image.colorspace_settings.name = 'Non-Color'
    target.image = image
    bpy.ops.object.bake(type=kind)
    image.filepath_raw = str(out/(kind+'.png'))
    image.file_format = 'PNG'
    image.save()
