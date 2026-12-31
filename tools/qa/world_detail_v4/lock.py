@model
def Teas(p):
    merch(p,'pots',RED,SLATE)


@model
def Scrolls(p):
    merch(p,'books',BRASS,RED)


@model
def Canopy(p):
    # Water side stays open, both ends terminate on pegged feet.
    for x in [-1.87,1.87]:
        p.drum(x,0,0,.189,.153,.347,STONE)
        p.drum(x,.347,0,.107,.088,3.216,RED)
        for h,r,w in [(2.61,.401,.11),(2.81,.739,.17),(2.975,1.013,.14)]:
            p.beam(x,h,0,.235,w,2*r,RED,.013)
            if not p.far: collar(p,x,h-.128,0,.147,.102,BRASS)
        for s in [-1,1]:
            tube(p,(x,2.12,0),(x,2.967,s*.879),.073,RED)
    for s in [-1,1]:
        seg=3 if p.far else 7
        for j in range(seg):
            a,b=j/seg,(j+1)/seg
            def height(t): return 3.814-1.264*t+.612*t*t
            profile=[(s*u*1.312,height(u)+h) for u,h in [(a,0),(a,.107),(b,.107),(b,0)]]
            slice_yz(p,profile,-2.244,2.244,SLATE)
        p.beam(0,3.137,1.284*s,4.55,.154,.158,RED,.012)
        if not p.far:
            for j in range(15):
                x=(j-7)*.298
                tube(p,(x,3.153,s*1.228),(x,3.153,s*1.391),.078,BRASS)
    tube(p,(-2.323,3.932,0),(2.323,3.932,0),.119,SLATE)
    for s in [-1,1]:
        tube(p,(s*2.22,3.93,0),(s*2.5,4.25,0),.11,BRASS,7,.042)
    if not p.far:
        bend(p,[(1.87,3.14,1.285),(1.87,2.72,1.285),(1.87,2.31,.145),
                (1.87,.198,.145),(1.87,.061,.427)],.051)
        p.beam(1.87,.008,.45,.371,.016,.449,IRON)
        for i in range(7): p.beam(1.87,.023,.271+i*.061,.32,.015,.026,BRASS)


@model
def Span(p):
    # Both ends coincide with the beam at local x=+/-1.87.
    n=6 if p.far else 16
    for j in range(2):
        points=[(-1.87+3.74*i/n,2.67-.07*j-(.39+.095*j)*sin(i*pi/n),.006+.091*j) for i in range(n+1)]
        bend(p,points,.019 if p.far else .016,IRON)
    for x in [-1.87,1.87]:
        p.drum(x,2.54,0,.122,.122,.17,BRASS)
    if not p.far:
        for x in [-1.09,1.09]:
            y=2.67-.39*cos(x*pi/3.74)
            tube(p,(x,y,0),(x,y-.162,0),.018)
            p.drum(x,y-.452,0,.089,.163,.173,RED,10)
            p.drum(x,y-.279,0,.163,.081,.125,BRASS,10)


@model
def TideStep(p):
    for j in range(4):
        z=.219+.362*j
        p.taper(0,-.732,z,2.41,.369,2.41,.356,.747-.149*j,STONE,.015)
    for s in [-1,1]:
        for j in [0,3]:
            p.drum(1.053*s,-.75,.219+.362*j,.079,.062,1.52-.149*j,RED)
        tube(p,(1.053*s,.762,.219),(1.053*s,.315,1.305),.058,BRASS)
