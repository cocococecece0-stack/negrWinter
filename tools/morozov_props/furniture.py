"""Street furniture: sand-cast frames, routed timber, welded garden panels."""
from math import sin, cos, pi, tau
from mathutils import Matrix
from geometry import (Part, X, Z, DARK, BLACK, ZINC, BRASS, FROST, SIGNAL, DISTRICT,
                      WOOD, PAINT, IRON, BONE, STONE)


def drift(m, at, length, width, lift, seed=0., tilt=0.):
    """An irregular bonded cap on a horizontal board, with a receding lip."""
    x,y,z = at
    n = m.steps(7,13,3)
    rings = []
    for i in range(n+1):
        t = i/n
        taper = .48 if i in (0,n) else 1.
        crown = lift*(.88+.19*sin(i*1.83+seed)+.12*cos(i*.957-seed))*taper
        left = width*(.49+.07*cos(i*2.74+seed))*taper
        right = width*(.46+.09*sin(i*3.48+seed))*taper
        # Section normal +X.
        profile = [(-.007,-left),(.54*crown,-left), (crown,-left*.49),
                   (.89*crown,right*.74),(.43*crown,right),(-.007,right)]
        if m.far:
            profile = [(-.01,-left),(crown,-left),(.8*crown,right),(-.01,right)]
        rings.append(m.vertices((x+length*(t-.5),y+h+tilt*w,z+w) for h,w in profile))
    m._loft(rings,FROST,(True,True),True,True)


def seat(m):
    # Back edge on z=0, arm tops at 0.76, posts on a 1.68 m spacing.
    for side in (-1,1):
        x = side*.84
        if m.far:
            m.stock((x,.24,.412),(.092,.48,.541),DARK)
            m.beam((x,.32,.23),(x,1.046,.081),.074,.065,DARK)
            m.stock((x,.754,.417),(.075,.064,.52),DARK)
            m.stock((x,.593,.604),(.054,.26,.062),DARK)
            continue
        # Flared shoes, swept rear stay, scroll under the cast arm.
        for z in (.244,.604):
            m.stock((x,.039,z),(.164,.077,.168),DARK,.016)
            if m.pc:
                for dx in [-.057,.057]:
                    m.turn((x+dx,.077,z),[(0,.016),(.014,.014)],ZINC,6,caps=(False,True))
            m.pipe([(x,.068,z),(x,.14,z), (x,.3,z+(.424-z)*.34),(x,.41,z)],.044,DARK,8)
        m.stock((x,.436,.42),(.083,.076,.571),DARK,.012)
        m.pipe([(x,.395,.205),(x,.517,.153),(x,.65,.116),(x,1.04,.045)],.039,DARK)
        m.pipe([(x,.445,.634),(x,.633,.625),(x,.702,.649),(x,.746,.612),
                (x,.754,.533),(x,.747,.22),(x,.717,.109)],.034,DARK)
        curl = [(x,.595+.108*sin(a),.369+.162*cos(a)) for a in (i*pi/m.steps(5,9) for i in range(m.steps(5,9)+1))]
        m.pipe([(x,.451,.52)]+curl+[(x,.432,.218)],.018,DISTRICT)
        m.turn((x,.585,.374),[(-.028,.058),(.028,.058)],BRASS,m.steps(8,12),X)
        m.pipe([(x,.456,.237),(x,.585,.374),(x,.448,.497)],.019,DARK)
        m.stock((x,.782,.418),(.089,.031,.397),(WOOD,"a07450"),.009)
    for i in range(4):
        timber = (WOOD,["af7548","92552d","ac7148","ba8151"][i])
        z = .224+i*.132
        m.stock((0,.499,z),(2.16,.056,.12),timber,.009)
        y = .612+i*.131
        back = .175-.024*i
        m.stock((0,y,back),(2.16,.119,.056),timber,.009,Matrix.Rotation(-.18,3,'X'))
        if m.far: continue
        for side in (-1,1):
            m.turn((side*.84,y,back+.026),[(0,.016),(.008,.013)],ZINC,6,Z,caps=(False,True))
            if m.pc:
                m.turn((side*.84,.526,z),[(0,.015),(.006,.012)],ZINC,6,caps=(False,True))
    drift(m,(0,1.061,.09),2.15,.117,.061,1.)
    drift(m,(-.474,.528,.276),1.136,.194,.043,2.)
    if not m.far:
        drift(m,(.79,.527,.236),.457,.115,.03)
        for s in (-1,1):
            m.pipe([(s*.839,.414,.46),(s*.66,.373,.46),(s*.56,.487,.46)],.019,DARK)


def rail(m):
    """2.62 m centre-to-centre garden run, two bays with stamped rosettes."""
    for j in range(3):
        x = j*1.31-1.31
        if m.far:
            m.stock((x,.512,0),(.075,1.024,.075),DARK)
            continue
        m.turn((x,0,0),[(0,.083),(.132,.066),(.193,.052),(.967,.043),
                         (1.017,.071),(1.054,.071)],DARK,8)
        m.turn((x,1.048,0),[(0,.078),(.045,.055),(.069,.018)],FROST,8)
        m.turn((x,.857,0),[(0,.057),(.064,.057)],DISTRICT,8)
    for bay in [-.655,.655]:
        for y in [.325,.944]:
            m.stock((bay,y,0),(1.29,.047,.053),DARK,.006 if m.pc else 0)
        if not m.far:
            drift(m,(bay,.966,0),1.22,.071,.033,bay)
        for s in [-1,1]:
            for a in [-1,1]:
                m.beam((bay+s*.589,.633+a*.306,0),(bay+s*.107,.633+a*.071,0),
                       .032,.039,DARK)
        if m.far:
            m.stock((bay,.632,0),(.225,.154,.036),DISTRICT)
            continue
        ring = [(bay+.143*cos(t),.633+.143*sin(t),0)
                for t in (tau*j/m.steps(12,20) for j in range(m.steps(12,20)+1))]
        m.pipe(ring,.018,DISTRICT,m.steps(5,7),caps=(False,False))
        m.turn((bay,.633,0),[(-.034,.047),(.034,.047)],BRASS,8,Z)
        for a in [-1,1]:
            m.stock((bay,.633+a*.149,0),(.029,.29,.033),DARK)
        if m.pc:
            for dx in [-.491,.491]:
                m.stock((bay+dx,.633,.006),(.023,.594,.032),DARK)
                for y in [.325,.944]:
                    m.turn((bay+dx,y,.021),[(0,.021),(.019,.015)],ZINC,6,Z,caps=(False,True))


def post(m):
    """Replace the 13 cm square curb post without changing the path."""
    if m.far:
        m.turn((0,0,0),[(0,.077),(.735,.061)],DARK,5,caps=(False,True))
        m.turn((0,.55,0),[(0,.071),(.067,.071)],BONE,5,caps=(False,False))
        return
    n = m.steps(8,14)
    m.turn((0,0,0),[(0,.108),(.052,.108),(.083,.076),(.171,.072),
                     (.187,.067),(.636,.065),(.655,.075),(.69,.076),(.707,.066)],DARK,n,caps=(False,True))
    m.turn((0,.696,0),[(0,.069),(.034,.048),(.047,.021)],FROST,n)
    for y,ink in [(.478,SIGNAL),(.557,BONE)]:
        m.turn((0,y,0),[(0,.064),(.007,.069),(.052,.069),(.059,.064)],ink,n,caps=(False,False))
    if m.pc:
        for side in [-1.,1.]:
            m.turn((side*.087,.05,0),[(0,.011),(.016,.011)],ZINC,6,caps=(False,True))


def build(profile):
    for model in [seat, rail, post]:
        part = Part(model.__name__,profile)
        model(part)
        part.finish()
