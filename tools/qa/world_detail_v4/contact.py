# Physical gutter and dropped return. Z=0 is the seam on the paving side.
def gutter(p,dropped=False):
    n=3 if p.far else 6
    for j in range(n):
        z=-1.5+(j+.5)*3/n
        d=3/n-.006
        a=.015 if dropped else .117-.003*(j%3)
        b=.016 if dropped else .114-.004*((j+1)%3)
        if j==0 and not dropped:
            a=.019
        if j==n-1 and not dropped:
            b=.019
        slice_yz(p,[(z-d*.5,-.032),(z+d*.5,-.032),(z+d*.5,b),(z-d*.5,a)],-.132,.132,STONE,.012)
        if not p.far:
            for i in [0,1]:
                p.taper(-.382-i*.5,-.021,z,.496,d,.486,d-.012,.038+.001*((i+j)%3),CEMENT,.006)
    if not p.far:
        for i in range(2):
            p.beam(.33,.009,-.31+i*.62,.312,.015,.045,IRON)
        for i in range(9):
            p.beam(.33,.009,i*.066-.264,.296,.023,.037,IRON,.006)


@model
def Drop(p):
    gutter(p,True)


@model
def Curb(p):
    gutter(p)


@model
def Heater(p):
    # open rail hung from its two rear uprights. Local origin is the host desk.
    p.beam(0,2.037,-.294,1.831,.049,.371,BRICK,.012)
    for s in [-1,1]:
        x=s*.795
        tube(p,(x,.845,-.424),(x,2.121,-.424),.032)
        tube(p,(x,1.829,-.424),(x,2.02,-.127),.021)
        p.drum(x,.818,-.424,.061,.061,.057,BRASS)
        p.drum(x,2.063,-.424,.048,.048,.083,BRASS)
    p.beam(0,2.021,-.099,1.857,.087,.032,BRASS,.008)
    tube(p,(-.783,1.929,-.27),(.783,1.929,-.27),.019)
    if p.far: return
    for j in range(4):
        x=(j-1.5)*.215
        hoop(p,x,1.887,-.27,.061,.044,.019,BRASS,9)
        p.drum(x,1.611-.047*(j%2),-.27,.064,.043,.234+.047*(j%2),IRON,8)
        p.drum(x,1.57-.047*(j%2),-.27,.075,.067,.055,BRASS)
    for i in range(5):
        x=-.539+.212*i
        p.drum(x,2.063,-.26,.086,.082,.195+.05*(i%2),STONE if i%2 else LIME,10)
        p.drum(x,2.258+.05*(i%2),-.26,.089,.089,.028,IRON,10)


@model
def Thaw(p):
    # Angular aggregate between the edge of the snow and the course joint.
    for j in range(3):
        for i in range(6):
            t=i*3.715+j*8.71
            x=.12*sin(t)+.21*(j-1)
            z=.21*(i-2.5)+.069*cos(t)
            p.drum(x,-.012,z,.028+.023*abs(cos(t)),.016,.025+.012*abs(sin(t)),[STONE,LIME,SLATE][j],5)
    if not p.far:
        for x,z in [(-.15,.25),(.21,-.32)]:
            tube(p,(x,.014,z),(x+.159,.027,z+.174),.009,BRICK,5,.005)
            tube(p,(x+.061,.017,z+.069),(x+.049,.018,z+.17),.006,BRICK,5,.004)
