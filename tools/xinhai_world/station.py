"""Paired station clocks and carved lantern shoes on the line's original piers."""
from math import pi, sin, cos, tau
from forms import (Model, rx, ry, rz, V, Z, BRUSHED, CAST, PAINT, GLAZE, STONE,
                   DIAL, LIT, TINT, IRON, BRONZE, BRASS, INK, LOTUS_GILT, IVORY)

ENAMEL = (PAINT+TINT,'f7f6f6')
EARTH = (STONE,'968b77')
GLOW = (GLAZE+LIT,'ffdda0')
BLACK = (PAINT,'102632')
CRIMSON = (PAINT,'b62c22')
FRONT = rx(pi/2)


def clock(m):
    n = m.lod(40,72,16)
    # Rear shell, rolled edge and an enamel dial recessed behind the rim.
    m.lathe((0,0,0),[(-.124,.76),(-.095,.879),(-.054,.93),(.065,.93),
                     (.094,.907)],ENAMEL,n,FRONT,wear=.23)
    m.cyl((0,-.096,0),.863,.022,(DIAL+LIT,'f7efdf'),n,FRONT,clock=True)
    m.ring((0,-.105,0),.881,.045,BRASS,n,FRONT,m.lod(6,9,4),wear=.52)
    m.cyl((0,.127,0),.71,.032,IRON,n,FRONT,bevel=.012)
    if not m.far:
        m.ring((0,.067,0),.919,.027,BRONZE,n,FRONT,5)
        m.ring((0,-.128,0),.836,.009,INK,n,FRONT,4)
        for j in range(12):
            a = tau*j/12
            m.box((.718*sin(a),-.116,.718*cos(a)),(.029,.019,.127),
                  BLACK,rot=ry(a))
            if m.pc or j%3==0:
                m.cyl((.884*sin(a),-.151,.884*cos(a)),.016,.012,BRONZE,8,FRONT)
    # The two superposed hands have separate pivots and counterweights.
    for index,(a,length,w) in enumerate([((10.+37/60)*tau/12,.461,.081),(37*tau/60,.687,.047)]):
        rot = ry(a)
        offset = V((0,-.136-index*.025,0))
        m.box(offset+rot @ Z*((length-.103)*.5),(w,.022,length+.103),
              BLACK,.006,rot)
        if not m.far:
            m.box(offset+rot @ Z*(length*.55)+V((0,-.012,0)),
                  (w*.34,.005,length*.65),BRASS,0.,rot)
    m.cyl((0,-.153,0),.077,.092,CRIMSON,16,FRONT,bevel=.013)
    if not m.far:
        m.cyl((0,-.204,0),.046,.015,BRASS,12,FRONT,bevel=.004)
        m.box((0,.147,0),(.524,.524,.01),LOTUS_GILT,rot=rx(-pi/2),chart=True)
    # Suspension yoke terminates inside the original lower guide beam.
    for s in (-1,1):
        m.box((s*.24,.009,.928),(.075,.126,.253),BRONZE,.008)
    m.box((0,0,1.046),(.696,.177,.091),ENAMEL,.009)
    for s in (-1,1):
        m.rod((s*.252,0,1.054),(s*.984,0,2.365),.086,.093,ENAMEL,.007)
        m.box((s*.984,0,2.344),(.302,.276,.097),BRONZE,.008)
        if not m.far:
            m.box((s*.251,-.098,1.046),(.09,.039,.09),BRASS,.006,ry(pi/4))


def pier(m):
    # The square 28 cm core is structural. The octagonal light chamber
    # surrounding it is wider than the core's diagonal at every height.
    n = m.lod(16,32,8)
    m.lathe((0,0,0),[(-.09,.31),(.041,.31),(.14,.292),(.166,.271),
                     (.641,.247),(.695,.278),(.761,.278)],EARTH,8,phase=pi/8)
    m.cyl((0,0,.756),.281,.088,BRONZE,n,bevel=.012,wear=.74)
    m.lathe((0,0,0),[(.795,.32),(.852,.329),(.918,.314),(1.016,.237),
                     (1.206,.226),(1.251,.272)],ENAMEL,n)
    m.cyl((0,0,.869),.333,.039,BRASS,n,wear=.64)
    m.cyl((0,0,1.253),.279,.073,INK,n,bevel=.011)
    m.cyl((0,0,1.29),.304,.038,BRONZE,n,bevel=.008)
    # Facets are flat along the paper panels. Posts sit in front of seams.
    m.lathe((0,0,0),[(1.296,.246),(1.385,.289),(1.968,.289),(2.067,.246)],
            GLOW,8,phase=pi/8)
    m.lathe((0,0,0),[(2.046,.27),(2.081,.324),(2.132,.324),(2.213,.231),
                     (2.355,.219),(2.412,.247),(2.468,.246)],ENAMEL,n)
    m.cyl((0,0,2.081),.328,.036,BRASS,n)
    for i in range(8):
        a = tau*(i+.5)/8
        u = V((cos(a),sin(a),0))
        if m.far:
            m.rod(u*.284+Z*1.285,u*.284+Z*2.058,.035,.035,INK)
            continue
        m.pipe([u*r+Z*z for z,r in ((1.289,.262),(1.385,.298),(1.968,.298),(2.061,.262))],
               .021,INK,6,wear=.31)
        a -= pi/8
        rot = rz(a+pi*.5) @ rx(pi/2)
        u = V((cos(a),sin(a),0))
        m.box(.272*u+Z*1.67,(.122,.122,.013),LOTUS_GILT,0.,rot,chart=True)
        m.box(.257*u+Z*.429,(.151,.312,.021),ENAMEL,.006,rot,wear=.27)
        m.box(.27*u+Z*.43,(.092,.092,.012),BRONZE,0.,rot @ rz(pi/4),wear=.56)
        if m.pc:
            for j in (-1,1):
                m.cyl(.269*u+Z*(.43+j*.108),.015,.017,BRASS,8,rot,bevel=.003)
            for h in (1.512,1.835):
                m.box(u*.268+Z*h,(.207,.017,.012),BRONZE,0.,rot)
    if not m.far:
        for z,r in ((.178,.27),(.639,.252),(1.053,.24),(1.194,.242),
                    (1.39,.297),(1.977,.297),(2.349,.232)):
            m.cyl((0,0,z),r,.023,BRASS if z>1.0 else BRONZE,8,rot=rz(pi/8),wear=.41)


def screen(m):
    for i in range(5):
        x = (i-2)*1.43
        m.box((x,-.043,0),(.115,.164,3.07),ENAMEL,.014,wear=.32)
        if not m.far:
            m.box((x,-.128,0),(.066,.01,2.98),BLACK,.003)
            for z in (-1.304,1.304):
                m.box((x,-.011,z),(.145,.21,.243),BRONZE,.011,wear=.44)
                m.cyl((x,-.124,z),.027,.038,BRASS,8,FRONT,bevel=.004)
            for s in (-1,1):
                if (i==0 and s<0) or (i==4 and s>0):
                    continue
                m.box((x+s*.053,-.017,-.963),(.202,.133,.785),ENAMEL,.008)
                m.rod((x,-.017,1.39),(x+s*.365,-.017,1.02),.041,.051,BRONZE)
                if m.pc:
                    for h in (-.793,-1.116):
                        m.cyl((x+s*.11,-.103,h),.028,.057,BRASS,8,FRONT,bevel=.004)
    for s in (-1,1):
        m.box((0,.031,s*1.401),(5.98,.126,.118),INK,.011)
    m.cyl((0,-.118,-.39),.048,5.917,BRASS,m.lod(12,16,6),ry(pi/2),wear=.91)
    m.box((0,-.129,-.189),(5.8,.079,.062),GLOW,.008)
    if not m.far:
        for i in range(4):
            x = (i-1.5)*1.43
            for h in (-1.244,-.555):
                m.box((x,-.039,h),(1.31,.026,.058),BRONZE,.008)
            m.box((x,-.044,-.907),(.29,.29,.021),LOTUS_GILT,rot=FRONT,chart=True)


def glazing(m):
    # Only one physical interface is drawn. The two sides share a dielectric.
    for i in range(1 if m.far else 4):
        x = 0 if m.far else (i-1.5)*1.43
        h = 2.852 if m.far else .707
        m.quad([(x-h,.025,-1.389),(x+h,.025,-1.389),(x+h,.025,1.389),(x-h,.025,1.389)],
               IVORY,chart=True)


def build(profile):
    for name,fn in [('StationClock',clock),('LanternPier',pier),
                    ('Windbreak',screen),('SafetyGlass',glazing)]:
        m = Model(name,profile)
        fn(m)
        m.bake(reach=.14)
