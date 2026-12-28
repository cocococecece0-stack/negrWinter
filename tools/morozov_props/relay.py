"""Electromechanical lineside receiver. Origin below the centre of its worktop."""
from math import sin, cos
from mathutils import Matrix
from geometry import (Part, Z, PAINT, PAPER, LENS, BONE, DARK, BLACK, BRASS,
                      ZINC, DISTRICT, GLOW, PANE)

TEAL = PAINT,"305054"
INK = PAINT,"172930"
RED = PAINT,"a83224"
DIAL = PAPER,"e4dbac"
VITREOUS = PAINT,"9eaa95"


def gauge(m,x,y,z,tilt):
    """Rolled steel bezel, printed scale, zero stop and red pointer."""
    n = m.steps(16,26)
    m.turn((x,y,z),[(-.026,.161),(.019,.16),(.049,.149)],[BLACK,ZINC],n,Z)
    m.turn((x,y,z),[(.047,.14),(.055,.136)],DARK,n,Z,caps=(False,True))
    m.turn((x,y,z),[(.053,.131),(.057,.131)],DIAL,n,Z,caps=(False,True))
    for i in range(9 if m.pc else 5):
        a = (i/(8 if m.pc else 4)-.5)*2.27
        length = .023 if i%2==0 else .015
        p = (x+.102*sin(a), y+.102*cos(a),z+.058)
        m.stock(p,(.009,length,.004),RED if a>.81 else INK,rot=Matrix.Rotation(-a,3,'Z'))
    m.beam((x,y-.035,z+.061),(x+.095*sin(tilt),y+.095*cos(tilt),z+.061),.012,.008,RED)
    m.turn((x,y-.031,z+.056),[(0,.021),(.014,.016)],BLACK,8,Z,caps=(False,True))


def receiver(m):
    # The upper enclosure reaches from -0.56 to -0.16. A recessed front
    # leaves room for the actual controls within the old worktop footprint.
    m.stock((0,1.873,-.368),(2.495,1.002,.387),TEAL,.047)
    m.stock((0,1.9,-.17),(2.354,.816,.035),BLACK,.016)
    m.stock((0,1.902,-.149),(2.307,.771,.023),VITREOUS,.01 if m.pc else 0.)
    if m.far:
        for x in [-.62,.62]:
            m.stock((x,2.009,-.128),(.952,.211,.017),GLOW)
        return
    # Each of the six original lamps has a gasket and a convex lens.
    for j in range(6):
        x = .328*(j-2.5)
        lamp = (LENS,"68d1ad" if j%2 else "f29c38")
        m.turn((x,2.177,-.142),[(0,.07),(.035,.069),(.044,.054)],[DARK,ZINC],
               m.steps(8,14),Z,caps=(False,True))
        m.turn((x,2.177,-.101),[(0,.049),(.019,.045),(.031,.021)],lamp,
               m.steps(8,14),Z,caps=(False,True))
        if m.pc:
            m.stock((x,2.084,-.135),(.156,.038,.009),DIAL)
            m.stock((x,2.084,-.13),(.078,.011,.004),INK)
    for side in [-1,1]:
        gauge(m,side*.209,1.891,-.129,.56 if side>0 else -.315)
        for y in [1.57,2.235]:
            m.turn((side*1.095,y,-.143),[(0,.021),(.02,.018)],ZINC,6,Z)
        # Panel handles, fitted to the end cheeks.
        m.pipe([(side*1.188,1.625,-.195),(side*1.188,1.639,-.078),
                (side*1.188,1.681,-.05),(side*1.188,2.1,-.05),
                (side*1.188,2.142,-.078),(side*1.188,2.16,-.195)],.023,ZINC)
        # Short cooling fins on the end panels.
        for j in range(m.steps(4,8)):
            m.stock((side*1.245,1.661+j*m.steps(.11,.055),-.37),
                    (.023,.023,.22),DARK,rot=Matrix.Rotation(side*.48,3,'Z'))
    # Left monitor grille and right-hand channel selector.
    m.stock((-.765,1.831,-.128),(.572,.411,.043),TEAL,.018 if m.pc else 0)
    for i in range(m.steps(6,10)):
        m.stock((-.765,1.684+i*m.steps(.059,.033),-.105),(.464,.017,.011),BLACK)
    m.stock((.764,1.835,-.125),(.591,.406,.036),INK,.014)
    m.stock((.764,1.926,-.101),(.507,.166,.022),PANE)
    for j in range(7):
        m.stock((.561+.067*j,1.936,-.089),(.016,.048 if j%2 else .085,.006),DIAL)
    m.stock((.828,1.923,-.084),(.013,.143,.008),RED)
    for i in range(3):
        x = .56+i*.204
        m.turn((x,1.736,-.119),[(0,.059),(.028,.066),(.091,.059),(.097,.049)],
               [ZINC,BLACK,DARK],m.steps(8,12),Z,caps=(False,True))
        m.stock((x,1.758,-.02),(.011,.041,.006),BONE,rot=Matrix.Rotation(-.26+i*.35,3,'Z'))
    m.stock((0,1.593,-.136),(.749,.097,.018),TEAL)
    # Four sprung keys and an emergency cutout on a Bakelite console tray.
    m.stock((.006,1.439,.019),(1.388,.115,.294),INK,.026)
    for i in range(5):
        x = .25*(i-2)
        m.turn((x,1.488,.036),[(0,.075),(.022,.073)],ZINC,m.steps(8,12),caps=(False,True))
        m.turn((x,1.508,.036),[(0,.057),(.032,.059),(.041,.047)],
               RED if i==4 else (BONE if i==0 else BLACK),m.steps(8,12),caps=(False,True))
    # Flexible lead runs from the desk gland to the side of the receiver.
    m.pipe([(-.934,1.39,.35),(-.904,1.48,.357),(-.825,1.509,.33),
            (-.772,1.528,.271),(-.751,1.546,.079),(-.769,1.571,-.175)],.018,BLACK)
    m.turn((-.934,1.379,.35),[(0,.057),(.037,.052)],ZINC,8)
    if m.pc:
        for x in [-1.18,-.884,.85,1.18]:
            for z in [-.61,.598]:
                m.turn((x,1.39,z),[(0,.017),(.012,.012)],ZINC,8)


def cabinet(m):
    # 2.7 x 1.4 m cabinet, 2.8 x 1.47 m laminate counter. The plinth
    # beds into the original ground. No new physics shapes are generated.
    m.stock((0,.043,0),(2.576,.276,1.264),DARK,.029)
    m.stock((0,.711,0),(2.69,1.176,1.364),TEAL,.027)
    m.stock((0,1.327,0),(2.798,.057,1.466),DARK,.014)
    m.stock((0,1.372,0),(2.8,.051,1.47),BONE,.012)
    if m.far:
        m.stock((0,.731,.686),(2.481,.896,.035),DISTRICT)
        for y in [.412,.97]:
            m.stock((0,y,.717),(2.214,.039,.036),ZINC)
        return
    for s in [-1,1]:
        m.stock((s*1.345,.729,-.014),(.017,1.,1.127),DISTRICT)
        m.stock((s*1.358,.856,0),(.017,.528,.738),INK)
        for i in range(m.steps(5,9)):
            m.stock((s*1.365,.658+i*m.steps(.099,.0495),0),(.041,m.steps(.054,.032),.671),TEAL,
                    rot=Matrix.Rotation(-s*.49,3,'Z'))
        x = s*.893
        m.stock((x,.722,.679),(.815,1.062,.022),INK)
        m.stock((x,.723,.688),(.765,1.008,.029),DISTRICT,.014)
        for y in [.327,1.093]:
            m.turn((x+s*.385,y,.703),[(-.066,.022),(.066,.022)],ZINC,7)
        m.pipe([(x-s*.277,.823,.693),(x-s*.277,.834,.754),
                (x-s*.277,1.029,.754),(x-s*.277,1.042,.693)],.019,ZINC)
        m.turn((x-s*.277,.733,.69),[(0,.043),(.041,.039)],BRASS,8,Z)
        m.stock((x-s*.277,.73,.731),(.011,.039,.008),INK)
        for i in range(m.steps(3,5)):
            m.stock((x,.302+i*.057,.704),(.499,.021,.026),TEAL,rot=Matrix.Rotation(.39,3,'X'))
    m.stock((0,.712,.685),(.912,1.07,.018),BLACK)
    for i in range(3):
        y = .366+.344*i
        m.stock((0,y,.705),(.847,.305,.052),DISTRICT,.018)
        m.pipe([(-.211,y,.723),(-.195,y,.773),(-.156,y,.785),(.156,y,.785),
                (.195,y,.773),(.211,y,.723)],.021,ZINC)
        if m.pc:
            m.stock((0,y+.088,.735),(.25,.074,.015),BRASS)
            m.stock((0,y+.088,.744),(.225,.058,.008),DIAL)


def build(profile):
    m = Part("relay",profile)
    cabinet(m)
    receiver(m)
    m.finish()
