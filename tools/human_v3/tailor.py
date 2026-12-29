"""Blender 5.x. Assemble a single skinned surface per actor, with tailored
overlayers. Call cloud.sh run tailor.py -- bind_dir build_dir profile [ids]."""
import bpy, json, sys
import numpy as np
from pathlib import Path
from mathutils.bvhtree import BVHTree
from math import cos, sin, pi

src,dst,profile,*selection=sys.argv[sys.argv.index('--')+1:]
src=Path(src); dst=Path(dst)/profile
dst.mkdir(exist_ok=True,parents=True)
cast=json.loads((src/'cast.json').read_text())
far=profile=='mobile_far'
pc=profile=='pc'
labels=['hips','chest','head','thigh_l','shin_l','boot_l','thigh_r','shin_r','boot_r','arm_l','fore_l','arm_r','fore_r']
parents=[-1,0,1,0,3,4,0,6,7,1,9,1,11]
anchors=[(0,.918,0),(0,.998,0),(0,1.508,0)]
for s in [-1,1]: anchors.extend([(s*.112,.918,0),(s*.112,.496,-.02),(s*.112,.108,-.014)])
for s in [-1,1]: anchors.extend([(s*.247,1.372,0),(s*.282,1.08,.02)])
def rig():
    bones=bpy.data.armatures.new('Street')
    arm=bpy.data.objects.new('Street',bones)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm
    bpy.ops.object.mode_set(mode='EDIT')
    for j,name in enumerate(labels):
        if far and j in (10,12):continue
        joint=bones.edit_bones.new(name)
        x,y,z=anchors[j]
        joint.head=(x,-z,y);joint.tail=(x,-z+.063,y)
        if j:joint.parent=bones.edit_bones[labels[parents[j]]]
    bpy.ops.object.mode_set(mode='OBJECT')
    return arm
# Triangle targets per island. Protect eyes, finger topology and the shoe last
# from the very different edge densities in the tailored jacket and hair cards.
cost={'face':(320,2550,6250),'hands':(145,1120,3430),'coat':(770,3060,7700),
      'eye':(26,208,720),'brow':(0,60,184),'shoe':(224,810,2050),
      'hair':(212,910,2470),'hat':(120,408,720)}
def island(part,p,f,u,w):
    if 'lid' in data.files and not far:
        cost.update(face=(320,3230,7580),eye=(26,362,938),brow=(0,104,192))

    budget=cost[part][0 if far else (2 if pc else 1)] if part in cost else len(f)
    if not budget:return
    keep,order=np.unique(f.ravel(),return_inverse=True)
    xyz=p[keep].copy()
    bind=w[keep].copy()
    if far:
        for fore in (10,12):
            xyz[:,2]-=bind[:,fore]*.24*np.maximum(0.,1.08-xyz[:,1])
            bind[:,fore-1]+=bind[:,fore];bind[:,fore]=0.
    xyz=xyz[:,[0,2,1]];xyz[:,1]*=-1
    mesh=bpy.data.meshes.new(part)
    mesh.from_pydata(xyz.tolist(),[],order.reshape(-1,3).tolist())
    mesh.polygons.foreach_set("use_smooth",np.ones(len(f),dtype=bool))
    mesh.uv_layers.new(name='Pattern').data.foreach_set('uv',np.ascontiguousarray(u,dtype='f').ravel())
    if part in ('face','eye') and 'lid' in data.files and not far:
        sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'people_v4'))
        from lids import encode
        encode(mesh,part,data,keep,order)
    mesh.update()
    ob=bpy.data.objects.new(part,mesh);bpy.context.collection.objects.link(ob)
    for label in labels:ob.vertex_groups.new(name=label)
    for j in range(13):
        for i in np.flatnonzero(bind[:,j]>.0001):
            ob.vertex_groups[j].add([int(i)],float(bind[i,j]),'REPLACE')
    bpy.context.view_layer.objects.active=ob;ob.select_set(True)
    if budget<len(f):
        dec=ob.modifiers.new('Preserve silhouette','DECIMATE')
        dec.ratio=budget/len(f)
        bpy.ops.object.modifier_apply(modifier=dec.name)
    ob.select_set(False)
    pieces.append(ob)
def drape(rows,lane=5,closed=True,conform=True):
    # Each point contains a 3D position and its weight dictionary. The seam is
    # split in UV only. Double-sided cloth has no hidden caps or backing mesh.
    n=len(rows[0]); p=[]; w=[]; uv=[]; f=[]
    for i,row in enumerate(rows):
        for j,(x,y,z,influences) in enumerate(row):
            if conform and lane==6 and abs(z)>.078:
                side=-1 if z<0 else 1
                hit,_,_,_=shell.ray_cast((x,y,side*.45),(0,0,-side),.45)
                if hit:
                    gap=.022 if len(row)>4 else .023
                    z=side*(max(abs(z)*.86,abs(hit.z)+gap)+.002*cos(j*2))
            p.append([x,y,z]); weights=np.zeros(13)
            for bone,wt in influences.items():weights[bone]=wt
            w.append(weights)
            if i and (closed or j<n-1):
                a=(i-1)*n+j;b=(i-1)*n+(j+1)%n
                for tri in [(a,b,b+n),(a,b+n,a+n)]:
                    f.append(tri)
                    uv.append([(2*lane+.05+.9*(j+int(k%n==(j+1)%n))/(n if closed else n-1), k//n/(len(rows)-1)) for k in tri])
    island('trim',np.array(p),np.array(f),np.array(uv),np.array(w))
def tailoring(style):
    n=12 if far else 28
    circle=[k*2*pi/n for k in range(n)]
    if style=='watchcap':
        drape([[(rx*cos(t),h+.011*sin(t),-.019+rz*sin(t),{2:1}) for t in circle]
            for h,rx,rz in [(1.666,.099,.122),(1.655,.105,.126),(1.683,.109,.13),
            (1.7,.104,.127),(1.696,.098,.12),(1.739,.089,.11),(1.777,.064,.069),(1.79,.002,.003)]])
    if style in ('cowl','courier','cloche','watchcap','shawl'):
        # Bias-cut wrap crosses under the jaw and lies on the coat shoulders.
        drape([[(a*cos(t),h+sin(t+skew)*.014+.005*sin(3*t+level)-.012*cos(t),z+b*sin(t),{1:1})
            for t in circle] for level,(h,a,b,z,skew) in enumerate([
            (1.418,.146,.137,-.015,1.),(1.434,.149,.142,-.017,1.),
            (1.447,.142,.139,-.022,-.4),(1.464,.144,.135,-.019,.35),
            (1.47,.124,.128,-.023,-1.),(1.502,.098,.108,-.022,-1.),
            (1.51,.089,.099,-.018,.1),(1.492,.064,.07,-.01,.1)])])
    if style in ('forge','printer','shawl'):
        hem=.53 if style=='forge' else .685
        # Both tabs terminate on the same fitted welt. Interpolate the
        # waist weights down the back instead of parenting a loose end
        # to the upper chest. Cast outwards so sleeves cannot catch a tie.
        def belt(t,y):
            unit=(cos(t),0.,sin(t))
            hit,_,_,_=shell.ray_cast((0,y,0),unit,.225)
            radius=.17
            if hit:
                radius=max(.119,min(.21,(hit.x**2+hit.z**2)**.5))
            radius+=.012+.003*cos((y-1.022)*85)
            return (radius*unit[0],y,radius*unit[2],{0:.63,1:.37})
        ties=sorted(circle+[pi*.375,pi*.625])
        drape([[belt(t,y) for t in ties] for y in
               ((1.,1.044) if far else (1.,1.006,1.038,1.044))],6,True,False)
        for side,leg in [(-1,3),(1,6)]:
            # Two lapped panels, each bending with one thigh on a stair.
            lines=[]
            for y,width,depth,leg_mix,chest in [(hem,.185,.164,1.,0.),(.778,.2,.175,.82,0.),
                (.874,.196,.188,.39,0.),(.913,.2,.191,.18,0.),(.962,.198,.189,.06,.085),(1.013,.188,.165,0.,.28),(1.05,.188,.165,0.,.48),
                (1.054,.135,.168,0.,.5),(1.25,.133,.175,0.,1.),(1.292,.123,.17,0.,1.)]:
                lines.append([(side*(width*k/6+(.002 if y<.8 else 0.)),y-.007*cos(k),-depth+.038*(k/6)**2+.004*sin(k*2),
                    {0:1-leg_mix-chest,leg:leg_mix,1:chest}) for k in range(7)])
            drape(lines,6,False)
            strap=[[(side*(x+dx),y,z,{1:w,0:1-w}) for dx in (-.014,.014)] for x,y,z,w in
                   [(.102,1.28,-.15,1.),(.109,1.315,-.133,1.),(.121,1.374,-.119,1.),
                    (.128,1.42,-.08,1.),(.134,1.448,-.05,1.),(.132,1.453,.006,1.),
                    (.127,1.446,.05,1.),(.115,1.38,.13,1.),(.094,1.20,.121,.91),
                    (.079,1.102,.121,.66)]]
            for y in (1.042,1.01):
                strap.append([belt(pi*.5-side*(pi*.125+d),y) for d in (-.08,.08)])
            for k,row in enumerate(strap[:-2]):
                for j,(x,y,z,weights) in enumerate(row):
                    if 3<=k<=6:
                        hit,_,_,_=shell.ray_cast((x,1.55,z),(0,-1,0),.19)
                        if hit: row[j]=(x,hit.y+.01,z,weights)
                    else:
                        sign=-1 if z<0 else 1
                        hit,_,_,_=shell.ray_cast((x,y,.38*sign),(0,0,-sign),.38)
                        if hit:
                            depth=abs(hit.z)+.01
                            if k==0: depth=max(.139,depth+.011)
                            row[j]=(x,y,sign*depth,weights)
            drape(strap,6,False,False)
    if style=='courier':
        # Folded document wallet and turned flap attached to the diagonal strap.
        for layer in range(2):
            rows=[]
            for h,z in ([(.839,-.159),(.846,-.184),(.966,-.19),(.982,-.172),(.981,-.125)] if not layer
                        else [(.925,-.202),(.942,-.209),(.976,-.205),(.987,-.18),(.986,-.131)]):
                rows.append([(-.202+j*.025,h+.006*sin(j*pi/6),z+.048*(1.-j/6)**2,{0:.88,1:.12}) for j in range(7)])
            drape(rows,6,False)
    if style in ('courier','felt','printer'):
        # Diagonal courier harness follows the chest above the hip seam.
        drape([[(x+dx,y-.62*dx,z,{1:w,0:1-w}) for dx in (-.021,-.013,.013,.021)]
            for x,y,z,w in [(-.18,.96,-.143,.1),(-.145,1.016,-.18,.25),(-.12,1.073,-.189,.45),
                (-.064,1.13,-.196,.72),(-.01,1.19,-.197,.9),(.025,1.243,-.185,1.),(.088,1.317,-.165,1.),
                (.15,1.389,-.158,1.),(.156,1.427,-.119,1.),(.155,1.467,-.071,1.),
                (.148,1.479,-.018,1.),(.148,1.47,.053,1.),(.145,1.438,.105,1.),
                (.14,1.397,.134,1.),(.023,1.26,.165,1.),(-.055,1.16,.16,.82),(-.18,.96,.146,.1),
                (-.212,.945,.1,.055),(-.233,.944,.048,.06),(-.238,.951,-.04,.08),
                (-.211,.955,-.101,.095),(-.18,.96,-.143,.1)]],6,False)
for index in map(int,selection or range(len(cast))):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    data=np.load(src/f'{index}.npz')
    pieces=[]
    arm=rig()
    for field in data.files:
        if field.endswith('p'):
            tag=field[:-1]
            coords=data[tag+'u']
            if tag=='hands' and (index<4 or index==16):
                coords[:,:,0]+=14 # same finger topology with a lined glove finish
            island(tag,data[tag+'p'],data[tag+'f'],coords,data[tag+'w'])
    shell=BVHTree.FromPolygons(data['coatp'].tolist(),data['coatf'].tolist(),all_triangles=True)
    tailoring(cast[index][-1])
    bpy.ops.object.select_all(action='DESELECT')
    for ob in pieces: ob.select_set(True)
    bpy.context.view_layer.objects.active=pieces[0]
    bpy.ops.object.join()
    ob=bpy.context.object; ob.name='Resident'; ob.data.name=f'Look{index:02d}'
    ob.parent=arm
    ob.modifiers.new('Street deformation','ARMATURE').object=arm
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    assert all(v.groups for v in ob.data.vertices)
    assert ob.matrix_world.is_identity
    print('TAILORED',index,profile,len(ob.data.polygons),flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(dst/f'{index:02d}.blend'),compress=True)
