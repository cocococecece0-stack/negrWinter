"""US 300 mm lanterns. Origin is the crossing centre in the game basis."""
import bpy,sys,math
from mathutils import Vector
from math import pi,cos,sin
dst,profile=sys.argv[-2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
far=profile=='mobile_far'
pc=profile=='pc'
n=8 if far else (28 if pc else 16)
parts=[]
def p(x,y,z):return Vector((x,-z,y))
def finish(slot,r=0):
    ob=bpy.context.object
    if r and not far:
        edge=ob.modifiers.new('Pressed edge','BEVEL')
        edge.width=r
        edge.segments=3 if pc else 1
        edge.harden_normals=True
        ob.modifiers.new('Face weights','WEIGHTED_NORMAL').keep_sharp=True
        bpy.ops.object.convert(target='MESH')
    layer=ob.data.uv_layers.active or ob.data.uv_layers.new()
    for loop in layer.data:loop.uv=(slot+.25,.5)
    parts.append(ob)
def block(c,size,slot=0,r=.012):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p(*c))
    ob=bpy.context.object
    ob.dimensions=(size[0],size[2],size[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    finish(slot,r)
def tube(a,b,r,s,slot=0,segs=10):
    a,b=p(*a),p(*b)
    bpy.ops.mesh.primitive_cone_add(vertices=segs,radius1=r,radius2=s,depth=(b-a).length,location=(a+b)/2)
    ob=bpy.context.object
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    for poly in ob.data.polygons:poly.use_smooth=len(poly.vertices)==4
    finish(slot)
def rim(x,y,z):
    # Cross-section of rolled bezel. The aperture remains open for PR80.
    stations=[(.139,0),(.144,.013),(.158,.016),(.172,.006),(.175,-.027)]
    verts=[];faces=[]
    for i in range(n):
        a=i*2*pi/n
        for radius,dz in stations:verts.append(p(x+radius*sin(a),y+radius*cos(a),z+dz))
    for i in range(n):
        for j in range(4):
            k=5*i+j;h=(k+5)%(n*5)
            faces.append((k,h,h+1,k+1))
    steps=n//2+2
    for i in range(steps+1):
        a=(i/steps-.5)*3.85
        s=sin(a);c=cos(a)
        tip=.129+.093*c
        k=len(verts)
        for r,d in [(.159,.01),(.159,tip),(.16,tip+.009),(.168,tip+.009),(.168,.008)]:
            verts.append(p(x+r*s,y+r*c,z+d))
        if i:
            for j in range(4):faces.append((k+j-5,k+j,k+j+1,k+j-4))
    mesh=bpy.data.meshes.new('Rolled snoot')
    mesh.from_pydata(verts,[],faces);mesh.update()
    ob=bpy.data.objects.new('Visor',mesh)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    finish(0)
tube((7.52,-.091,11.4),(7.52,4.98,11.4),.112,.075,1,12)
tube((7.52,-.091,11.4),(7.52,.31,11.4),.189,.148,1)
tube((7.52,4.86,11.4),(3.14,4.86,11.4),.093,.063,1)
tube((7.52,4.09,11.4),(5.8,4.86,11.4),.042,.038,1)
block((3.35,4.24,11.341),(.535,1.296,.063),0,.025)
for i in range(3):
    y=3.86+.38*i
    block((3.35,y,11.423),(.386,.372,.28),0,.037)
    block((3.35,y,11.562),(.369,.362,.044),2,.018)
    if not far:
        rim(3.35,y,11.598)
        for s in (-1,1):
            tube((3.35+s*.172,y-.118,11.585),(3.35+s*.172,y+.122,11.585),.012,.012,1,6)
            if pc:
                for v in (-1,1):
                    tube((3.35+s*.153,y+v*.149,11.574),(3.35+s*.153,y+v*.149,11.599),.013,.013,3,6)
for y in (3.765,4.724):
    tube((3.35,y,11.32),(3.35,y,11.165),.052,.043,1)
tube((3.35,3.765,11.16),(3.35,4.85,11.16),.034,.034,1)
tube((3.35,4.85,11.16),(3.35,4.85,11.4),.034,.034,1)
# Independent pedestrian head, captive hinge and open three-sided sunshade.
block((7.52,2.25,11.462),(.45,.463,.19),0,.035)
block((7.52,2.25,11.558),(.417,.413,.041),2,.018)
block((7.52,2.462,11.659),(.45,.024,.211),0,.008)
for s in (-1,1):block((7.52+s*.21,2.25,11.633),(.017,.411,.163),0,.007)
if not far:
    for y in (.325,1.22,1.93,2.54,4.02,4.86):
        tube((7.52,y,11.4),(7.52,y+.058,11.4),.132,.129,3,12)
    for s in (-1,1):
        block((3.35+s*.241,4.24,11.379),(.032,1.207,.021),4,.005)
    t=(3.35,4.826,11.214)
    for i in range(1,10):
        q=(3.35+.46*i,4.835-.319*sin(i*pi/9),11.245)
        tube(t,q,.012,.012,0,5);t=q
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active=parts[0]
bpy.ops.object.join()
ob=bpy.context.object
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
ob.name='Signal'
print('Signal tris',sum(len(f.vertices)-2 for f in ob.data.polygons))
bpy.ops.wm.save_as_mainfile(filepath=dst)
