"""PR46 cloud.sh run lotus.py -- /absolute/output. One small shared atlas."""
from math import cos, sin, tau, radians
from pathlib import Path
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'xinhai_surfaces'))
import blender_kit as kit

out = Path(sys.argv[sys.argv.index('--') + 1])
out.mkdir(exist_ok=True, parents=True)
scene = kit.init_scene(1)
# Dimensions of a cast lotus bud in mm, seated on a 146 mm stone post.
profile = [(0,71),(7,74),(14,74),(18,61),(28,54),(38,54),(44,66),
           (52,66),(57,52),(71,45),(84,54),(103,63),(125,60),(146,48),
           (166,27),(185,19),(192,23),(200,23),(218,6)]
kit.SLOTS[0] = 'bronze'
kit.FINISHES['bronze'] = ('shipyard/metal_plate_02', 2., (3.32,1.88,.69), 'arm')


def lathe(label, count, high):
    vertices, faces = [], []
    for i, (z, radius) in enumerate(profile):
        for j in range(count):
            a = j*tau/count
            lobe = (.5+.5*cos(8*a))**(2 if high else 1)
            r = radius + lobe * max(0, 1-abs(z-125)/57)*7
            if high and 80 < z < 175:
                r += 1.1*cos(16*a)
            vertices.append((.001*r*cos(a), .001*r*sin(a), .001*z))
            if i:
                k = (i-1)*count+j
                n = (i-1)*count+(j+1)%count
                faces.append((k,n,n+count,k+count))
    for j in range(1,count-1):
        faces.append((0,j+1,j))
        k = len(vertices)-count
        faces.append((k,k+j,k+j+1))
    data = bpy.data.meshes.new(label)
    data.from_pydata(vertices, [], faces)
    data.update()
    group = bpy.data.collections.new('HIGH' if high else 'LOW')
    scene.collection.children.link(group)
    obj = bpy.data.objects.new(label, data)
    group.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    if high:
        bevel = obj.modifiers.new('Foundry radii', 'BEVEL')
        bevel.width = .0018
        bevel.segments = 3
        bevel.angle_limit = radians(26)
        bpy.ops.object.modifier_apply(modifier=bevel.name)
    for face in data.polygons:
        face.use_smooth = True
    data.set_sharp_from_angle(angle=radians(37))
    weighted = obj.modifiers.new('Weighted shoulders', 'WEIGHTED_NORMAL')
    weighted.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=weighted.name)
    if high:
        kit.make_source_uv(data)
    else:
        data.uv_layers.new(name='Bake')
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=radians(57), island_margin=.009,
                                 margin_method='FRACTION', scale_to_bounds=True)
        bpy.ops.object.mode_set(mode='OBJECT')
    print(label, sum(len(f.vertices)-2 for f in data.polygons), flush=True)
    obj.select_set(False)
    return obj


source = lathe('Cast', 128, True)
target = lathe('PR_Lotus_LOD0', 16, False)
mat, (diffuse, mask, bsdf, emit, output) = kit.photo_graph('bronze')
source.data.materials.append(mat)
dest = bpy.data.materials.new('Receiver')
target.data.materials.append(dest)
source.select_set(True)
target.select_set(True)
maps = {}
for name, kind in [('BaseColor','EMIT'),('NormalGL','NORMAL'),('Contact','AO'),('ORM','EMIT')]:
    im = bpy.data.images.new(name, width=512, height=512, alpha=False)
    im.colorspace_settings.name = 'sRGB' if name=='BaseColor' else 'Non-Color'
    tree = dest.node_tree
    tree.nodes.active = kit.image_node(tree, im)
    links = mat.node_tree.links
    links.new(diffuse if name=='BaseColor' else mask, emit.inputs['Color'])
    links.new((emit if kind=='EMIT' else bsdf).outputs[0], output.inputs['Surface'])
    scene.cycles.samples = 16 if kind=='AO' else 1
    bpy.ops.object.bake(type=kind, margin=4, uv_layer='Bake', use_selected_to_active=True,
                        cage_extrusion=.009, max_ray_distance=.019)
    data = kit.pixels(im)
    print(name, data[:,:3].min(axis=0), data[:,:3].max(axis=0), flush=True)
    if name=='Contact':
        ao = data[:,0].copy()
        continue
    if name=='ORM':
        data[:,0] *= ao
        data[:,1] = .22+.38*data[:,1]
        data[:,2] = .79+.17*data[:,2]
        im.pixels.foreach_set(data.ravel())
        im.update()
    im.filepath_raw = str(out/(name+'.png'))
    im.file_format = 'PNG'
    im.save()
    im.pack()
    maps[name] = im
bpy.data.objects.remove(source, do_unlink=True)
target.data.materials.clear()
brass = kit.atlas_material(maps)
brass.name = 'Lotus bronze'
target.data.materials.append(brass)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Lotus.blend'))
