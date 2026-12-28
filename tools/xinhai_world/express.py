"""Hand-upholstered saloon furniture. Local X follows the length of the car."""
from math import pi, sin, cos, tau, copysign
from forms import (Model, V, I, X, Y, Z, rx, ry, rz, path_lengths, HIDE, LINEN, SATIN, BRUSHED,
                   TINT, LIT, GLAZE, BRASS, BRONZE, DARK, WOOD, IRON, INK, IVORY, STEEL,
                   LOTUS_GILT)

PIPING = (HIDE,'efc681')
MOQUETTE = (SATIN+TINT,'fffdfa')
SADDLE = (HIDE,'a6452e')
STRAP = (HIDE,'643529')
GLOW = (GLAZE+LIT,'ffefc5')
TRIM = (BRUSHED,'e5d6b9')


def pad(m,p,rotation,hy,hz,mat):
    """Curved cushion with a compressed centre and eased side bolsters."""
    n = m.lod(12,20,6)

    def arc(a):
        return copysign(abs(a)**.445,a) if abs(a)>1.e-6 else 0.

    contour = [V((0,hy*arc(sin(tau*i/n)),-hz*arc(cos(tau*i/n)))) for i in range(n)]
    ds = path_lengths(contour+[contour[0]])
    rings = []
    loops = [(-.272,.64),(-.26,.94),(-.215,1.),(0,.899),(.215,1.),(.26,.94),(.272,.64)]
    if not m.pc:
        loops = [(-.272,.68),(-.232,1.),(0,.907),(.232,1.),(.272,.68)]
    for x,w in loops:
        rings.append(m.verts(p+rotation @ (x*X+w*c) for c in contour))
    for k,(a,b) in enumerate(zip(rings,rings[1:])):
        x,y = loops[k][0],loops[k+1][0]
        for j in range(n):
            f = (j+1)%n
            q,r = ds[j],ds[j+1]
            # Profile sweeps counterclockwise looking down X. YZ tangent x X.
            uv = [(u/.282,v/.282) for u,v in ((x,q),(x,r),(y,r),(y,q))]
            m.face([a[j],a[f],b[f],b[j]],mat,uv,
                   wear=.72 if contour[j].y<-.78*hy else .07,smooth=True)
    m.face(rings[0][::-1],mat)
    m.face(rings[-1],mat)
    if m.pc:
        for s in (-1,1):
            route = [p+rotation @ (X*(s*.248)+.966*c) for c in contour]
            m.pipe(route+[route[0]],.0041,PIPING,4)


def bank(m):
    # Original envelope 3.40 x .62 m. A recessed plinth clears the shoes.
    m.box((0,.061,.214),(3.231,.387,.375),INK,.017,wear=.21)
    m.box((0,.047,.067),(3.256,.437,.105),IRON,.012,wear=.42)
    m.box((0,-.004,.374),(3.34,.53,.091),DARK,.015,wear=.69)
    m.box((0,.208,.73),(3.359,.102,.721),WOOD,.016,rx(-.143),wear=.48)
    m.box((0,.256,1.071),(3.38,.101,.074),DARK,.015,wear=.92)
    m.box((0,-.269,.367),(3.329,.018,.021),BRASS,.005,wear=.85)
    if m.far:
        m.box((0,-.047,.487),(3.289,.517,.144),SADDLE)
        m.box((0,.078,.827),(3.292,.165,.536),MOQUETTE,rot=rx(-.17))
        return
    for i in range(6):
        x = (i-2.5)*.548
        pad(m,V((x,-.05,.484)),I,.258,.081,SADDLE)
        pad(m,V((x,.089,.824)),rx(1.396),.27,.092,MOQUETTE)
        m.pipe([(x-.235,-.305,.483),(x+.235,-.305,.483)],.006,PIPING,5,wear=.48)
        for z in (.182,.225,.268):
            m.box((x,-.14,z),(.423,.027,.015),BRONZE)
        if m.pc:
            # Sewn brass buttons run along the textile bolster, not the trim.
            for s in (-1,1):
                m.cyl((x+s*.16,.018,.927),.014,.014,PIPING,10,rx(pi/2),bevel=.003)
    for s in (-1,1):
        x = s*1.658
        m.box((x,-.013,.412),(.074,.566,.197),WOOD,.016,wear=.62)
        m.box((x,.189,.729),(.077,.15,.714),DARK,.019,rx(-.143),wear=.71)
        m.pipe([(x,-.207,.462),(x,-.207,.681),(x,-.194,.721),(x,-.166,.742),
                (x,-.119,.751),(x,.141,.751),(x,.17,.776),(x,.185,.92)],.023,
               TRIM,m.lod(8,12,5),wear=.94)
        m.cyl((x,-.021,.751),.033,.247,STRAP,12,rx(pi/2),bevel=.009,wear=.68)
        m.cyl((x,-.207,.522),.046,.042,BRASS,12,bevel=.006)
        m.box((x+s*.039,.166,.641),(.129,.129,.008),LOTUS_GILT,rot=ry(s*pi/2),chart=True)
        for j in (-1,1):
            m.cyl((x+s*.04,.215*j,.404),.023,.02,BRASS,10,ry(pi/2),bevel=.003)


def grip(m):
    m.cyl((0,0,0),.042,.071,TRIM,12,ry(pi/2),bevel=.006,wear=.72)
    m.box((0,0,-.101),(.046,.026,.177),STRAP,.006,wear=.38)
    m.box((0,0,-.177),(.076,.043,.042),BRONZE,.005)
    if m.far:
        m.rod((0,0,-.181),(-.086,0,-.329),.027,.033,IVORY)
        m.rod((0,0,-.181),(.086,0,-.329),.027,.033,IVORY)
        m.box((0,0,-.33),(.196,.04,.044),BRASS)
        return
    m.pipe([(x,0,z) for x,z in [(0,-.18),(.031,-.195),(.092,-.289),(.096,-.308),
            (.089,-.324),(.068,-.335),(-.068,-.335),(-.089,-.324),(-.096,-.308),
            (-.092,-.289),(-.031,-.195),(0,-.18)]],.014,IVORY,m.lod(7,11,5),wear=.89)
    m.cyl((0,0,-.335),.022,.139,BRASS,10,ry(pi/2),bevel=.006,wear=.82)
    for z in (-.059,-.14):
        m.cyl((0,0,z),.009,.033,BRASS,8,rx(pi/2))
    if m.pc:
        for x in (-.017,.017):
            for j in range(7):
                m.box((x,-.013,-.063-j*.012),(.003,.002,.006),PIPING)


def rack(m):
    m.cyl((0,0,0),.03,9.86,TRIM,m.lod(12,20,6),ry(pi/2),wear=.83)
    m.box((0,-.13,.42),(9.749,.129,.057),INK,.009)
    if m.far:
        m.box((0,-.13,.379),(9.704,.092,.031),GLOW)
        return
    for i in range(6):
        x = (i-2.5)*1.62
        m.box((x,-.13,.381),(1.558,.096,.034),GLOW,.01)
        for s in (-1,1):
            m.box((x,-.13+.053*s,.395),(1.602,.012,.046),BRASS)
    for s in (-1,1):
        for x in (.95,2.71,4.64):
            m.cyl((x*s,0,.214),.018,.412,BRONZE,8)
            m.cyl((x*s,0,.411),.059,.044,STEEL,10,bevel=.006)
            m.cyl((x*s,0,0),.043,.081,BRONZE,12,ry(pi/2),bevel=.005)
            m.cyl((x*s,0,.073),.025,.063,IRON,8)


def build(profile):
    for name,fn in [('SixSeatBank',bank),('StrapHandle',grip),('LightingRail',rack)]:
        m = Model(name,profile)
        fn(m)
        m.bake(reach=.117)
