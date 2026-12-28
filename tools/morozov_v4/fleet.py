"""Morozov short-wheelbase crew coach. Metres, front +Z, tyres touch y=0."""
import sys
from pathlib import Path
from math import sin, cos, pi, tau, radians
import bpy
import bmesh
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'morozov_props'))
from geometry import Part, Vector, Matrix, X, Z, BLACK, DARK, BONE, ZINC, FROST, PANE, SIGNAL, DISTRICT, PAINT, CLOTH, PAPER

sys.path.insert(0,str(Path(__file__).resolve().parent))
import estate

red = (PAINT,'be3319')
cloth = (CLOTH,'455963')
reflector = (PAINT,'eae4ce')
out = Path(sys.argv[sys.argv.index('--')+1])
assert bpy.app.version == (5,3,1)

def running(m,s,z):
    axis = X*s
    at = (1.029*s,.438,z)
    n = m.steps(16,28,9)
    tyre = [(-.14,.438),(.14,.438)] if m.far else [
        (-.148,.375),(-.111,.438),(.096,.438),(.142,.404),(.159,.33),(.142,.254)]
    # Seat a vertex of the 9-sided proxy on the same contact plane as both hero tyres.
    m.turn(at,tyre,BLACK,n,axis,phase=-pi*.5 if m.far else 0.)
    m.turn(at,[(.146,.258),(.168,.25)] if m.far else
           [(.143,.26),(.17,.258),(.167,.231),(.153,.213),(.154,.118),(.187,.102)],ZINC,n,axis)
    if m.far: return
    m.turn(at,[(.186,.084),(.207,.074)],DARK,n,axis)
    for i in range(8):
        a = tau*i/8
        m.turn((1.188*s,.438+.173*sin(a),z+.173*cos(a)),[(-.01,.032),(.001,.034)],BLACK,6,axis)
        if m.pc:
            m.turn((1.202*s,.438+.096*sin(a),z+.096*cos(a)),[(0,.014),(.029,.013)],ZINC,6,axis)
    # The daylight gap between arch lip and tyre is real, including in LOD2.
    arc = [z-.537*cos(pi*i/n) for i in range(n+1)]
    points = [(1.184*s,.445+.537*sin(pi*i/n),u) for i,u in enumerate(arc)]
    for a,b in zip(points,points[1:]):
        m.sheet([a,b,(b[0],1.104,b[2]),(a[0],1.104,a[2])][::-s],DISTRICT)
        m.sheet([a,(.89*s,a[1],a[2]),(.89*s,b[1],b[2]),b][::s],DARK)
    m.pipe([(1.188*s,.304,z-.537)]+points+[(1.188*s,.304,z+.537)],.025,BLACK,6)

def seat_grip(m,s,z):
    # The middle tangents are perpendicular. A common binormal prevents a
    # half-turn where transporting the previous frame would collapse it.
    rings = []
    for x,y,dx,dy in [(.58,1.97,0,1),(.58,2.056,s,1),(.989,2.056,s,-1),(.989,1.97,0,-1)]:
        v = Vector((dy,-dx,0)).normalized()
        centre = Vector((s*x,y,z))
        rings.append(m.vertices(centre+.018*(Z*cos(tau*j/10)+v*sin(tau*j/10)) for j in range(10)))
    m._loft(rings,ZINC,(True,True),True,True)

def coach(profile):
    m = Part('coach',profile)
    pane = m if m.far else Part('windscreen',profile)
    def cross(y,x,z,r):
        corners = [(x,-z+r),(x-r,-z),(-x+r,-z),(-x,-z+r),
                   (-x,z-r),(-x+r,z),(x-r,z),(x,z-r)]
        return m.vertices((u,y,v) for u,v in corners)
    def belt(rows,color):
        m._loft([cross(*r) for r in rows],color,(True,True),False,False)
    belt([(.43,.855,3.36,.121),(1.112,.865,3.38,.124)],BLACK)
    belt([(1.103,1.19,3.532,.134),(1.232,1.205,3.557,.138),
          (1.293,1.201,3.553,.137),(1.421,1.195,3.543,.137),(1.458,1.187,3.533,.134)],
         [DISTRICT,ZINC,BONE,BLACK])
    belt([(2.498,1.171,3.449,.128),(2.546,1.178,3.455,.132),
          (2.748,1.156,3.429,.176),(2.867,1.049,3.332,.19),
          (2.926,.843,3.185,.288),(2.951,.483,3.014,.306)],[BLACK,BONE,BONE,FROST,FROST])
    m.stock((0,2.955,-.76),(1.098,.126,1.112),BONE,.045)
    if not m.far:
        m.stock((0,3.027,-.76),(1.084,.046,1.106),FROST,.018)
        m.stock((0,1.552,2.944),(2.12,.25,.601),DARK,.064)
        m.pipe([(.57+.218*cos(tau*i/20),1.78+.12*sin(tau*i/20),2.635+.184*sin(tau*i/20)) for i in range(21)],.019,BLACK)
        m.beam((.57,1.435,2.79),(.57,1.78,2.63),.049,.049,BLACK)
    for s in [-1,1]:
        for z in [-1.945,1.945]:
            running(m,s,z)
        for a,b in [(-3.415,-2.482),(-1.408,1.408),(2.482,3.415)]:
            m.stock((s*1.052,.704,(a+b)/2),(.264,.8,b-a),DISTRICT,.014)
            if not m.far:
                m.stock((s*1.19,.354,(a+b)/2),(.023,.065,b-a),DARK)
        # Slight tumblehome and curved front/rear header.
        pane.sheet([(1.185*s,1.447,-3.396),(1.169*s,2.519,-3.311),
                    (1.169*s,2.519,3.311),(1.185*s,1.447,3.396)][::s],PANE)
        pane.sheet([(-1.056,1.445,s*3.529),(1.056,1.445,s*3.529),
                    (1.038,2.519,s*3.443),(-1.038,2.519,s*3.443)][::s],PANE)
        for end in [-1,1]:
            m.beam((1.101*s,1.397,3.421*end),(1.083*s,2.551,3.344*end),.194,.207,BONE,.029)
        for z in [-2.421,-1.247,-.018,1.172,2.414]:
            m.stock((s*1.175,1.98,z),(.078,1.055,.096),BLACK,.012 if m.pc else 0.)
        m.stock((s*1.183,2.262,0),(.049,.042,6.647),DARK)
        m.stock((0,.721,3.417*s),(2.286,.785,.223),DISTRICT,.066)
        m.stock((0,.394,3.511*s),(2.358,.201,.207),DARK,.046)
        m.stock((0,.454,3.621*s),(2.154,.042,.022),ZINC)
        if not m.far:
            for z in [-2.66,-1.811,-.951,-.096,.76,1.61]:
                if s<0 and z< -2.: continue
                m.stock((.788*s,1.724,z),(.658,.539,.117),cloth,.048 if m.pc else 0.,Matrix.Rotation(-.13,3,'X'))
                m.stock((.788*s,1.514,z+.15),(.658,.087,.433),cloth,.021 if m.pc else 0.)
                if m.pc: seat_grip(m,s,z)
            m.pipe([(.431*s,1.447,-2.966),(.431*s,2.334,-2.966),(.431*s,2.334,2.15),(.431*s,1.447,2.15)],.022,SIGNAL)
            m.pipe([(1.135*s,2.423,3.342),(1.365*s,2.423,3.557),(1.365*s,2.151,3.594)],.022,BLACK)
            m.stock((1.365*s,2.08,3.584),(.204,.364,.115),DARK,.034)
            m.stock((1.365*s,2.08,3.523),(.171,.318,.017),PANE,.007)
            m.pipe([(.349*s,1.446,3.589),(.65*s,1.781,3.542),(.871*s,2.145,3.503)],.013,BLACK)
            m.stock((.981*s,2.645,3.439),(.168,.069,.054),SIGNAL,.018)
        for d,r,key in [(3.514,.159,BLACK),(3.542,.127,ZINC),(3.561,.105,reflector)]:
            m.turn((.904*s,.831,d),[(0.,r),(.025,r*.98)],key,m.steps(14,22,7),Z)
        m.stock((s*1.091,.953,3.526),(.102,.15,.064),SIGNAL,.019)
        m.stock((s*.882,.83,-3.545),(.182,.354,.061),BLACK,.018)
        for i,key in enumerate([reflector,red,SIGNAL]):
            m.stock((s*.882,.724+i*.109,-3.582),(.137,.09,.025),key)
    m.stock((0,1.975,3.485),(.057,1.079,.046),BLACK,0.,Matrix.Rotation(-.08,3,'X'))
    m.stock((0,2.638,3.448),(1.436,.177,.044),BLACK,.015)
    m.stock((0,.841,3.537),(1.229,.406,.049),BLACK,.021)
    for i in range(m.steps(7,9,3)):
        m.stock((0,.672+i*.339/(m.steps(7,9,3)-1),3.57),(1.158,.018,.027),ZINC)
    for x in [-.401,.401]:
        m.sheet([(x+.4,.31,-3.537),(x-.4,.31,-3.537),(x-.4,1.11,-3.537),(x+.4,1.11,-3.537)],
                (PAPER,'77908b'),[(0,0),(1,0),(1,1),(0,1)])
    # Twin folding leaves on the kerb side, each glazed above the handrail.
    for z in [-2.92,2.92]:
        m.stock((-1.207,1.4,z),(.049,2.16,.854),BLACK,.017)
        for d in [-.201,.201]:
            m.stock((-1.24,1.4,z+d),(.032,2.064,.354),BONE)
            m.stock((-1.266,1.817,z+d),(.023,1.096,.291),PANE)
            if not m.far: m.stock((-1.265,.75,z+d),(.021,.611,.286),DISTRICT)
        m.stock((-1.24,.296,z),(.139,.044,.901),ZINC)
    return [m] if m.far else [m,pane]

def finish(parts):
    for part in parts:
        ob = part.finish()
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.0001)
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
        bm.to_mesh(ob.data)
        bm.free()
        for polygon in ob.data.polygons:
            polygon.use_smooth = True
        ob.data.set_sharp_from_angle(angle=radians(36))
        modifier = ob.modifiers.new('Weighted shoulder','WEIGHTED_NORMAL')
        modifier.keep_sharp = True
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=modifier.name)
        (wagon if part.name=="estate" else low).objects.link(ob)
        scene.collection.objects.unlink(ob)
        print(profile,ob.name,len(ob.data.loop_triangles))

for profile in ('mobile','pc','mobile_far'):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    low = bpy.data.collections.new('LOW')
    scene.collection.children.link(low)
    wagon = bpy.data.collections.new('ESTATE')
    scene.collection.children.link(wagon)
    finish(coach(profile)+[estate.build(profile)])
    bpy.ops.wm.save_as_mainfile(filepath=str(out/(profile+'.blend')))
