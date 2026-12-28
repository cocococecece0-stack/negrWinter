"""Poly Haven implements. Keep original charts, bind poses and metric scale."""
import os
from pathlib import Path
from math import pi
import bpy, bmesh
from forge import Model,V,rx

# One 2x4 sheet of 512px cells, last two reserved for cover and page stock.
ITEMS = [('Vice','bench_vice_01',(1000,2700,260)),
         ('Hammer','cross_pein_hammer',(390,1100,92)),
         ('Ewer','jug_01',(614,1780,138)),
         ('Basin','brass_pot_02',(568,1810,114)),
         ('Cabinet','wooden_bookshelf_worn',(684,2100,165)),
         ('Taboret','gothic_coffee_table',(2300,5300,620)),
         ('Codices','book_encyclopedia_set_01',(530,1950,152))]

def build(profile):
    root = Path(os.environ['NOCTIS_SCANS'])
    for cell,(label,asset,counts) in enumerate(ITEMS):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(root/asset/(asset+'.gltf')),merge_vertices=True)
        objects = sorted(set(bpy.data.objects)-before,key=lambda obj:obj.name)
        parts = [p for p in objects if p.type=='MESH' and p.data.materials and p.data.uv_layers.active]
        if label=='Codices': parts=parts[:6]
        bpy.context.view_layer.update()
        total = sum(len(o.data.polygons) for o in parts)
        m = Model('PR_'+label,profile)
        used_faces = set()
        for o in parts:
            bpy.context.view_layer.objects.active = o
            for mod in list(o.modifiers):
                if mod.type=='ARMATURE': bpy.ops.object.modifier_apply(modifier=mod.name)
            # The scan splits seams and bevel normals. Weld positions first
            # so simplification cannot detach legs or separate the spines.
            if label in ('Taboret','Cabinet','Codices'):
                bm = bmesh.new()
                bm.from_mesh(o.data)
                bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00004)
                bm.to_mesh(o.data)
                bm.free()
            if total > m.lod(*counts):
                mod = o.modifiers.new('Lod','DECIMATE')
                mod.ratio = max(m.lod(*counts)/total,min(1.,10/max(1,len(o.data.polygons))))
                mod.use_collapse_triangulate = True
                bpy.ops.object.modifier_apply(modifier=mod.name)
            d = o.data
            def local(v):
                p=o.matrix_world@v.co
                return rx(pi/2)@p if label=='Hammer' else p
            ids = m.verts(local(v) for v in d.vertices)
            tex = d.uv_layers.active.data
            d.calc_loop_triangles()
            for tri in d.loop_triangles:
                slot = cell+int('paper' in d.materials[tri.material_index].name.lower())
                uv = []
                for loop in tri.loops:
                    x,y = tex[loop].uv
                    # Clamp extrapolated edge UVs from the collapse modifier.
                    x,y = [min(1.,max(0.,v)) for v in (x,y)]
                    uv.append(((slot%4)*.25+(8+496*x)/2048,(1-slot//4)*.5+(8+496*y)/1024))
                a,b,c = (ids[i] for i in tri.vertices)
                if (m.v[b]-m.v[a]).cross(m.v[c]-m.v[a]).length<1.e-10: continue
                key = tuple(sorted((a,b,c)))
                if key in used_faces: continue
                used_faces.add(key)
                m.face([a,b,c],(0,'ffffff'),uv,smooth=True)
        for obj in objects: bpy.data.objects.remove(obj,do_unlink=True)
        used = sorted({i for tri in m.f for i in tri})
        indices = {j:i for i,j in enumerate(used)}
        m.v = [m.v[j] for j in used]
        m.f = [[indices[j] for j in tri] for tri in m.f]
        lo,hi = [V([f(v[i] for v in m.v) for i in range(3)]) for f in (min,max)]
        print('SIZE',label,hi-lo)
        foot = (lo+hi)/2
        foot.z = lo.z
        m.v = [v-foot for v in m.v]
        if label=='Taboret':
            for v in m.v: v.z *= .559/(hi.z-lo.z)
        if label=='Vice':
            for v in m.v: v.z -= .086
        m.bake(sharp=38,reach=.067)
