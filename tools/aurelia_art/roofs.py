"""Two metre-based roof kits. Blender Z up. The cap, back ladder and
hatches are inferred from the upper-right tank in the golden-hour view."""
from math import sin,cos,pi
from mathutils import Vector as V
import bpy,sys
dst,profile=sys.argv[sys.argv.index('--')+1:]
far=profile=='mobile_far'
pc=profile=='pc'
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
Z=V((0,0,1))
X=V((1,0,0))
faces=[]
def quad(points,lane=0,uv=None,smooth=False):
    pts=[V(p) for p in points]
    if uv is None:
        right=(pts[1]-pts[0]).normalized()
        up=right.cross(pts[-1]-pts[0]).normalized().cross(right)
        uv=[(right.dot(p-pts[0]),up.dot(p-pts[0])) for p in pts]
    faces.append((pts,[(16*lane+x,y) for x,y in uv],smooth))
def spin(x,y,rings,lane=0,n=12,smooth=True):
    for (r,z),(t,h) in zip(rings,rings[1:]):
        for j in range(n):
            def pt(i,d,a):
                return (x+d*cos(i*2*pi/n),y+d*sin(i*2*pi/n),a)
            pts=[pt(j,r,z),pt(j+1,r,z),pt(j+1,t,h),pt(j,t,h)]
            u=2*pi*max(r,t)/n
            if t==0:
                quad(pts[:3],lane)
            elif r==0:
                quad([pts[0],*pts[2:]],lane)
            elif abs(z-h)<.0001:
                quad(pts,lane)
            else:
                quad(pts,lane,[(j*u,z),((j+1)*u,z),((j+1)*u,h),(j*u,h)],smooth)
def strut(a,b,r,lane=0,n=4):
    a,b=V(a),V(b)
    d=(b-a).normalized()
    i=d.cross(Z if abs(d.z)<.87 else X).normalized()
    j=d.cross(i)
    rim=[(i*cos((2*k+1)*pi/n)+j*sin((2*k+1)*pi/n))*r for k in range(n)]
    for c,e in zip(rim,rim[1:]+rim[:1]):
        quad([a+c,a+e,b+e,b+c],lane)
    quad([a+p for p in reversed(rim)],lane)
    quad([b+p for p in rim],lane)
def casting(x,y,z,w,d,h,r,lane=0):
    rings=[]
    for lift,inset in [(0,r*.42),(.45*r,0),(h-.45*r,0),(h,r*.42)]:
        a=w/2-inset
        b=d/2-inset
        c=r-inset
        rings.append([(x+i,y+j,z+lift) for i,j in [(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]])
    quad(rings[0][::-1],lane)
    for lo,hi in zip(rings,rings[1:]):
        for i in range(8):quad([lo[i-1],lo[i],hi[i],hi[i-1]],lane)
    quad(rings[-1],lane)
def flush(name):
    points,polygons,uv,lookup=[],[],[],{}
    for path,tex,smooth in faces:
        ids=[]
        for p in path:
            key=tuple(round(x,6) for x in p)
            if key not in lookup:
                lookup[key]=len(points)
                points.append(key)
            ids.append(lookup[key])
        polygons.append(ids)
        uv.extend(tex)
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(points,[],polygons)
    assert not mesh.validate()
    mesh.update()
    data=mesh.uv_layers.new(name='FinishMetres').data
    for i,v in enumerate(uv):data[i].uv=v
    for p,info in zip(mesh.polygons,faces):p.use_smooth=info[2]
    ob=bpy.data.objects.new(name,mesh)
    scene.collection.objects.link(ob)
    mesh.materials.append(bpy.data.materials.new(name))
    print(name,list(ob.dimensions),sum(len(f)-2 for f in polygons),'tris')
    faces.clear()
# Hollow steel support frame on four bearing plates, diagonal bracing.
N=12 if far else 36 if pc else 24
corners=[(-1,-1),(1,-1),(1,1),(-1,1)]
for k,(x,y) in enumerate(corners):
    a,b=corners[(k+1)%4]
    if not far: casting(1.86*x,1.86*y,0,.48,.48,.137,.04,2)
    strut((x*1.86,y*1.86,.11 if not far else 0),(x*1.63,y*1.63,2.84),.186)
    strut((x*1.84,y*1.84,.21),(a*1.63,b*1.63,2.68),.075)
    if not far: strut((a*1.84,b*1.84,.21),(x*1.63,y*1.63,2.68),.065)
    strut((2.22*x,2.22*y,2.66),(2.22*a,2.22*b,2.66),.16)
spin(0,0,[(0,2.75),(2.04,2.75),(2.04,2.94),(1.88,2.94)],0,N)
spin(0,0,[(1.88,2.94),(1.91,3.02),(1.91,6.84),(1.864,6.94)],1,N,False)
for z in ([3.12,6.64] if far else [3.12,3.52,4.12,4.94,5.81,6.64]):
    spin(0,0,[(1.897,z),(1.94,z+.016),(1.94,z+.091),(1.897,z+.099)],0,N)
spin(0,0,[(1.82,6.86),(2.13,6.86),(2.135,6.96),(.197,7.96),(0,7.96)],2,N,False)
if not far:
    spin(0,0,[(.18,7.913),(.18,8.1),(.252,8.1),(.252,8.175),(0,8.18)],0,N)
    strut((0,0,.025),(0,0,2.79),.183,0,10)
    for x in (-.287,.287):
        strut((x,-2.065,.14),(x,-2.065,7.15),.044)
    for j in range(22):
        z=.25+j*.313
        strut((-.28,-2.068,z),(.28,-2.068,z),.027)
    for k in range(12):
        a=2*pi*k/12
        strut((.19*cos(a),.19*sin(a),7.96),(2.123*cos(a),2.123*sin(a),6.966),.024)
    for z in (3.2,4.84,6.56):
        for x in (-.286,.286):strut((x,-2.07,z),(x,-1.78,z),.041)
    if pc:
        for z in (3.3,3.74,4.18,4.62,5.06,5.5):
            for j in range(7):
                a=pi+.133*(j-3)
                b=a+.134
                strut((.78*sin(a),-2.01+.76*cos(a),z),(.78*sin(b),-2.01+.76*cos(b),z),.018)
casting(0,0,2.657,4.65,4.61,.138,.052)
strut((-2.062,1.307,2.783),(-2.062,1.307,9.83),.045)
if not far:
    for z in [3.84,6.65]:
        strut((-2.062,1.307,z),(-1.31,1.3,z),.047)
    for k in (-1,1):
        strut((-2.06,k*1.95,2.767),(-1.83,k*1.56,.47),.105)
        strut((2.06,k*1.95,2.767),(1.83,k*1.56,.47),.105)
flush('Cistern')
# Raised air handler. Service panel, two fans, intake plenum and squared gooseneck.
casting(0,0,0,4.86,3.06,.21,.085,0)
casting(0,0,.2,4.54,2.77,1.87,.084,2)
for side in (-1,1):
    for k in (-1,0,1):
        x=1.38*k
        def point(dx,h):return (x-dx*side,side*1.393,h)
        quad([point(-.653,.46),point(.653,.46),point(.653,1.77),point(-.653,1.77)],3,[(0,0),(1,0),(1,1),(0,1)])
    x=1.12*side
    spin(x,0,[(.92,2.06),(.95,2.25),(.86,2.31),(.784,2.31),(.76,2.17),(0,2.17)],0,N)
    if not far:
        for k in range(9):
            a=k*2*pi/9
            strut((x,0,2.261),(x+.853*cos(a),.853*sin(a),2.261),.029,2)
        for r in (.29,.55,.74):
            spin(x,0,[(r,2.241),(r,2.284),(r-.025,2.284)],2,N)
        spin(x,0,[(.176,2.25),(.156,2.337),(0,2.337)],2,N)
        casting(side*2.41,.33,.48,.37,1.11,1.26,.063,0)
        for y in (-.64,-.85):
            strut((side*2.72,y,.06),(side*2.72,y,1.24),.067,0,8)
            strut((side*2.72,y,1.24),(side*2.25,y,1.24),.067,0,8)
flush('Chiller')
bpy.ops.wm.save_as_mainfile(filepath=dst,compress=True)
