"""Eaves are ruled shells between quadratic sections, with a curling last metre."""
def sweep(p,width,projection,lift,drop,thickness,slot,steps):
    # Shared rings give a continuous shaded soffit instead of separate tile prisms.
    n = len(p.v)
    for i in range(steps+1):
        x = i*2./steps-1.
        for k in range(2):
            for j in range(4):
                t = j/3.
                z = -.15 + (projection+.15)*t
                y = drop*(1.-t)**2+lift*x**4*(.24+t*t)-thickness*k
                p.v.append(((width*.5-.68*(1.-t))*x, -z, y))
    def face(indices):
        p.f.append(indices)
        p.labels.append((slot,1.))
    for i in range(steps):
        a = n+8*i
        for j in (0,1,2,4,5,6):
            face([a+j,a+j+1,a+j+9,a+j+8])
        for j in [0,3]:
            face([a+j,a+j+4,a+j+12,a+j+8])
    for a in [n,n+8*steps]:
        for j in range(3):
            face([a+j,a+j+1,a+j+5,a+j+4])

@model
def MoonEave(p):
    sweep(p,14.15,3.35,1.14,2.3,.28,SLATE,6 if p.far else 16)
    p.beam(0,-.36,1.07,11.88,.55,2.41,RED,.045,ao=.74)
    for i in (-1,0,1):
        x = i*4.33
        p.taper(x,-2.,.41,.57,1.,.74,1.43,1.48,RED,shift=.21)
        if p.far: continue
        # Interleaved dougong bearing blocks and flared transverse arms.
        for j in range(3):
            y = -1.58+j*.45
            z = .81+.43*j
            p.taper(x,y,z,.72+.45*j,.53,1.44+.59*j,.63,.29,BRASS if j==1 else RED)
            p.beam(x,y+.32,z-.42,.44,.22,2.09+j*.47,RED)
            for s in [-1,1]:
                p.beam(x+s*(.58+.27*j),y+.31,z,.31,.22,.59,BRASS)
    if p.far: return
    for i in range(-9,10):
        x = i*.73
        p.drum(x,-.22+1.4*(x/7.075)**4,3.34,.103,.086,.22,BRASS,5)
    for s in [-1,1]:
        p.taper(6.93*s,1.3,3.22,.35,.47,.09,.12,.86,BRASS,shift=.21)

@model
def RidgeScreen(p):
    # Horse-head firewalls, stepped back from the lane.
    profile = [(-3.2,-.32),(-3.2,1.5),(-2.,1.5),(-2.,2.74),(-1.,2.74),
               (-1.,4.6),(1.,4.6),(1.,2.74),(2.,2.74),(2.,1.5),(3.2,1.5),(3.2,-.32)]
    p.prism(profile,-.56,.54,CEMENT,.046)
    for x,y,w in [(0,4.64,2.55),(-1.5,2.8,1.6),(1.5,2.8,1.6),(-2.6,1.55,1.63),(2.6,1.55,1.63)]:
        p.taper(x,y-.13,0,w,1.55,w-.34,.34,.49,SLATE)
    if p.far: return
    for s in (-1,1):
        p.beam(0,2.16,s*.61,.94,2.87,.23,BRICK,.038)
        p.arch(0,2.7,s*.79,.66,.92,.2,.23,RED)
        for x in (-.49,0,.49):
            p.beam(x,1.73,.82*s,.12,2.1,.23,RED)

@model
def Customs(p):
    # Two-storey vaulted warehouse reveal, scaled to the 26/6 m arcade.
    for s in (-1,1):
        p.beam(s*1.965,2.29,.38,.43,4.64,.86,BRICK,.048)
        p.taper(s*1.965,4.34,.42,.48,.95,.71,1.19,.27,STONE)
    p.arch(0,4.58,.38,1.745,1.23,.39,.87,BRICK,6 if p.far else 12)
    p.beam(0,.12,.5,4.35,.26,1.2,STONE)
    if p.far: return
    p.arch(0,4.58,.72,1.68,1.2,.145,.42,STONE,12)
    for i in range(1,8):
        a = i*pi/8
        p.taper(1.94*cos(a),4.37+1.46*sin(a),.88,.24,.27,.3,.27,.39,STONE)
    p.beam(0,6.19,.49,4.36,.22,1.25,BRICK,.032)

@model
def WharfBridge(p):
    # Riveted lattice transfer beam with a shallow parabolic top chord.
    n = 8
    for i in range(n):
        x = (i-4)*2.85
        a,b = [2.92-1.5*((j-4)/4.)**2 for j in [i,i+1]]
        p.prism([(x,a),(x+2.85,b),(x+2.85,b+.29),(x,a+.29)],1.58,2.55,IRON)
        c,d = (a,.12) if i%2 else (.12,b)
        p.prism([(x,c-.21),(x+2.85,d-.21),(x+2.85,d+.12),(x,c+.12)],1.82,2.32,RED)
        if not p.far:
            p.beam(x,a*.5,2.03,.18,a,.49,IRON)
            p.beam(x,a-.17,1.12,.23,.23,2.84,IRON)
            p.beam(x,.13,2.42,.65,.61,.14,SLATE)
    p.beam(0,0,1.12,23.76,.46,2.94,SLATE,.047)
    for s in (-1,1):
        p.taper(s*11.28,-1.82,.43,.56,1.12,1.45,2.7,1.84,IRON,shift=.59)

@model
def WindComb(p):
    # Narrow side fins behind the corners of contemporary apartment wings.
    p.taper(0,-.54,0,3.7,2.26,2.43,1.72,4.4,CEMENT,.052)
    for i in range(-1,2):
        h = 7.6-abs(i)*2.36
        p.taper(i*.89,3.52,0,.63,1.76,.23,1.,h,SLATE)
        if not p.far:
            for k in range(4):
                p.beam(i*.89,4.+k*.97,.84,.78,.19,.45,BRASS)
    if not p.far:
        p.beam(0,3.66,0,3.7,.39,2.82,IRON,.045)
