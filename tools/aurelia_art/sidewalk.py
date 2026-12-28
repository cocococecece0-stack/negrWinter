"""PR46 cloud.sh run sidewalk.py -- INPUT_CACHE OUTPUT. Metric, +Y normal maps."""
from pathlib import Path
import bpy
import sys
from math import pi, radians, sin, cos
import numpy as np

cache, out = [Path(v).resolve() for v in sys.argv[sys.argv.index("--")+1:]]
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
channels = ("diff", "nor_gl", "arm")
sources = ("water_manhole_cover", "security_camera_01", "planter_box_01")
sheets = {name: np.ones((1024,1024,4),np.float32) for name in channels}

def read(path):
    img = bpy.data.images.load(str(path))
    img.colorspace_settings.name = 'Non-Color'
    img.scale(512,512)
    buf = np.empty((512,512,4),np.float32)
    img.pixels.foreach_get(buf.ravel())
    bpy.data.images.remove(img)
    return buf

# Build the high side of an outdoor condenser face. Project the fan cage,
# blades, screw heads and return louvres onto the fourth 512px atlas cell.
def high_finish(obj, color, bevel):
    mat = bpy.data.materials.get(color)
    if not mat:
        mat = bpy.data.materials.new(color)
        mat.use_nodes = True
        rgb = [int(color[i:i+2],16)/255 for i in (0,2,4)]
        mat.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (*rgb,1)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("Edge roll","BEVEL")
        mod.width, mod.segments = bevel, 3

def slab(loc, size, color='c8c6b9', tilt=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    obj.rotation_euler.z = tilt
    high_finish(obj,color,min(.008,min(size)*.32))

def disc(loc, r, depth, color):
    bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=depth,location=loc)
    high_finish(bpy.context.object,color,min(.004,r*.3))

slab((0,0,.014),(1.04,1.04,.024))
disc((-.112,0,.033),.367,.014,'20272c')
for i in range(7):
    a = 2*pi*i/7
    slab((-.112+.164*cos(a),.195*sin(a),.05),(.29,.092,.014),'49535a',a+.34)
for i in range(12):
    bpy.ops.mesh.primitive_torus_add(major_radius=.082+i*.0255,minor_radius=.005,
        major_segments=80,minor_segments=8,location=(-.112,0,.074))
    high_finish(bpy.context.object,'abb0a9',0)
for i in range(4):
    slab((-.112,0,.078),(.738,.012,.012),'929d99',i*pi*.25)
disc((-.112,0,.085),.077,.031,'b3b7ae')
slab((.369,0,.033),(.198,.839,.023),'49565c')
for i in range(17):
    slab((.369,.044*(i-8),.058),(.18,.027,.026))
for x in (-.45,.45):
    for y in (-.45,.45):
        disc((x,y,.04),.017,.024,'6c7471')
        slab((x,y,.052),(.024,.005,.004),'1c252b',.75)
bpy.ops.mesh.primitive_plane_add(size=1)
low=bpy.context.object
bpy.ops.object.select_all(action='SELECT')
mat=bpy.data.materials.new("Projection")
mat.use_nodes=True
low.data.materials.append(mat)
node=mat.node_tree.nodes.new('ShaderNodeTexImage')
mat.node_tree.nodes.active=node
for kind in ("DIFFUSE","NORMAL","AO"):
    img=bpy.data.images.new(kind,512,512,float_buffer=True)
    img.colorspace_settings.name='Non-Color'
    node.image=img
    scene.cycles.samples=12 if kind=="AO" else 1
    opts={"pass_filter":{"COLOR"}} if kind=="DIFFUSE" else {}
    bpy.ops.object.bake(type=kind,use_selected_to_active=True,cage_extrusion=.15,
                        max_ray_distance=.16,margin=0,**opts)
    buf=np.empty((512,512,4),np.float32)
    img.pixels.foreach_get(buf.ravel())
    assert buf[:,:,0].std()>.035
    print("BAKED",kind,buf[:,:,0].std())
    if kind=="AO":
        sheets["arm"][512:,512:,:3] = (.99,.43,.16)
        sheets["arm"][512:,512:,0] = buf[:,:,0]
    else:
        sheets["diff" if kind=="DIFFUSE" else "nor_gl"][512:,512:,:3] = buf[:,:,:3]
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
for i, name in enumerate(sources):
    x,y = (i%2)*512,(i//2)*512
    for ch in channels:
        sheets[ch][y:y+512,x:x+512] = read(cache/name/"textures"/f"{name}_{ch}_1k.jpg")
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.import_scene.gltf(filepath=str(cache/name/(name+".gltf")))
    models=list(bpy.context.selected_objects)
    for obj in models:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active=obj
        obj.select_set(True)
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        mesh=obj.data
        mesh.materials.clear()
        mesh.calc_loop_triangles()
        before=len(mesh.loop_triangles)
        budget=[112 if before<1000 else 190,412,220][i]
        mod=obj.modifiers.new("Close LOD","DECIMATE")
        mod.ratio=budget/before
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        mesh.validate()
        mesh.update()
        mesh.set_sharp_from_angle(angle=radians(38))
        mod=obj.modifiers.new("Edge highlights","WEIGHTED_NORMAL")
        mod.keep_sharp=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        for corner in mesh.uv_layers.active.data:
            corner.uv.x = (x+512*corner.uv.x)/1024
            corner.uv.y = (y+512*corner.uv.y)/1024
        mesh.calc_loop_triangles()
        print("PROP",obj.name,before,len(mesh.loop_triangles),obj.dimensions)
    for obj in models: obj.select_set(True)
    if len(models)>1: bpy.ops.object.join()
    bpy.context.object.name=["Cover","CameraCase","Planter"][i]
for name, data in sheets.items():
    img=bpy.data.images.new(name,1024,1024,alpha=False)
    img.colorspace_settings.name='Non-Color'
    img.pixels.foreach_set(data.ravel())
    img.filepath_raw=str(out/("fixtures_"+name+".png"))
    img.file_format='PNG'
    img.save()
bpy.ops.wm.save_as_mainfile(filepath=str(cache/"fixtures.blend"))
