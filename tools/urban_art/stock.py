"""Adapt Poly Haven CC0 source GLTFs. Run through PR46 cloud.sh run -- <source> <out.blend> mobile|mobile_far|pc."""
import bpy, sys, math, hashlib, json
from pathlib import Path
from mathutils import Matrix,Vector
src,dst,profile=sys.argv[-3:]
src=Path(src)
manifest=Path(__file__).resolve().parents[2]/'assets/urban_art/SOURCES.json'
for k,v in json.loads(manifest.read_text()).items():
    for f in v['files']:
        assert hashlib.sha256((src/k/f['name']).read_bytes()).hexdigest()==f['sha256']
far=profile=='mobile_far'
pc=profile=='pc'
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.unit_settings.system='METRIC'
sc.render.engine='CYCLES'
sc.cycles.samples=5
sc.render.bake.target='VERTEX_COLORS'
sc.render.threads_mode='FIXED'
sc.render.threads=2
sc.world=bpy.data.worlds.new("Open sky")
def select(o):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=o
    o.select_set(True)
def apply(o,mod):
    select(o);bpy.ops.object.modifier_apply(modifier=mod.name)
def group(name,objects):
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.join()
    o=objects[0];o.name=name+('Far' if far else '')
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    m=o.data
    # Decimation can leave isolated vertices. glTF only exports face corners.
    surface={loop.vertex_index for loop in m.loops}
    lo=[min(m.vertices[k].co[i] for k in surface) for i in range(3)]
    hi=[max(m.vertices[k].co[i] for k in surface) for i in range(3)]
    m.transform(Matrix.Translation(Vector((-(lo[0]+hi[0])*.5,-(lo[1]+hi[1])*.5,-lo[2]))))
    # Spatially isolate the AO bake. Re-centre all origins at ground level on export.
    for old in sc.objects:old.hide_render=(old!=o)
    colors=m.color_attributes.new(name='Bent',type='FLOAT_COLOR',domain='CORNER')
    m.color_attributes.active_color=colors
    bpy.ops.object.bake(type='AO',target='VERTEX_COLORS')
    baked=[.56+.44*min(1,c.color[0]) for c in colors.data]
    labels=m.uv_layers.new(name="Occlusion")
    for i,f in enumerate(m.loops):
        labels.data[i].uv=(.5,1.-baked[i])
    m.color_attributes.remove(colors)
    m.uv_layers.active_index=0
    m.materials.clear()
    for f in m.polygons:f.material_index=0
    m.update()
    print('STOCK',o.name,len(m.polygons),tuple(o.dimensions),min(baked),max(baked))
    bpy.ops.object.select_all(action='DESELECT')

for label,slug,tile,counts in [
    ('StreetBench','painted_wooden_bench',0,(248,630,630)),
    ('StreetCafe','outdoor_table_chair_set_01',1,(265,752,2050)),
    ('StreetBed','planter_box_01',3,(147,448,1550)),
    ('StreetHydrant','fire_hydrant',4,(300,888,2870))]:
    bpy.ops.import_scene.gltf(filepath=str(src/slug/(slug+'.gltf')))
    pieces=[]
    for o in list(bpy.context.selected_objects):
        if o.type!='MESH' or 'aged' in o.name or ('chain' in o.name and not pc):
            bpy.data.objects.remove(o,do_unlink=True)
            continue
        idx=2 if label=='StreetCafe' and 'chair' in o.name else tile
        if o.data.users>1:o.data=o.data.copy()
        budget=counts[0 if far else (2 if pc else 1)]
        if tile==4 and 'cap' in o.name:budget=int(budget*.153)
        if len(o.data.polygons)>budget:
            dec=o.modifiers.new('Silhouette','DECIMATE')
            dec.ratio=budget/len(o.data.polygons)
            apply(o,dec)
        for u in o.data.uv_layers[0].data:
            a,b=u.uv
            u.uv=((idx%3+.014+.972*a)/3,(1-idx//3+.014+.972*b)/2)
        pieces.append(o)
    bpy.ops.object.select_all(action='DESELECT')
    group(label,pieces)

# Inset municipal grate, 54 x 33 cm. Cast frame and ten real slots backed by the gutter.
objects=[]
def cast(x,y,z,w,d,h):
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z))
    o=bpy.context.object;o.dimensions=(w,d,h)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if not far:
        edge=o.modifiers.new("Soft casting",'BEVEL');edge.width=.0026;edge.segments=1;edge.angle_limit=math.radians(36)
        apply(o,edge)
        apply(o,o.modifiers.new("Plate normals",'WEIGHTED_NORMAL'))
    for f in o.data.polygons:
        axis=max(range(3),key=lambda k:abs(f.normal[k]))
        for i in f.loop_indices:
            p=o.matrix_world@o.data.vertices[o.data.loops[i].vertex_index].co
            u=p[0] if axis!=0 else p[1]
            v=p[1] if axis==2 else p[2]
            o.data.uv_layers[0].data[i].uv=((2.5+u*1.46)/3,(.5+v*1.46)/2)
    objects.append(o)
cast(0,0,.003,.54,.33,.006)
for side in [-1,1]:
    cast(.258*side,0,.014,.024,.33,.022)
    cast(0,.153*side,.014,.492,.024,.022)
for i in range(10):cast((i-4.5)*.049,0,.014,.022,.282,.019)
bpy.ops.object.select_all(action='DESELECT')
group("StreetGully",objects)
for ob in sc.objects:ob.hide_render=False
bpy.ops.wm.save_as_mainfile(filepath=dst)
