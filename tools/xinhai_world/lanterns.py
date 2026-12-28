"""Paper on bent ribs, open wooden lanterns and knotted silk pendants."""
from math import pi, cos, sin, tau

from forms import (Model,V,BRASS,BRONZE,DARK,IRON,WOOD,GLAZE,SILK,LINEN,CAST,
                   LACQUER,LOTUS_GILT,INK,LIT,TINT,CHINA,STONE,JADE,PAINT,rx,rz)

GOLD_THREAD = (CAST,'eca849')
CORD = (LINEN,'cd3222')
JADE_BEAD = (GLAZE,'4d9785')


def shade(m, z, scale, ceramic=False):
    # The ridge line runs over the gores. The silk seam hides beneath a stay.
    curve = [(-.264,.116),(-.236,.171),(-.191,.203),(-.103,.233),(0,.241),
             (.103,.233),(.191,.203),(.236,.171),(.264,.116)]
    if m.far:
        curve = [curve[i] for i in (0,2,4,6,8)]
    def p(a,h,r):
        return (r*scale*cos(a),r*scale*sin(a),z+h*scale)
    paper = (LIT+TINT+(CHINA if ceramic else SILK),'fff6de' if ceramic else 'fff2e2')
    m.lathe((0,0,z),[(h*scale,r*scale) for h,r in curve],paper,
            m.lod(24,36,12),wrap=3,cap=False,flute=6,relief=.021)
    if not m.far:
        for i in range(6):
            angle = pi*.5+tau*i/6
            m.pipe([p(angle,h,r*1.021) for h,r in curve],.0041*scale,
                   GOLD_THREAD if ceramic else DARK,n=m.lod(4,6,4),cap=False)
        for h,r in (curve[1],curve[-2]):
            m.ring((0,0,z+h*scale),r*scale,.0062*scale,BRASS,n=m.lod(24,36,8),sides=4)
    for sign in (-1,1):
        top = z+sign*.273*scale
        m.cyl((0,0,top),.143*scale,.052*scale,DARK,m.lod(16,24,8),bevel=.006*scale,wear=.58)
        if not m.far:
            m.cyl((0,0,top+.007*sign*scale),.145*scale,.009*scale,BRASS,m.lod(16,24,8),wear=.67)
            if m.pc:
                for j in range(12):
                    a = tau*j/12
                    m.cyl(p(a,sign*.262,.1422),.006*scale,.007*scale,BRASS,7,rz(a+pi*.5)@rx(pi*.5))


def plum(m):
    # Footprint 0.49 m, the original island tops are 1.3 m deep.
    n = m.lod(16,24,8)
    m.lathe((0,0,0),[(0,.15),(.021,.155),(.05,.122),(.062,.081),(.103,.068),(.132,.119)],DARK,n)
    m.cyl((0,0,.052),.126,.012,BRASS,n,wear=.9)
    if not m.far:
        m.cyl((0,0,.018),.158,.011,BRONZE,n)
        m.cyl((0,0,.091),.078,.035,JADE_BEAD,n)
        m.cyl((0,0,.109),.081,.008,BRASS,n)
    shade(m,.419,1.)
    m.lathe((0,0,0),[(.711,.105),(.735,.082),(.75,.041),(.765,.034)],BRONZE,n)
    if not m.far:
        m.lathe((0,0,0),[(.755,.013),(.773,.028),(.798,.019),(.809,.006)],JADE_BEAD,n)


def orchid(m):
    n = m.lod(12,24,6)
    m.lathe((0,0,0),[(0,.159),(.034,.166),(.071,.113),(.101,.107),(.135,.22)],DARK,n)
    m.cyl((0,0,.127),.222,.032,BRONZE,n,wear=.63)
    m.lathe((0,0,0),[(.145,.217),(.616,.217)],(LIT+TINT+CHINA,'ffe8bb'),6,wrap=3,cap=False)
    for i in range(6):
        a = pi*.5+tau*i/6
        at = V((.218*cos(a),.218*sin(a),.38))
        m.box(at,(.025,.032,.483),DARK,0.,rz(a))
        if m.far:
            continue
        for s in (-1,1):
            m.cyl(at+V((0,0,s*.203)),.024,.027,BRASS,7)
            for sign in (-1,1):
                b = a+sign*pi*2/3
                m.rod(at+V((0,0,.161*s)),at+V((.066*cos(b),.066*sin(b),s*.228)),.014,.016,WOOD)
    m.lathe((0,0,0),[(.612,.227),(.64,.227),(.659,.165),(.674,.133),(.72,.075)],DARK,n)
    if not m.far:
        for z,r in [(.062,.139),(.146,.226),(.618,.232),(.67,.151),(.721,.079)]:
            m.cyl((0,0,z),r,.013,BRASS,n,wear=.62)
    m.lathe((0,0,0),[(.715,.043),(.755,.037),(.768,.017)],JADE_BEAD,n)
    if not m.far:
        m.ring((0,0,.778),.035,.0065,BRONZE,n,rx(pi*.5))


def pendant(m):
    # Origin at the cord knot. Positive local Z goes up to the support.
    shade(m,-.408,1.17)
    n = m.lod(12,20,6)
    m.cyl((0,0,-.03),.089,.073,BRONZE,n,bevel=.012)
    m.lathe((0,0,0),[(-.838,.026),(-.799,.064),(-.754,.103)],BRONZE,n)
    m.lathe((0,0,0),[(-1.154,.068),(-.97,.043),(-.932,.022),(-.899,.026),(-.811,.011)],CORD,n,
            flute=6,relief=.16)
    if m.far:
        return
    for z,r in [(-.86,.04),(-.89,.029),(-.94,.033)]:
        m.cyl((0,0,z),r,.017,BRASS,n)
    m.lathe((0,0,0),[(-.886,.021),(-.871,.04),(-.844,.039),(-.828,.023)],JADE_BEAD,n)
    for i in range(m.lod(7,12,3)):
        a = tau*i/m.lod(7,12,3)
        m.pipe([(r*cos(a),r*sin(a),z) for r,z in [(.026,-.93),(.057,-1.04),(.073,-1.14-.013*sin(a*3))]],
               .006,GOLD_THREAD if i%3==0 else CORD,4)


def build(profile):
    for name,create in [('PlumLamp',plum),('PorcelainLamp',orchid),('Pendant',pendant)]:
        m = Model(name,profile)
        create(m)
        m.bake()
