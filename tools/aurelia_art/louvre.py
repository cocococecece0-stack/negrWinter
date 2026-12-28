"""Bake an aluminium intake cassette with folded blades and quarter-turn catches."""
import bpy,sys
from math import pi,cos,sin
import numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True)
s=bpy.context.scene
s.render.engine='CYCLES'
s.cycles.device='CPU'
def extrusion(x,y,w,h,d,r,tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,d))
    ob=bpy.context.object
    ob.dimensions=(w,h,r)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.rotation_euler.x=tilt
    edge=ob.modifiers.new("Hem","BEVEL")
    edge.width=min(.007,r*.236)
    edge.segments=4
extrusion(0,0,1.05,1.05,.004,.006)
for side in (-1,1):
    extrusion(.454*side,0,.083,1.,.035,.062)
    extrusion(0,.468*side,.832,.064,.035,.062)
    for i in (-1,0,1):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.018,depth=.017,location=(side*.452,i*.407,.071))
        extrusion(side*.452,i*.407,.024,.005,.08,.002)
for i in range(15):
    extrusion(0,(i-7)*.057,.831,.067,.037,.016,.72)
extrusion(.09,0,.024,.882,.069,.024)
bpy.ops.mesh.primitive_plane_add(size=1)
low=bpy.context.object
bpy.ops.object.select_all(action='SELECT')
mat=bpy.data.materials.new("Intake")
mat.use_nodes=True
low.data.materials.append(mat)
node=mat.node_tree.nodes.new('ShaderNodeTexImage')
mat.node_tree.nodes.active=node
buf=np.ones((512*512,4),dtype=np.float32)
for channel in ['NORMAL','AO']:
    tex=bpy.data.images.new(channel,512,512,float_buffer=True)
    tex.colorspace_settings.name='Non-Color'
    node.image=tex
    s.cycles.samples=12 if channel=='AO' else 1
    bpy.ops.object.bake(type=channel,use_selected_to_active=True,cage_extrusion=.143,max_ray_distance=.154,margin=0)
    sample=np.empty_like(buf)
    tex.pixels.foreach_get(sample.ravel())
    if channel=='NORMAL': buf[:,:2]=sample[:,:2]
    else: buf[:,2]=sample[:,0]
assert buf[:,2].std()>.07 and buf[:,1].std()>.05
tex.pixels.foreach_set(buf.ravel())
tex.file_format='PNG'
tex.filepath_raw=sys.argv[-1]
tex.save()
print("BAKE",buf.min(axis=0),buf.max(axis=0))
