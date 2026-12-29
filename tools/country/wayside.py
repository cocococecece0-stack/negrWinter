"""Original metric wayside construction kit. Blender 4.3+.
blender -b -t 2 --factory-startup --python-exit-code 1 -P tools/country/wayside.py
X,Y horizontal, +Z up. Front faces south (-Y). Baked bevels, UV metres.
"""
from math import pi,sin,cos,radians
from pathlib import Path
import bpy,bmesh
from mathutils import Vector,Matrix
out=Path(__file__).resolve().parents[2]/'assets/country'
bpy.ops.wm.read_factory_settings(use_empty=True)
wood,stone,steel,tile,paint,lamp=range(6)
parts=bmesh.new()
code=parts.verts.layers.float_color.new('Plate')
def tag(verts,k):
    for v in verts: v[code]=(k/5,1,1,1)
def block(p,d,k=wood,rot=None):
    mat=Matrix.Translation(p)@(rot if rot is not None else Matrix.Identity(4))@Matrix.Diagonal((*d,1))
    tag(bmesh.ops.create_cube(parts,size=1,matrix=mat)['verts'],k)
def rod(a,b,w=.09,k=steel,depth=None):
    a,b=Vector(a),Vector(b)
    v=b-a
    rot=v.to_track_quat('Z','Y').to_matrix().to_4x4()
    if depth:
        side=Vector((0,1,0))
        rot=Matrix((side.cross(v.normalized()),side,v.normalized())).transposed().to_4x4()
    block((a+b)*.5,(w,depth or w,v.length),k,rot)
def tube(x,y,z,r,r2,h,k=steel,n=16):
    tag(bmesh.ops.create_cone(parts,cap_ends=True,cap_tris=False,segments=n,radius1=r,radius2=r2,depth=h,matrix=Matrix.Translation((x,y,z+h*.5)))['verts'],k)
def ring(x,y,z,r,k,w=.1,n=16):
    def p(i):return x+r*cos(i*2*pi/n),y+r*sin(i*2*pi/n),z
    for i in range(n):rod(p(i),p(i+1),w,k)
def export(name):
    global parts,code
    mesh=bpy.data.meshes.new(name)
    parts.to_mesh(mesh)
    parts.free()
    parts=bmesh.new()
    code=parts.verts.layers.float_color.new('Plate')
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    bevel=obj.modifiers.new('Arris','BEVEL')
    bevel.segments=1
    bevel.width=.014
    bevel.angle_limit=radians(38)
    bevel.harden_normals=True
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    mesh=obj.data
    mesh.set_sharp_from_angle(angle=radians(38))
    mesh.shade_smooth()
    weight=obj.modifiers.new('Plane normals','WEIGHTED_NORMAL')
    weight.keep_sharp=True
    bpy.ops.object.modifier_apply(modifier=weight.name)
    mesh=obj.data
    uv=mesh.uv_layers.new(name='Metres')
    for face in mesh.polygons:
        axis=max(range(3),key=lambda i:abs(face.normal[i]))
        for j in face.loop_indices:
            x,y,z=mesh.vertices[mesh.loops[j].vertex_index].co
            uv.data[j].uv=((y,z),(x,z),(x,y))[axis]
    mesh.calc_loop_triangles()
    print('EXPORT',name,len(mesh.loop_triangles),obj.dimensions[:])
    bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,export_materials='NONE',export_colors=True,export_tangents=True,export_yup=True,export_all_vertex_colors=True) if bpy.app.version<(4,2,0) else bpy.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',use_selection=True,export_materials='NONE',export_vertex_color='ACTIVE',export_tangents=True,export_yup=True,export_all_vertex_colors=True)
    obj.select_set(False)
    bpy.data.objects.remove(obj,do_unlink=True)
# Occupied volume includes real openings on both sides and a stove, loft,
# shelving and a bench. Wall lengths terminate at stiles, not a hidden shell.
def hut(flood):
    block((0,0,-.53),(8.4,6.35,1.18),stone)
    for x in [-4,4]:
        block((x,0,1.54),(.19,6,3.05),wood)
        for y in [-2.86,0,2.86]:block((x,y,1.6),(.34,.32,3.2),paint)
    for y in [-3,3]:
        for side in [-1,1]:
            for a,b in [(.67,1.55),(3,4)]:
                block(((a+b)*side*.5,y,1.53),(b-a,.18,3.06),wood)
            for z,h in [(.5,.98),(2.72,.64)]:block((2.275*side,y,z),(1.45,.19,h),wood)
            for z in [1,2.4]:block((2.275*side,y,z),(1.77,.34,.1),paint)
            for x in [1.55,2.275,3.]:block((side*x,y,1.7),(.077,.24,1.38),steel)
            block((side*2.275,y,1.94),(1.45,.22,.06),steel)
            block((side*.68,y,1.23),(.15,.29,2.46),paint)
        block((0,y,2.74),(1.34,.22,.67),wood)
        for i in range(8):
            block((0,y,3.14+i*.19),(7.88-i*.95,.18,.19),wood)
    for s in [-1,1]:
        rod((0,0,4.72),(s*4.59,0,2.97),.19,tile,7.3)
        for y in [-3.64,-1.6,1.6,3.64]:rod((0,y,4.67),(s*4.61,y,2.92),.18,wood)
        block((s*4.55,0,2.92),(.17,7.4,.24),paint)
    block((0,0,4.74),(.29,7.5,.14),steel)
    for y in [-2.88,0,2.88]: block((0,y,2.96),(8,.27,.22),wood)
    if not flood:
        block((-3.18,1.65,.88),(1.24,1.15,1.66),stone)
        tube(-3.18,1.65,1.71,.18,.16,3.45)
        tube(-3.18,1.65,5.1,.24,.23,.18)
        block((-3.18,1.04,.62),(.9,.12,.68),steel)
        for y in [-1.37,1.37]:
            for x in [2.34,3.45]:block((x,y,.51),(.12,.16,.99))
        block((2.9,0,.99),(1.46,3,.12))
        for z in [.24,.63,1.21,1.68,2.18]:block((-3.54,-1.2,z),(.83,2.39,.088))
        for y in [-2.39,-.01]: block((-3.54,y,1.13),(.8,.12,2.25))
        for y in [-1.12,1.12]: block((1.67,y,.28),(.39,.2,.45))
        block((1.67,0,.56),(.47,2.6,.11))
    else:
        for x in [-3.7,3.7]:
            rod((x,-3.25,.32),(x*.36,-3.25,2.74),.2)
            block((x,-3.25,1.47),(.27,.27,4.2),stone)
    export('inundated' if flood else 'wayhouse')
hut(False)
hut(True)
# Island light, tapering masonry shaft, maintenance stage and Fresnel cage.
tube(0,0,-3,4.8,4.34,4,stone,24)
tube(0,0,1,3.78,3.47,2,steel,24)
tube(0,0,3,3.42,2.13,21,stone,24)
for z in [4,10,16,22]:
    r=3.44-(z-3)*1.29/21
    tube(0,0,z,r+.095,r+.02,1.24,paint,24)
    for i in range(4):
        a=pi*.5*i
        mat=Matrix.Rotation(a,4,'Z')
        block((cos(a)*(r-.06),sin(a)*(r-.06),z+2.7),(.28,.83,1.6),steel,mat)
        block((cos(a)*(r+.067),sin(a)*(r+.067),z+2.7),(.046,.51,1.21),tile,mat)
tube(0,0,23.5,2.19,3.98,1.31,stone,24)
tube(0,0,24.81,4,4,.29,steel,24)
for i in range(16):
    x,y=cos(2*pi*i/16),sin(2*pi*i/16)
    rod((3.81*x,3.81*y,25),(3.81*x,3.81*y,26.3))
    rod((1.94*x,1.94*y,25),(1.94*x,1.94*y,28.38),.14)
ring(0,0,26.27,3.81,steel)
ring(0,0,25.65,3.81,steel,.05)
tube(0,0,25.12,2,2,.84,paint)
tube(0,0,25.96,1.22,1.22,2.14,lamp)
tube(0,0,28.1,2.47,.32,1.74,paint,24)
tube(0,0,29.8,.16,.041,1.58,steel,10)
export('beacon')
# Trussed parabolic reflector with off-axis elevation.
def dish(a,r):
    x,z=cos(a)*r,sin(a)*r
    y=5.4-.072*r*r
    return x,y*.92-z*.39,18+y*.39+z*.92
for x in [-3.,3.]:
    for y in [-3.,3.]:
        block((x,y,.03),(1.3,1.3,1.97),stone)
        rod((x,y,.82),(.35*x,.35*y,17.7),.46)
        for j in range(4):
            t=1-.15*j
            rod((x*t,y*t,1+4*j),(-x*(t-.15),y*(t-.15),5+4*j),.13,paint)
            rod((x*t,y*t,1+4*j),(x*(t-.15),-y*(t-.15),5+4*j),.13)
block((0,0,16),(4,4,1.4),steel)
for j in range(20):
    a=2*pi*j/20
    for r in [2,4,6,8]:
        rod(dish(a,r),dish(a,r-2),.17,paint if j%5==0 else steel)
        rod(dish(a,r),dish(a+pi/10,r),.1)
        rod(dish(a,r),dish(a+pi/10,r-2),.061)
    if j%5==0: rod(dish(a,8),(0,-2,16.97),.12)
    rod((0,0,17.1),dish(a,6),.12)
tube(0,0,21,.06,.06,4,paint)
tube(0,0,25,.21,.21,.38,lamp)
export('array')
# Cut-and-cover vault. Width 17 m, no floor crossing the road surface.
for s in [-1,1]:
    block((8.9*s,0,.37),(1.02,12,7.34),stone)
    for y in [-5.83,0,5.83]:
        block((8.33*s,y,2.04),(.37,.6,4.1),steel)
        block((8.055*s,y,3.42),(.23,.36,.32),lamp)
for i in range(14):
    a,b=i*pi/14,(i+1)*pi/14
    def vault(t,y):return 8.88*cos(t),y,4+4.95*sin(t)
    rod(vault(a,0),vault(b,0),.97,stone,12)
    for y in [-5.95,0,5.95]:rod(vault(a,y),vault(b,y),1.21,steel,.39)
export('vault')
# Branch line waiting shelter and open platform.
block((0,0,-.14),(4,23,1.22),stone)
for j in range(5):
    y=-9+j*4.5
    block((1.63,y,2.42),(.22,.24,4.1),steel)
    rod((1.63,y,3.04),(-.8,y,4.18),.117,paint)
    block((0,y,4.28),(4.6,.19,.18),steel)
block((0,0,4.52),(4.63,22.3,.24),tile)
for y in [-6.,6.]:
    block((1.12,y,1),(.59,3,.16))
    for i in [-1,1]:block((1.12,y+i,.73),(.35,.18,.6),steel)
    block((1.54,y,1.48),(.13,3,.84))
    block((.11,y,4.14),(.2,2.92,.065),lamp)
export('shelter')
