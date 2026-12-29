"""Open tracery. The portal, lancet and rose are unfilled throughout."""
def lancet(p,x,y,z,rise,span,band,depth,finish):
    segments = 3 if p.far else 6
    for side in [-1,1]:
        profile = []
        for e,steps in [(0.,range(segments+1)),(band,reversed(range(segments+1)))]:
            for i in steps:
                t = i/segments
                profile.append((x+side*(span+e)*(1.-t*t),y+(rise+e*1.23)*t))
        p.prism(profile,z-depth/2,z+depth/2,finish)

def ring(p,x,y,z,r,b,d,mat,n):
    for a in (pi,-pi):
        p.arch(x,y,z,r,r,b,d,mat,n,a)

@model
def RoseBridge(p):
    # High transom between paired stone piers. A double lancet carries a pierced wheel.
    p.beam(0,.17,0,9.07,.42,1.28,STONE,.045)
    p.taper(0,-.24,0,8.12,.92,9.32,1.43,.47,STONE,ao=.74)
    lancet(p,0,.36,0,6.63,4.15,.51,.95,STONE)
    ring(p,0,4.15,.12,1.62,.34,.74,STONE,7 if p.far else 16)
    if p.far: return
    for x in [-2.,2.]:
        lancet(p,x,.32,.18,2.64,1.97,.245,.76,STONE)
    ring(p,0,4.15,.23,.44,.13,.51,BRASS,8)
    for i in range(6):
        a = i*pi/3.
        ring(p,1.05*cos(a),4.15+1.05*sin(a),.16,.421,.126,.43,STONE,6)
    lancet(p,0,.36,.47,6.63,4.15,.124,.18,BRASS)
    p.beam(0,.34,.71,9.09,.14,.14,BRASS)

@model
def Flyer(p):
    # Freestanding counterpier outside the galleries. The inclined coping
    # and curved intrados meet above the cloister, never in its walking plane.
    p.taper(0,-14.,0,.46,.57,3.22,3.35,14.,SLATE)
    p.taper(0,0,0,3.22,3.35,1.65,2.12,12.74,STONE,.091)
    p.taper(0,12.74,0,1.92,2.27,.11,.16,6.,SLATE)
    sides = 4 if p.far else 10
    def web(y):
        line = [(8.*i/sides,y+4.4*math.sqrt(i/sides)) for i in range(sides+1)]
        p.prism(line+[(8.,y+5.49),(0,y+2.31)],-.62,.62,STONE)
        if not p.far:
            p.prism([(0,y+2.32),(8.,y+5.5),(8.,y+5.76),(0,y+2.58)],-.79,.79,BRASS)
    web(5.45)
    if p.far: return
    for y in [1.,4.5,7.93,12.56]:
        r = 3.3-y*.118
        p.taper(0,y,0,r,r+.42,r+.47,r+.82,.48,STONE)
    for z in [-.76,.76]:
        p.drum(0,12.77,z,.34,.03,4.4,BRASS,5)

@model
def Vestry(p):
    # A pitched hall with a recessed lantern ridge, two lower aisles and
    # a deep eave. The open entry arch rises through the centre of the gable.
    for side in (-1,1):
        p.prism([(side*12.68,0.),(side*6.72,3.58),(side*6.72,4.32),(side*12.68,.62)],-19.65,.44,SLATE)
        p.beam(side*12.16,.13,-9.5,1.08,.69,20.29,STONE)
        p.beam(side*6.86,2.21,-9.64,.58,4.78,19.66,STONE)
        p.prism([(side*7.52,4.07),(0,10.21),(0,10.92),(side*7.52,4.94)],-19.72,.62,SLATE)
    p.beam(0,10.68,-9.52,.78,.86,20.35,BRASS)
    p.prism([(-7.,0),(-7.,4.36),(0,10.39),(7.,4.36),(7.,0)],-19.37,-.16,STONE)
    if p.far: return
    for s in (-1,1):
        for y in [1.51,6.32]:
            w = 12.51 if y<3. else 7.28
            b = 6.71 if y<3. else 0.
            for j in range(6):
                z = -.11-3.7*j
                high = 4.53 if y<3. else 11.12
                low = .62 if y<3. else 4.91
                p.prism([(s*w,low-.17),(s*b,high-.17),(s*b,high+.14),(s*w,low+.14)],z-.19,z+.19,IRON)
    p.beam(0,4.2,.36,14.62,.47,1.24,STONE,.053)
    for s in (-1,1):
        p.beam(s*6.94,2.,.33,.96,4.87,1.18,STONE,.056)
    ring(p,0,6.71,.07,1.65,.34,.83,BRASS,16)
    for x in (-4.,-2.,2.,4.):
        lancet(p,x,1.12,.22,2.44,.74,.21,.81,STONE)
    for i in range(5):
        a = 2*pi*i/5.
        ring(p,cos(a),6.71+sin(a),.18,.46,.135,.79,SLATE,6)

@model
def Needle(p):
    p.drum(0,-.6,0,1.76,1.25,2.41,STONE)
    p.drum(0,1.78,0,1.67,1.44,.61,BRASS)
    p.drum(0,2.35,0,1.31,.105,7.45,SLATE)
    if p.far: return
    for i in range(6):
        x,z = 1.1*cos(i*pi/3),1.1*sin(i*pi/3)
        p.drum(x,2.34,z,.37,.19,1.54,STONE,5)
        p.drum(x,3.88,z,.42,.032,2.12,BRASS,5)
    p.drum(0,9.48,0,.19,.04,1.93,BRASS,6)

@model
def Splay(p):
    # Two recessed stone light surrounds returning into the existing pier.
    for x in (-.68,.68):
        for s in (-1,1):
            p.taper(x+s*.534,0,0,.21,.69,.15,.51,4.09,STONE)
        lancet(p,x,4.02,0,1.77,.45,.19,.64,STONE)
        if not p.far:
            lancet(p,x,4.02,.33,1.77,.45,.061,.08,BRASS)
            for s in (-1,1):
                p.taper(x+s*.54,3.67,.16,.17,.44,.31,.61,.31,STONE)
    p.beam(0,.055,.017,2.87,.19,.92,STONE,.027)
