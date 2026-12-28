"""Blender 5.3.1. Independent structure on the south face of the stair.
Game axes in metres. No colliders or destructible objects in this export.
"""
import math
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector as V

folder, tier = sys.argv[sys.argv.index('--')+1:]
folder = Path(folder)
far, pc = tier == 'mobile_far', tier == 'pc'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
STONE, TEAL, OXIDE, DARK, PANE, CAP, ALLOY, BULB, WOOD, TILE, GLASS = range(11)
X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
verts, faces, slots, rounds = [], [], [], []

def solid(slot, ring, offset, radius=0):
    start = len(verts)
    count = len(ring)
    for shift in [V(), V(offset)]:
        for p in ring:
            x,y,z = V(p)+shift
            verts.append((x,-z,y))
            rounds.append(0 if far else radius)
    a = list(range(start,start+count))
    b = [i+count for i in a]
    faces.extend([a,b[::-1]])
    for i in range(count):
        faces.append([a[i-1],b[i-1],b[i],a[i]])
    slots.extend([slot]*(count+2))

def plate(slot, centre, size, radius=0):
    w,h,d = size
    c = V(centre)-Z*d*.5
    solid(slot,[c+X*(u*w)+Y*(v*h) for u,v in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]],Z*d,radius)

def tube(slot, a, b, r, count=8):
    p = V(b)-V(a)
    u = p.cross(X if abs(p.normalized().x)<.9 else Z).normalized()
    v = p.normalized().cross(u)
    n = 5 if far else count+4 if pc else count
    ring = [V(a)+r*(u*math.cos(i*math.tau/n)+v*math.sin(i*math.tau/n)) for i in range(n)]
    solid(slot,ring,p)

def fold(slot, x, width, yz):
    solid(slot,[(x-width/2,y,z) for y,z in yz],X*width)

def floor_bay(level):
    # Three separate castings with actual 14 mm shadow gaps and splayed
    # jambs. The centre light stays open onto the playable flights.
    y = 1.45+level*2.9
    plate(DARK,(0,y+.39,7.754),(4.52,.92,.112))
    for index in (-1,0,1):
        w = 1.147 if not index else 1.666
        x = index*1.421
        plate(STONE,(x,y+.39,7.868),(w,.875,.149),.014)
        if index and level:
            finish = OXIDE if level==2 else TEAL
            plate(finish,(x,y+.39,7.95),(1.529,.649,.052),.009)
            for h in (.044,.733):
                plate(ALLOY,(x,y+h,7.99),(1.574,.048,.113))
            if not far:
                for k in (-2,-1,0,1,2):
                    plate(ALLOY,(x+k*.384,y+.39,7.992),(.029,.662,.06))
                for edge in (-.72,.72):
                    tube(DARK,(x+edge,y+.657,7.967),(x+edge,y+.657,7.998),.021,6)
    fold(DARK,0,4.57,[(y+.773,7.69),(y+.885,7.69),(y+.849,8.117),
                       (y+.767,8.117),(y+.73,8.084),(y+.79,8.054)])
    fold(CAP,0,4.62,[(y+.887,7.735),(y+.971,7.754),(y+.947,8.09),
                      (y+.921,8.13),(y+.841,8.113)])
    plate(TEAL,(0,y+2.695,7.86),(4.55,.248,.214),.012)
    # Each sash is inset 198 mm behind the outer bead. The upper
    # fanlights are different pieces of glass. Recesses survive the LOD.
    for col in (-2,-1,1,2):
        x = col*.866
        for h,height in [(1.474,1.032),(2.315,.464)]:
            plate(PANE,(x,y+h,7.732),(.848,height,.034))
        if not far:
            for edge in (-1,1):
                plate(TEAL,(x+.361*edge,y+1.749,7.799),(.044,1.617,.12))
            plate(ALLOY,(x,y+1.012,7.816),(.738,.062,.171))
            plate(DARK,(x,y+2.487,7.782),(.752,.063,.081))
            if col in (-1,2):
                for dy in [1.26,1.82]:
                    tube(OXIDE,(x+.354,y+dy,7.88),(x+.354,y+dy+.136,7.88),.029)
    for col in range(6):
        x = (col-2.5)*.866
        plate(DARK,(x,y+1.724,7.82),(.083,1.741,.264),.007)
        if not far:
            plate(ALLOY,(x,y+1.723,7.957),(.034,1.729,.034))
    plate(DARK,(0,y+2.033,7.819),(4.43,.092,.243),.008)
    plate(BULB,(0,y+2.529,6.829),(1.18,.065,.217))

def downpipe(side):
    x = side*2.361
    points = [(x,.084,8.303),(x,.148,8.14),(x,.307,8.016),
              (x,12.872,8.016),(x,13.13,8.215),(x,13.315,8.215)]
    for a,b in zip(points,points[1:]):
        tube(DARK,a,b,.076,12)
    if far: return
    for i in range(5):
        y = .41+2.9*i
        tube(ALLOY,(x,y,8.016),(x,y+.106,8.016),.087,10)
        tube(OXIDE,(x,y+.056,8.016),(x,y+.087,8.016),.096,10)
        plate(DARK,(x,y+.074,7.915),(.205,.061,.182))
        for u in (-.104,.104):
            tube(ALLOY,(x+u,y+.071,7.997),(x+u,y+.071,8.043),.019,6)
    tube(DARK,points[0],(x,.076,8.325),.067)
    for y in (1.48,4.38,7.28,10.18):
        plate(TEAL,(side*2.208,y+1.37,7.86),(.104,2.91,.184),.009)

def canopy():
    # Cross section of a folded zinc verge and continuous strip light.
    fold(TEAL,0,3.28,[(3.155,7.725),(3.206,7.725),(3.135,9.392),
                      (3.003,9.401),(2.982,9.373),(3.053,9.333),(3.058,7.725)])
    fold(CAP,0,3.32,[(3.203,7.71),(3.296,7.72),(3.256,9.308),
                      (3.215,9.416),(3.131,9.409)])
    plate(DARK,(0,3.012,8.874),(1.726,.094,.274),.016)
    plate(BULB,(0,2.967,8.88),(1.548,.055,.192),.013)
    for side in (-1,1):
        tube(DARK,(side*2.176,2.39,7.891),(side*1.451,3.049,9.226),.067)
        plate(ALLOY,(side*2.175,2.392,7.94),(.172,.303,.115),.014)
        if not far:
            for y in (2.29,2.495):
                tube(OXIDE,(side*2.175,y,7.98),(side*2.175,y,8.032),.024,6)
            plate(DARK,(side*1.487,3.03,8.567),(.116,.101,1.56))
    if not far:
        for j in range(-4,5):
            plate(ALLOY,(.347*j,3.039,8.542),(.017,.057,1.583))
        for x in (-1.403,1.403):
            for y in (1.665,2.032):
                tube(ALLOY,(x,y,8.052),(x,y,8.077),.022,6)
    plate(ALLOY,(0,1.85,7.984),(3.054,.609,.071),.019)

def curbside():
    # The two litter baskets sit next to the original benches. Front and
    # back are slatted on a steel liner. Leave the footway and posts clear.
    for side in (-1,1):
        x,z = 8.445*side,13.97 if side<0 else 11.86
        plate(DARK,(x,.069,z),(.362,.118,.34),.018)
        plate(TEAL,(x,.428,z),(.379,.64,.369),.021)
        plate(DARK,(x,.742,z),(.414,.049,.413),.012)
        for u in (-1,1):
            plate(DARK,(x,.753,z+u*.19),(.432,.199,.04))
            plate(ALLOY,(x+u*.201,.755,z),(.031,.058,.38))
            if not far:
                for j in range(-2,3):
                    plate(WOOD,(x+u*.192,.407,z+j*.075),(.029,.555,.061),.004)
        plate(TEAL,(x,.824,z),(.451,.046,.444),.01)
        plate(CAP,(x,.853,z),(.435,.031,.429),.009)
        for p in (5.84,14.75):
            # Cast iron sump at the toe of the windrow. Road plane -85 mm.
            a = side*4.128
            plate(DARK,(a,-.081,p),(.42,.017,.713))
            if not far:
                for u in (-1,1):
                    plate(OXIDE,(a+.193*u,-.072,p),(.043,.019,.697))
                    plate(OXIDE,(a,-.073,p+.331*u),(.362,.018,.032))
                for k in range(-5,6):
                    plate(ALLOY,(a,-.072,p+.057*k),(.36,.018,.029))
        # The cable ends are clamped to actual starter lamp positions.
        for p in (0,6,12):
            def point(t):
                return (side*8.8,3.048-.88*t*(1-t),p+6*t)
            n = 4 if far else 10
            for j in range(n):
                tube(DARK,point(j/n),point((j+1)/n),.015,5)
            if not far:
                for end in ((0,6) if p==12 else (0,)):
                    tube(ALLOY,(side*8.8,2.995,p+end),(side*8.8,3.09,p+end),.084)

def build():
    for level in range(4):
        floor_bay(level)
    for side in (-1,1):
        downpipe(side)
    canopy()
    curbside()

def mesh_object():
    mesh = bpy.data.meshes.new('Severnaya')
    mesh.from_pydata(verts,[],faces)
    for face,slot in zip(mesh.polygons,slots):
        face.material_index = slot
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.verts.ensure_lookup_table()
    edges = {}
    for e in bm.edges:
        r = rounds[e.verts[0].index]
        if r: edges.setdefault((r,e.link_faces[0].material_index),[]).append(e)
    for (r,slot),selected in edges.items():
        bmesh.ops.bevel(bm,geom=selected,offset=r,segments=2 if pc else 1,
                        affect='EDGES',material=slot,clamp_overlap=True,profile=.5)
    for e in bm.edges:
        e.smooth = e.calc_face_angle(0)<math.radians(38)
    for f in bm.faces: f.smooth = True
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    uv = mesh.uv_layers.new(name='Metres')
    for f in mesh.polygons:
        n = f.normal
        tangent = (V((0,1,0)) if abs(n.z)>.91 else Z).cross(n).normalized()
        vertical = n.cross(tangent)
        # Leave the low bits for metre UVs. Offset by 64 per material.
        for loop in f.loop_indices:
            p = mesh.vertices[mesh.loops[loop].vertex_index].co
            uv.data[loop].uv = (p.dot(tangent)+64*f.material_index,p.dot(vertical))
        f.material_index = 0
    obj = bpy.data.objects.new('Portal',mesh)
    scene.collection.objects.link(obj)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new('Area weighted returns','WEIGHTED_NORMAL')
    mod.keep_sharp = True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj

def bake(obj):
    # Static, indirect contact only. No sun, emissive panes or baked weather.
    mesh = obj.data
    mesh.uv_layers.new(name='Contact')
    mesh.uv_layers.active_index = 1
    mesh.uv_layers[1].active_render = True
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(64),island_margin=.003,
                             margin_method='ADD',scale_to_bounds=True)
    bpy.ops.object.mode_set(mode='OBJECT')
    size = 512
    img = bpy.data.images.new('Contact',size,size,alpha=False)
    img.colorspace_settings.name = 'Non-Color'
    mat = bpy.data.materials.new('Occlusion')
    mat.use_nodes = True
    node = mat.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = img
    mat.node_tree.nodes.active = node
    mesh.materials.append(mat)
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 6
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = 3
    scene.render.bake.margin = 2
    scene.world = bpy.data.worlds.new('Diffuse sky')
    scene.world.light_settings.distance = .58
    bpy.ops.object.bake(type='AO',margin=2,uv_layer='Contact')
    img.filepath_raw = str(folder/(tier+'_ao.png'))
    img.file_format = 'PNG'
    img.save()
    mesh.materials.clear()
    mesh.uv_layers.active_index = 0
    mesh.uv_layers[0].active_render = True
    bpy.data.materials.remove(mat)
    bpy.data.images.remove(img)

build()
portal = mesh_object()
bake(portal)
print('PORTAL',tier,len(portal.data.vertices),len(portal.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=str(folder/(tier+'.blend')),compress=True)
