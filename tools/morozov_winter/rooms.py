"""Bake eight original cross-sections into a 4x2 atlas. No external art.
blender -b --factory-startup -P rooms.py -- /absolute/path/to/rooms.png
"""
from math import pi
from pathlib import Path
import sys
import bpy

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 16
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 4
scene.cycles.diffuse_bounces = 3
scene.cycles.seed = 827
scene.render.resolution_x, scene.render.resolution_y = 1024, 512
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGB'
scene.render.filepath = str(Path(sys.argv[sys.argv.index('--')+1]).resolve())
scene.view_settings.view_transform = 'AgX'
scene.view_settings.exposure = .23
world = bpy.data.worlds.new('Winter fill')
world.use_nodes = True
world.node_tree.nodes['Background'].inputs['Color'].default_value = (.058,.059,.081,1)
scene.world = world

def finish(name, color, glow=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = mat.node_tree.nodes.get('Principled BSDF')
    node.inputs['Base Color'].default_value = (*color,1)
    node.inputs['Roughness'].default_value = .72
    if glow:
        node.inputs['Emission Color'].default_value = (*color,1)
        node.inputs['Emission Strength'].default_value = glow
    return mat

oak = finish('birch',(.48,.29,.14))
dark = finish('walnut',(.087,.052,.034))
ink = finish('enamel',(.022,.03,.032))
linen = finish('linen',(.75,.69,.54))
plaster = finish('limewash',(.76,.72,.66))
light = finish('opal',(.97,.80,.54),4)
green = finish('green',(.07,.23,.14))
red = finish('oxide',(.38,.085,.041))
blue = finish('blue',(.075,.19,.26))
screen = finish('display',(.21,.4,.6),1.2)
paints = [plaster, linen, blue, green, oak, red, linen, plaster]
meshes = {}

def box(x,y,z,w,d,h,mat):
    if mat not in meshes:
        mesh = bpy.data.meshes.new(mat.name)
        mesh.from_pydata([(i-.5,j-.5,k-.5) for k in range(2) for j in range(2) for i in range(2)], [],
                         [(0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)])
        mesh.materials.append(mat)
        meshes[mat] = mesh
    obj = bpy.data.objects.new(mat.name,meshes[mat])
    scene.collection.objects.link(obj)
    obj.location = (ox+x,y,oz+z)
    obj.scale = (w,d,h)
    return obj

for i in range(8):
    ox, oz = 4*(i%4)-6, 4*(1-i//4)
    side = 1 if i%2 else -1
    box(0,2.35,1.65,4,.13,3.3,paints[i])
    for x in [-1.95,1.95]:
        box(x,1.1,1.65,.08,2.4,3.3,plaster)
    box(0,1.1,0,4,2.44,.1,dark)
    box(0,1.1,3.25,4,2.44,.1,plaster)
    box(0,2.21,.14,4,.09,.17,linen)
    # Bookcase / fitted kitchen / picture rail / dormitory.
    if i in (0,3,5,7):
        x = 1.04*side
        box(x,2.11,1.35,1.32,.24,2.6,dark)
        for shelf in range(5):
            z = .16+shelf*.49
            box(x,1.9,z,1.32,.38,.045,oak)
            for b in range(10):
                if (b+shelf*i)%8==0: continue
                h = .27+.034*((i+2*b+3*shelf)%5)
                box(x-.54+.12*b,1.88,z+.02+h*.5,.11,.23,h,[linen,red,green,ink,oak][(b*3+shelf)%5])
    if i in (1,4,6):
        for j in range(5):
            x = (j-2)*.71
            box(x,2,.53,.694,.52,.95,oak)
            box(x,2.,2.41,.69,.42,.89,linen if i!=4 else green)
            box(x+.25,1.77,2.19,.028,.046,.19,ink)
        box(0,1.91,1.04,3.61,.74,.086,dark)
        box(.78,1.67,1.31,.55,.36,.44,ink)
        box(.78,1.47,1.32,.41,.04,.27,screen)
    else:
        x = -.72*side
        box(x,2.22,1.76,1.08,.076,.87,dark)
        box(x,2.17,1.76,.99,.035,.78,linen)
        box(x,2.13,1.76,.82,.035,.63,blue if i!=2 else green)
        box(x,2.10,1.61,.79,.03,.26,oak)
        box(x+.19,2.08,1.87,.21,.02,.2,red)
        box(x,1.51,.51,1.85,.66,.89,red if i==3 else blue)
        box(x,1.08,.42,1.85,.48,.26,linen)
        box(x+.45,.96,.72,.38,.12,.38,oak).rotation_euler.y = .2
    # Desk with silhouette or potted plant by the window.
    if i in (0,2,4,7):
        box(0,.53,.84,2.04,.62,.085,dark)
        for x in [-.94,.94]: box(x,.49,.42,.068,.45,.82,dark)
        box(.26,.51,1.07,.061,.07,.46,ink)
        box(.26,.51,1.38,.84,.088,.54,ink)
        box(.26,.46,1.38,.78,.028,.46,screen if i==4 else blue)
    else:
        box(.93*side,.49,.81,.42,.38,.58,red)
        box(.93*side,.49,1.42,.044,.042,.89,green)
        for n in range(9):
            leaf = box((.93+.18*(-1)**n)*side,.49,1.12+.086*n,.43,.18,.105,green)
            leaf.rotation_euler.y = -.49*side*(-1)**n
    drop = .37 if i in (1,3,4) else .75
    x = (-.63 if i%3 else .25)*side
    box(x,1.19,3.18-.5*drop,.023,.023,drop,ink)
    box(x,1.19,3.17-drop,.78,.42,.22,light)
    box(x,1.19,3.29-drop,.79,.44,.056,dark)
    bulb = bpy.data.lights.new('Pendant','POINT')
    bulb.energy = [176,211,138,283,202,210,147,185][i]
    bulb.color = (1,.79,.60) if i not in (2,6) else (.81,.92,1.)
    bulb.shadow_soft_size = .33
    source = bpy.data.objects.new(bulb.name,bulb)
    source.location = (ox+x,1.12,oz+2.87-drop)
    scene.collection.objects.link(source)
cam = bpy.data.cameras.new('Atlas')
cam.type = 'ORTHO'
cam.ortho_scale = 16
scene.camera = bpy.data.objects.new('Atlas',cam)
scene.collection.objects.link(scene.camera)
scene.camera.location = (0,-7,4)
scene.camera.rotation_euler = (pi/2,0,0)
bpy.ops.render.render(write_still=True)

# Display-sized atlas. A short separable prefilter in linear light keeps
# Monte Carlo grain off tiny curtains and specular edges before ASTC.
import numpy as np
def soften(filename):
    image = bpy.data.images.load(str(filename))
    w, h = image.size
    pixels = np.empty(w*h*4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(h,w,4)
    for axis in (0,1):
        pixels = sum(f*np.roll(pixels, k-2, axis=axis) for k,f in enumerate([1,4,6,4,1]))/16.
    image.pixels.foreach_set(pixels.ravel())
    image.save()
soften(scene.render.filepath)
