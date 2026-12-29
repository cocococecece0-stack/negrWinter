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

@model
def Piloti(p):
    # Northern entry jambs with a chamfered plinth and an independent drip.
    # Leaves the existing door, bulb and bracket envelope open.
    for s in (-1,1):
        x = s*1.473
        p.taper(x,-.018,.18,.332,.53,.245,.36,2.67,CEMENT,.032,ao=.83)
        if not p.far:
            p.taper(x,-.025,.24,.39,.61,.35,.56,.59,SLATE,.035)
            p.beam(s*1.562,1.56,.41,.044,1.95,.064,IRON)
    p.beam(0,2.783,1.306,3.36,.24,.16,SLATE)
    p.taper(0,2.913,.63,3.44,1.65,3.19,1.49,.149,LIME)
    if p.far: return
    for s in (-1,1):
        p.beam(1.621*s,2.776,.622,.148,.242,1.48,IRON)
    for i in range(8):
        p.beam((i-3.5)*.394,2.774,1.396,.356,.142,.047,IRON)

@model
def Transept(p):
    # Station clock attic with radial brick voussoirs and an open oculus.
    for s in [-1,1]:
        p.beam(s*2.86,1.31,.53,.92,3.37,1.78,BRICK,.052)
        p.taper(s*2.86,2.85,.53,1.35,2.1,.83,1.64,.73,STONE)
        p.taper(s*2.86,3.55,.53,.91,1.64,.19,.92,1.6,SLATE)
    p.arch(0,1.72,.43,2.28,2.93,.84,1.62,BRICK,7 if p.far else 14)
    p.beam(0,.43,.59,7.41,.49,1.9,STONE)
    if p.far: return
    p.arch(0,1.72,.79,3.09,3.74,.17,1.26,LIME,14)
    for a in (pi,-pi):
        p.arch(0,2.66,.98,1.48,1.48,.41,.81,STONE,13,a)
    for i in range(-5,6):
        t = pi*.5+i*.24
        p.drum(1.69*cos(t),2.65+1.69*sin(t),1.42,.138,.124,.24,BRASS,6)
    for s in [-1,1]:
        p.prism([(s*.32,.61),(s*1.31,.61),(s*2.58,2.16),(s*2.58,2.78)],.61,1.16,BRICK)

@model
def Faculty(p):
    # Cantilever study bays. Two 3.15 m storeys with paired fins, raked side
    # reveals and a horizontal shelf, retaining the original glazing behind.
    for s in (-1,1):
        p.taper(s*3.17,0,.59,.31,1.4,.28,2.19,6.3,CEMENT,.039,shift=.39)
    p.beam(0,3.12,.78,6.52,.37,1.65,CEMENT)
    p.beam(0,6.14,1.,6.82,.32,2.25,CEMENT)
    if p.far: return
    for s in (-1,1):
        p.taper(s*.157,0,.43,.13,1.07,.13,1.76,6.3,SLATE,shift=.32)
        for y in (3.18,6.18):
            p.beam(0,y+s*.29,1.37 if y<4 else 1.85,6.42,.083,.48,IRON)
    p.beam(0,6.37,1.,6.85,.146,2.28,LIME)
    p.beam(0,3.35,.78,6.52,.102,1.71,LIME)

@model
def Relay(p):
    # Wide, fluted service tower rising through the TV centre's stepped shoulder.
    p.taper(0,-.53,0,4.74,3.8,3.53,3.32,10.91,SLATE,.094)
    p.taper(0,10.32,0,3.62,3.52,5.35,4.84,1.65,CEMENT)
    p.beam(0,12.16,0,5.39,.57,4.86,LIME)
    p.drum(0,12.43,0,.81,.086,8.65,IRON,6)
    if p.far: return
    for i in range(-2,3):
        x = i*.715
        p.taper(x,.06,1.96,.26,.65,.16,.46,10.78,CEMENT,shift=-.31)
    for i in [0,1,2]:
        p.drum(0,13.68+1.74*i,0,1.77-.23*i,1.77-.23*i,.33,RED)
    p.drum(0,20.96,0,.21,.063,1.43,RED,6)

@model
def HeadHouse(p):
    # Grain hoist clad in precast ribs and a sheet-steel north light.
    p.taper(0,-.41,0,4.8,3.82,3.85,3.14,5.26,BRICK)
    p.taper(0,4.73,0,3.91,3.32,6.53,4.67,1.41,CEMENT,.063)
    p.prism([(-3.24,6.06),(3.24,6.06),(3.24,9.11),(-3.24,7.23)],-2.32,2.32,SLATE)
    p.prism([(-3.6,7.1),(3.61,9.15),(3.61,9.5),(-3.6,7.45)],-2.59,2.56,LIME)
    if p.far: return
    for j in range(6):
        p.beam((j-2.5)*1.15,6.69+.153*j,2.37,.19,1.34+j*.306,.37,IRON)
    for s in (-1,1):
        p.taper(1.67*s,-.19,1.93,.36,.46,.26,.38,5.32,CEMENT,shift=-.31)
        p.beam(3.23*s,5.98,0,.25,.37,5.01,RED)

@model
def Hangar(p):
    # Deep bow-string apron spanning the vaulted hangar end.
    p.arch(0,0.,.86,9.81,4.23,.59,2.08,IRON,8 if p.far else 20)
    p.beam(0,.07,.83,20.22,.36,2.07,SLATE)
    p.arch(0,.03,.85,10.37,4.79,.19,2.25,LIME,8 if p.far else 20)
    for s in [-1,1]:
        p.taper(9.63*s,-2.32,.46,.56,1.,1.14,2.,2.33,CEMENT,shift=.43)
    if p.far: return
    for i in range(-5,6):
        x = i*1.69
        y = 4.3*math.sqrt(1.-(x/9.84)**2)
        p.beam(x,y*.5,1.58,.16,y,.21,IRON)
        p.beam(x,y-.06,1.,.21,.21,2.06,IRON)
    for s in [-1,1]:
        p.prism([(0.,.13),(s*6.72,3.14),(s*6.72,3.44),(0.,.54)],1.57,1.86,RED)
