"""Clothed city cast. Supply the CC0 MakeHuman base.obj and default_weights.mhw
beside the output .blend. Dimensions follow the game's Quaternius retarget."""
import bpy,bmesh,sys,hashlib,json
from pathlib import Path
from mathutils import Vector as V
from math import pi,cos,sin
dst,profile=sys.argv[-2:]
root=Path(dst).parent
base=root/'makehuman-base.obj'
assert hashlib.sha256(base.read_bytes()).hexdigest()=='8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c'
src=json.loads((root/'default_weights.mhw').read_text());assert src['license']=='CC0'
far=profile=='mobile_far';pc=profile=='pc'
bpy.ops.wm.read_factory_settings(use_empty=True)
# Godot coordinates to Blender, then exported Y-up through glTF.
def B(p):return V((p[0],-p[2],p[1]))
names=['hips','chest','head','thigh_l','shin_l','boot_l','thigh_r','shin_r','boot_r','arm_l','fore_l','arm_r','fore_r']
parents=[-1,0,1,0,3,4,0,6,7,1,9,1,11]
centres=[(0,.918,0),(0,.998,0),(0,1.508,0)]
for s in [-1,1]:centres.extend([(s*.112,.918,0),(s*.112,.496,-.02),(s*.112,.108,-.014)])
for s in [-1,1]:centres.extend([(s*.247,1.372,0),(s*.282,1.08,.02)])
bones=bpy.data.armatures.new('Street')
arm=bpy.data.objects.new('Street',bones)
bpy.context.collection.objects.link(arm);bpy.context.view_layer.objects.active=arm
bpy.ops.object.mode_set(mode='EDIT')
for j,name in enumerate(names):
    if far and j in (10,12):continue
    bone=bones.edit_bones.new(name)
    bone.head=B(centres[j]);bone.tail=bone.head+V((0,.063,0))
    if j:bone.parent=bones.edit_bones[names[parents[j]]]
bpy.ops.object.mode_set(mode='OBJECT')
verts=[];uvs=[];faces=[];group=''
for l in base.read_text().splitlines():
    a=l.split()
    if not a:continue
    if a[0]=='v':verts.append(V(tuple(map(float,a[1:4]))))
    if a[0]=='vt':uvs.append(tuple(map(float,a[1:3])))
    if a[0]=='g':group=a[1]
    if a[0]=='f' and group=='body':faces.append([tuple(int(v)-1 for v in x.split('/')[:2]) for x in a[1:]])
hands=set()
for k,values in src['weights'].items():
    if k.startswith(('finger','wrist')): hands.update(i for i,w in values if w>.025)
def add(points,polys,uv,joints,mat,ratio=1,smooth=True):
    mesh=bpy.data.meshes.new('Cut')
    # Far sleeves retain the bend of the resting elbow, skinned as one chain.
    if far:
        for i,weights in enumerate(joints):
            if 10 in weights or 12 in weights:
                x,y,z=points[i];d=max(0,1.08-y)
                points[i]=(x,y+.046*d,z-.30*d)
    mesh.from_pydata([B(p) for p in points],[],polys);mesh.update()
    layer=mesh.uv_layers.new()
    for i,loop in enumerate(mesh.loops):
        u,v=uv[i]
        layer.data[i].uv=(2*mat+.05+u*.86,v)
    for f in mesh.polygons:f.use_smooth=smooth
    obj=bpy.data.objects.new('Pattern',mesh);bpy.context.collection.objects.link(obj)
    for j in names:obj.vertex_groups.new(name=j)
    for i,weights in enumerate(joints):
        for k,w in weights.items():
            if far and k in (10,12):k-=1
            if w>.0001:obj.vertex_groups[k].add([i],w,'ADD')
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    if ratio<1:
        dec=obj.modifiers.new('Surface reduction','DECIMATE');dec.ratio=ratio
        bpy.ops.object.modifier_apply(modifier=dec.name)
    obj.select_set(False)
    pieces.append(obj)
def human(head):
    points=[];ids={};polys=[];uv=[];weights=[]
    for poly in faces:
        if head:
            if not all(verts[v].y>5.55 and abs(verts[v].x)<1.61 for v,t in poly):continue
        elif not all(v in hands for v,t in poly):continue
        face=[]
        for v,t in poly:
            if v not in ids:
                ids[v]=len(points)
                x,y,z=verts[v]
                if head:
                    p=(-x*.109,1.517+(y-6.22)*.105,-(z-.46)*.109)
                    # Tuck the shoulder cut under the collar and shape the jaw.
                    jaw=min(1,max(0,(1.624-p[1])/.088))
                    neck=min(1,max(0,(1.511-p[1])/.045))
                    p=(p[0]*(1+jaw*[-.062,.11,.054,-.032][style])*(1.-.49*neck),p[1],p[2]*(1-.31*neck))
                    bone=2
                else:
                    s=-1 if x>0 else 1
                    wrist=V((4.31,2.45,1.756))
                    axis=V((.47,-1.11,1.25)).normalized()
                    offset=axis.rotation_difference(V((0,-1,0)))@(V((abs(x),y,z))-wrist)
                    p=(s*(.294+.094*offset.x),.834+.092*offset.y,-.032-.092*offset.z)
                    bone=10 if s<0 else 12
                points.append(p)
                head_weight=min(1,max(0,(p[1]-1.468)/.05))
                weights.append({2:head_weight,1:1-head_weight} if head else {bone:1})
            uv.append(uvs[t]);face.append(ids[v])
        polys.append(face)
    add(points,polys,uv,weights,1,(.052 if far else (.56 if pc else .242)) if head else (.07 if far else (.39 if pc else .16)))
def sew(rows,slot,bone,n=12,square=1):
    # Cross sections follow body measurements. Smooth weights across each hinge.
    pts=[];uv=[];polys=[];weights=[]
    def power(v):return (1 if v>=0 else -1)*abs(v)**square
    for level,(h,x,z,a,b) in enumerate(rows):
        for k in range(n):
            t=(k+.5)*2*pi/n
            pts.append((x+a*power(cos(t)),h,z+b*power(sin(t))))
            weights.append(bone(h) if callable(bone) else {bone:1})
            if level:
                i=(level-1)*n+k;j=(level-1)*n+(k+1)%n
                polys.append((i,i+n,j+n,j))
                for r,yy in [(k,rows[level-1][0]),(k,h),(k+1,h),(k+1,rows[level-1][0])]:
                    uv.append((r/n,yy*1.65))
    for off,order in [(0,range(n)),(len(pts)-n,range(n-1,-1,-1))]:
        polys.append([off+i for i in order])
        uv.extend([(.5+.46*cos((i+.5)*2*pi/n),.5+.46*sin((i+.5)*2*pi/n)) for i in order])
    add(pts,polys,uv,weights,slot)
def mix(k,h,hinge,span):
    w=max(0,min(1,.5+(h-hinge)/span))
    return {k:w,k+1:1-w}
def power_curve(x):return (1 if x>=0 else -1)*abs(x)**.7
def patch(poly,mat,bone):
    add(poly,[list(range(len(poly)))],[(.5+x,y)for x,y,z in poly],[{bone:1}]*len(poly),mat)
for style,label in enumerate(['Office','Dock','Winter','Guild']):
    pieces=[]
    human(True)
    if not far:human(False)
    n=8 if far else (20 if pc else 14)
    cold=style==2
    width=[1.,1.07,1.12,1.03][style]
    # Scalp follows the brow line and falls behind both ears.
    rings=[(1.637,.085,.101),(1.693,.091,.108),(1.74,.075,.09),(1.767,.043,.054),(1.777,.008,.015)]
    sew([(h,0,.009,x,z)for h,x,z in rings],2,2,n)
    sew([(1.559,0,.06,.061,.026),(1.62,0,.05,.085,.061),(1.69,0,.034,.086,.081)],2,2,n)
    if style in (1,2):
        sew([(1.666,0,0,.095,.112),(1.68,0,0,.113,.128),(1.699,0,.003,.108,.125),
             (1.754,0,.004,.092,.111),(1.79,0,0,.062,.072),(1.795,0,0,.025,.03)],6 if style==1 else 5,2,n)
        if style==1:sew([(1.678,0,-.069,.112,.09),(1.69,0,-.069,.11,.09)],6,2,n)
    if style==3:
        sew([(1.656,0,0,.149,.168),(1.667,0,0,.149,.169),(1.682,0,0,.101,.123),
             (1.783,0,0,.094,.111),(1.791,0,0,.084,.09)],5,2,n)
    for s in (-1,1):
        if not far:
            for mat,rad,d,z in [(7,.014,.011,-.086),(2,.006,.004,-.097)]:
                sew([(1.629+t*rad,.034*s,z,rad*f,d*f)for t,f in [(-.92,.31),(-.3,.96),(.3,.96),(.92,.31)]],mat,2,8)
            # Follow the brow ridge rather than a constant depth through the skull.
            height=[.006,.008,.007,.005][style]
            brow=[(.012,1.645,-.117),(.026,1.649,-.112),(.04,1.652,-.108),(.052,1.65,-.102),(.061,1.644,-.092)]
            for j in range(4):
                x,y,z=brow[j];a,b,c=brow[j+1]
                patch([(x*s,y,z),(a*s,b,c),(a*s,b+height*(1-j*.29),c),(x*s,y+height,z)],2,2)
    if not far:
        for s in (-1,1):
            patch([(0,1.555,-.123),(.012*s,1.556,-.122),(.026*s,1.558,-.114),
                   (.009*s,1.562,-.126),(0,1.561,-.126)],8,2)
        if style==3:
            sew([(1.492,0,-.078,.025,.021),(1.524,0,-.092,.039,.029),(1.541,0,-.099,.034,.023)],2,2,12)
        if style==0:
            # Full-rim spectacles on the office silhouette.
            for s in (-1,1):
                rim=[]
                for k in range(17):
                    a=k*pi/8
                    x=.036+.024*power_curve(cos(a))
                    rim.append((s*x,1.628+.015*power_curve(sin(a)),-.134+.24*x))
                for a,b in zip(rim,rim[1:]):
                    def inset(p):return (.036*s+.91*(p[0]-.036*s),1.628+.87*(p[1]-1.628),p[2])
                    patch([a,b,inset(b),inset(a)],5,2)
                patch([(.06*s,1.628,-.12),(.088*s,1.626,-.02),(.089*s,1.631,-.02),(.06*s,1.633,-.12)],5,2)
            patch([(-.013,1.632,-.132),(.013,1.632,-.132),(.013,1.635,-.132),(-.013,1.635,-.132)],5,2)
    hem=[.894,.919,.765,.833][style]
    torso=lambda h:{0:1} if h<.92 else ({1:1} if h>1.17 else {0:(1.17-h)/.25,1:(h-.92)/.25})
    sew([(y,0,z,a*width,b*width) for y,a,b,z in [(hem,.223,.158,.0),(hem+.035,.222,.156,.0),(.971,.217,.157,0),
        (1.043,.181,.128,0),(1.078,.189,.129,0),(1.23,.208,.141,-.009),(1.35,.243,.139,0),
        (1.39,.243,.113,0),(1.436,.129,.093,.0),(1.45,.086,.082,0)]],0,torso,n)
    sew([(1.414,0,0,.098,.1),(1.46,0,0,.094,.087),(1.49 if cold else 1.468,0,0,.093,.084)],5,1,n)
    if cold:
        # Padded storm collar, rolled hood and articulated horizontal baffles.
        sew([(1.202,0,.145,.064,.029),(1.299,0,.152,.158,.085),
             (1.395,0,.119,.184,.106),(1.46,0,.095,.124,.078)],0,1,n)
        sew([(1.394,0,-.025,.157,.132),(1.43,0,-.023,.142,.137),
             (1.457,0,-.015,.138,.122),(1.487,0,-.018,.116,.112)],5,1,n)
        if not far:
            for h,a,b,z in [(.801,.224,.156,0),(.887,.221,.156,0),(1.08,.19,.13,0),
                            (1.175,.204,.14,-.006),(1.27,.23,.144,-.006)]:
                sew([(h+t,0,z,a*width+d,b*width+d) for t,d in
                     [(0,-.004),(.013,.009),(.052,.013),(.077,.004),(.083,-.004)]],0,torso,n)
    if style==0:
        patch([(-.113,1.424,-.129),(.113,1.424,-.129),(0,1.171,-.167)],7,1)
        patch([(-.027,1.432,-.135),(.027,1.432,-.135),(.014,1.381,-.159),(.024,1.27,-.164),(0,1.197,-.175),(-.024,1.27,-.164)],5,1)
    if style==1:
        for y,a,b in [(1.123,.223,.157),(1.277,.251,.162)]:
            sew([(y,0,-.005,a,b),(y+.033,0,-.005,a+.009,b+.003)],7,torso,n)
        if not far:
            for side in [-1,1]:
                x=side*.12
                sew([(.939,x,-.134,.067,.038),(1.032,x,-.123,.067,.043),
                     (1.052,x,-.107,.076,.047),(1.067,x,-.101,.071,.039)],5,torso,10,.46)
    if style==3:
        sew([(.905,0,0,.225,.166),(.978,0,0,.219,.158)],4,0,n)
        # Split leather apron. Each panel follows its own thigh on stairs.
        for side,s in enumerate([-1,1]):
            points=[];faces_strip=[];uv=[];weights=[]
            for row,(h,w,d,f) in enumerate([(.946,.171,.179,0),(.852,.192,.18,.72),
                                              (.712,.204,.164,1),(.575,.198,.145,1)]):
                for col in range(4):
                    points.append((s*(.006+w*col/3),h,-d+.043*(col/3)**2))
                    weights.append({0:1-f,3+3*side:f})
                    if col and row:
                        k=len(points)-1
                        face=(k-5,k-4,k,k-1)
                        faces_strip.append(face)
                        uv.extend([(.5+points[j][0],points[j][1]) for j in face])
            add(points,faces_strip,uv,weights,5)
    for side,s in enumerate([-1,1]):
        arm_id=9+side*2;leg=3+side*3
        if style==0:
            patch([(s*.083,1.453,-.1),(s*.163,1.355,-.14),(s*.116,1.332,-.152),
                   (s*.141,1.317,-.144),(0,1.13,-.159)],5,1)
        sew([(y,s*x,z,a*width,b*width) for y,x,z,a,b in [
          (.809,.294,-.026,.047,.051),(.865,.293,-.02,.058,.063),(.997,.288,.01,.068,.074),
          (1.064,.284,.02,.073,.081),(1.087,.281,.021,.073,.082),(1.122,.279,.015,.071,.083),
          (1.26,.262,.004,.081,.093),(1.36,.228,0,.081,.103),(1.384,.214,0,.077,.092),(1.403,.199,0,.055,.068),(1.409,.19,0,.028,.045)]],0,lambda h:mix(arm_id,h,1.08,.14),n)
        sew([(.798,.294*s,-.031,.055,.057),(.838,.294*s,-.025,.059,.06)],5,arm_id+1,8)
        if far:sew([(.699,s*.3,-.053,.037,.039),(.81,s*.294,-.03,.049,.05)],1,arm_id+1,6)
        sew([(h,x*s,z,rx,rz)for h,x,z,rx,rz in [(.115,.112,-.012,.081,.091),(.16,.112,-.009,.084,.093),
          (.20,.112,0,.075,.081),(.335,.112,.008,.082,.088),(.465,.112,-.012,.085,.092),(.495,.112,-.02,.09,.098),
          (.531,.112,-.012,.089,.094),(.71,.11,.004,.099,.111),(.81,.105,.004,.101,.112),(.88,.099,.002,.094,.099),(.968,.087,0,.082,.09)]],
          3,lambda h:mix(leg,h,.496,.164),n)
        for mat,cut in [(4,[(.005,.074,.14,-.061),(.027,.078,.142,-.06),(.041,.076,.142,-.06)]),
                        (5,[(.032,.075,.138,-.06),(.066,.074,.135,-.062),(.091,.069,.115,-.049),(.125,.067,.081,-.018),(.165,.068,.079,-.016)])]:
            sew([(h,s*.112,z,x,b) for h,x,b,z in cut],mat,leg+2,n,.67)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in pieces:ob.select_set(True)
    bpy.context.view_layer.objects.active=pieces[0];bpy.ops.object.join()
    ob=bpy.context.object;ob.name=label
    bm=bmesh.new();bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(ob.data);bm.free()
    ob.parent=arm
    ob.modifiers.new('Weighted clothing','ARMATURE').object=arm
    print(label,sum(len(f.vertices)-2 for f in ob.data.polygons),'tris')
bpy.ops.wm.save_as_mainfile(filepath=dst)
