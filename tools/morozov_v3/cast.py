"""Cast concrete storey bay. Blender 5.3.1 selected-to-active normal and AO."""
import bpy, sys
import numpy as np
from math import sin,cos,pi
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
size=1024
points,faces=[],[]
def ring(path):
    start=len(points)
    points.extend(path)
    return list(range(start,len(points)))
def shape(levels):
    prior=[]
    for level in levels:
        r=ring(level)
        if prior:
            for j in range(len(r)):
                faces.append([prior[j-1],prior[j],r[j],r[j-1]])
        prior=r
    faces.append(prior)

def slab(x,y,w,h,d,bevel):
    levels=[]
    for i in range(9):
        theta=pi*i/16
        r=bevel*(1-cos(theta))
        z=d-bevel+bevel*sin(theta)
        if i==0: z=.002
        levels.append([(x+a*(w/2-r),y+b*(h/2-r),z) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]])
    shape(levels)

slab(0,0,3.39,3.18,.007,.002)
slab(0,0,3.29,3.104,.046,.021)
for s in [-1,1]:
    slab(1.158*s,.029,.122,1.925,.108,.017)
    for y in [-1.326,1.326]:
        levels=[]
        for r,z in [(.055,.038),(.055,.05),(.049,.057),(.045,.058),(.039,.048),(.031,.047),(.024,.054)]:
            levels.append([(1.421*s+r*cos(a*pi/24),y+r*sin(a*pi/24),z) for a in range(48)])
        shape(levels)
slab(0,.952,2.45,.113,.102,.018)
slab(0,-.861,2.53,.128,.144,.013)
slab(0,-.948,2.45,.046,.109,.014)
slab(0,-1.469,3.283,.069,.065,.009)

def obj(name,pts,polys):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(pts,[],polys)
    mesh.update()
    instance=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(instance)
    instance.select_set(True)
    return instance
high=obj('Formwork',points,faces)
low=obj('Bay',[(x*20/12,y*1.575,0) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]],[(0,1,2,3)])
uv=low.data.uv_layers.new()
for i,p in enumerate([(0,0),(1,0),(1,1),(0,1)]): uv.data[i].uv=p
mat=bpy.data.materials.new('Receiver')
mat.use_nodes=True
low.data.materials.append(mat)
node=mat.node_tree.nodes.new('ShaderNodeTexImage')
mat.node_tree.nodes.active=node
bpy.context.view_layer.objects.active=low
rgb=np.ones((size*size,4),dtype=np.float32)
for mode in ['NORMAL','AO']:
    scene.cycles.samples=12 if mode=='AO' else 1
    img=bpy.data.images.new(mode,size,size,float_buffer=True)
    img.colorspace_settings.name='Non-Color'
    node.image=img
    bpy.ops.object.bake(type=mode,use_selected_to_active=True,cage_extrusion=.19,max_ray_distance=.21,margin=0)
    data=np.empty_like(rgb)
    img.pixels.foreach_get(data.ravel())
    if mode=='AO': rgb[:,2]=data[:,0]
    else: rgb[:,:2]=data[:,:2]
    print(mode, data.min(axis=0), data.max(axis=0))
img.pixels.foreach_set(rgb.ravel())
img.filepath_raw=sys.argv[-1]
img.file_format='PNG'
img.save()
