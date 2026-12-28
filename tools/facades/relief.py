"""Original lotus and returning-key medallion. Blender 5.3 Cycles, selected
high to active low. RG = tangent normal XY, B = occlusion, A = gilt mask.
Run cloud.sh run .../relief.py -- /tmp/lotus.png [resolution]
"""
from math import cos, sin, pi, atan2, tau
from pathlib import Path
import sys

import bpy
import numpy as np

args = sys.argv[sys.argv.index("--")+1:]
output = Path(args[0]).resolve()
output.parent.mkdir(parents=True, exist_ok=True)
width = int(args[1]) if len(args)>1 else 1024
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 12
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.image_settings.color_depth = "8"
scene.view_settings.view_transform = "Standard"
points = []
polys = []
gilt = []


def plate(size, z):
    i = len(points)
    points.extend([(x*size, y*size, z) for x, y in [(-1,-1),(1,-1),(1,1),(-1,1)]])
    polys.append((i, i+1, i+2, i+3))
    gilt.append(0)


def sweep(line, r, h, material=1, loop=False):
    # Rounded raised chisel cuts. Line coordinates in metres.
    k = len(points)
    steps = 9
    for i, (x, y) in enumerate(line):
        ax, ay = line[i-1] if loop or i else (x,y)
        bx, by = line[(i+1)%len(line)] if loop or i+1<len(line) else (x,y)
        a = atan2(by-ay, bx-ax)
        for j in range(steps):
            b = pi*j/(steps-1)
            points.append((x+sin(a)*r*cos(b),y-cos(a)*r*cos(b),.0007+h*sin(b)))
        if i or loop:
            prev = k+((i-1)%len(line))*steps
            cur = k+i*steps
            for j in range(steps-1):
                polys.append((prev+j,cur+j,cur+j+1,prev+j+1))
                gilt.append(material)


def polar(a, r):
    return cos(a)*r, sin(a)*r


def mesh(name, vertices, faces):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    return obj


plate(.53, .0009)
for radius, w, h, mat in [(.393,.013,.012,0),(.37,.004,.006,1),(.328,.007,.008,1),
                             (.111,.008,.01,1),(.082,.01,.017,0),(.044,.025,.019,1)]:
    sweep([polar(tau*i/192, radius) for i in range(192)],w,h,mat,True)
for i in range(12):
    a = tau*i/12
    for shift, length, width_a, thick, mat in [(pi/12,.168,.124,.012,0),(0,.202,.176,.009,1)]:
        edge = []
        for j in range(80):
            t = j*tau/80
            radius = .115+length*(.5-.5*cos(t))
            angle = a+shift+width_a*sin(t)*(.89-.11*cos(t))
            edge.append(polar(angle,radius))
        sweep(edge, thick, .011 if mat else .007, mat, True)
    sweep([polar(a+.032*sin(j*pi/10),.128+j*.008) for j in range(19)],.005,.006)
    x, y = polar(a,.349)
    sweep([(x+.008*cos(j*pi/12),y+.008*sin(j*pi/12)) for j in range(24)],.005,.006,1,True)
for i in range(4):
    a = i*pi/2
    def turn(x, y):
        return x*cos(a)-y*sin(a), x*sin(a)+y*cos(a)
    sweep([turn(x,.469) for x in [-.47,.47]],.011,.011,0)
    sweep([turn(x,.447) for x in [-.45,.45]],.004,.005)
    for flip in [-1,1]:
        line = [(.16,.42),(.42,.42),(.42,.17),(.363,.17),(.363,.32),
                (.315,.32),(.315,.383),(.226,.383),(.226,.355),(.285,.355)]
        sweep([turn(flip*x,y) for x,y in line],.008,.009)
high = mesh("Carved lacquer",points,polys)
for v in [0.,1.]:
    mat = bpy.data.materials.new("Lacquer" if v==0 else "Gold leaf")
    mat.use_nodes = True
    tree = mat.node_tree
    node = tree.nodes.new("ShaderNodeEmission")
    node.inputs["Color"].default_value = (v,v,v,1)
    tree.links.new(node.outputs[0],tree.nodes.get("Material Output").inputs["Surface"])
    high.data.materials.append(mat)
for i, f in enumerate(high.data.polygons):
    f.material_index = gilt[i]
    f.use_smooth = i!=0
low = mesh("Facing", [(-.5,-.5,0),(.5,-.5,0),(.5,.5,0),(-.5,.5,0)], [(0,1,2,3)])
uv = low.data.uv_layers.new(name="Relief")
for i, pair in enumerate([(0,0),(1,0),(1,1),(0,1)]):
    uv.data[i].uv = pair
mat = bpy.data.materials.new("Receiver")
mat.use_nodes = True
low.data.materials.append(mat)
image_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
mat.node_tree.nodes.active = image_node
high.select_set(True)
low.select_set(True)
bpy.context.view_layer.objects.active = low
rgba = np.zeros((width*width,4),dtype=np.float32)
for bake, channels in [("NORMAL",slice(0,2)),("AO",2),("EMIT",3)]:
    image = bpy.data.images.new(bake,width,width,alpha=False,float_buffer=True)
    image.colorspace_settings.name = "Non-Color"
    image_node.image = image
    scene.cycles.samples = 16 if bake=="AO" else 1
    bpy.ops.object.bake(type=bake, use_selected_to_active=True, use_clear=True, margin=0,
                        cage_extrusion=.04, max_ray_distance=.06, normal_space="TANGENT")
    data = np.empty((width*width,4),dtype=np.float32)
    image.pixels.foreach_get(data.ravel())
    rgba[:,channels] = data[:,:2] if bake=="NORMAL" else data[:,0]
    print("CYCLES_BAKE",bake,width,round(float(data[:,0].std()),5),flush=True)
    assert data[:,0].std()>.01
packed = bpy.data.images.new("Lotus", width, width, alpha=True, float_buffer=True)
packed.colorspace_settings.name = "Non-Color"
packed.alpha_mode = "CHANNEL_PACKED"
packed.pixels.foreach_set(np.clip(rgba,0.,1.).ravel())
packed.filepath_raw = str(output)
packed.file_format = "PNG"
packed.save()
print("HIGH_TO_LOW",len(polys),"faces to",len(low.data.polygons),"face",output)
