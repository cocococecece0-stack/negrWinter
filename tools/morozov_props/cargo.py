"""Port containers. Corner castings follow the original 3 x 3 x 12 m envelope."""
from math import pi
from mathutils import Matrix
from geometry import Part, X, Z, DARK, ZINC, BLACK, BONE, SIGNAL, DISTRICT, FROST, PAINT

INK = PAINT,"192d38"


def flutes(m,mid,axis,outward,length,pitches):
    """Pressed sheet: fold the actual wall, including the sill and top returns."""
    # Axis increases as viewed from outside. Each run has continuous metric U.
    step = length/pitches
    coords = []
    for i in range(pitches):
        coords.extend(((i+k)*step,depth) for k,depth in [(0.,0.),(.37,0.),(.52,.048),(.85,.048)])
    coords.append((length,0.))
    seam = []
    for x,offset in coords:
        c = mid+axis*(x-length*.5)+outward*offset
        seam.append(m.vertices([(c.x,.143,c.z),(c.x,2.865,c.z)]))
    for i,(a,b) in enumerate(zip(seam,seam[1:])):
        u0,u1 = coords[i][0],coords[i+1][0]
        m.face([a[0],b[0],b[1],a[1]],DISTRICT,[(u0,.143),(u1,.143),(u1,2.865),(u0,2.865)])


def placards(m):
    # Sail-shaped port mark. The metal badge sits against the door.
    m.stock((-.695,2.18,5.889),(.648,.606,.027),INK,.012 if m.pc else 0.)
    m.stock((-.695,2.188,5.905),(.584,.533,.01),BONE)
    m.stock((-.696,2.197,5.914),(.027,.417,.012),INK)
    for a in [-1,1]:
        m.beam((-.696+a*.048,2.373,5.915),(-.696+a*.216,2.101,5.915),.049,.014,INK)
        m.stock((-.696+a*.129,2.099,5.917),(.164,.036,.014),INK)
    m.stock((-.696,2.012,5.915),(.493,.044,.012),INK)
    m.stock((.689,2.128,5.884),(.467,.467,.031),BLACK,.005 if m.pc else 0.,Matrix.Rotation(pi*.25,3,'Z'))
    m.stock((.689,2.128,5.9),(.389,.389,.014),SIGNAL,rot=Matrix.Rotation(pi*.25,3,'Z'))
    m.stock((.689,2.162,5.911),(.046,.197,.014),INK)
    m.stock((.689,1.998,5.911),(.046,.044,.014),INK)
    # Removable packing list behind a lip.
    m.stock((.688,.674,5.88),(.504,.383,.032),DARK)
    m.stock((.688,.681,5.896),(.462,.331,.018),BONE)
    for j in range(4):
        m.stock((.653,.595+j*.057,5.906),(.291 if j!=2 else .343,.019,.009),INK)


def door(m,s):
    x = s*.692
    m.stock((x,1.489,5.808),(1.326,2.648,.104),DISTRICT,.022)
    for y in [.496,.914,1.418,1.986,2.499]:
        m.stock((x,y,5.858),(1.284,.092,.042),DISTRICT,.012 if m.pc else 0.)
    for y in [.36,1.212,2.387,2.642]:
        m.stock((s*1.29,y,5.881),(.322,.101,.074),DARK)
        m.turn((s*1.409,y,5.957),[(-.086,.039),(.086,.039)],ZINC,m.steps(6,10))
        if m.pc:
            m.turn((s*1.18,y,5.91),[(0,.024),(.019,.021)],ZINC,6,Z)
    for edge in [-1,1]:
        pos = x+edge*.428
        m.turn((pos,.115,5.917),[(0,.032),(2.764,.032)],ZINC,m.steps(7,12))
        for y in [.177,.837,1.644,2.812]:
            m.stock((pos,y,5.901),(.156,.086,.131),DARK,.006 if m.pc else 0.)
            if m.pc:
                for dx in [-.055,.055]:
                    m.turn((pos+dx,y,5.964),[(0,.012),(.018,.012)],ZINC,6,Z,caps=(False,True))
        y = 1.033 if edge*s>0 else 1.246
        m.turn((pos,y,5.919),[(-.077,.051),(.077,.051)],ZINC,8)
        m.pipe([(pos,y,5.947),(pos-edge*.075,y,5.983),(pos-edge*.397,y,5.983)],.021,ZINC,6)
        m.stock((pos-edge*.309,y,5.942),(.073,.143,.142),DARK)
        m.stock((pos-edge*.31,y+.018,6.013),(.041,.064,.018),SIGNAL)
    if m.pc:
        m.stock((x,2.743,5.86),(.76,.062,.019),INK)
        for i in range(10):
            m.stock((x+.072*(i-4.5),2.743,5.871),(.018 if i%2 else .039,.043,.007),BONE)


def remote(m):
    # The doors become an inlaid end face. No stack of coplanar decals
    # to shimmer in the fog, even at the far edge of the stream window.
    outline = [(-1.48,0.),(1.48,0.),(1.48,2.95),(-1.48,2.95)]
    rings = [m.vertices([(x,y,z) for x,y in outline]) for z in (-5.966,5.966)]
    m._loft(rings,DISTRICT,(True,False),False,False)
    m.stock((0,2.966,0),(2.977,.078,11.975),FROST)
    front = dict(zip(outline,rings[-1]))
    def vertex(x,y):
        if (x,y) not in front:
            front[x,y] = m.vertices([(x,y,5.966)])[0]
        return front[x,y]
    def patch(a,b,y0,y1,ink):
        m.face([vertex(a,y0),vertex(b,y0),vertex(b,y1),vertex(a,y1)],ink)
    patch(-.043,.043,0.,2.95,BLACK)
    for s in [-1,1]:
        for left,right,key in [(.043,.216,DISTRICT),(.216,.298,ZINC),(.298,1.057,DISTRICT),
                               (1.057,1.146,ZINC),(1.146,1.48,DISTRICT)]:
            a,b = sorted([s*left,s*right])
            if left==.298:
                patch(a,b,0.,1.929,key)
                patch(a,b,1.929,2.412,BONE if s<0 else SIGNAL)
                patch(a,b,2.412,2.95,key)
            else:
                patch(a,b,0.,2.95,key)


def build(profile):
    m = Part("freight",profile)
    if m.far:
        remote(m)
        m.finish()
        return
    # Both long walls and the rear are continuous corrugated surfaces.
    for s in [-1,1]:
        flutes(m,X*(s*1.423),Z*(-s),s*X,11.74,29)
    flutes(m,-Z*5.876,-X,-Z,2.803,7)
    m.stock((0,.079,0),(2.931,.155,11.881),DISTRICT,.022)
    m.stock((0,2.897,0),(2.939,.137,11.924),DISTRICT,.016)
    m.stock((0,2.966,-.041),(2.933,.079,11.812),FROST,.035)
    m.stock((0,1.489,5.751),(2.843,2.701,.056),BLACK)
    for s in [-1,1]:
        door(m,s)
        for y in [.098,2.887]:
            m.stock((s*1.458,y,0),(.076,.138,11.78),DISTRICT,.008 if m.pc else 0.)
            m.stock((0,y,s*5.899),(2.86,.145,.18),DISTRICT,.009 if m.pc else 0.)
        for t in [-1,1]:
            x,z = s*1.406,t*5.894
            m.stock((x,1.498,z),(.165,2.819,.157),DISTRICT,.018)
            # The old body sits 41 mm above grade. Cast support shoes
            # bridge that reveal without moving the original collision box.
            m.stock((x,-.019,z),(.192,.062,.192),DARK,.006 if m.pc else 0.)
            for y in [.093,2.907]:
                m.stock((x,y,z),(.196,.179,.207),DARK,.011 if m.pc else 0.)
                m.turn((x,y,z+t*.102),[(0,.059,.034),(.003,.059,.034)],BLACK,8,t*Z)
                m.turn((x+s*.097,y,z),[(0,.044,.031),(.004,.044,.031)],BLACK,8,s*X)
            # High-visibility corner tabs and fork pockets in the sill.
            for y in [.289,2.706]:
                m.stock((s*1.489,y,z),(.011,.135,.106),SIGNAL)
            m.stock((s*1.495,.091,t*1.046),(.012,.099,.351),BLACK)
    placards(m)
    m.finish()
