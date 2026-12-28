"""PR46 cloud.sh run assemble.py -- CACHE OUT [sheet...] (Blender 5.3.1)."""
import json
import sys
import math
from pathlib import Path
import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index('--')+1:]
cache, out = map(Path,args[:2])
groups = json.loads(Path(__file__).with_name('library.json').read_text())
budgets = {'winter':[1320,1190,1610,810], 'salon':[1900,1060,1440,790],
           'dock':[3320,720,2940,1480], 'guild':[1550,2780,715,820]}
names = {'winter':['Sack','Fuse','Switch','Mix'], 'salon':['Table','Seat','Tea','Pot'],
         'dock':['Welder','Spanner','Tools','Case'], 'guild':['Tun','Coffer','Mallet','Taper']}

def bounds(objects):
    low, high = [], []
    for axis in range(3):
        values = [(obj.matrix_world @ Vector(v))[axis] for obj in objects for v in obj.bound_box]
        low.append(min(values))
        high.append(max(values))
    return Vector(low), Vector(high)

def stand(objects):
    lo,hi = bounds(objects)
    foot = (lo+hi)*.5
    foot.z = lo.z
    for ob in objects:
        ob.matrix_world = Matrix.Translation(-foot) @ ob.matrix_world
    return hi-lo

def import_part(key):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(cache/key/(key+'.gltf')))
    parts = [ob for ob in bpy.context.selected_objects if ob.type=='MESH']
    for obj in parts:
        xf = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = xf
        obj.data.materials.clear()
    if key=='tea_set_01':
        # The source is a contact sheet. Set teapot and cups on the table.
        order = {'teapot_01':(0,.098), 'cup_small_01':(-.18,-.104),
                 'cup_small_02':(.18,-.104), 'sugar_cup_01':(0,-.13)}
        for obj in parts[:]:
            part = obj.name.removeprefix(key+'_')
            if part not in order:
                parts.remove(obj)
                bpy.data.objects.remove(obj,do_unlink=True)
                continue
            stand([obj])
            obj.location += Vector((*order[part],0))
    if key in ['wooden_hammer_01','adjustable_wrench']:
        for ob in parts: ob.matrix_world = Matrix.Rotation(math.pi/2,4,'X') @ ob.matrix_world
    bpy.context.view_layer.update()
    stand(parts)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in parts: ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    if len(parts)>1: bpy.ops.object.join()
    return bpy.context.object

def simplify(obj,cap,slot):
    bpy.context.view_layer.objects.active = obj
    count = len(obj.data.polygons)
    if count>cap:
        mod = obj.modifiers.new('Profile','DECIMATE')
        mod.ratio = cap/count
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.context.view_layer.update()
    extent = stand([obj])
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    uvs = obj.data.uv_layers.active.data
    for loop in uvs:
        u,v = loop.uv
        if not (-.01<u<1.01 and -.01<v<1.01): raise ValueError((obj.name,u,v))
        loop.uv = ((slot%2)*.5+(8+496*u)/1024, (1-slot//2)*.5+(8+496*v)/1024)
    print('STOCK',obj.name,len(obj.data.polygons),tuple(round(x,4) for x in extent))

for group in args[2:] or groups:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for i,key in enumerate(groups[group]):
        obj = import_part(key)
        obj.name = names[group][i]
        far = obj.copy()
        far.name = obj.name+'Far'
        far.data = obj.data.copy()
        bpy.context.scene.collection.objects.link(far)
        cap = budgets[group][i]
        simplify(obj,cap,i)
        simplify(far,int(cap*.27),i)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(group+'.blend')),compress=True)
