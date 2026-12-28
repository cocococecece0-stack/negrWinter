"""Cooper's staves, drawn sack, bound register and a handled smoothing plane."""
from math import sin,cos,pi,tau
from forge import Model,V,X,Y,Z,rx,ry,rz,OAK,HIDE,CLOTH,IRON,BLACK,BRASS,BRONZE

def cask(m):
    n = m.lod(14,20,8)
    profile = [(0,.304),(.16,.338),(.46,.369),(.74,.337),(.91,.306)]
    if m.far:
        m.lathe((0,0,0),profile[::2],OAK,n)
    else:
        for i in range(n):
            a,b = tau*(i+.016)/n,tau*(i+.984)/n
            # Individual convex boards including the returns at the head.
            u = V((cos(a),sin(a),0))
            v = V((cos(b),sin(b),0))
            tint = (7,('8b5532','a87048','a16a3e','80502d')[i%4])
            radii = [(z,r+.003*cos(i*4)) for z,r in profile]
            for (z0,r0),(z1,r1) in zip(radii,radii[1:]):
                m.quad([z0*Z+u*r0,z0*Z+v*r0,z1*Z+v*r1,z1*Z+u*r1],tint)
            m.quad([Z*.91+u*.306,Z*.91+v*.306,Z*.91+v*.27,Z*.91+u*.27],tint,wear=.5)
        m.lathe((0,0,0),[(z,r-.013) for z,r in profile],HIDE,n)
        m.cyl(Z*.918,.283,.018,OAK,n)
        for x in [-.16,-.055,.055,.16]:
            r = (.281**2-x*x)**.5
            m.box((x,0,.927),(.004,r*2,.003),HIDE)
    for z,r in [(.074,.334),(.795,.345)]+([] if m.far else [(.315,.373),(.57,.373)]):
        m.lathe((0,0,z),[(0,r),(.054,r)],BLACK,n,cap=False,wear=.55)
        if not m.far:
            m.cyl((0,-r,.027+z),.019,.024,BRONZE,6,rx(pi/2))
    if m.pc:
        m.cyl((0,-.37,.455),.043,.035,OAK,12,rx(pi/2),bevel=.003)

def sack(m):
    n = m.lod(24,40,8)
    section = [(0,.176),(.055,.229),(.19,.248),(.34,.211),(.426,.137),(.474,.067),
               (.514,.069),(.576,.118),(.567,.087),(.525,.021)]
    if m.far: section=section[::2]
    m.lathe((0,0,0),section,CLOTH,n,flute=6,relief=.084)
    for p in m.v:
        t = p.z/.57
        p.x += .052*t*t
        p.y *= .86
        p.z += t**3*.026*sin(44*p.y+11*p.x)
    m.cyl((.038,0,.493),.077,.032,HIDE,m.lod(12,16,6))
    if not m.far:
        for i in [-1,1]:
            m.ring((.038,0,.491+i*.012),.077,.009,OAK,m.lod(10,14,6),sides=4)
            m.pipe([(.038,-.076,.491),(.08*i,-.105,.494),(.107*i,-.122,.453),(.074*i,-.16,.4)],.009,HIDE,5)

def register(m):
    paper = (10,'efd7ab')
    for s in [-1,1]:
        m.box((s*.137,0,.016),(.27,.361,.03),(7,'692c1e'),.007,ry(.035*s))
        m.box((s*.133,0,.051),(.253,.338,.048),paper,.006)
        cuts = m.lod(5,9,2)
        for i in range(cuts):
            def point(k,y):
                t=k/cuts
                return V((s*(.003+.262*t),y,.064+.028*sin(pi*t*.91)+.015*t))
            a,b,c,d = point(i,-.172),point(i+1,-.172),point(i+1,.172),point(i,.172)
            m.quad([a,b,c,d] if s>0 else [d,c,b,a],paper)
            if not m.far:
                for j in range(10):
                    t=.13+j*.072
                    if i==0 or i+1==cuts: continue
                    at,bt = a.lerp(d,t)+.001*Z,b.lerp(c,t)+.001*Z
                    if j%4==0: bt=at.lerp(bt,.64)
                    m.quad([at,bt,bt+Y*.004,at+Y*.004][::s],HIDE)
        if not m.far:
            for j in [-1,1]:
                m.box((s*.249,j*.157,.034),(.045,.043,.008),BRASS,.002)
    m.cyl((0,0,.038),.029,.362,HIDE,m.lod(10,14,6),rx(pi/2))
    if not m.far:
        m.box((.008,-.043,.09),(.016,.39,.004),(10,'872424'),rot=rz(-.05))

def plane(m):
    m.box((0,0,.015),(.114,.35,.03),BLACK,.011,wear=.72)
    m.box((0,0,.055),(.108,.34,.067),OAK,.012)
    m.box((0,-.036,.111),(.081,.012,.136),IRON,.002,rx(-.56),.65)
    m.box((0,-.059,.106),(.072,.041,.084),BRONZE,.006,rx(-.56))
    m.lathe((0,-.123,.079),[(0,.03),(.033,.018),(.063,.035),(.08,.019)],HIDE,m.lod(8,12,5))
    m.pipe([(0,.122,.075),(0,.094,.109),(0,.097,.168),(0,.124,.209),(0,.157,.212)],
           [.032,.027,.025,.028,.014],HIDE,m.lod(8,13,4))
    if not m.far:
        m.cyl((0,-.09,.132),.014,.016,BRASS,8,rx(pi/2-.56),bevel=.003)

def build(profile):
    for name,fn in [('Cask',cask),('Sack',sack),('Folio',register),('Plane',plane)]:
        m = Model('PR_'+name,profile)
        fn(m)
        m.bake(sharp=39,reach=.09)
