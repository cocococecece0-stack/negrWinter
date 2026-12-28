"""Working-scale display models for the workshops. Individual moving quest
machines are separate children in the game and are deliberately left alone.
"""
from math import sin, cos, pi, tau
from forms import (Model,V,X,Y,Z,I,rx,ry,rz,CHERRY,STONE,BRUSHED,GLAZE,LOTUS_GILT,
                   LACQUER,BRASS,BRONZE,STEEL,IRON,JADE,DARK,WOOD,INK,PAINT,OPTIC,TINT,
                   HIDE,CAST)

ENAMEL = (TINT+PAINT,'fcfcff')
NICKEL = (BRUSHED,'e1d4b1')
COPPER = (BRUSHED,'ffab72')
BLACK = (HIDE,'33241d')


def press(m):
    n = m.lod(12,20,6)
    m.box((0,0,.031),(.68,.603,.062),DARK,.011,wear=.73)
    m.box((0,0,.086),(.648,.567,.061),ENAMEL,.013,wear=.83)
    m.box((0,0,.136),(.399,.423,.041),IRON,.007,wear=.7)
    m.box((0,0,.267),(.368,.355,.05),STEEL,.006,wear=.96)
    m.box((0,0,.31),(.306,.279,.04),ENAMEL,.008,wear=.7)
    m.box((0,0,.591),(.647,.184,.101),ENAMEL,.016,wear=.92)
    for s in (-1,1):
        x = .264*s
        m.cyl((x,0,.363),.034,.495,NICKEL,n)
        m.cyl((x,0,.594),.071,.127,ENAMEL,n,bevel=.012,wear=.75)
        m.cyl((x,0,.158),.054,.093,ENAMEL,n,bevel=.008,wear=.68)
        if m.far:
            continue
        m.cyl((x,0,.663),.041,.029,BRONZE,6)
        m.cyl((x,0,.68),.019,.009,STEEL,9)
        m.cyl((x,0,.201),.056,.017,BRASS,10,wear=.56)
        m.cyl((x,0,.53),.047,.041,BRASS,10)
        m.cyl((x,0,.305),.043,.07,BRONZE,10)
        m.box((.207*s,0,.304),(.112,.053,.042),ENAMEL)
        for end in (-1,1):
            m.rod((x,end*.161,.115),(x,end*.017,.209),.036,.023,ENAMEL)
            m.cyl((x,.226*end,.119),.034,.009,IRON,8)
            m.cyl((x,.226*end,.131),.024,.021,BRASS,6)
        m.box((0,s*.093,.594),(.345,.009,.057),BRASS)
        m.box((0,s*.099,.594),(.305,.006,.04),INK)
        m.box((0,s*.103,.594),(.11,.032,.003),LOTUS_GILT,0.,rx(-s*pi/2),chart=True)
        for end in (-1,1):
            m.cyl((end*.14,s*.104,.594),.009,.007,BRASS,8,rx(pi/2))
    m.cyl((0,0,.55),.043,.456,IRON,n)
    m.lathe((0,0,0),[(.329,.091),(.35,.09),(.369,.057),(.391,.055)],BRONZE,n)
    m.cyl((0,0,.594),.078,.156,BRONZE,n,bevel=.009,wear=.6)
    if not m.far:
        # A continuous helix cut only over the exposed portions of the ram.
        for start,turns in [(.388,6),(.672,3)]:
            divs = m.lod(10,16,5)
            k = turns*divs
            m.pipe([(.043*cos(tau*i/divs),.043*sin(tau*i/divs),start+.022*i/divs)
                    for i in range(k+1)],.008,STEEL,m.lod(4,5,3),wear=.84)
        m.box((0,-.028,.162),(.337,.32,.011),WOOD,.002)
        m.box((0,-.028,.171),(.265,.265,.009),LOTUS_GILT,chart=True)
    m.cyl((0,0,.77),.063,.085,ENAMEL,n,bevel=.009)
    m.cyl((0,0,.816),.045,.018,BRASS,n)
    axis = rz(.23) @ ry(pi/2)
    m.cyl((0,0,.772),.017,.534,BRASS,n,axis)
    for sign in (-1,1):
        tip = V((0,0,.772))+axis @ (Z*sign*.23)
        m.cyl(tip,.034,.131,DARK,n,axis,bevel=.008,wear=1.)
        if not m.far:
            for d in (-.051,.051):
                m.cyl(tip+axis @ (Z*d),.036,.012,BRASS,n,axis,wear=.9)


def telescope(m):
    n = m.lod(14,24,8)
    # Sliding timber legs with bronze clamps. Keep the lens at a real angle
    # to the player and clear the model at the adjacent 1 m pitch.
    for i in range(3):
        d = V((cos(tau*i/3+.45),sin(tau*i/3+.45),0))
        foot = d*.286+Z*.024
        hip = d*.081+Z*.501
        m.rod(foot,hip,.048,.052,WOOD)
        m.cyl(foot,.04,.048,IRON,8)
        if m.far: continue
        cross = Z.cross(d)
        for sign in (-1,1):
            shift = cross*sign*.032
            m.rod(foot.lerp(hip,.43)+shift,hip+shift,.017,.057,DARK)
        for at in (.14,.46,.81):
            m.rod(foot.lerp(hip,at),foot.lerp(hip,at+.053),.094,.077,BRASS,wear=.81)
        m.rod(d*.184+Z*.248,d*.012+Z*.248,.023,.022,BRONZE)
    m.lathe((0,0,0),[(.463,.137),(.498,.145),(.52,.096),(.54,.083)],ENAMEL,n)
    m.cyl((0,0,.538),.102,.026,BRASS,n)
    m.box((0,0,.548),(.328,.1,.052),BRONZE,.009)
    origin = V((0,0,.685))
    for s in (-1,1):
        m.rod((s*.14,0,.546),(s*.14,0,.685),.051,.07,BRONZE)
        m.cyl(origin+X*s*.154,.059,.078,ENAMEL,n,ry(pi/2))
        if not m.far:
            m.cyl(origin+X*s*.201,.04,.021,BRASS,n,ry(pi/2))
            m.cyl(origin+X*s*.222,.02,.031,IRON,8,ry(pi/2))
            m.pipe([origin+X*s*.205,origin+X*s*.25-Y*.08-Z*.044],.009,BRASS)
    axis = rx(1.25)
    def at(d):
        return origin+axis @ (Z*d)
    # Recessed blackened cell around a faint blue, convex, backed lens.
    m.lathe(origin,[(-.332,.054),(-.245,.061),(-.188,.102),(.213,.111),(.238,.128),(.343,.142)],ENAMEL,n,axis)
    m.cyl(at(.342),.157,.091,BRONZE,n,axis,bevel=.009,wear=.87)
    m.cyl(at(.387),.139,.016,INK,n,axis)
    m.lathe(origin,[(.395,.127),(.405,.117),(.418,.062),(.42,.014)],(OPTIC+GLAZE,'165c78'),n,axis)
    m.cyl(at(-.34),.045,.114,IRON,n,axis)
    m.cyl(at(-.397),.052,.043,BLACK,n,axis)
    if m.far: return
    for z,r,w,mat in [(-.381,.051,.013,BRASS),(-.319,.067,.021,BRASS),
                      (-.19,.11,.015,BRASS),(-.149,.112,.008,BRASS),
                      (-.068,.119,.037,BRONZE),(.068,.12,.037,BRONZE),
                      (.19,.12,.019,BRASS),(.259,.136,.019,BRASS),(.37,.16,.018,BRASS)]:
        m.cyl(at(z),r,w,mat,n,axis,wear=.69)
    m.ring(at(.396),.126,.007,BRASS,n,axis,sides=5)
    # Finder scope and its two clamps, with a knurled focussing wheel.
    up = axis @ Y
    for d in (-.167,-.046):
        m.rod(at(d)+up*.093,at(d)+up*.166,.025,.023,BRONZE)
    m.cyl(at(-.111)+up*.169,.025,.231,BRASS,10,axis)
    m.cyl(at(.008)+up*.169,.036,.046,IRON,10,axis)
    m.cyl(at(-.231)+up*.169,.03,.039,INK,10,axis)
    m.cyl(at(-.268)+X*.067,.039,.043,BRONZE,12,ry(pi/2))
    if m.pc:
        for i in range(16):
            m.cyl(at(-.267)+V((.067,.039*cos(i*pi/8),.039*sin(i*pi/8))),.0038,.042,BRASS,5,ry(pi/2))


def impeller(m):
    n = m.lod(20,36,10)
    m.lathe((0,0,0),[(0,.305),(.025,.327),(.071,.327),(.093,.297),(.12,.281)],ENAMEL,n)
    m.cyl((0,0,.111),.274,.042,IRON,n)
    m.lathe((0,0,0),[(.129,.158),(.173,.153),(.213,.103),(.31,.083)],ENAMEL,n)
    m.cyl((0,0,.399),.066,.397,STEEL,n)
    m.cyl((0,0,.363),.097,.071,BRONZE,n)
    if not m.far:
        m.ring((0,0,.083),.307,.011,BRASS,n,sides=5)
        m.cyl((0,0,.187),.145,.015,COPPER,n)
        for i in range(10):
            x,y = .232*cos(i*tau/10),.232*sin(i*tau/10)
            m.cyl((x,y,.144),.021,.028,BRASS,6)
    # Twisted blades with finite trailing edges. They leave real gaps
    # between the impeller and the partial shroud.
    count = m.lod(4,7,2)
    for i in range(8):
        strips = []
        for j in range(count+1):
            t = j/count
            a = tau*i/8+.52*t*t
            d = V((cos(a),sin(a),0))
            b = Z.cross(d)
            c = d*(.072+.232*t)+Z*(.424+.024*sin(pi*t))
            chord = (b*(.021+.064*t)+Z*(.048-.022*t))
            normal = d.cross(chord).normalized()*.009
            strips.append(m.verts([c-chord-normal,c+chord-normal,
                                    c+chord+normal,c-chord+normal]))
        for lo,hi in zip(strips,strips[1:]):
            for j in range(4):
                k = (j+1)%4
                m.face([lo[j],lo[k],hi[k],hi[j]],COPPER if j%2==0 else BRASS,
                       wear=.77 if j==1 else 0.,smooth=True)
        m.face(strips[0][::-1],BRONZE)
        m.face(strips[-1],BRASS)
    m.lathe((0,0,0),[(.463,.094),(.514,.084),(.536,.071),(.615,.064),(.672,.027),(.68,.008)],ENAMEL,n)
    m.cyl((0,0,.563),.074,.045,BRONZE,8)
    if m.far: return
    m.ring((0,0,.524),.077,.009,BRASS,n,sides=5)
    for z in [.308,.531]:
        curve = [(.317*cos(j*pi/n),.317*sin(j*pi/n),z) for j in range(n+1)]
        m.pipe(curve,.017,ENAMEL,6)
    for j in range(5):
        x,y=.317*cos(j*pi/4),.317*sin(j*pi/4)
        m.rod((x*.8,y*.8,.116),(x,y,.314),.029,.029,BRONZE)
        m.cyl((x,y,.419),.013,.238,BRONZE,6)
        m.cyl((x,y,.543),.024,.013,BRASS,6)


def build(profile):
    for name,create in [('ScrewPress',press),('Refractor',telescope),('Impeller',impeller)]:
        model = Model(name,profile)
        create(model)
        model.bake()
