"""Shared Blender bevel, metre UV and surface ID export for the two country kits."""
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
    for v in verts: v[code]=((k%6)/5,1 if k<6 else 0,1,1)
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
