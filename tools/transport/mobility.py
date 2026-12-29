"""Run via PR46 cloud.sh run mobility.py -- CHECKOUT OUTPUT.
Keep source normals, authored finish IDs and metric UVs. Encode independent
rolling islands and local occlusion in the secondary coordinates.
"""
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

root, output = [Path(x).resolve() for x in sys.argv[sys.argv.index('--')+1:]]
output.mkdir(exist_ok=True,parents=True)

def process(model, profile):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    bpy.ops.wm.obj_import(filepath=str(root/'assets/morozov_props'/profile/(model+'.obj')))
    body = bpy.context.object
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    mesh = body.data
    assert min(v.co.z for v in mesh.vertices) > -.02
    coach = model == 'coach'
    radius = .438 if coach else .32
    front, rear = (1.945, -1.945) if coach else (1.298, -1.316)
    assert 7.2 < body.dimensions.y < 7.5 if coach else 4.2 < body.dimensions.y < 4.8
    # Test whole connected parts. Selecting by vertex would tear the arch
    # lip and tyre apart at full lock. OBJ +Z points towards Blender -Y.
    neighbours = [set() for v in mesh.vertices]
    for edge in mesh.edges:
        a,b = edge.vertices
        neighbours[a].add(b)
        neighbours[b].add(a)
    rolling = set()
    remaining = set(range(len(neighbours)))
    while remaining:
        island = []
        queue = [remaining.pop()]
        while queue:
            p = queue.pop()
            island.append(p)
            for j in neighbours[p]:
                if j in remaining:
                    queue.append(j)
                    remaining.remove(j)
        coords = [mesh.vertices[i].co for i in island]
        if any(all(abs(v.x)>(.86 if coach else .62) and
                   math.hypot(v.y+axle,v.z-radius)<radius+.016 for v in coords)
               for axle in (front,rear)):
            rolling.update(island)
    assert len(rolling)>70
    tree = BVHTree.FromPolygons([v.co for v in mesh.vertices],[p.vertices[:] for p in mesh.polygons])
    ao = []
    for v in mesh.vertices:
        axis = v.normal.to_track_quat('Z','Y')
        hits = 0.
        for i in range(12):
            z = math.sqrt((i+.5)/12)
            r = math.sqrt(1-z*z)
            ray = axis @ Vector((r*math.cos(i*2.4),r*math.sin(i*2.4),z))
            d = tree.ray_cast(v.co+.005*v.normal,ray,.46)[3]
            if d is not None: hits += 1-d/.46
        ao.append(1-.55*hits/12)
    mesh.uv_layers.new(name='Motion')
    original, detail = mesh.uv_layers
    for loop in mesh.loops:
        i = loop.vertex_index
        uv = original.data[loop.index].uv
        finish = math.floor(uv.x/32)
        uv.x -= finish*32+16
        detail.data[loop.index].uv = (finish+(.75 if i in rolling else .25),1.-ao[i])
    mat = bpy.data.materials.new('Fleet')
    mat.use_nodes = True
    attr = mat.node_tree.nodes.new('ShaderNodeVertexColor')
    attr.layer_name = mesh.color_attributes[0].name
    mat.node_tree.links.new(attr.outputs[0],mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    mesh.materials.clear()
    mesh.materials.append(mat)
    body.name = model.title()
    print('FLEET',model,profile,len(mesh.loop_triangles),body.dimensions[:],len(rolling),min(ao))
    bpy.ops.wm.save_as_mainfile(filepath=str(output/(model+'_'+profile+'.blend')))

for family in ['coach','estate']:
    for tier in ['mobile','mobile_far','pc']:
        process(family,tier)
