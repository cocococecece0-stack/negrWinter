"""Licensed market stock, metre scale. Re-project existing UVs to a shared sheet."""
import os
from pathlib import Path
import bpy
from forge import Model,V

# name, source, triangle targets for each mesh, per profile.
ITEMS = [('PR_Grenade','food_pomegranate_01',(250,642,52)),
         ('PR_Coffer','wooden_crate_01',(1350,4850,315)),
         ('PR_Pannier','wicker_basket_01',(4040,7640,120)),
         ('PR_Apple','food_apple_01',(162,438,48))]

def build(profile):
    root = Path(os.environ['NOCTIS_SCANS'])
    for cell,(name,asset,counts) in enumerate(ITEMS):
        if cell==2 and profile=='mobile_far':
            m = Model(name,profile)
            m.lathe((0,0,0),[(0,.14),(.112,.193),(.12,.19),(.12,.174),(.026,.131)],(0,'b18855'),12)
            for v in m.v: v.y *= .77
            m.bake()
            continue
        bpy.ops.object.select_all(action='DESELECT')
        bpy.ops.import_scene.gltf(filepath=str(root/asset/(asset+'.gltf')),merge_vertices=True)
        parts = [p for p in bpy.context.selected_objects if p.type=='MESH']
        bpy.context.view_layer.update()
        total = sum(len(o.data.polygons) for o in parts)
        m = Model(name,profile)
        for o in parts:
            bpy.context.view_layer.objects.active = o
            if total > m.lod(*counts):
                mod = o.modifiers.new('Folds','DECIMATE')
                mod.ratio = m.lod(*counts)/total
                mod.use_collapse_triangulate = True
                bpy.ops.object.modifier_apply(modifier=mod.name)
            d = o.data
            ids = m.verts([o.matrix_world@v.co for v in d.vertices])
            tex = d.uv_layers.active.data
            d.calc_loop_triangles()
            for tri in d.loop_triangles:
                uv = []
                for loop in tri.loops:
                    x,y = tex[loop].uv
                    uv.append(((cell%2)*.5+(8+496*x)/1024,(1-cell//2)*.5+(8+496*y)/1024))
                a,b,c = (ids[i] for i in tri.vertices)
                if (m.v[b]-m.v[a]).cross(m.v[c]-m.v[a]).length<1.e-10: continue
                m.face([a,b,c],(0,'ffffff'),uv,smooth=True)
        for o in parts: bpy.data.objects.remove(o,do_unlink=True)
        lo,hi = [V([f(v[i] for v in m.v) for i in range(3)]) for f in (min,max)]
        print("SIZE",name,hi-lo)
        foot = (lo+hi)/2
        foot.z = lo.z
        m.v = [v-foot for v in m.v]
        m.bake(sharp=40,reach=.036 if cell==3 else .1)
