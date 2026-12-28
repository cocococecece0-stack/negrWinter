"""Open bus shelter. Left-hand closed wing, +Z to the kerb. Roof is retained in Godot."""
from math import cos, sin, pi
from mathutils import Matrix
from geometry import (Part, X, Z, UP, PAINT, PAPER, GLASS, STONE, DISTRICT, ZINC, BLACK,
                      BONE, DARK, BRASS, FROST, SIGNAL, GLOW)

SMOKE = GLASS,"567381"
MIST = GLASS,"73868b"
SEAL = PAINT,"212f32"
CREAM = PAINT,"c5c2aa"
NOTE = PAPER,"dfd8bb"
INK = PAINT,"163d53"
TICKET = PAINT,"b74421"


def screen(m,at,angle,length,panes):
    """Extruded steel stiles carry safety glazing over a cast concrete kickboard."""
    m.frame = Matrix.Translation(at) @ Matrix.Rotation(angle,4,'Y')
    w = length/panes
    # End uprights and plate channels surround a recessed band in the kickboard.
    m.stock((0,.217,0),(length-.031,.635,.169),STONE,.022)
    m.stock((0,.663,0),(length-.063,.284,.113),DISTRICT,.01 if m.pc else 0.)
    m.stock((0,2.984,0),(length-.048,.53,.141),DISTRICT,.016 if m.pc else 0.)
    m.stock((0,1.753,0),(length-.077,2.031,.068),SMOKE)
    if m.far:
        for y in [.818,2.707]:
            m.stock((0,y,0),(length,.083,.163),CREAM)
        for i in range(panes+1):
            m.stock(((i-panes*.5)*w,1.755,0),(.094,2.984,.161),DARK)
    else:
        for y,h,d,ink in [(.513,.076,.197,DARK),(.789,.083,.201,ZINC),
                          (1.134,.056,.154,CREAM),(2.723,.098,.19,DARK),(3.163,.149,.187,DARK)]:
            m.stock((0,y,0),(length,h,d),ink,.009 if m.pc else 0.)
        # Vertical rubber glazing beads are recessed behind the steel uprights.
        for i in range(panes+1):
            x = (i-panes*.5)*w
            m.stock((x,1.586,0),(.084,3.363,.173),DARK,.011 if m.pc else 0.)
            m.stock((x,1.776,0),(.132,1.927,.094),SEAL)
            m.stock((x,.204,0),(.141,.605,.216),DARK,.012 if m.pc else 0.)
            for y in [.411,1.136,2.726]:
                m.turn((x,y,.071),[(0,.022),(.048,.018)],ZINC,6,Z,caps=(False,True))
        for bay in range(panes):
            x = w*(bay-(panes-1)*.5)
            # Diffuse lower glass and a pair of narrow ceramic sight lines.
            m.stock((x,.957,0),(w-.087,.283,.078),MIST)
            for y,ink in [(1.317,DISTRICT),(1.388,BONE)]:
                m.stock((x,y,0),(w-.104,.038,.072),ink)
            if m.pc:
                for end in [-1,1]:
                    m.stock((x+end*(.5*w-.148),.624,.063),(.067,.102,.018),ZINC,.005)
                for j in range(3):
                    m.stock((x,2.86+j*.071,.073),(w-.22,.032,.027),SEAL,
                            rot=Matrix.Rotation(-.464,3,'X'))
        # Snow catches the exterior ledge but not the interior grab bar.
        m.stock((0,.83,-.102),(length-.103,.052,.041),FROST)
    m.frame = Matrix.Identity(4)


def post(m,s):
    x,z = s*3.05,2.86
    if m.far:
        m.stock((x,1.574,z),(.158,3.348,.158),DARK)
        m.stock((x,.198,z),(.285,.583,.285),STONE)
        return
    n = m.steps(9,16)
    m.turn((x,-.1,z),[(0,.201),(.219,.191),(.365,.151),(.402,.148)],STONE,n)
    m.turn((x,.282,z),[(0,.159),(.038,.16),(.058,.121),(.109,.092),
                       (2.694,.083),(2.763,.124),(2.959,.144)],
           [ZINC,DARK,DARK,DARK,ZINC,DARK],n,caps=(False,True))
    for y in [.531,2.311,2.89]:
        m.turn((x,y,z),[(0,.1),(.016,.111),(.068,.111),(.088,.1)],DISTRICT,n,caps=(True,True))
    # Quarter-arc haunch, clevis and diagonal stay. The post lines up
    # with the end of the existing 6.78 m roof frame.
    arc = [(x-s*.894*(1.-cos(a)),2.284+.894*sin(a),z)
           for a in (j*.5*pi/m.steps(6,12) for j in range(m.steps(6,12)+1))]
    m.pipe(arc,.048,DARK,m.steps(6,10))
    m.beam((x,2.86,z),(x-s*.348,3.239,z),.046,.077,DARK,.006 if m.pc else 0.)
    for sign in [-1,1]:
        m.turn((x-s*.273,2.918,z+sign*.049),[(-.041,.059),(.041,.059)],BRASS,8,Z)
    m.stock((x,3.19,z),(.343,.144,.329),DARK,.017)
    m.pipe([(x,2.39,z),(x,2.568,z-.038),(x,3.219,z-.631)],.054,DARK)
    if m.pc:
        for dx in [-.097,.097]:
            for dz in [-.096,.096]:
                m.turn((x+dx,.275,z+dz),[(0,.018),(.045,.015)],ZINC,6,caps=(False,True))


def shelter(m):
    screen(m,(0,0,-2.7),0.,5.704,4)
    screen(m,(-3.,0,.09),pi/2,5.182,3)
    screen(m,(3.,0,-1.653),-pi/2,1.696,1)
    for s in [-1,1]:
        # Single capped corner channel instead of intersecting uprights.
        m.stock((s*2.965,1.582,-2.669),(.246,3.359,.283),DARK,.024 if m.pc else 0.)
        post(m,s)
        m.stock((s*3.026,3.216,.087),(.141,.117,5.684),DARK)
    m.stock((0,3.238,0),(6.088,.089,.118),ZINC)
    m.stock((0,3.227,2.857),(6.225,.127,.152),DARK)
    m.stock((0,3.225,0),(2.56,.135,.42),DARK,.026)
    if m.far:
        m.stock((0,3.143,0),(2.426,.064,.361),GLOW)
    else:
        for z in [-.098,.098]:
            m.turn((0,3.157,z),[(-1.214,.054),(1.214,.054)],GLOW,8,X)
        for x in [-1.24,0,1.24]:
            m.stock((x,3.173,0),(.059,.149,.436),ZINC,.012 if m.pc else 0.)
        # Grab bar on the short return, away from the open passenger lane.
        m.pipe([(2.978,.967,-2.411),(2.856,.958,-2.411),(2.813,.955,-2.371),
                (2.813,.955,-1.074),(2.856,.958,-1.034),(2.978,.967,-1.034)],.033,SIGNAL)


def route(m):
    """Weatherproof double-leaf route box with vitreous panels and bus icon."""
    m.stock((0,1.824,0),(1.691,1.865,.123),DARK,.038)
    m.stock((0,1.827,.063),(1.608,1.788,.025),CREAM,.008)
    m.stock((0,2.425,.084),(1.541,.522,.026),DISTRICT,.009)
    m.stock((0,1.568,.084),(1.525,1.101,.033),NOTE,.009 if m.pc else 0.)
    if m.far:
        m.stock((0,1.956,.102),(1.455,.204,.012),INK)
        return
    for j in [-1,1]:
        x = j*.793
        m.turn((x,1.36,.069),[(0,.024),(.241,.024)],ZINC,7)
        m.turn((x,2.12,.069),[(0,.024),(.241,.024)],ZINC,7)
        m.turn((x,1.773,.062),[(0,.031),(.04,.028)],BRASS,8,Z)
    m.stock((0,2.759,.015),(1.763,.064,.244),DARK,.023)
    # Top half of the route box. The front glazing is opaque only behind
    # the icon and column header, leaving the schedule legible.
    m.stock((-.523,2.426,.104),(.364,.393,.018),BONE,.005)
    m.stock((-.523,2.448,.117),(.268,.243,.017),INK,.005)
    m.stock((-.523,2.473,.128),(.212,.101,.012),MIST)
    for s in [-1,1]:
        m.stock((-.523+s*.082,2.309,.119),(.044,.064,.015),DARK)
        m.turn((-.523+s*.088,2.368,.127),[(0,.022),(.008,.022)],BONE,7,Z,caps=(False,True))
    m.stock((0,1.957,.103),(1.432,.195,.012),INK)
    m.stock((-.536,1.445,.103),(.026,.643,.011),DISTRICT)
    for j in range(3):
        y = 1.217+j*.241
        m.turn((-.536,y,.108),[(0,.064),(.012,.064)],TICKET if j==1 else INK,10,Z,caps=(False,True))
        m.turn((-.536,y,.118),[(0,.032),(.007,.032)],NOTE,7,Z,caps=(False,True))
        m.stock((.282,y,.104),(.038,.126,.012),DISTRICT)
    for y in [1.081,1.34,1.58,1.82]:
        m.stock((.133,y,.102),(1.071,.011,.008),CREAM)


def build(profile):
    for model in [shelter,route]:
        m = Part(model.__name__,profile)
        model(m)
        m.finish()
