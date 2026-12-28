"""North district fastback, Y up in game, front toward -Z. All lengths in m."""
import sys
from math import pi, sin, cos, sqrt
import bpy
from mathutils import Vector as V

dst, profile = sys.argv[sys.argv.index('--')+1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.unit_settings.system='METRIC'
far=profile=='mobile_far'
high=profile=='pc'
groups={}
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))

def face(layer,pts,n,smooth=False):
    pts=list(map(V,pts))
    if (pts[1]-pts[0]).cross(pts[2]-pts[0]).dot(n)<0: pts.reverse()
    groups.setdefault(layer,[]).append((pts,smooth))

def strip(layer,a,b,n,smooth=False):
    for i in range(len(a)-1):
        face(layer,[a[i],a[i+1],b[i+1],b[i]],n,smooth)

def interp(t,points):
    for (a,x),(b,y) in zip(points,points[1:]):
        if t<=b: return x+(y-x)*max(0,(t-a)/(b-a))
    return points[-1][1]

def width(z):
    return interp(z,[(-2.21,.695),(-2.14,.834),(-1.92,.912),(-1.48,.972),(-.97,.949),(-.18,.93),(.72,.95),(1.4,.982),(1.93,.938),(2.13,.875),(2.2,.718)])

def belt(z):
    return interp(z,[(-2.21,.71),(-2.12,.803),(-1.76,.908),(-1.35,.961),(-.78,.938),(.12,.965),(1.28,1.033),(1.8,1.009),(2.2,.936)])

def rod(a,b,r,layer='Satin',sides=5):
    a,b=V(a),V(b)
    p=(b-a).normalized()
    u=p.cross(X if abs(p.x)<.8 else Y).normalized()
    v=p.cross(u)
    ring=[r*(cos(2*pi*i/sides)*u+sin(2*pi*i/sides)*v) for i in range(sides+1)]
    for i in range(sides):
        f,g=ring[i:i+2]
        face(layer,[a+f,b+f,b+g,a+g],f+g,True)

# Rolled flank and crown sections are continuous through the fenders.
# Lower edge follows a semicircle above each tyre, with a folded return.
n=6 if far else (15 if high else 12)
rows=[(-2.21,.242),(-2.14,.225),(-1.92,.206)]
for axle in [-1.35,1.28]:
    rows.append((axle-.488,.186))
    rows.extend((axle-.475*cos(i*pi/n),.442+.475*sin(i*pi/n)) for i in range(n+1))
    rows.append((axle+.488,.186))
    if axle<0: rows.extend([(-.76,.18),(-.35,.18),(.17,.18),(.62,.18)])
rows.extend([(1.93,.213),(2.13,.231),(2.2,.262)])
for s in [-1,1]:
    last=None
    for z,low in rows:
        w=width(z)
        h=belt(z)
        p=lambda x,y: V((s*x,y,z))
        ribbon=[p(w-.146,low+.009),p(w-.019,low),p(w+.005,low+.021),
                p(w+.006,low+(h-low)*.66),p(w-.012,h-.009),p(w-.055,h+.018),
                p(w*.71,h+.052),p(w*.65,h+.048),p(0,h+.068)]
        # Tuck the lower door pressing inside the arch tangencies. Preserve
        # the sill and hub clearances, then roll out to a crisp belt line.
        if -.86 < z < .79 and not far:
            c = max(0.,1.-((z+.04)/.87)**2)
            ribbon[3:4] = [p(w-.041*c,.375+.065*c),p(w-.019*c,h-.242),
                           p(w+.013*c,h-.19),p(w+.015*c,h-.151)]
        if far: ribbon=[ribbon[i] for i in (0,1,4,5,8)]
        if last:
            face('Seal',[last[0],last[1],ribbon[1],ribbon[0]],-Y)
            if len(last)==len(ribbon):
                strip('Body',last[1:],ribbon[1:],s*X+Y,True)
            else:
                # End both new creases in a fan at the wheel return.
                small,big=(last,ribbon) if len(last)<len(ribbon) else (ribbon,last)
                strip('Body',small[1:4],big[1:4],s*X,True)
                for j in range(3,6):
                    face('Body',[small[3],big[j],big[j+1]],s*X,True)
                strip('Body',small[3:],big[6:],s*X+Y,True)
        last=ribbon
    if far:
        # Keep the mirror width, lower sill and separation at the tail.
        rod((s*.813,.996,-.686),(s*1.048,1.114,-.593),.057,'Seal',4)
        rod((s*.998,1.114,-.593),(s*1.14,1.114,-.575),.072,'Body',5)
    if not far:
        # Fold the cut edges back against the wheel tub. The tyre is
        # independently instanced and sits just inside this stamped lip.
        for axle in [-1.35,1.28]:
            prev=None
            for i in range(n+1):
                angle=pi*i/n
                lip=[]
                for r,delta in [(.462,-.024),(.476,.014),(.504,.009)]:
                    az=axle-r*cos(angle)
                    lip.append(V((s*(width(az)+delta),.442+r*sin(angle),az)))
                if prev:
                    strip('Body',prev,lip,X*s,True)
                prev=lip
        rod((s*.936,.223,-.836),(s*.946,.223,.768),.045,'Seal')
        rod((s*.959,.279,-.836),(s*.966,.279,.768),.015)
        # Recessed handles on both doors and the swage below the glass.
        for handle in (-.041,.623):
            pos=V((s*(width(handle)+.005),belt(handle)-.121,handle))
            rod(pos-Z*.089,pos+Z*.099,.032,'Seal',5)
            rod(pos-Z*.077+X*s*.02,pos+Z*.082+X*s*.02,.021,'Satin',6)
        for a,b in zip(rows,rows[1:]):
            if a[0]<-.92 or b[0]>.88: continue
            def crease(z):
                return V((s*(width(z)+.009),belt(z)-.186,z))
            rod(crease(a[0]),crease(b[0]),.009,'Body',4)
        # The wiper bridge follows the raked windshield. No floating blades.
        wiper=V((s*.365,belt(-.943)+.188,-.943))
        rod(wiper-X*.284-Y*.036-Z*.047,wiper+X*.292+Y*.043+Z*.05,.013,'Seal')
        rod(wiper,wiper+X*.196-Y*.094-Z*.113,.012,'Seal',4)
        # Twin channels in the stamped bonnet and a termination at the cowl.
        line=[V((s*width(z)*.662,belt(z)+.054,z)) for z in (-2.13,-1.92,-1.49,-1.35,-1.06)]
        for a,b in zip(line,line[1:]):
            rod(a,b,.008,'Seal',4)
        rod(line[0]+Y*.009,line[1]+Y*.009,.014,'Body',5)
        rod((s*.81,1.,-.684),(s*1.012,1.094,-.61),.036,'Seal')
        for j in range(8):
            a,b=j*pi/4,(j+1)*pi/4
            def mirror(t,d):
                return V((s*(1.018+.128*cos(t)*d),1.127+.066*sin(t)*d,-.558-(1-d)*.15))
            face('Body',[mirror(a,1),mirror(b,1),mirror(b,.48),mirror(a,.48)],-Z,True)
            face('Body',[mirror(a,.48),mirror(b,.48),mirror(a,0)],-Z,True)
            face('Glass',[mirror(a,1),mirror(b,1),mirror(b,0)+Z*.15],Z)
        rod((s*.818,.961,-.856),(s*.873,1.056,1.11),.009)
        # Vertical panel closeout and two lower tail valance creases.
        rod((s*.57,.282,2.214),(s*.818,.294,2.106),.036,'Seal')
        rod((s*.732,.698,2.185),(s*.88,.681,2.085),.012,'Satin')
        rod((s*.29,.904,2.236),(s*.612,.932,2.207),.013,'Satin')
    # Flush greenhouse. B pillars and rear quarter lights lie on shell cuts.
    path=[(-1.056,0.,.807),(-.878,.156,.79),(-.466,.383,.708),(-.316,.422,.679),
          (-.07,.451,.662),(.163,.451,.663),(.228,.447,.662),(.47,.418,.667),(.699,.361,.682),
          (.898,.288,.707),(1.136,.174,.748),(1.298,.087,.774),(1.484,0.,.794)]
    prev=None
    for i,(z,r,w) in enumerate(path):
        h=belt(z)
        v=lambda x,y: V((s*x,y,z))
        roof=h+.069+r
        land=v(width(z)-.102,h+.033)
        arc=[land,v(width(z)-.106,h+.064),v(w+.021,roof-.052),v(w,roof-.016),
             v(w*.951,roof),v(w*.76,roof+.022),v(w*.45,roof+.038),v(0,roof+.042)]
        if prev:
            frame=i in (1,2,6,11,12)
            strip('Seal',prev[:2],arc[:2],X*s)
            strip('Body' if frame else 'Glass',prev[1:3],arc[1:3],X*s,True)
            strip('Satin' if not frame else 'Body',prev[2:4],arc[2:4],X*s+Y)
            strip('Body',prev[3:5],arc[3:5],X*s+Y,True)
            strip('Glass' if i in (1,2,3,8,9,10,11,12) else 'Body',prev[4:],arc[4:],Y,True)
        prev=arc

# Recessed radiator and optical units, twin rear blades and registration plate.
for end in [-1,1]:
    front=end<0
    z=-2.21 if front else 2.2
    w=width(z)
    h=belt(z)
    for s in [-1,1]:
        prev=None
        for scale in [0,.58,.88,1]:
            depth=(1-scale**2)*.048
            row=[V((s*w*scale,y,z+end*(depth+d))) for y,d in
                 [(.23,-.008),(.314,.009),(.381,-.014),(h-.13,.003),(h,-.002),(h+.068*(1-scale**2),0)]]
            if prev: strip('Body',prev,row,Z*end,True)
            prev=row
        def lamp(t,y,off):
            return V((s*t,h+y,z+end*(.073+off-.86*max(t-.652,0.))))
        layer='Optic' if front else 'Tail'
        for a,b in [(.365,.55),(.55,.669),(.669,.831)]:
            def seg(x):
                dy=(x-.4)*.21
                return [lamp(x,y+dy,d) for y,d in [(-.178,0),(-.15,.016),(-.067,.011),(-.049,.002)]]
            strip(layer,seg(a),seg(b),Z*end+X*s,True)
            if not far:
                rod(seg(a)[1],seg(b)[1],.011,'Satin' if front else 'Tail')
                if not front:
                    rod(seg(a)[2],seg(b)[2],.009,'Satin')
                    for sub in range(5):
                        x=a+(b-a)*(sub+.5)/5
                        rod(seg(x)[1]+Z*.006,seg(x)[2]+Z*.011,.004,'Tail',4)
                if front:
                    q=lamp((a+b)/2,-.099+((a+b)/2-.4)*.21,.02)
                    # Projector casing, bright ring and convex lens. Sweep
                    # the outboard projector around the bumper shoulder.
                    rings=10 if high else 8
                    r=.045 if a<.55 else .038
                    for j in range(rings):
                        a0,b0=j*2*pi/rings,(j+1)*2*pi/rings
                        def section(t):
                            u,v=r*cos(t),r*sin(t)
                            radial=X*u+Y*v+Z*(s*.86*u if a>.66 else 0)
                            return [q+radial*scale-Z*d for scale,d in
                                    [(1.27,-.003),(1.,.004),(.72,.013)]]
                        a1,a2=section(a0),section(b0)
                        strip('Seal',a1[:2],a2[:2],-Z,True)
                        strip('Satin',a1[1:],a2[1:],-Z,True)
                        face('Optic',[a1[2],a2[2],q-Z*.025],-Z,True)
                    rod(seg(a)[2]-Z*.011,seg(b)[2]-Z*.011,.011,'Optic',5)
        if front:
            face('Seal',[lamp(.02,-.12,.014),lamp(.339,-.12,.012),lamp(.483,-.38,.01),lamp(.02,-.38,.016)],-Z)
            if not far:
                for j in range(5):
                    rod(lamp(.008,-.14-j*.044,.022),lamp(.34+j*.027,-.14-j*.044,.022),.009)
            face('Seal',[lamp(.5,-.247,.019),lamp(.71,-.205,.013),lamp(.68,-.35,.014),lamp(.553,-.363,.017)],-Z)
            if not far:
                for j in range(3):
                    rod(lamp(.547,-.273-j*.034,.028),lamp(.694,-.24-j*.035,.024),.009,'Satin',4)
                rod(lamp(.504,-.385,.024),lamp(.674,-.379,.021),.022,'Seal',6)
        elif not far:
            # Flattened rolled exhaust outlet with a recessed black bore.
            # Keep it inside the bumper and clear of the tyre envelope.
            previous=None
            for j in range(13):
                a=j*pi/6
                mouth=[V((s*(.504+cos(a)*.092*r),.343+sin(a)*.053*r,z0))
                       for r,z0 in [(1.,2.18),(1.,2.276),(.84,2.281),(.8,2.263)]]
                if previous:
                    normal=V((s*cos(a-.262),sin(a-.262),0))
                    strip('Seal',previous[:2],mouth[:2],normal,True)
                    strip('Satin',previous[1:3],mouth[1:3],Z,True)
                    strip('Seal',previous[2:],mouth[2:],-normal)
                    face('Seal',[previous[-1],mouth[-1],(s*.504,.343,2.263)],Z)
                previous=mouth
        rod((0,.29,z+end*.062),(s*.691,.29,z+end*.041),.039,'Seal')
    def panel(r,y,dh,depth,material):
        face(material,[(u,y+v,z+end*depth) for u,v in [(-r,-dh),(r,-dh),(r,dh),(-r,dh)]],end*Z)
    panel(.312,.479,.081,.105,'Seal')
    for sign in (-1,1):
        x=sign*.312
        face('Seal',[(x,.398,z),(x,.56,z),(x,.56,z+end*.105),(x,.398,z+end*.105)],sign*X)
        y=.479+sign*.081
        face('Seal',[(-.312,y,z),(.312,y,z),(.312,y,z+end*.105),(-.312,y,z+end*.105)],sign*Y)
    panel(.293,.479,.066,.108,'Plate')
    if not front:
        panel(.401,.814,.018,.08,'Tail')
        panel(.053,.845,.023,.085,'Satin')
face('Seal',[(-.809,.198,2.15),(.809,.198,2.15),(.809,.198,-2.18),(-.809,.198,-2.18)],-Y)

total=0
for label,faces in groups.items():
    verts=[]; indices=[]; lut={}
    for pts,smooth in faces:
        ring=[]
        for p in pts:
            key=tuple(round(t,6) for t in (p.x,-p.z,p.y))
            if key not in lut:
                lut[key]=len(verts)
                verts.append(key)
            ring.append(lut[key])
        indices.append(ring)
    mesh=bpy.data.meshes.new(label)
    mesh.from_pydata(verts,[],indices)
    assert not mesh.validate()
    mesh.update()
    mesh.set_sharp_from_angle(angle=40*pi/180)
    uv=mesh.uv_layers.new(name='VehicleMetres')
    for f,(_,smooth) in zip(mesh.polygons,faces):
        f.use_smooth=smooth
        n=f.normal
        tangent=V((0,0,1) if abs(n.z)<.78 else (0,1,0)).cross(n).normalized()
        bitangent=n.cross(tangent)
        for j in f.loop_indices:
            p=mesh.vertices[mesh.loops[j].vertex_index].co
            if label=='Plate':
                uv.data[j].uv=(.5+p.x*(1 if p.y<0 else -1)/.586,(p.z-.413)/.132)
            elif label in ('Optic','Satin','Tail'):
                # Separate finish bands above the plate's 0..1 aperture.
                lane={'Satin':2,'Optic':4,'Tail':6}[label]
                uv.data[j].uv=(p.dot(tangent),lane+p.z*.34)
            else:
                uv.data[j].uv=(p.dot(tangent),p.dot(bitangent))
    obj=bpy.data.objects.new(label,mesh)
    bpy.context.collection.objects.link(obj)
    mat=bpy.data.materials.new(label)
    mesh.materials.append(mat)
    total+=sum(len(f.vertices)-2 for f in mesh.polygons)
# Validate the shared envelope from side, front and ten oblique axes.
for j in range(12):
    a = j*pi/12
    points = [v.co.x*cos(a)+v.co.y*sin(a) for o in bpy.context.scene.objects for v in o.data.vertices]
    assert 2.24 < max(points)-min(points) < 5.05
print("SHELL TRIANGLES",total)
bpy.ops.wm.save_as_mainfile(filepath=dst,compress=True)
