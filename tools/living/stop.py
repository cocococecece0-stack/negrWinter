"""Transit canopy. Pressed edge, swept trusses and bent tube bench ends.
The local +Z axis points across the pavement to the kerb."""
import sys, bpy, bmesh
from math import sin,cos,pi
from mathutils import Vector as V
dst,profile=sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
far=profile=='mobile_far'
pc=profile=='pc'
vertices=[];faces=[];slots=[]

def join(rings,slot):
    count=len(rings[0])
    base=len(vertices)
    for j,ring in enumerate(rings):
        vertices.extend((x,-z,y) for x,y,z in ring)
        if j==0:continue
        start=base+(j-1)*count
        for k in range(count):
            a=start+k;b=start+(k+1)%count
            faces.append([a,b,b+count,a+count]);slots.append(slot)
    faces.extend([list(range(base,base+count)),list(range(len(vertices)-count,len(vertices)))])
    slots.extend([slot,slot])

def pipe(points,r,slot,n=6):
    rings=[]
    for i,centre in enumerate(points):
        t=(V(points[min(len(points)-1,i+1)])-V(points[max(0,i-1)])).normalized()
        u=t.cross(V((1,0,0)) if abs(t.x)<.8 else V((0,1,0))).normalized()
        v=t.cross(u)
        rings.append([V(centre)+r*(u*cos(2*pi*k/n)+v*sin(2*pi*k/n)) for k in range(n)])
    join(rings,slot)

# Drip rail and shallow camber in continuous rolled sheet, in metres.
steps=5 if far else (24 if pc else 12)
profile_y=lambda z:3.01+.142*(1.-(z/1.19)**2)
path=[-1.16+i*2.32/steps for i in range(steps+1)]
join([[(x,profile_y(z)+dy,z) for x,dy in [(-3.05,0),(3.05,0),(3.05,.064),(-3.05,.064)]] for z in path],1)
for x in (-2.8,0.,2.8):
    pipe([(x,-.09,-.8),(x,2.99,-.8)],.077,0,8 if not pc else 12)
    pipe([(x,-.09,-.8),(x,.21,-.8)],.121,1,8)
    # Tapered load-bearing bracket, folded flange under the glazing.
    join([[(x+s*.044,profile_y(z)+dy,z) for s,dy in [(-1,-h),(1,-h),(1,0),(-1,0)]]
          for z,h in [(-1.13,.116),(-.81,.59),(-.56,.382),(-.26,.234),(.36,.126),(1.09,.053)]],0)
    if not far:
        for y in [.21,.395,2.23,2.83]:
            pipe([(x,y,-.8),(x,y+.048,-.8)],.09,3,10)
            pipe([(x,y+.025,-.728),(x,y+.025,-.696)],.018,1)
        pipe([(x,2.046,-.8),(x,2.91,.79)],.034,3,8)
        pipe([(x,profile_y(z)-.023,z) for z in path],.036,3)
for z in (-1.14,1.14):
    pipe([(-3.05,3.015,z),(3.05,3.015,z)],.047,0,8)
for y in [.25,2.778]:
    pipe([(-2.86,y,-.833),(2.86,y,-.833)],.049,1)
for x in [-1.49,1.49]:
    pipe([(x,-.09,-.28),(x,.501,-.28)],.063,1)
    pipe([(x,.485,-.583),(x,.485,.058)],.047,0)
    if not far:
        pipe([(x,.48,-.281),(x,.719,-.528),(x,.786,-.54),(x,.813,-.51),
              (x,.829,-.431),(x,.829,-.111),(x,.805,-.061),(x,.771,-.027),(x,.51,.012)],.021,3,10)
        for s in (-1,1):
            pipe([(x+s*.088,-.091,-.28),(x+s*.088,-.051,-.28)],.023,3)
        pipe([(x,-.076,-.28),(x,-.064,-.28)],.136,1,12)
if not far:
    # Security screws and gasket crimp around the printed network map.
    for x in (.549,2.413):
        pipe([(x,1.105,-.767),(x,2.475,-.767)],.033,1)
        for y in (1.132,2.45): pipe([(x,y,-.768),(x,y,-.72)],.016,3)
    for y in (1.103,2.475):
        pipe([(.55,y,-.766),(2.41,y,-.766)],.026,1)
mesh=bpy.data.meshes.new('Canopy')
mesh.from_pydata(vertices,[],faces);mesh.update()
uv=mesh.uv_layers.new()
for f,slot in zip(mesh.polygons,slots):
    for k in f.loop_indices:uv.data[k].uv=(slot+.25,.5)
bm=bmesh.new();bm.from_mesh(mesh)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
bm.to_mesh(mesh);bm.free()
ob=bpy.data.objects.new('Canopy',mesh)
bpy.context.collection.objects.link(ob)
bpy.context.view_layer.objects.active=ob
ob.select_set(True)
if not far:
    bevel=ob.modifiers.new('Fold radius','BEVEL')
    bevel.width=.006;bevel.segments=2 if pc else 1;bevel.angle_limit=1.16
    bevel.harden_normals=True
    ob.modifiers.new('Stable flats','WEIGHTED_NORMAL').keep_sharp=True
    bpy.ops.object.convert(target='MESH')
print('Canopy tris',sum(len(f.vertices)-2 for f in ob.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=dst)
