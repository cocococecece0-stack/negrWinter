"""Northern perimeter blocks. Repeating floors register to the existing 3.15 m grid."""
@model
def Loggia(p):
    # Hollow continuous stair-side bay. Full returns and a folded plate guard.
    p.beam(0,.075,.81,3.14,.19,1.75,CEMENT,.023,.78)
    for s in (-1,1):
        p.taper(s*1.46,.15,.73,.18,1.52,.18,1.52,3.,CEMENT,ao=.8)
    p.beam(0,.68,1.5,2.84,1.04,.155,CEMENT,.035)
    if p.far: return
    p.beam(0,1.21,1.5,3.1,.082,.25,IRON,.012)
    p.beam(0,1.272,1.51,3.12,.054,.23,LIME)
    for x in (-1.,0.,1.):
        p.beam(x,.66,1.605,.85,.72,.075,SLATE,ao=.85)
        for k in (-1,1):
            p.beam(x+k*.41,.66,1.65,.054,.8,.093,IRON)

@model
def StationArch(p):
    # Segmental brick head with a projecting stone key and sprung shoulders.
    for s in (-1,1):
        p.beam(s*1.39,1.05,.33,.37,2.1,.78,BRICK)
        if not p.far:
            p.beam(s*1.39,2.02,.43,.55,.18,.97,STONE,.025)
            p.taper(s*1.39,0,.36,.53,.86,.39,.75,.49,STONE)
    p.arch(0,2.05,.35,1.21,.64,.32,.82,BRICK,6 if p.far else 12)
    if p.far: return
    p.arch(0,2.05,.53,1.18,.60,.096,.59,STONE)
    p.taper(0,2.53,.62,.26,.62,.48,.62,.60,STONE,.023)
    p.beam(0,3.035,.28,3.34,.18,.76,STONE)

@model
def CraneBay(p):
    # 9.2 m cantilever truss, 2.2 m projection above the loading door.
    p.taper(0,1.34,1.,9.24,2.25,9.32,2.35,.19,IRON,.026)
    p.beam(0,1.56,1.,9.37,.1,2.42,LIME)
    p.beam(0,.14,1.96,9.12,.24,.22,RED)
    for s in (-1,1):
        p.beam(s*4.43,.66,1.03,.2,1.32,2.24,RED)
    for i in range(6):
        x = (i-3)*1.47
        a,b = (.2,1.38) if i%2 else (1.38,.2)
        p.prism([(x,a-.09),(x+1.47,b-.09),(x+1.47,b+.09),(x,a+.09)],1.86,2.03,RED)
    if p.far: return
    for i in range(-3,4):
        p.beam(1.47*i,.78,1.81,.074,1.16,.086,IRON)
        p.beam(1.47*i,1.26,1.,.11,.17,2.15,IRON)
    p.beam(0,.06,2.09,9.28,.064,.19,IRON)

@model
def StairHead(p):
    # Raised lift core, sloping haunches and shuttered exhaust behind parapet.
    p.taper(0,-.4,0,4.88,4.34,4.1,3.64,1.46,CEMENT,ao=.76)
    p.beam(0,2.47,0,4.12,3.06,3.68,BRICK,.045)
    p.taper(0,3.96,0,4.15,3.74,4.87,4.4,.48,CEMENT)
    p.beam(0,4.51,0,5.,.2,4.51,LIME)
    if p.far: return
    for s in (-1,1):
        p.beam(0,2.72,1.86*s,2.82,1.56,.13,SLATE,ao=.5)
        for i in range(5):
            p.beam(0,2.13+i*.30,s*2.01,2.94,.092,.34,IRON)
        p.beam(s*1.82,2.32,1.87,.29,3.4,.34,CEMENT,.028)
    p.drum(-1.,4.57,0,.34,.25,1.62,IRON)
    p.drum(-1.,6.14,0,.54,.12,.28,IRON)

@model
def Boiler(p):
    p.taper(0,-.4,0,3.5,3.5,2.6,2.6,2.9,BRICK,.065)
    n = 6 if p.far else 12
    p.drum(0,2.43,0,1.29,.74,10.6,BRICK,n)
    p.drum(0,12.62,0,.82,1.04,.75,SLATE,n)
    if p.far: return
    for i in range(5):
        r = 1.3-i*.115
        p.drum(0,2.9+i*2.2,0,r,r,.2,IRON,n)
    p.drum(0,13.33,0,1.12,1.12,.17,IRON,n)

@model
def FieldTower(p):
    # Tapered dispatch turret. Opaque metal head with a ventilated rim.
    p.taper(0,-.4,0,3.4,3.4,2.64,2.64,3.8,CEMENT,.05)
    p.drum(0,3.34,0,1.85,3.31,1.22,CEMENT)
    p.drum(0,4.5,0,2.78,3.1,1.97,SLATE)
    p.drum(0,6.43,0,3.68,3.68,.4,IRON)
    p.drum(0,6.82,0,3.71,1.4,.6,LIME)
    if p.far: return
    for i in range(8):
        a = i*pi/4
        p.drum(cos(a)*2.94,4.5,sin(a)*2.94,.15,.18,2.,CEMENT,5)
    p.drum(0,7.2,0,.16,.06,3.4,RED,6)
