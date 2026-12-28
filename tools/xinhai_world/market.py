"""Replace the three existing merchandised bays. Nothing structural is exported."""
from math import pi, sin, cos, tau
from forms import (Model, V, rx, ry, rz, TINT, LIT, LINEN, GLAZE, CHINA, SILK, BRASS,
                   BRONZE, DARK, WOOD, LOTUS_GILT, IRON, IVORY, BRUSHED, INK)
from tea import pot, INK_WASH, CELADON

WARP = (LINEN+TINT,'fff4e4')
ECRU = (LINEN,'fff3c9')
CORD = (LINEN,'402920')
LIGHT = (LIT+SILK,'ffe1b5')
MILK = (LIT+GLAZE,'ffdfa5')


def sale(m):
    # 2.19 m is also the height of the highest stepped plinth below.
    # Full return at the back. No solid block behind the teapots.
    m.box((0,0,.019),(3.92,.424,.038),WOOD,.007,wear=.63)
    m.receiver(35,5)
    m.box((0,-.211,.014),(3.9,.012,.018),BRASS)
    for k in (-1,0,1):
        # Same design as the garden pot. Differences in lid, tint and handle
        # remain readable from the pavement, even in the lowest profile.
        china = Model('stock', 'mobile_far' if m.far else 'pc' if m.pc else 'mobile')
        pot(china,display=True)
        offset = len(m.v)
        rot = rz(.35*k)
        centre = V((k,-.034,.038))
        m.v.extend(centre+rot @ p for p in china.v)
        palette = [
            ((CHINA,'fffde8'),IVORY), (INK_WASH,CELADON),
            ((CHINA,'eab895'),(GLAZE,'9b3f2c'))][k+1]
        for ids,(mat,uv,wear,smooth) in zip(china.f,china.data):
            if mat==INK_WASH:
                mat = palette[0]
            elif mat==CELADON:
                mat = palette[1]
            m.face([i+offset for i in ids],mat,uv,wear,smooth)
        if not m.far:
            m.box((k,-.212,.011),(.216,.019,.051),BRONZE,.004)
            m.box((k,-.223,.011),(.178,.041,.006),LOTUS_GILT,rot=rx(pi/2),chart=True)
    if m.pc:
        for s in (-1,1):
            m.box((s*1.924,0,.044),(.068,.421,.052),DARK,.005)
            m.box((s*1.924,-.209,.043),(.075,.022,.061),BRONZE,.005)


def applique(m,a,b,c,d,mat,uv):
    ids = m.verts([a,b,c,d])
    m.face(ids,mat,uv)
    shift = V((0,-.001,.001))
    m.face(m.verts(q+shift for q in (d,c,b,a)),mat,uv[::-1])


def valance(m):
    # Canvas tension is greatest at the rails and lowest at mid-span. Keep a
    # folded edge and a real curved silhouette on the two-sided fabric.
    n = m.lod(6,12,3)
    rows = m.lod(4,6,1)
    for strip in range(6):
        fabric = ECRU if strip%2==0 else WARP
        def p(i,j):
            u = i/n
            v = j/rows
            x = (strip-3+u)*.662
            y = .552-v*1.108
            z = .179-.353*v-sin(pi*v)*(.033+.048*sin(pi*u))
            return V((x,y,z))
        for i in range(n):
            for j in range(rows):
                a,b = p(i,j),p(i+1,j)
                c,d = p(i+1,j+1),p(i,j+1)
                applique(m,a,b,c,d,fabric,[(q.x*2.2,q.y*2.2) for q in (a,b,c,d)])
            a,b = p(i,rows),p(i+1,rows)
            def hem(k):
                return p(k,rows)+V((0,-.021,-.117-.088*sin(pi*k/n)))
            c,d = hem(i+1),hem(i)
            applique(m,a,b,c,d,fabric,[(q.x*2.2,q.z*2.2) for q in (a,b,c,d)])
            if not m.far:
                c2,d2 = c+V((0,-.002,.025)),d+V((0,-.002,.025))
                m.quad([d,c,c2,d2],(LINEN,'c99b51'))
        if not m.far:
            m.pipe([p(0,j) for j in range(rows+1)],.006,BRONZE,4)
            if m.pc:
                x = (strip-2.5)*.662
                m.box((x,-.581,-.268),(.112,.112,.01),LOTUS_GILT,rot=rx(pi/2),chart=True)
    m.cyl((0,-.553,-.18),.021,3.994,BRONZE,m.lod(8,12,4),ry(pi/2))
    m.cyl((0,.553,.174),.028,3.994,WOOD,m.lod(8,12,4),ry(pi/2))
    for s in (-1,1):
        x = s*1.958
        m.rod((x,.552,.049),(x,-.565,-.198),.034,.032,WOOD,.003)
        if not m.far:
            m.rod((x,.549,-.283),(x,-.43,-.179),.028,.022,BRONZE)
            m.cyl((s*1.992,-.557,-.179),.039,.059,BRASS,10,ry(pi/2),bevel=.005)


def canopy_lights(m):
    # Silk and opal lanterns alternate on the original six hook centres.
    n = m.lod(10,16,6)
    m.box((.085,.212,.005),(3.367,.044,.058),DARK,.005)
    for k in range(6):
        x = 1.61-k*.61
        h = .241+.36*abs(sin(k*3.83+.78))
        m.box((x,.112,-.01),(.041,.256,.036),BRONZE)
        if m.far:
            m.box((x,0,-h*.5),(.023,.022,h),CORD)
            m.lathe((x,0,-h),[(-.211,.044),(-.169,.106),(-.054,.107),(0,.057)],MILK,n)
            continue
        m.cyl((x,0,-h*.5),.009,h,CORD,6)
        m.lathe((x,0,-h),[(-.217,.052),(-.196,.089),(-.151,.109),(-.079,.107),
                          (-.042,.094),(-.022,.057)],LIGHT if k%2 else MILK,n,wrap=1)
        for z in (-.221,-.016):
            m.cyl((x,0,-h+z),.074,.032,BRONZE,n,bevel=.005 if m.pc else 0.)
        m.cyl((x,0,-h-.263),.016,.061,WARP,6)
        if m.pc:
            for i in range(6):
                u = V((cos(tau*i/6),sin(tau*i/6),0))
                m.pipe([V((x,0,-h-z))+u*r for z,r in ((.021,.061),(.063,.107),(.151,.111),(.22,.061))],
                       .004,WOOD,4)


def build(profile):
    for name,fn in [('TeaShelf',sale),('ScallopedShade',valance),('MarketLights',canopy_lights)]:
        m = Model(name,profile)
        fn(m)
        m.bake(reach=.1)
