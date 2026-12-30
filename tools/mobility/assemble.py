"""Run in Blender via cloud.sh run assemble.py -- SCRATCH OUT. No live source dependencies."""
import sys
import bpy
import bmesh
import numpy as np
from pathlib import Path
from collections import defaultdict


def split_courier(base, folder):
    """Use the committed PR103 donor, never a previous generation of the cut."""
    for tier in ('mobile','pc'):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(base/(tier+'.glb')),merge_vertices=False)
        for name in ('Coach','Trim','Panes'):
            source=bpy.data.objects[name]
            bpy.context.view_layer.objects.active=source
            source.select_set(True)
            bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
            bm=bmesh.new()
            bm.from_mesh(source.data)
            for axis,cut in ((1,-2.74),(0,-.718),(0,.718),(2,.642),(2,2.226),(0,0.)):
                n=[0.,0.,0.]
                n[axis]=1.
                faces=[f for f in bm.faces if min(v.co.y for v in f.verts)<-2.739 and
                       min(v.co[axis] for v in f.verts)<cut<max(v.co[axis] for v in f.verts)]
                geom=set(faces)
                for f in faces:
                    geom.update(f.edges)
                    geom.update(f.verts)
                if geom:
                    bmesh.ops.bisect_plane(bm,geom=list(geom),dist=.000002,
                        plane_co=[x*cut for x in n],plane_no=n)
            bmesh.ops.triangulate(bm,faces=list(bm.faces))
            def section(f):
                x,y,z=f.calc_center_median()
                if y< -2.74 and abs(x)<.718 and .642<z<2.226: return 'L' if x<0 else 'R'
                return ''
            for group in ('','L','R'):
                copy=bm.copy()
                bmesh.ops.delete(copy,geom=[f for f in copy.faces if section(f)!=group],context='FACES')
                if copy.faces:
                    me=bpy.data.meshes.new(name+group)
                    copy.to_mesh(me)
                    me.validate()
                    me.update()
                    if group:
                        ob=bpy.data.objects.new('Gate'+name+group,me)
                        bpy.context.collection.objects.link(ob)
                    else: source.data=me
                copy.free()
            bm.free()
        print('GATE',tier,[(o.name,len(o.data.polygons)) for o in bpy.context.scene.objects])
        bpy.ops.export_scene.gltf(filepath=str(folder/(tier+'.glb')),export_format='GLB',
            export_materials='NONE',export_normals=True,export_tangents=True,
            export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)


if '--gates' in sys.argv:
    split_courier(*map(Path,sys.argv[sys.argv.index('--gates')+1:]))
    sys.exit(0)


def fittings(folder):
    """Blender 5.3.1. Draw in Godot metres. UV0 in metres, UV1.x finish code."""
    from mathutils import Vector, Matrix
    from math import cos, sin, pi, tau
    folder.mkdir(exist_ok=True, parents=True)
    for tier in ('mobile', 'pc', 'far'):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        rings = {'mobile': 24, 'pc': 40, 'far': 12}[tier]
        bm = bmesh.new()
        def prism(outline, d, kind, bevel=0):
            # A closed extrusion along an arbitrary axis. Keep the groups
            # disjoint for brake/trim materials and for mechanical pivots.
            a = [bm.verts.new(p) for p in outline]
            b = [bm.verts.new(v.co+Vector(d)) for v in a]
            faces = [bm.faces.new(a), bm.faces.new(b)]
            for i in range(len(a)):
                faces.append(bm.faces.new((a[i-1], a[i], b[i], b[i-1])))
            for f in faces:
                f.material_index = kind
            bmesh.ops.recalc_face_normals(bm, faces=faces)
            if bevel:
                edges = set(e for f in faces for e in f.edges)
                bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=1,
                                affect='EDGES', material=kind, clamp_overlap=True)
        def pad(at, size, kind, edge=0):
            x,y,z = at
            a,b,c = (v*.5 for v in size)
            prism([(x+s*a,y+t*b,z-c) for s,t in [(-1,-1),(1,-1),(1,1),(-1,1)]],
                  (0,0,c*2), kind, edge)
        def tube(p, q, r, kind, count=8):
            d = Vector(q)-Vector(p)
            a = d.orthogonal().normalized()*r
            b = d.cross(a).normalized()*r
            prism([Vector(p)+a*cos(i*tau/count)+b*sin(i*tau/count) for i in range(count)],d,kind)
        def ring(p, axis, r, width, kind, count):
            axis = Vector(axis).normalized()
            a = axis.orthogonal().normalized()
            b = axis.cross(a)
            segments = 6 if tier!='pc' else 9
            verts = []
            for i in range(count):
                v = a*cos(tau*i/count)+b*sin(tau*i/count)
                verts.append([bm.verts.new(Vector(p)+v*(r+width*cos(tau*j/segments))+
                              axis*width*sin(tau*j/segments)) for j in range(segments)])
            for row,prev in zip(verts,verts[-1:]+verts[:-1]):
                for j in range(segments):
                    bm.faces.new((prev[j-1],row[j-1],row[j],prev[j])).material_index=kind
        def finish(name):
            nonlocal bm
            bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
            uv = bm.loops.layers.uv.new('UVMap')
            tags = bm.loops.layers.uv.new('Finish')
            bm.normal_update()
            for f in bm.faces:
                assert f.calc_area()>1.e-10, name
                f.smooth=True
                n = f.normal
                i = max(range(3),key=lambda k:abs(n[k]))
                for l in f.loops:
                    p = l.vert.co
                    l[uv].uv = (p[(i+1)%3]*(1 if n[i]>0 else -1),p[(i+2)%3])
                    l[tags].uv = ((f.material_index+.5)/64,.5)
                f.material_index=0
            for e in bm.edges:
                assert e.is_manifold
                e.smooth=e.calc_face_angle()<.68
            bmesh.ops.triangulate(bm,faces=list(bm.faces))
            bm.transform(Matrix.Rotation(pi/2,4,'X'))
            me = bpy.data.meshes.new(name)
            bm.to_mesh(me)
            bm.free()
            bm = bmesh.new()
            assert not me.validate()
            me.update()
            ob=bpy.data.objects.new(name,me)
            bpy.context.collection.objects.link(ob)
            bpy.context.view_layer.objects.active=ob
            mod=ob.modifiers.new('Edge returns','WEIGHTED_NORMAL')
            mod.keep_sharp=True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        if '--voyage' in sys.argv:
            if tier=='far':
                bm.free()
                continue
            # Paired inner mouldings follow the glass edges, not the hinge.
            # The dashboard cowl overlaps the foot of both uprights.
            for key,low,top,depth in [
                    ('swiftlet',(.603,1.012,-.80),(.461,1.429,-.105),.21),
                    ('porter',(.747,1.347,-1.84),(.674,1.827,-1.63),.26),
                    ('vector',(.707,1.091,-.986),(.561,1.474,-.362),.19),
                    ('livery',(.697,.965,-1.118),(.536,1.376,-.452),.23)]:
                x,y,z=low
                for s in (-1,1):
                    a=Vector((x*s,y,z))
                    b=Vector((top[0]*s,top[1],top[2]))
                    # Wrapped weatherstrip, cloth face and grab handles.
                    tube(a,b,.023 if key=="swiftlet" else .035,2,12)
                    lip=Vector((-.006*s,-.008,.014))
                    tube(a+lip,b+lip,.016 if key=="swiftlet" else .029,7,12)
                    if key=='porter':
                        grip=Vector((-.044*s,0,.086))
                        p,q=a.lerp(b,.29),a.lerp(b,.72)
                        for pt in [p,q]:
                            tube(pt,pt+grip,.026,1,10)
                        tube(p+grip,q+grip,.022,2,12)
                pad((0,y-.043,z+depth*.46),(x*2.03,.115,depth),2,.019)
                tube((-x,y-.014,z+depth),(x,y-.014,z+depth),.009,1,10)
                # Short vents with rolled surrounds and individual blades.
                for s in (-1,1):
                    at=s*x*.63
                    pad((at,y+.016,z+depth*.61),(.252,.01,.048),1,.003)
                    for j in range(3):
                        pad((at,y+.024,z+depth*.61+(j-1)*.012),(.242,.009,.009),2,.002)
                finish('Reveal_'+key)
            # Each vehicle gets one instrument case with its own mount and
            # one moving part. All pivots are authored at the local origin.
            for key in ('tower','ferry'):
                brass=key=='tower'
                tube((0,0,-.068),(0,0,.003),.176,0 if brass else 9,rings)
                tube((0,0,.002),(0,0,.012),.158,2,rings)
                ring((0,0,.012),(0,0,1),.164,.013,9 if brass else 1,rings)
                for i in range(17):
                    a=(i-8)*.27
                    d=.104 if i%4==0 else .126
                    tube((d*sin(a),d*cos(a),.014),(.143*sin(a),.143*cos(a),.014),
                         .005,4 if i%4==0 else 9,6)
                if brass:
                    for s in (-1,1):
                        tube((.115*s,.11,-.037),(.115*s,.67,-.037),.021,9)
                        ring((s*.116,.328,-.035),(0,1,0),.036,.009,1,12)
                else:
                    for s in (-1,1):
                        pad((s*.104,0,-.096),(.048,.19,.066),0,.009)
                finish('Case_'+key)
            prism([(-.018,-.04,.023),(0,.125,.023),(.018,-.04,.023)],(0,0,.009),5)
            tube((0,0,.017),(0,0,.046),.021,9,12)
            finish('Index')
            for key in ('express','exchange','relay_bus'):
                kind=9 if key=='express' else 1
                pad((0,0,-.043),(.952,.155,.078),2,.013)
                for s in (-1,1):
                    tube((.342*s,.069,-.043),(.342*s,.38,-.043),.015,kind)
                    pad((0,s*.069,0),(.925,.011,.018),kind,.003)
                if key=='relay_bus':
                    # Hinged cord runs along the inside of the saloon header.
                    for s in (-1,1):
                        tube((.442*s,-.029,0),(.442*s,-.187,0),.009,1)
                    tube((-.442,-.187,0),(.442,-.187,0),.008,8)
                else:
                    for i in range(9 if key=='exchange' else 3):
                        x=(i-4)*.1 if key=='exchange' else (i-1)*.397
                        tube((x,-.031,-.008),(x,-.031,.005),.013,kind,10)
                finish('Case_'+key)
            pad((0,0,0),(.053,.021,.009),4,.003)
            finish('Runner')
            bm.free()
            bpy.ops.export_scene.gltf(filepath=str(folder/(tier+'.glb')),export_format='GLB',
                export_materials='NONE',export_normals=True,export_tangents=True,
                export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)
            continue
        # One non-rolling assembly on each steering knuckle. The outside
        # wheel barrel and tyre remain the model's original rotating mesh.
        for s,label in [(-1,'L'),(1,'R')]:
            tube((s*.014,0,0),(s*.034,0,0),.146,1,rings)
            tube((s*.034,0,0),(s*.049,0,0),.069,2,rings)
            prism([(s*.011,.144*sin(a),.144*cos(a)) for a in (-.44,-.2,.2,.44)]+
                  [(s*.011,.094*sin(a),.094*cos(a)) for a in (.44,.2,-.2,-.44)],
                  (s*.047,0,0),3,.003 if tier!='far' else 0)
            if tier=='pc':
                for j in range(16):
                    a = j*tau/16
                    y,z = sin(a)*.12,cos(a)*.12
                    tube((s*.034,y,z),(s*.035,y,z),.005,2,6)
            finish('Brake'+label)
        if tier!='far':
            # Instrument binnacle, sun hood, recessed readout and tach scale.
            pad((0,-.06,-.028),(.187,.107,.076),2,.01)
            pad((0,0,-.023),(.241,.098,.06),2,.009)
            pad((0,0,.007),(.229,.086,.008),1,.003)
            pad((0,0,.012),(.22,.078,.004),6,.001)
            pad((0,.046,.008),(.232,.007,.047),2,.002)
            ring((-.067,0,.016),(0,0,1),.034,.0023,1,rings)
            for j in range(21):
                a = -2.18+j*.218
                r = .022 if j%5==0 else .027
                tube((-.067+r*sin(a),r*cos(a),.016),(-.067+.031*sin(a),.031*cos(a),.016),
                     .0013 if j%5==0 else .0008,4 if j<17 else 5,5)
            for place in range(3):
                x=.081-.035*place
                for k,(dx,dy) in enumerate([(0,2),(1,1),(1,-1),(0,-2),(-1,-1),(-1,1),(0,0)]):
                    size=(.004,.019,.001) if dx else (.019,.004,.001)
                    pad((x+dx*.011,dy*.011,.015),size,10+place*7+k)
            pad((-.016,0,.015),(.002,.051,.001),1)
            finish('Instrument')
            tube((0,0,0),(0,.028,0),.0016,5,6)
            tube((0,0,-.002),(0,0,.003),.005,1,12)
            finish('Pointer')
            for n,width in [('BrakePedal',.088),('Throttle',.049)]:
                tube((0,0,0),(0,-.113,.049),.009,1)
                pad((0,-.122,.053),(width,.081,.016),2,.004)
                for i in range(5):
                    pad((0,-.152+i*.015,.062),(width-.013,.005,.004),1,.001)
                finish(n)
            # Recessed cup reflector and raised lens, forward axis -Z.
            tube((0,0,.034),(0,0,-.006),.043,1,rings)
            ring((0,0,-.005),(0,0,1),.037,.004,2,rings)
            tube((0,0,-.006),(0,0,-.012),.032,4,rings)
            ring((0,0,-.012),(0,0,1),.022,.0015,1,rings)
            finish('Projector')
            # New cargo floor, retractable runner, tool chest and webbing.
            pad((0,.598,2.01),(1.548,.076,1.765),2,.012)
            for s in (-1,1):
                pad((s*.752,1.399,2.035),(.043,1.603,1.727),2,.008)
                pad((s*.39,.652,2.10),(.049,.032,1.56),1,.005)
                pad((s*.73,1.438,2.862),(.035,1.626,.064),1,.006)
            pad((0,1.405,1.284),(1.503,1.622,.06),2,.008)
            pad((0,2.219,2.044),(1.535,.046,1.682),2,.006)
            finish('Hold')
            pad((0,-.024,0),(.95,.048,.71),1,.009)
            for s in (-1,1):
                pad((s*.39,-.053,-.484),(.037,.035,1.57),2,.005)
                pad((s*.46,.042,0),(.026,.098,.697),1,.006)
                pad((0,.042,s*.339),(.896,.098,.022),1,.006)
            finish('Drawer')
            pad((0,.182,0),(.695,.364,.455),7,.023)
            pad((0,.335,0),(.71,.081,.467),3,.016)
            for side in (-1,1):
                for i in range(4):
                    pad(((i-1.5)*.115,.177,side*.227),(.043,.18,.016),7,.006)
                pad((side*.277,.295,.238),(.048,.109,.021),1,.006)
                pad((side*.277,.299,.25),(.032,.076,.01),2,.003)
                tube((.113*side,.374,0),(.113*side,.419,0),.012,1)
            tube((-.119,.418,0),(.119,.418,0),.019,2,12)
            finish('Trunk')
            for s in (-1,1):
                pad((s*.204,.381,0),(.04,.01,.489),8,.002)
                for d in (-1,1):
                    pad((s*.204,.188,d*.242),(.04,.384,.01),8,.002)
                pad((s*.204,.175,.252),(.056,.064,.018),1,.004)
            finish('Belts')
            # Passenger fittings are kept in the same material atlas.
            passenger(finish,pad,tube,ring,rings)
        bm.free()
        print('FITTINGS',tier,[(o.name,len(o.data.polygons)) for o in bpy.context.scene.objects])
        bpy.ops.export_scene.gltf(filepath=str(folder/(tier+'.glb')),export_format='GLB',
            export_materials='NONE',export_normals=True,export_tangents=True,
            export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)


def passenger(finish,pad,tube,ring,rings):
    # Hanging loops are above the passenger corridor. No fittings cross
    # the two 1.8/2.0 m railway gates or the gangplank at x=0.
    for name,roof,w,span in [('Exchange',1.37,.94,4.4),('Express',2.79,.82,4.48),
                              ('Relay',2.62,.49,2.37)]:
        for s in (-1,1):
            x=s*w
            y=roof-.19
            tube((x,y,-span),(x,y,span),.019,1)
            for side in (-1,1):
                for z in (span,span*.52):
                    tube((x,y,z*side),(x,roof+.026,z*side),.02,1)
                for i in range(3 if name!='Relay' else 2):
                    z=side*(.42+i*.19)*span
                    # Leave the bus front landing over the single doorway clear.
                    if name=='Relay' and s<0 and side>0: continue
                    pad((x,y-.079,z),(.018,.177,.043),7,.004)
                    ring((x,y-.235,z),(1,0,0),.077,.011,8,12 if rings==24 else 18)
                if name!='Express':  # Keep the existing crossmembers and paired light tracks.
                    pad((x*.47,roof-.035,side*span*.535),(.109,.052,span*.81),2,.012)
                    pad((x*.47,roof-.063,side*span*.535),(.071,.012,span*.78),4,.005)
                else:
                    tube((x,2.329,side*1.17),(x,y,side*1.17),.024,9,10)
            if name=='Express':
                for j in (-3.98,-3.34,-2.70,-2.06,-1.42,1.42,2.06,2.70,3.34,3.98):
                    pad((s*1.32,.895,j),(.104,.616,.619),7,.039)
                    pad((s*1.302,1.176,j),(.139,.09,.59),8,.024)
                    pad((s*.849,.504,j),(.073,.118,.624),7,.023)
        if name=='Relay':
            # Route panel faces the passenger at z=.34, just behind the header.
            pad((0,2.19,2.899),(1.14,.202,.045),2,.018)
            for x in (-.415,.415):
                tube((x,2.28,2.90),(x,2.655,2.90),.024,1)
        # Finalize each cabin separately.
        finish(name)
    for s in (-1,1):
        for z in (-1.58,1.58):
            tube((s*1.796,.89,z),(s*1.796,2.55,z),.048,9)
            for y in (1.05,2.32):
                ring((s*1.796,y,z),(0,1,0),.057,.013,9,12)
        # RiverCabin already contains cushions and a ceiling lamp. Dress
        # the forward stile with a cork ring and a braided perimeter rope.
        tube((s*1.78,1.284,-1.6),(s*1.78,1.284,1.6),.027,9)
        x=s*1.655
        pad((s*1.757,1.88,0),(.067,.54,.112),0,.015)
        ring((x,1.87,0),(1,0,0),.231,.058,3,rings)
        ring((x,1.87,0),(1,0,0),.311,.011,8,rings)
        for dy,dz in [(1,0),(-1,0),(0,1),(0,-1)]:
            pad((x,1.87+dy*.245,dz*.245),(.124,.15 if dy else .065,.065 if dy else .15),7,.02)
        for y in (1.64,2.1):
            tube((s*1.706,y,0),(s*1.78,y,0),.028,9)
        for j in range(5):
            pad((s*1.351,.789,(j-2)*.601),(.038,.089,.555),0,.014)
    finish('Ferry')
    for s in (-1,1):
        tube((-1.66,1.058,s*1.51),(1.66,1.058,s*1.51),.037,0,12)
        for x in (-1.62,0,1.62):
            tube((x,1.058,s*1.51),(x,1.058,s*1.69),.024,9)
        for x in (-1.24,1.24):
            tube((x,2.92,s*1.22),(x,3.075,s*1.22),.025,9)
            tube((x,2.58,s*1.22),(x,2.92,s*1.22),.09,4,12)
            for y in (2.58,2.92):
                tube((x,y-.041,s*1.22),(x,y+.041,s*1.22),.121,9,12)
            for dx in (-.094,.094):
                tube((x+dx,2.58,s*1.22),(x+dx,2.92,s*1.22),.012,2)
    finish('Belfry')


if '--voyage' in sys.argv:
    fittings(Path(sys.argv[sys.argv.index('--voyage')+1]))
    sys.exit(0)

if '--fittings' in sys.argv:
    fittings(Path(sys.argv[sys.argv.index('--fittings')+1]))
    sys.exit(0)


tmp,out=map(Path,sys.argv[sys.argv.index('--')+1:])
bpy.ops.wm.read_factory_settings(use_empty=True)

def section(name,rows,atlas=False):
    coords,indices,uv,parts=[],[],[],[]
    axle=.125 if name.startswith('Front') else .875 if name.startswith('Rear') else .5
    count=0
    for xyz,f,st,kind in rows:
        unique,idx=np.unique(f,return_inverse=True)
        coords.append(xyz[unique])
        indices.append(idx.reshape(-1,3)+count)
        count+=len(unique)
        uv.append(st)
        parts.append(np.tile([(kind+.5)/(64 if atlas else 20),1-axle],(f.size,1)))
    me=bpy.data.meshes.new(name)
    me.from_pydata(np.concatenate(coords).tolist(),[],np.concatenate(indices).tolist())
    me.update()
    layer=me.uv_layers.new(name='UVMap')
    layer.data.foreach_set('uv',np.concatenate(uv).astype('f').ravel())
    if atlas or name in ['Hull','FrontL','FrontR','RearL','RearR']:
        me.uv_layers.new(name='Finish').data.foreach_set('uv',np.concatenate(parts).astype('f').ravel())
    bm=bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000005)
    bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.000003)
    for face in bm.faces: face.smooth=True
    for e in bm.edges:
        if e.is_manifold and e.calc_face_angle()>.70: e.smooth=False
    bm.to_mesh(me)
    bm.free()
    me.update()
    return me

def bounds(me):
    a=np.empty(len(me.vertices)*3,'f')
    me.vertices.foreach_get('co',a)
    a=a.reshape(-1,3)
    return a,a.min(0),a.max(0)

def reduce(name,me,budget):
    ob=bpy.data.objects.new(name,me.copy())
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    if budget<len(me.polygons):
        mod=ob.modifiers.new('Silhouette','DECIMATE')
        mod.ratio=max(.005,budget/len(me.polygons))
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        # Independent axle and hinge reductions, with fixed contact planes.
        _,lo,hi=bounds(me)
        v,a,b=bounds(ob.data)
        v[:]=(v-a)*(hi-lo)/np.maximum(b-a,1e-6)+lo
        ob.data.vertices.foreach_set('co',v.ravel())
        ob.data.update()
    ob.data.validate(clean_customdata=False)
    ob.data.update()
    normal=ob.modifiers.new('Panel normals','WEIGHTED_NORMAL')
    normal.keep_sharp=True
    normal.weight=30
    bpy.ops.object.modifier_apply(modifier=normal.name)
    return ob

def sliding_leaf(ob):
    # Split the actual offside entrance on the donor, after simplification.
    # UV2.y=.38 is a door, .5 fixed coachwork. Keep UV0 continuous.
    bm=bmesh.new()
    bm.from_mesh(ob.data)
    for axis,cut in [(1,.81),(1,2.15),(2,.724),(2,3.69),(0,1.34)]:
        n=[0.,0.,0.]
        n[axis]=1.
        q=[x*cut for x in n]
        faces=[f for f in bm.faces if any(v.co.x>1.27 for v in f.verts)
               and min(v.co[axis] for v in f.verts)<cut<max(v.co[axis] for v in f.verts)]
        geom=set(faces)
        for f in faces: geom.update(f.edges);geom.update(f.verts)
        bmesh.ops.bisect_plane(bm,geom=list(geom),dist=.00001,plane_co=q,plane_no=n)
    layer=bm.loops.layers.uv['Finish']
    count=0
    for face in bm.faces:
        x,y,z=face.calc_center_median()
        if x>1.34 and .81<y<2.15 and .724<z<3.69:
            for loop in face.loops: loop[layer].uv.y=.62
            count+=1
    assert count>10
    bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.validate()
    ob.data.update()

def door_cards(meshes,key):
    # Split only the continuous, single-piece shells. Do not cut the
    # passenger cushions, mirrors, or the separately manufactured glass.
    edge, front, rear, sill, crown = {
        'porter':(.739,.811,1.805,.808,1.801),
        'swiftlet':(.664,-.329,.68,.366,1.012),
        'vector':(.766,-.137,.925,.426,1.167)
    }[key]
    for skin,leaf in ([('Trim','Inner'),('Coach','Leaf')] if key=='porter' else [('Trim','Inner')]):
        bm=bmesh.new()
        bm.from_mesh(meshes[skin])
        for axis,cut in ((0,-edge),(0,edge),(1,front),(1,rear),(2,sill),(2,crown)):
            n=[0.,0.,0.]
            n[axis]=1.
            geom=set()
            for f in bm.faces:
                if not any(abs(v.co.x)>edge-.01 for v in f.verts): continue
                if min(v.co[axis] for v in f.verts)<cut<max(v.co[axis] for v in f.verts):
                    geom.add(f)
                    geom.update(f.edges)
                    geom.update(f.verts)
            if geom:
                bmesh.ops.bisect_plane(bm,geom=list(geom),dist=.000001,
                    plane_co=[x*cut for x in n],plane_no=n)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
        def label(f):
            x,y,z=f.calc_center_median()
            if abs(x)>edge and front<y<rear and sill<z<crown:
                return leaf+('L' if x<0 else 'R')
            return skin
        for name in (skin,leaf+'L',leaf+'R'):
            copy=bm.copy()
            bmesh.ops.delete(copy,geom=[f for f in copy.faces if label(f)!=name],context='FACES')
            if name!=skin and name in meshes: copy.from_mesh(meshes[name])
            assert copy.faces
            me=bpy.data.meshes.new(name)
            copy.to_mesh(me)
            me.validate()
            me.update()
            meshes[name]=me
            copy.free()
        bm.free()

for source in sorted(tmp.glob('*.npz')):
    groups=defaultdict(list)
    with np.load(source) as data:
        for i in (x for x in data if x.isdigit()):
            name,kind=data[i]
            groups[str(name)].append((data['p'+i],data['f'+i],data['u'+i],int(kind)))
    road='Hull' in groups
    prefix=out/'street'/source.stem if road else out/source.stem
    prefix.mkdir(exist_ok=True,parents=True)
    meshes={name:section(name,rows,source.stem=='porter') for name,rows in groups.items()}
    if source.stem in ("swiftlet","porter","vector"): door_cards(meshes,source.stem)
    tiers=[('mobile',1.),('pc',2.45),('far',.144)]
    if source.stem=='coach': tiers.append(('boarding',7.))
    for tier,mult in tiers:
        objects=[]
        for name,me in meshes.items():
            if road:
                budget=(4900 if name=='Hull' else 430)*mult
                if name=="Hull" and tier=="far" and source.stem in ["taxi","coach"]: budget=2350
            else:
                budget={'Trim':10100,'Coach':7600,'Steer':1470,'Panes':1600}.get(name,
                    2120 if name.startswith('Rim') else 1280 if name.startswith(('Inner','Leaf')) else 480)*mult
            ob=reduce(name,me,max(budget,36))
            if name=='Hull' and source.stem=='coach' and tier!='far': sliding_leaf(ob)
            objects.append(ob)
        if road:
            for ob in objects: ob.select_set(True)
            bpy.context.view_layer.objects.active=objects[0]
            bpy.ops.object.join()
            objects=[bpy.context.active_object]
            objects[0].name='Street'
        for ob in objects: assert not ob.data.validate(clean_customdata=False)
        print('FLEET',source.stem,tier,sum(len(ob.data.polygons) for ob in objects),flush=True)
        bpy.ops.export_scene.gltf(filepath=str(prefix/(tier+'.glb')),export_format='GLB',
            export_materials='NONE',export_normals=True,export_tangents=True,
            export_texcoords=True,export_animations=False,export_cameras=False,export_lights=False)
        for ob in objects: bpy.data.objects.remove(ob,do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)
