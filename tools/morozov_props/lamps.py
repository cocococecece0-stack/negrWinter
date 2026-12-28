"""Municipal lighting family. The arm projects toward local +X."""
from geometry import (Part, X, DARK, BLACK, ZINC, FROST, BRASS, GLOW,
                      DISTRICT, SIGNAL, BONE, pi, cos, sin)


def column(m, style):
    historic = style=="lantern"
    paint = DISTRICT if historic else DARK
    if m.far:
        m.turn((0,0,0),[(0,.106),(5.86,.057)],paint,5,caps=(False,False))
        m.turn((0,0,0),[(0,.17),(.75,.137)],paint,5,caps=(False,True))
        return
    # Lower swaged boot, drainage lip, bolted flange and inspection hatch.
    m.turn((0,0,0),[(0,.176),(.062,.176),(.083,.143),(.595,.133),
                   (.653,.139),(.708,.109),(.756,.091)],paint,m.steps(8,14),caps=(False,False))
    m.turn((0,0,0),[(.741,.092),(5.26,.059),(5.32,.047),(5.89,.043)],paint,m.steps(8,12))
    m.turn((0,0,0),[(.58,.137),(.614,.142)],BRASS if historic else ZINC,m.steps(8,14))
    m.stock((-.132,.343,0),(.025,.363,.14),BLACK,.006)
    m.stock((-.148,.342,0),(.014,.325,.12),paint,.005)
    for y in (.21,.475):
        m.turn((-.154,y,0),[(0,.013),(.012,.011)],ZINC,6,-X,caps=(False,True))
    bands = [(5.12,.1,ZINC)]
    if style != "gantry":
        bands.extend([(1.32,.195,DISTRICT),(1.53,.036,BONE)])
    for y,h,tint in bands:
        r = .094 if y<2 else .067
        m.turn((0,y,0),[(0,r-.01),(.004,r),(h-.004,r),(h,r-.01)],tint,m.steps(8,12),caps=(False,False))
    if m.pc:
        for i in range(4):
            t = pi*.25+i*pi*.5
            m.turn((.151*cos(t),.062,.151*sin(t)),[(0,.018),(.025,.018)],ZINC,6,caps=(False,True))


def swan(m):
    column(m,"swan")
    if m.far:
        m.beam((0,5.68,0),(1.38,6.18,0),.078,.074,DARK)
    else:
        path = [(0,5.51,0),(.021,5.74,0),(.097,5.89,0),(.24,6.005,0),(.48,6.088,0),(1.41,6.24,0)]
        m.pipe(path,.046,DARK)
        m.pipe([(0,5.17,0),(.17,5.5,0),(.37,5.81,0),(.7,6.12,0)],.022,ZINC)
        m.turn((0,5.62,0),[(0,.069),(.18,.069),(.2,.053)],ZINC)
    # Cast elliptical cap with a recessed prismatic diffuser.
    p = (1.46,6.03,0)
    n = m.steps(10,16,6)
    profile = [(.04,.52,.19),(.22,.27,.117)] if m.far else [
        (.04,.5,.182),(.086,.531,.197),(.132,.48,.187),(.218,.29,.119),(.229,.14,.066)]
    m.turn(p,profile,DISTRICT,n)
    m.turn(p,[(-.092,.26,.065),(.035,.452,.154)],GLOW,n,caps=(True,False))
    if m.far: return
    m.turn(p,[(.018,.47,.169),(.043,.514,.191)],BLACK,n,caps=(False,False))
    m.turn(p,[(.179,.359,.15),(.255,.208,.08)],FROST,n,caps=(False,True))
    if m.pc:
        for x in [-.24,-.12,0,.12,.24]:
            m.stock((1.46+x,6.148,0),(.031,.064,.359-.16*abs(x)),DARK,.006)


def lantern(m):
    column(m,"lantern")
    if not m.far:
        for y,r in [(1.15,.133),(4.94,.099),(5.24,.087),(5.78,.142)]:
            m.turn((0,y,0),[(-.05,r*.7),(0,r),(.044,r),(.069,r*.7)],BRASS)
        m.pipe([(0,5.11,0),(.24,5.38,0),(.49,5.58,0),(.8,5.73,0),(1.,5.76,0)],.029,DARK)
        if m.pc:
            arc = [(.46+.177*cos(i*pi/10),5.526+.177*sin(i*pi/10),0) for i in range(21)]
            m.pipe(arc,.017,BRASS,caps=(False,False))
    m.beam((0,5.8,0),(1.33,5.8,0),.091,.092,DARK)
    if m.far:
        m.turn((1.18,0,0),[(5.76,.17),(6.3,.341)],GLOW,5,caps=(True,False))
        m.turn((1.18,0,0),[(6.3,.436),(6.61,.035)],DARK,5)
        return
    m.turn((1.18,0,0),[(5.7,.061),(5.84,.215),(5.89,.21)],DARK)
    m.turn((1.18,0,0),[(5.88,.17),(6.36,.295)],GLOW,6,caps=(False,False))
    m.turn((1.18,0,0),[(6.34,.353),(6.4,.39),(6.58,.127),(6.65,.079)],DISTRICT,6)
    m.turn((1.18,0,0),[(6.444,.344),(6.62,.127),(6.64,.085)],FROST,6)
    m.turn((1.18,0,0),[(6.63,.078),(6.736,.053),(6.8,.011)],BRASS)
    for i in range(6):
        angle = i*pi/3
        m.beam((1.18+.17*cos(angle),5.87,.17*sin(angle)),
               (1.18+.3*cos(angle),6.36,.3*sin(angle)),.031,.032,DARK)


def gantry(m):
    column(m,"gantry")
    m.beam((0,5.8,0),(1.46,5.988,0),.105,.113,DARK)
    m.beam((0,5.16,0),(.84,5.91,0),.064,.067,DARK)
    m.stock((1.4,5.89,0),(1.09,.143,.41),DISTRICT,.032)
    m.stock((1.4,5.789,0),(.916,.073,.33),GLOW,.024)
    if m.far: return
    m.stock((1.4,5.965,0),(.85,.11,.322),DARK,.025)
    m.stock((1.4,6.033,0),(.868,.046,.342),FROST,.019)
    m.pipe([(0,5.63,.054),(.15,5.585,.065),(.66,5.683,.066),(.944,5.959,.064)],.014,BLACK)
    for j in range(5):
        m.stock((1.02+.19*j,5.774,0),(.022,.068,.36),DARK)
    for i in range(3):
        y = .94+i*.19
        m.turn((0,y,0),[(0,.083),(.006,.094),(.085,.094),(.091,.083)],SIGNAL,m.steps(8,12),caps=(False,False))
    if m.pc:
        for i in range(7):
            m.stock((1.07+.11*i,5.977,0),(.035,.123,.39),ZINC,.006)


def build(profile):
    for model in [swan,lantern,gantry]:
        part = Part(model.__name__,profile)
        model(part)
        part.finish()
