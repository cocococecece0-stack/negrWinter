"""Exchange setbacks, warehouse attics, planted terrace returns and cape outriggers."""
@model
def Radiator(p):
    # Deep stepped limestone tower finials with bronze flutes on the upper returns.
    p.taper(0,-.7,0,6.1,3.6,5.02,3.,3.4,STONE,.071)
    for i in range(-2,3):
        height = [15.8,10.7,7.35][abs(i)]
        p.taper(i*1.05,2.6,0,1.1,2.65,.88,1.96,height-3.,STONE)
        p.taper(i*1.05,height-.4,0,1.,2.05,.55,1.17,1.17,BRASS)
        if not p.far:
            for side in [-1,1]:
                p.taper(i*1.05,2.7,side*1.324,.32,.25,.22,.16,height-3.,BRASS,shift=-side*.337)
    if p.far: return
    for s in (-1,1):
        p.prism([(-2.23,1.),(0,3.4),(2.23,1.),(2.23,1.67),(0,4.2),(-2.23,1.67)],
                1.6*s-.2,1.6*s+.2,BRASS)
    p.drum(0,16.39,0,.24,.044,4.3,BRASS)

@model
def Flute(p):
    # A three-storey bay, splayed out at the spandrel.
    p.taper(0,0,.42,1.1,1.12,.75,.85,9.45,STONE,.05)
    p.taper(0,0,.88,.58,.57,.29,.4,9.45,BRASS)
    if p.far: return
    for i in range(3):
        y = i*3.15
        for s in [-1,1]:
            p.prism([(s*.21,y+1.25),(s*.63,y+2.41),(s*.63,y+2.93),(s*.21,y+1.78)],.67,1.01,BRASS)
        p.beam(0,y+2.91,.78,1.26,.135,.64,STONE,.018)

@model
def Marquee(p):
    # Bronze-clad folded podium with chamfered returns. Entire soffit above 5 m.
    p.taper(0,0,1.04,10.4,2.32,12.54,2.92,.83,SLATE,.052,ao=.65)
    p.beam(0,.92,1.19,12.65,.21,2.89,BRASS,.028)
    for i in [-1,0,1]:
        w = 2. if i else 3.44
        x = i*4.2
        p.prism([(x-w*.5,.95),(x+w*.5,.95),(x+.18,1.97),(x-.18,1.97)],1.84,2.49,BRASS)
        if not p.far:
            for j in range(-2,3):
                p.beam(x+.26*j,1.15,2.52,.106,1.21-.2*abs(j),.12,IRON)
    if p.far: return
    for i in range(-4,5):
        p.beam(i*1.16,.1,1.,.19,.37,2.36,BRASS)

@model
def MaltGable(p):
    # Dutch stepped masonry attic and copper coping.
    stairs = [(4.76,0.),(4.76,1.56),(3.39,1.56),(3.39,2.91),(2.09,2.91),
              (2.09,4.41),(.82,4.41),(.82,5.58)]
    p.prism([(-x,y-.25) for x,y in stairs]+[(x,y-.25) for x,y in reversed(stairs)],-1.12,.42,BRICK,.061)
    p.beam(0,1.,.48,9.88,.31,.58,STONE)
    if p.far: return
    for i in range(1,8,2):
        a,y = stairs[i]
        b = stairs[i+1][0] if i<7 else 0
        for side in (-1,1):
            p.beam((a+b)*side/2,y-.21,-.32,a-b+.13,.18,1.84,BRASS,.018)
    p.arch(0,2.86,.49,1.,1.,.22,.34,STONE,16)
    p.arch(0,2.86,.49,1.,1.,.22,.34,STONE,16,angle=-pi)
    for i in range(-2,3):
        p.beam(0,2.86+.26*i,.48,1.68,.12,.32,IRON)

@model
def ExchangeWindow(p):
    for s in (-1,1):
        p.beam(s*1.07,2.57,.38,.30,5.14,.93,BRICK)
    p.arch(0,5.13,.38,.92,.78,.34,.95,BRICK,5 if p.far else 12)
    if p.far: return
    p.arch(0,5.13,.78,.87,.71,.16,.37,STONE)
    p.beam(0,.12,.59,2.61,.24,1.31,STONE,.032)
    for s in (-1,1):
        p.beam(s*1.07,5.06,.54,.51,.21,1.16,STONE,.027)
    p.taper(0,5.68,.83,.28,.53,.52,.53,.59,STONE,.027)

def curve(p,r0,r1,y,h,mat):
    n = 5 if p.far else 12
    def ring(y):
        return [(r*cos(pi*i/(2*n)),y,r*sin(pi*i/(2*n))) for r,j in
                [(r0,range(n+1)),(r1,reversed(range(n+1)))] for i in j]
    p.solid(ring(y),ring(y+h),mat)

@model
def GardenReturn(p):
    # L-shaped continuous gallery passes round the outside of the corner.
    for i in (0,1):
        w,d = (2.21,6.) if i==0 else (6.,2.21)
        p.beam(-3. if i else 1.02,0,1.02 if i else -3.,w,.32,d,CEMENT,.035)
        x,z = (-3.,1.95) if i else (1.95,-3.)
        p.beam(x,.61,z,6. if i else .31,1.,.31 if i else 6.,STONE)
        if not p.far:
            p.beam(x,1.14,z,6. if i else .4,.12,.4 if i else 6.,SLATE)
            for j in range(1,6):
                p.beam(-j if i else 1.95,-.37,1.95 if i else -j,.14,.48,.14,IRON)
    curve(p,.015,2.125,-.16,.32,CEMENT)
    curve(p,1.795,2.105,.11,1.,STONE)
    if not p.far: curve(p,1.75,2.15,1.08,.12,SLATE)

@model
def Pergola(p):
    for s in (-1,1):
        p.taper(s*5.5,-.48,0,1.13,2.2,.43,1.34,5.73,STONE,.072,shift=.51)
    p.taper(0,5.,.5,13.32,1.86,14.4,2.92,.62,SLATE)
    if p.far: return
    for i in range(-7,8):
        p.beam(i*.89,5.87,.34,.16,.68,4.46-.027*i*i,BRASS)
    p.beam(0,4.74,1.,13.28,.19,.8,IRON)

@model
def Exo(p):
    # Tied A-frame carries a cantilevered belt truss at three-storey intervals.
    for s in (-1,1):
        p.prism([(s*4.52,0.),(s*5.14,0.),(s*.29,9.45),(0.,9.45)],.59,1.46,IRON,.044)
    p.beam(0,.24,.71,10.,.49,1.64,SLATE)
    if p.far: return
    for s in (-1,1):
        p.taper(s*4.66,0.,.88,.98,1.88,.68,1.28,1.35,IRON)
        p.prism([(s*3.,2.94),(s*3.13,2.94),(s*.15,9.32),(0.,9.32)],1.42,1.55,BRASS)
    p.beam(0,9.11,.72,1.67,.68,1.81,IRON,.08)

@model
def Sail(p):
    for i in range(4):
        x = i*2.43-3.65
        h = 6.+i*3.11
        p.prism([(x-1.28,-.62),(x+1.28,-.62),(x+1.28,h+1.6),(x-1.28,h-1.6)],-1.02,.38,SLATE,.06)
        p.taper(x+1.08,-.5,0.,.45,2.82,.19,1.22,h+2.25,IRON)
        if not p.far:
            for j in range(4):
                p.beam(x-.17,h-2.32-j*.6,.57,1.98,.15,.72,IRON)

@model
def Cistern(p):
    # Riveted roof tank on two braced bents in the former warehouse quarter.
    n = 8 if p.far else 16
    for s in [-1,1]:
        for t in [-1,1]:
            p.taper(s*1.66,-.35,t*1.58,.39,.39,.24,.24,3.92,IRON)
        p.prism([(-1.72,.17),(-1.48,.12),(1.73,3.35),(1.46,3.44)],
                1.47*s-.11,1.47*s+.11,IRON)
    p.beam(0,3.57,0,4.62,.42,4.62,SLATE,.055)
    p.drum(0,3.75,0,2.27,2.27,4.47,RED,n)
    p.drum(0,8.19,0,2.54,.22,1.51,SLATE,n)
    if p.far: return
    for j in range(4):
        p.drum(0,4.+j*1.31,0,2.31,2.31,.127,IRON,n)
    p.drum(0,9.54,0,.29,.29,.74,IRON)
    p.drum(-1.84,-.13,1.88,.17,.17,4.12,IRON)

@model
def SkyGate(p):
    # An open mechanical crown with sloping aluminium cheeks. No glass fill.
    for side in [-1,1]:
        x = side*5.73
        p.prism([(x-side*1.52,-.46),(x+side*1.1,-.46),(x+side*.84,12.18),
                 (x-side*.16,10.76)],-1.26,.91,IRON,.073)
        p.prism([(side*6.2,10.62),(side*6.38,12.14),(0.,9.58),(0.,8.65)],-1.07,.84,SLATE)
        if not p.far:
            p.prism([(x-side,0.),(x-side*.66,0.),(x+side*.49,10.91),(x+side*.19,10.87)],.83,1.02,BRASS)
            for j in range(4):
                p.beam(side*(j+.6)*1.16,8.93+.47*j,.11,.186,1.76,2.31,IRON)
    p.beam(0,8.42,0,12.14,.82,2.12,SLATE)
    if not p.far:
        for j in range(4):
            p.beam(0,6.28+.5*j,.2,11.54,.22,1.31,IRON)
