"""Noctis foundry. Dimensions inferred from PR42 pivots and the two PR58 hall views."""
from math import sin, cos, pi, tau
from forge import Model, V, Z, rx, ry, rz, IRON, BLACK, BRASS, BRONZE, STONE, GLASS

def curl(m,centre,r,turns,angle,mirror,metal=IRON):
    length = m.lod(11,19,5)
    route=[]
    for i in range(length+1):
        u = i/length
        a = angle+u*turns*tau
        route.append(V(centre)+V((mirror*cos(a),0,sin(a)))*r*(1.-.86*u))
    m.pipe(route,[.022-.011*i/length for i in range(length+1)],metal,m.lod(5,7,4),wear=.51)

def lamp(m):
    # Six separate panes taper toward a cast lower socket.
    m.lathe((0,0,0),[(0,.045),(.08,.111),(.19,.117),(.278,.342),(.316,.347)],BLACK,6)
    m.lathe((0,0,0),[(.311,.314),(.985,.403),(1.057,.394)],GLASS,6,wrap=6)
    m.lathe((0,0,0),[(1.036,.43),(1.092,.475),(1.155,.421),(1.336,.167),(1.41,.13)],
            IRON,6,wear=.48)
    m.lathe((0,0,0),[(1.39,.122),(1.47,.071),(1.548,.048)],BRONZE,m.lod(10,14,5))
    if m.far:
        for k in range(6):
            rot=rz(tau*k/6)
            m.rod(rot @ V((0,-.31,.304)),rot @ V((0,-.409,1.049)),.054,.062,BLACK)
        m.cyl((0,0,1.567),.038,.113,BLACK,5)
        return
    for h,r in [(.121,.129),(.288,.365),(.337,.342),(.979,.419),(1.084,.487),(1.389,.144)]:
        m.cyl((0,0,h),r,.025,BRONZE if h!=.337 else BRASS,6,wear=.77)
    m.ring((0,0,1.56),.069,.018,IRON,12,rx(pi*.5),5)
    for k in range(6):
        rot=rz(tau*k/6)
        a=rot @ V((0,-.31,.304))
        b=rot @ V((0,-.409,1.049))
        m.rod(a,b,.051,.056,BLACK,.006 if m.pc else 0.,wear=.58)
        m.rod(rot @ V((0,-.441,1.136)),rot @ V((0,-.155,1.345)),.032,.042,BRONZE)
        m.lathe(b,[(.046,.042),(.084,.049),(.18,.011)],BRONZE,6)
        rot=rz(tau*(k+.5)/6)
        # Crockets and pointed tracery follow the battered glazing.
        for sign in (-1,1):
            path = [rot @ V((sign*x,-.25-z*.114,z)) for x,z in
                    [(.181,.752),(.158,.852),(.114,.91),(.0,.982)]]
            m.pipe(path,.013,IRON,5)
            if m.pc:
                m.pipe([rot @ V((sign*x,-.25-z*.114,z)) for x,z in
                        [(.151,.378),(.108,.418),(.072,.509),(.079,.558),
                         (.12,.57),(.136,.535),(.113,.516)]],.009,BRONZE,5)
        if m.pc:
            m.box(rot @ V((0,-.376,1.009)),(.054,.024,.054),BRASS,.004,rot @ ry(pi/4))

def column(m):
    n=m.lod(12,20,6)
    m.lathe((0,0,0),[(-.1,.39),(.031,.39),(.087,.351),(.14,.332),(.47,.257),
                     (.525,.246)],STONE,8,phase=pi/8)
    m.lathe((0,0,0),[(.49,.263),(.563,.292),(.728,.194),(.846,.181),(.939,.113),
                     (2.833,.094),(3.,.139),(3.12,.104),(3.37,.098),(3.52,.139)],IRON,n)
    for h,r in [(.568,.294),(.844,.195),(2.961,.148),(3.43,.127)]:
        m.cyl((0,0,h),r,.05,BRONZE,n,bevel=.008,wear=.71)
    if m.far: return
    for k in range(8):
        rot=rz(k*pi/4)
        m.rod(rot @ V((.113,0,.931)),rot @ V((.095,0,2.859)),.021,.024,BLACK)
        m.box(rot @ V((.287,0,.285)),(.028,.082,.298),BRONZE,.005,rot @ ry(-.22),wear=.46)
    for sign in (-1,1):
        m.pipe([(sign*x,0,z) for x,z in [(.08,3.04),(.16,3.095),(.314,3.25),
                (.404,3.438),(.373,3.594),(.257,3.703)]],.031,BLACK,6)
        curl(m,(.257*sign,0,3.56),.143,1.17,pi/2,sign,BRONZE)
        curl(m,(.212*sign,0,3.248),.108,1.05,-pi/2,sign)
    if m.pc:
        for h,r in [(.62,.266),(.783,.195),(.897,.161),(2.877,.127),(3.099,.128)]:
            m.ring((0,0,h),r,.012,BRASS,n,sides=5,wear=.8)

def brazier(m):
    n=m.lod(10,18,6)
    m.lathe((0,0,0),[(0,.149),(.08,.174),(.136,.097),(.637,.066),(.723,.124),
                     (.77,.157),(.848,.166)],BLACK,n)
    m.lathe((0,0,0),[(.846,.111),(.897,.171),(.924,.194)],BRONZE,n)
    for h,r in [(.145,.102),(.741,.163)]:
        m.cyl((0,0,h),r,.046,IRON if h>1 else BRONZE,n,wear=.68)
    m.ring((0,0,1.15),.23,.024,IRON,n,sides=4)
    for k in range(m.lod(7,8,4)):
        a=tau*k/m.lod(7,8,4)
        radial=V((cos(a),sin(a),0))
        m.pipe([radial*r+Z*z for r,z in [(.131,.85),(.23,1.14),(.254,1.31),(.302,1.417)]],
               [.024,.023,.019,.003],IRON,m.lod(5,6,3))
    for i in range(m.lod(3,5,1)):
        rot=rz(tau*i*.389)
        origin=Z*.913+(rot @ V((.095,0,0)) if i else V((0,0,0)))
        height=.69 if not i else .365+.09*sin(i*4)
        m.pipe([origin+rot @ V((x,0,h*height)) for x,h in
                [(0,0),(.041,.32),(-.022,.64),(.034,1)]],
               [.093,.119,.068,.006] if not i else [.066,.052,.032,.004],
               (15,'ffb530' if not i else 'f3671f'),m.lod(6,8,4),wear=height)

def build(profile):
    for label,fn in [('PR_Vesper',lamp),('PR_Standard',column),('PR_Cresset',brazier)]:
        m=Model(label,profile)
        fn(m)
        if fn==lamp:
            m.v = [p-.7*Z for p in m.v]  # Preserve PR42 hanging pivot.
        m.bake(reach=.135)
