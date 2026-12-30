"""Original fittings for the four urban orders. Run build.py -- streetworks.
Positive Z faces the street, metres. UV2 finish and reveal AO use the same
plate layout and bevel / 38 degree normal pipeline as the first orders.
"""
from math import cos, sin, pi, hypot


def rail(p, a, b, z, w, d, material, edge=0.):
    x, y = a
    v, u = b
    k = w / (2 * hypot(v-x,u-y))
    dx, dy = (y-u)*k, (v-x)*k
    p.prism([(x+dx,y+dy),(v+dx,u+dy),(v-dx,u-dy),(x-dx,y-dy)],
            z-d/2,z+d/2,material,edge)


def section(p, profile, left, right, material, bevel=0., ao=1.):
    p.solid(*[[(x,y,z) for z,y in profile] for x in (left,right)],material,bevel,ao)


def apron(p, path, y, rise, material, edge):
    p.solid(*[[(x,h,z) for x,z in path] for h in (y,y+rise)],material,edge)


@model
def MzGallery(p):
    # Cranked precast floor, canted end plates, open upper air gap.
    apron(p,[(-1.52,-.08),(1.52,-.08),(1.52,.98),(1.13,1.49),(-1.13,1.49),(-1.52,.98)],
          0,.176,CEMENT,.021)
    apron(p,[(-1.51,.94),(-1.16,1.46),(1.16,1.46),(1.51,.94),(1.38,.88),
             (1.07,1.31),(-1.07,1.31),(-1.38,.88)],.165,.73,RED,.016)
    for s in [-1,1]:
        section(p,[(-.09,.11),(.97,.11),(1.06,.85),(.91,1.02),(.84,2.9),(.18,3.15),(-.09,3.15)],
                s*1.36,s*1.51,CEMENT,.019,.81)
    if p.far:
        return
    for x in [-1.09,-.51,0,.51,1.09]:
        p.drum(x,.86,1.39,.031,.031,.33,IRON)
    p.beam(0,1.182,1.39,2.29,.057,.1,IRON,.012)
    p.beam(0,.925,1.39,2.31,.07,.19,LIME,.011)
    for s in [-1,1]:
        p.beam(s*.62,.52,1.467,.89,.46,.029,IRON,.011,.72)
        p.beam(s*.62,.53,1.488,.82,.39,.028,CEMENT,.01)
        section(p,[(-.06,.03),(.79,.03),(.26,-.23),(-.06,-.23)],1.22*s,1.34*s,IRON,.012,.61)


@model
def MzTransfer(p):
    # Six metre folded-plate loading hood with a Warren truss and plate shoes.
    section(p,[(-.13,.43),(1.92,.26),(2.11,.34),(2.08,.45),(.16,.64),(-.13,.6)],
            -3.13,3.13,IRON,.022)
    p.beam(0,-.27,1.76,6.04,.147,.19,RED,.018)
    for s in [-1,1]:
        section(p,[(-.09,-.82),(.16,-.81),(1.96,.24),(1.83,.31),(.08,-.39),(-.09,-.39)],
                2.74*s,2.98*s,IRON,.018)
    if p.far:
        return
    for i in range(10):
        y = -.22 if i%2 else .315
        rail(p,(-2.91+i*.582,y),(-2.328+i*.582,.095-y),1.78,.084,.09,IRON,.011)
    for x in [-2.86,2.86]:
        p.beam(x,-.25,.07,.42,1.51,.17,RED,.017,.72)
        for y in [-.81,.29]:
            p.drum(x,y,.177,.065,.065,.105,BRASS,6)
    p.beam(0,.511,1.87,6.33,.117,.43,LIME,.017)


@model
def MzDepot(p):
    # Brick segment head with a cut keystone and separate archivolt.
    p.arch(0,0,.15,1.38,.73,.218,.46,BRICK,7 if p.far else 16)
    for s in [-1,1]:
        p.taper(1.48*s,-.71,.14,.23,.36,.34,.55,.74,STONE,.016)
    if not p.far:
        p.arch(0,0,.413,1.42,.77,.061,.104,STONE,16)
        p.taper(0,.63,.23,.21,.56,.41,.61,.48,STONE,.022)
        for j in [-2,-1,1,2]:
            a = pi/2+j*.48
            rail(p,(1.39*cos(a),.73*sin(a)),(1.58*cos(a),.92*sin(a)),.392,.034,.06,IRON)


@model
def AtFan(p):
    # Fan motif cut from the cap of a stepped setback pilaster.
    p.prism([(-.24,-1.69),(.24,-1.69),(.33,-.8),(.98,.16),(.98,.53),
             (.56,.53),(.56,.79),(-.56,.79),(-.56,.53),(-.98,.53),(-.98,.16),(-.33,-.8)],
            -.13,.48,STONE,.027)
    p.taper(0,.78,.31,1.35,.89,1.83,1.14,.29,BRASS,.019)
    if not p.far:
        for j in range(-3,4):
            rail(p,(j*.058,-.89+abs(j)*.11),(j*.259,.63-abs(j)*.091),
                 .554,.087,.22,BRASS if j%2==0 else IRON,.014)
        p.prism([(0,-1.51),(.147,-1.29),(0,-.96),(-.147,-1.29)],.47,.58,BRASS,.011)


@model
def AtLintel(p):
    # Cast lintel. Deep jamb return, curved drip and weathered consoles.
    p.arch(0,0,.206,1.19,.41,.22,.51,BRICK,6 if p.far else 14)
    for s in [-1,1]:
        section(p,[(-.07,.03),(.66,.03),(.67,-.19),(.37,-.29),(.18,-.74),(-.07,-.79)],
                s*1.12,s*1.45,STONE,.025,.79)
    if not p.far:
        for i in range(-3,4):
            a = pi/2+i*.36
            rail(p,(1.2*cos(a),.41*sin(a)),(1.43*cos(a),.66*sin(a)),.47,.041,.093,STONE)
        p.arch(0,0,.472,1.42,.64,.082,.15,IRON,14)
        p.taper(0,.292,.291,.183,.64,.34,.748,.50,STONE,.015)


@model
def AtReed(p):
    # Hollow folded sun sail, punched through on both long sides.
    section(p,[(-.08,0),(.21,.05),(1.24,1.21),(.84,5.52),(.16,6.29),(-.08,6.29),
               (.58,5.41),(.91,1.31)],-.113,.113,IRON,.018)
    for y in [1.28,5.36]:
        p.taper(0,y,.48,.26,1.16,.19,1.09,.154,BRASS,.014)
    if not p.far:
        section(p,[(.94,1.34),(1.,1.33),(.621,5.37),(.56,5.37)],-.18,.18,BRASS,.011)
        for j in range(1,6):
            y = 1.31+.67*j
            p.taper(0,y,.46,.14,1.03-.064*j,.14,1.03-.064*j,.069,SLATE,.011,shift=-.11)


@model
def XiCloud(p):
    # Dou, gong and projecting ang around a central tenon.
    section(p,[(-.11,-.83),(.24,-.83),(.39,-.65),(.38,-.54),(.73,-.54),(.88,-.36),
               (.87,-.25),(1.18,-.25),(1.36,-.04),(1.34,.11),(-.11,.11)],
            -.142,.142,RED,.021)
    p.prism([(-.91,.37),(-.82,.07),(-.52,.07),(-.35,-.13),(.35,-.13),
             (.52,.07),(.82,.07),(.91,.37),(.57,.37),(.46,.23),(-.46,.23),(-.57,.37)],
            .77,1.11,RED,.018)
    p.taper(0,-.97,.11,.26,.32,.43,.54,.4,SLATE,.017)
    for s in [-1,1]:
        p.taper(.71*s,.32,.94,.27,.33,.47,.51,.26,SLATE,.016,shift=.049)
    if p.far:
        return
    for k in range(3):
        p.taper(0,-.73+.294*k,.36+k*.305,.32,.17,.44,.23,.115,BRASS,.013)
    for s in [-1,1]:
        rail(p,(0,-.123),(.7*s,.28),1.13,.057,.082,BRASS,.01)
        section(p,[(.22,.42),(1.32,.42),(1.58,.62),(1.57,.71),(.22,.65)],
                .61*s,.81*s,RED,.017)
    p.prism([(-.13,.061),(0,-.074),(.13,.061),(0,.204)],1.1,1.245,BRASS,.012)


@model
def XiMain(p):
    # Paired risers. Flanged sleeve, saddles and a five-spoke isolation wheel.
    for x,r in [(-.24,.163),(.21,.104)]:
        p.drum(x,0,.37,r,r,3.15,IRON,6 if p.far else 12)
        for h in [.42,2.69]:
            p.beam(x,h,.14,.19,.13,.42,IRON,.013,.6)
            if not p.far:
                p.drum(x,h-.05,.37,r+.031,r+.031,.101,BRASS,12)
    if not p.far:
        for j in range(2):
            p.drum(-.24,1.32+j*.121,.37,.241,.241,.103,RED,12)
        for j in range(8):
            a = j*pi/4
            p.drum(-.24+.202*cos(a),1.27,.37+.202*sin(a),.023,.023,.32,IRON,6)
        p.beam(-.24,1.44,.618,.097,.097,.49,BRASS,.011)
        for j in range(10):
            a,b = j*pi/5,(j+1)*pi/5
            u,v = [(-.24+.274*cos(t),1.44+.274*sin(t)) for t in (a,b)]
            rail(p,u,v,.852,.047,.05,RED)
            if j%2:
                rail(p,(-.24,1.44),u,.84,.032,.041,IRON)


@model
def NoCusp(p):
    # Splayed archivolt between archivists' windows. Open lancet with
    # trefoil cusps and a pendant terminating above the public passage.
    for s in [-1,1]:
        profile = [(.97,-1.16),(.97,-.68),(.68,.02),(.18,.52),(0,.64),(0,.93),
                   (.29,.74),(.92,.13),(1.22,-.63),(1.22,-1.16)]
        p.prism([(s*x,y) for x,y in profile],-.09,.29,STONE,.022)
        p.taper(1.09*s,-1.53,.13,.11,.12,.39,.55,.42,SLATE,.017)
        if not p.far:
            p.arch(s*.53,-.76,.06,.345,.38,.087,.27,IRON,8)
            rail(p,(.96*s,-.78),(.42*s,.069),.113,.087,.21,BRASS,.012)
            rail(p,(.42*s,.069),(0,.59),.113,.081,.22,BRASS,.012)
    p.taper(0,.51,.14,.18,.34,.31,.58,.62,IRON,.016)
    if not p.far:
        p.drum(0,1.1,.16,.171,.024,.64,BRASS,6)
        p.arch(0,-.49,.21,.271,.389,.093,.16,BRASS,9)


@model
def Setts(p):
    # 14.4 metre run. Both 1.2 m end stones descend to a dropped crossing.
    # Sidewalk is local +Z. A perforated iron cover sits 6 mm above grade.
    n = 3 if p.far else 12
    ends = [-7.2,-6.,6.,7.2] if p.far else [-7.2+1.2*i for i in range(13)]
    def edge(x,h,chip):
        return [(x,-.031,-.099),(x,h-.028,-.099),(x,h,-.074+chip),
                (x,h,.078),(x,h-.021,.099),(x,-.031,.099)]
    for i in range(n):
        x,y = ends[i]+.006,ends[i+1]-.006
        chip = .047 if i in [2,9] else .0
        p.solid(edge(x,.032 if i==0 else .153,chip),edge(y,.032 if i==n-1 else .153,0),
                CEMENT,0 if i in [0,n-1] else .01,.94)
    if p.far:
        return
    x,z = -3.57,.92
    p.drum(x,-.024,z,.372,.372,.029,IRON,20)
    p.drum(x,.003,z,.325,.325,.005,SLATE,20)
    for i in range(-4,5):
        a = (1-(i/5)**2)**.5
        p.beam(x,.010,z+i*.062,.565*a,.008,.021,IRON)
    for s in [-1,1]:
        p.drum(x+.342*s,.004,z,.017,.017,.009,BRASS,6)
