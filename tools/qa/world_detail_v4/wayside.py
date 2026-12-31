@model
def Linesman(p):
    for s in [-1,1]:
        x=3.8*s
        p.drum(x,-1.85,0,.222,.191,2.32,CEMENT)
        p.drum(x,.4,0,.141,.094,5.73,BRICK)
        p.beam(x,5.733,0,.15,.128,1.36,IRON,.012)
        tube(p,(x,5.06,0),(x,5.7,.62),.042)
        for z in [-.55,.55]:
            p.drum(x,5.788,z,.068,.075,.193,LIME)
        if not p.far:
            for y in [.37,1.4,1.7,5.6]:
                p.drum(x,y,0,.158,.158,.074,IRON)
            p.beam(x,1.53,.182,.344,.61,.216,SLATE,.019)
            tube(p,(x,.11,.14),(x,1.3,.14),.027)
    for z in [-.55,.55]:
        n=4 if p.far else 12
        bend(p,[((t*2-1)*3.8,5.96-2.9*t*(1-t),z) for t in [i/n for i in range(n+1)]],.024)


@model
def Receiver(p):
    p.taper(0,-1.4,0,1.56,1.56,1.26,1.26,1.84,CEMENT,.02)
    for i in range(3):
        a=i*2*pi/3
        x,z=.53*sin(a),.53*cos(a)
        tube(p,(x,.44,z),(x*.34,7,z*.34),.07,IRON,8,.047)
        for j in range(6):
            r=.53*(1.-j*.11)
            tube(p,(r*sin(a),.49+j*1.05,r*cos(a)),((r-.058)*sin(a+2*pi/3),1.54+j*1.05,(r-.058)*cos(a+2*pi/3)),.026,BRASS)
    p.drum(0,6.85,0,.296,.221,.424,IRON)
    for j in range(6):
        p.beam(0,7.32+j*.312,0,2.74-j*.32,.052,.07,LIME,.009)
    tube(p,(0,7,0),(0,9.85,0),.063)
    p.drum(0,9.85,0,.107,.105,.18,RED)


@model
def Sounding(p):
    p.drum(0,-3.25,0,.247,.157,5.43,BRICK,10)
    for h in [.14,.29,2.06]:
        p.drum(0,h,0,.214,.21,.087,IRON)
    p.beam(0,.59,.193,.183,2.763,.069,LIME,.012)
    for i in range(6 if p.far else 14):
        p.beam(-.017,1.84-.192*i,.234,.119 if i%2 else .148,.085,.019,RED)
    hoop(p,.224,.88,0,.176,.129,.071,BRASS,10)
    tube(p,(0,.875,0),(.131,.875,0),.062)


@model
def Pilot(p):
    p.taper(0,-1.6,0,1.37,1.37,1.,1.,2.2,STONE,.021)
    p.drum(0,.6,0,.37,.194,2.335,SLATE)
    p.drum(0,2.92,0,.221,.61,.22,IRON)
    p.drum(0,3.14,0,.321,.321,.826,LIME,10)
    p.drum(0,3.96,0,.672,.153,.473,BRASS,10)
    for j in range(6):
        p.drum(.452*sin(j*pi/3),3.14,.452*cos(j*pi/3),.033,.033,.861,IRON,6)
    p.drum(0,4.4,0,.087,.03,.495,IRON)


@model
def Mile(p):
    for x in [-.487,.487]:
        p.drum(x,-1.4,0,.123,.124,1.73,CEMENT)
        p.beam(x,1.277,0,.111,2.02,.143,IRON,.013)
    p.beam(0,1.72,.124,1.324,.896,.126,BRICK,.022)
    p.beam(0,2.214,.142,1.48,.085,.453,SLATE,.017)
    for y in [1.31,2.133]:
        p.beam(0,y,.195,1.367,.05,.052,BRASS,.008)
