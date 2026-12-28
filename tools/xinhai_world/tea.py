"""Gongfu tea service, glazed canisters and pierced teahouse joinery."""
from math import pi, cos, sin, tau
from forms import (Model, V, X, Y, Z, I, rx, ry, rz, TINT, GLAZE, CHINA, ROSE,
                   BAMBOO, BRUSHED, LOTUS_GILT, BRASS, BRONZE, DARK, IVORY, WOOD,
                   LACQUER, PORCELAIN, SATIN, STONE, INK)

CELADON = (TINT+GLAZE,'fffbef')
INK_WASH = (TINT+CHINA,'fffcf5')
TEA = (GLAZE,'7d3b0e')
RATTAN = (BAMBOO,'ce9d52')
MAT = (SATIN+TINT,'fffcdf')
CINNABAR = (ROSE,'bc5c39')
HOLLOW = (ROSE,'391f1b')


def pot(m, display=False):
    n = m.lod(12,18,6) if display else m.lod(22,36,10)
    m.lathe((0,0,0),[(0,.099),(.015,.107),(.033,.106)],CELADON,n)
    curve = [(.024,.103),(.042,.143),(.081,.178),(.133,.2),(.183,.204),(.23,.188),
             (.268,.155),(.29,.114),(.302,.11),(.314,.119)]
    if m.pc:
        curve[3:3] = [(.105,.19)]
    if m.far:
        curve = [curve[i] for i in (0,3,5,9)] if display else curve[::2]
    m.lathe((0,0,0),curve,INK_WASH,n,wrap=2)
    m.lathe((0,0,0),[(.304,.115),(.324,.122),(.33,.114),(.35,.078),(.36,.034)],
            CELADON,n)
    m.lathe((0,0,0),[(.358,.023),(.376,.017),(.388,.033),(.404,.026),(.412,.014)],
            CELADON,m.lod(12,18,6))
    if not m.far and not display:
        m.ring((0,0,.314),.121,.005,BRASS,n,sides=5,wear=.94)
        m.cyl((0,0,.364),.026,.011,BRASS,12)
        m.cyl((0,0,.023),.111,.01,BRASS,n,wear=.53)
        m.cyl((0,.075,.351),.006,.003,HOLLOW,8)
    # Open, rolled lip on a swept, rising spout. The dark interior recedes
    # along the same tangent so there is no solid disc at the mouth.
    points = [(.154,.136),(.206,.152),(.241,.175),(.268,.213),(.284,.259),(.302,.298),(.332,.319)]
    radii = [.066,.059,.048,.037,.029,.026,.035]
    if m.far:
        points,radii = points[::2],radii[::2]
    route = [V((x,0,z)) for x,z in points]
    m.pipe(route,radii,CELADON,m.lod(6,8,4) if display else m.lod(10,16,6),cap=m.far)
    if display and not m.far:
        m.pipe([route[-1],route[-2]],[.035,.018],HOLLOW,6,cap=False)
    elif not m.far:
        d = (route[-1]-route[-2]).normalized()
        m.pipe([route[-1]-d*.002,route[-1]+d*.005,route[-1]+d*.007,route[-1]],
               [.035,.035,.028,.023],BRASS,12,cap=False,wear=.92)
        m.pipe([route[-1],route[-1]-d*.022,route[-2]],[.023,.018,.014],HOLLOW,12,cap=False)
    handle = [(-.146,.256),(-.211,.286),(-.262,.297),(-.3,.285),(-.325,.254),
              (-.328,.218),(-.316,.181),(-.283,.144),(-.238,.117),(-.166,.094)]
    path = [V((x,0,z)) for x,z in handle]
    if m.far or display:
        path = path[::2]+[path[-1]]
    m.pipe(path,.019,CELADON,m.lod(8,12,4),wear=.42)
    if not m.far and not display:
        for u,v in ((0,1),(-1,-2)):
            m.pipe([path[u],path[u].lerp(path[v],.74)],[.039,.021],BRONZE,10,wear=.49)
        if m.pc:
            for i in range(2,7):
                for k in range(3):
                    m.pipe([path[i].lerp(path[i+1],k/3),path[i].lerp(path[i+1],(k+.84)/3)],
                           .022,RATTAN,10,wear=.66)


def service(m):
    # Drip tray with an inset slatted floor, two footed cups and tea.
    m.box((0,0,.013),(1.15,.64,.026),DARK,.009,wear=.4)
    if m.far:
        m.box((0,0,.031),(1.124,.617,.012),RATTAN)
    else:
        for i in range(14):
            m.box((0,(i-6.5)*.041,.031),(1.081,.034,.012),RATTAN,.002 if m.pc else 0.,wear=.34)
            m.receiver(m.lod(18,30,1),1)
        for s in (-1,1):
            m.box((0,s*.305,.028),(1.145,.031,.034),CINNABAR,.005,wear=.88)
            m.box((s*.556,0,.032),(.037,.585,.043),WOOD,.005,wear=.81)
            m.box((0,s*.32,.023),(.966,.004,.007),BRASS)
        # Round trivet sets the kettle base at 48 mm.
        m.cyl((-.16,.052,.042),.187,.012,INK,24)
        m.ring((-.16,.052,.048),.176,.004,BRASS,24,sides=4)
    n = m.lod(16,24,8)
    for side in (-1,1):
        p = (.321,.15*side,0.)
        if m.far:
            m.lathe(p,[(.037,.061),(.17,.104)],IVORY,n)
            continue
        m.lathe(p,[(.037,.081),(.045,.102),(.057,.117),(.06,.104),(.047,.075)],CELADON,n)
        m.cyl((p[0],p[1],.056),.054,.021,IVORY,n)
        m.lathe(p,[(.061,.051),(.078,.068),(.112,.089),(.161,.099),(.188,.105)],
                PORCELAIN,n,wrap=2,cap=False)
        m.lathe(p,[(.188,.105),(.189,.098),(.168,.093),(.106,.083),(.069,.046)],
                IVORY,n,cap=False)
        m.cyl((p[0],p[1],.146),.094,.004,TEA,n)
        m.ring((p[0],p[1],.188),.102,.003,BRASS,n,sides=4)
        if m.pc:
            m.ring((p[0],p[1],.149),.089,.0025,TEA,n,sides=5)
            m.ring((p[0],p[1],.057),.115,.002,BRASS,n,sides=4)


def caddy(m):
    n = m.lod(16,28,8)
    m.lathe((0,0,0),[(0,.125),(.031,.144),(.058,.152),(.264,.157),(.313,.14),(.342,.105)],
            INK_WASH,n,wrap=2)
    m.cyl((0,0,.351),.106,.054,CELADON,n,bevel=.007)
    m.lathe((0,0,0),[(.355,.124),(.386,.125),(.402,.082),(.409,.036)],BRONZE,n)
    if m.far:
        return
    m.cyl((0,0,.032),.146,.012,BRONZE,n,wear=.61)
    m.cyl((0,0,.335),.116,.013,BRASS,n)
    m.cyl((0,0,.381),.128,.009,BRASS,n,wear=.83)
    m.cyl((0,0,.409),.045,.016,CELADON,12,bevel=.004)
    m.box((0,-.156,.166),(.118,.118,.009),LOTUS_GILT,rot=rx(pi/2) @ rz(pi/4),chart=True)
    if m.pc:
        for z,r in [(0.061,.152),(.27,.156)]:
            m.ring((0,0,z),r,.004,BRASS,n,sides=5)
        m.cyl((0,0,.421),.032,.012,BRASS,14,bevel=.005)


def shelves(m):
    m.box((0,0,.839),(4.74,3.405,.163),WOOD,.019,wear=.73)
    m.box((0,-1.22,.942),(4.77,.87,.051),DARK,.009,wear=.77)
    m.box((0,-1.22,.967),(4.508,.794,.007),MAT)
    m.receiver(m.lod(33,54,1),m.lod(6,10,1))
    for sign in (-1,1):
        m.box((0,sign*1.701,.867),(4.721,.017,.032),BRONZE,.004,wear=.62)
        m.box((sign*2.377,-1.22,.945),(.021,.876,.049),BRONZE,.004)
    for x in (-2.19,0,2.19):
        m.box((x,.64,1.63),(.09,.376,1.409),DARK,.011,wear=.28)
    for z in (1.,1.61,2.25):
        m.box((0,.64,z),(4.58,.48,.084),WOOD,.012,wear=.52)
        m.receiver(m.lod(44,72,1),m.lod(5,8,1))
        if m.far:
            continue
        m.box((0,.402,z),(4.53,.021,.023),BRONZE,.004,wear=.84)
        for x in (-2.19,0.,2.19):
            m.box((x,.43,z),(.121,.084,.106),BRONZE,.006,wear=.58)
            m.box((x,.383,z),(.098,.083,.013),LOTUS_GILT,rot=rx(pi/2),chart=True)
            if z<1.1:
                continue
            for s in (-1,1):
                if x*s>0:
                    continue
                m.rod((x,.497,z-.277),(x+s*.221,.497,z-.022),.047,.057,WOOD,.004)
                if m.pc:
                    m.pipe([(x+s*.035,.466,z-.277),(x+s*.079,.466,z-.185),
                            (x+s*.146,.466,z-.119),(x+s*.263,.466,z-.048)],.009,BRASS,6)


def lattice(m):
    # The centre is opaque. Light passes through the actual openwork.
    for w,h,mat in [(.64,.047,WOOD),(.482,.025,BRONZE)]:
        for k in range(4):
            rot = ry(pi*(k*.5+.25))
            p = rot @ (Z*((w-h)*.5))
            m.box(p,(w-h*.86,.104,h),mat,.004 if m.pc else 0.,rot,wear=.37)
    m.box((0,0,0),(.246,.123,.246),DARK,.008,ry(pi/4))
    for s in (-1,1):
        m.box((0,.064*s,0),(.236,.236,.011),LOTUS_GILT,rot=rx(-s*pi*.5) @ rz(pi/4),chart=True)
    for k in range(4):
        rot = ry(pi*k/2)
        m.box(rot @ (Z*.226),(.028,.073,.151),WOOD,rot=rot)
        if m.far:
            continue
        m.box(rot @ (Z*.207),(.248,.048,.022),BRONZE,rot=rot)
        for s in (-1,1):
            m.box(rot @ V((s*.114,0,.145)),(.021,.059,.117),BRONZE,rot=rot)
            m.box(rot @ V((s*.151,0,.097)),(.08,.051,.019),WOOD,rot=rot)
            if m.pc:
                m.box(rot @ V((s*.112,0,.21)),(.029,.092,.029),BRASS,.004,rot)


def post(m):
    n = m.lod(24,36,10)
    foot = (STONE,'e2cfaf')
    shaft = (TINT+ROSE,'fffaf5')
    if m.far:
        m.lathe((0,0,0),[(0,.39),(.12,.39),(.23,.311),(.35,.34),(.45,.24)],foot,n)
        m.lathe((0,0,0),[(.434,.247),(4.08,.204)],shaft,n)
        m.cyl((0,0,.53),.26,.162,BRASS,n)
        m.cyl((0,0,3.54),.246,.084,BRASS,n)
        return
    # A carved bell with paired flutes on a two-stage stone socle.
    m.lathe((0,0,0),[(0,.372),(.022,.389),(.076,.389),(.093,.373),
                     (.11,.382),(.135,.369),(.145,.306),(.193,.305)],foot,n)
    m.lathe((0,0,0),[(.177,.294),(.196,.318),(.246,.341),(.302,.343),
                     (.36,.308),(.404,.242)],foot,m.lod(36,60,12),flute=12,relief=.047)
    m.lathe((0,0,0),[(.385,.263),(.416,.278),(.455,.266)],foot,n)
    m.lathe((0,0,0),[(.433,.244),(.837,.246),(1.33,.239),(1.88,.232),(3.49,.211),(4.08,.204)],
            shaft,n,wear=[.37,.83,.45,.17,.05])
    for z,r in [(.46,.257),(.6,.26),(3.54,.246)]:
        m.cyl((0,0,z),r,.081,BRONZE,n,bevel=.009,wear=.57)
        m.cyl((0,0,z),r+.004,.029,BRASS,n,wear=.8)
    for k in range(4):
        rot = rz(k*pi*.5)
        stone = rot @ V((0,-.224,3.312))
        m.box(stone,(.229,.326,.034),WOOD,.011,rot @ rx(pi/2))
        m.box(stone+rot @ V((0,-.02,0)),(.195,.195,.01),LOTUS_GILT,rot=rot @ rx(pi/2),chart=True)
        if m.pc:
            for j in (-1,1):
                m.cyl(stone+rot @ V((0,-.025,j*.133)),.014,.012,BRASS,10,rot @ rx(pi/2))
    if m.pc:
        for j in range(12):
            v = V((cos(tau*j/12),sin(tau*j/12),0))
            m.cyl(v*.259+Z*.532,.016,.092,BRASS,8)


def tin(m):
    # Faceted lacquer caddy with a vented lid, rolled seams and brass foot.
    n = m.lod(12,24,8)
    c = (TINT+GLAZE,'f8efdf')
    m.lathe((0,0,0),[(0,.114),(.026,.135),(.063,.133),(.092,.153),(.264,.153),
                     (.313,.109),(.333,.108)],c,n,phase=pi/n,flute=6,relief=.044)
    m.lathe((0,0,0),[(.319,.124),(.35,.123),(.36,.094),(.371,.022)],BRONZE,n)
    m.cyl((0,0,.377),.02,.036,BRONZE,8)
    m.cyl((0,0,.398),.04,.02,c,n,bevel=.005)
    if m.far:
        return
    for z,r in [(.022,.14),(.099,.166),(.262,.165),(.33,.13)]:
        m.cyl((0,0,z),r,.012,BRASS,n,rot=rz(pi/n),wear=.56)
    for i in range(6):
        rot = rz(tau*i/6)
        p = rot @ V((0,-.153,.174))
        m.box(p,(.116,.152,.012),WOOD,.003 if m.pc else 0.,rot @ rx(pi/2))
        m.box(p+rot @ V((0,-.008,0)),(.105,.106,.007),LOTUS_GILT,rot=rot @ rx(pi/2),chart=True)


def build(profile):
    for name,fn in [('ScholarPot',pot),('ServingTray',service),('GlazedJar',caddy),
                    ('TeaCase',shelves),('PiercedDiamond',lattice),('CarvedPost',post),('LiddedCaddy',tin)]:
        model = Model(name,profile)
        fn(model)
        blockers = None
        if name=='TeaCase':
            blockers = Model('BakeOnly',profile)
            for z in (1.,1.61,2.25):
                for i in range(8):
                    if int(z*3+i)%5!=2:
                        blockers.cyl(((i-3.5)*.53,.64,z+.163),.137,.239,WOOD,12)
            for i in range(3):
                blockers.box(((i-1)*1.39,-1.18,.986),(1.15,.64,.029),WOOD)
        model.bake(reach=.145 if blockers or name=='ServingTray' else .079,occluders=blockers)
