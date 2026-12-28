"""Bake a repeating, 22 cm square lotus carving from a dense relief in Cycles."""
import sys
from pathlib import Path

import bpy
import numpy as np

out = Path(sys.argv[sys.argv.index('--')+1])
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 4
scene.cycles.device = 'CPU'
scene.render.bake.margin = 4
scene.render.bake.use_selected_to_active = True
scene.render.bake.cage_extrusion = .012
scene.render.bake.max_ray_distance = .018

# All dimensions are metres. Both rows of petals meet the centre boss.
steps = 384
t = np.linspace(-.5, .5, steps+1)
x, y = np.meshgrid(t, t)
radius = np.hypot(x, y)
angle = np.arctan2(y, x)
edge = np.maximum(abs(x), abs(y))


def fillet(distance, width):
    return np.maximum(0, 1 - (distance/width)**2)**1.5


def petals(origin, length, n, phase):
    wave = np.cos(n*angle + phase)
    mid = origin + .035*wave
    return fillet(radius-mid, length) * (.52+.48*wave)**.6


z = .0048*petals(.234, .12, 12, 0) + .0031*petals(.132, .082, 8, np.pi)
z += .006*fillet(radius, .086) + .0016*fillet(radius-.082,.011)
z += .002*fillet(radius-.385,.011) + .003*fillet(edge-.456,.021)
z += .0017*fillet(radius-.407,.01)
for i in (-1, 1):
    for j in (-1, 1):
        # Tiny pearl clusters at the spandrels.
        for a,b,r in [(.358,.358,.046),(.279,.39,.023),(.39,.279,.023)]:
            z += .0037*fillet(np.hypot(x-i*a,y-j*b),r)
z += .000025*np.sin(115*x+np.cos(108*y))*np.sin(194*y)


def obj(name, points, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points, [], faces)
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    ob.select_set(True)
    return ob


step = steps+1
high = obj('HandCut', np.column_stack((x.ravel()*.22, y.ravel()*.22, z.ravel())).tolist(),
           [(a,a+1,a+1+step,a+step) for i in range(steps) for a in range(i*step, i*step+steps)])
high.data.polygons.foreach_set('use_smooth', np.ones(steps*steps, dtype=bool))
low = obj('Receiver', [(-.11,-.11,0),(.11,-.11,0),(.11,.11,0),(-.11,.11,0)], [(0,1,2,3)])
uv = low.data.uv_layers.new()
for loop, v in zip(uv.data, [(0,0),(1,0),(1,1),(0,1)]):
    loop.uv = v
mat = bpy.data.materials.new('Carved')
mat.use_nodes = True
low.data.materials.append(mat)
target = mat.node_tree.nodes.new('ShaderNodeTexImage')
mat.node_tree.nodes.active = target
bpy.context.view_layer.objects.active = low
image = bpy.data.images.new('Raised lotus', 512, 512, alpha=False, is_data=True)
target.image = image
assert bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT') == {'FINISHED'}
image.filepath_raw = str(out/'lotus_n.png')
image.file_format = 'PNG'
image.save()
pixels = np.array(image.pixels[:], dtype=np.float32).reshape((512,512,4))
assert pixels[:,:,0].std() > .045 and pixels[:,:,2].mean() > .8
np.save(out/'relief.npy', z)
print('RELIEF_BAKED', len(high.data.polygons)*2, 'tris', 'mean xyz', pixels.mean(axis=(0,1)))
