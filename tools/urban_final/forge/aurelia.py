@model
def Fanlight(p):
    # Folded bronze porte-cochere, routed back to two stepped granite shoes.
    # The underside has two visible concentric fascias and a ribbed soffit.
    n = 8 if p.far else 16
    def arc(r,d):
        return [(r*cos(t*pi/n),.11+d*sin(t*pi/n)) for t in range(n+1)]
    course(p,arc(3.54,2.46)+[(-3.54,-.09),(3.54,-.09)],.0,.237,SLATE,.021)
    course(p,arc(3.62,2.56)+arc(3.33,2.31)[::-1],.207,.19,BRASS)
    for s in [-1,1]:
        slice_yz(p,[(-.14,-.57),(.27,-.57),(.51,-.21),(1.05,-.05),(1.17,.08),(-.14,.08)],
                 s*2.35,s*2.77,STONE,.019,.77)
        if not p.far:
            p.beam(s*2.56,.93,.12,.47,1.51,.34,STONE,.017)
            p.beam(s*2.56,1.53,.283,.64,.19,.33,BRASS,.019)
            slice_yz(p,[(.29,1.49),(1.76,.28),(1.82,.329),(.32,1.61)],
                     s*2.517,s*2.603,IRON)
    if p.far:
        return
    course(p,arc(3.37,2.36)+arc(3.28,2.27)[::-1],-.134,.161,BRASS)
    for i in range(1,12):
        a=pi*i/12
        x,z=3.36*cos(a),2.36*sin(a)
        dx,dz=.046*sin(a),-.046*cos(a)
        course(p,[(-dx,.04-dz),(x-dx,z+.12-dz),(x+dx,z+.12+dz),
                  (dx,.04+dz)],-.117,.125,BRASS)
    for i in range(-3,4):
        h=1.066-.21*abs(i)
        x=i*.36
        p.prism([(x-.161,.28),(x+.161,.28),(x+.161,.28+h),
                 (x,.41+h),(x-.161,.28+h)],2.44,2.585,BRASS,.011)


@model
def ArcadeShoe(p):
    # Chamfered cheeks around the rain leader. A double return on either
    # side of the gallery leaves the entire centre and cross-aisle open.
    path=[(-.45,-.12),(.45,-.12),(.45,.33),(.28,.56),(-.28,.56),(-.45,.33)]
    course(p,path,0,.26,SLATE,.018)
    course(p,[(x*.76,z*.8) for x,z in path],.249,3.51,STONE,.02)
    course(p,path,3.74,.28,IRON,.012)
    if p.far:
        return
    for s in (-1,1):
        p.beam(.182*s,2.004,.468,.044,3.44,.078,BRASS,.011)
        p.beam(.244*s,2.004,.408,.044,3.44,.088,SLATE)
    for i in range(3):
        y=3.19+.181*i
        course(p,[(x*(.78+.07*i),z) for x,z in path],y,.052,IRON)
    p.beam(0,1.922,.448,.194,2.52,.039,SLATE)
    for s in (-1,1):
        p.beam(0,1.922+s*1.28,.471,.248,.06,.079,BRASS,.011)
