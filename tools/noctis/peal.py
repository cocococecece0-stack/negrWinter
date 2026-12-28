"""Cast bell on the original trunnion. Lower lip at -3.28 m. Hollow inside."""
from math import pi,cos,sin,tau
from forge import Model,Z,Y,V,BRASS,BLACK,BRONZE,rx,rz

def build(profile):
    m = Model('PR_Bourdon',profile)
    n = m.lod(28,48,14)
    sections = [(-3.28,1.81),(-3.28,1.957),(-3.25,1.98),(-3.19,1.98),
                (-3.12,1.864),(-3.,1.707),(-2.78,1.51),(-2.52,1.37),
                (-2.14,1.26),(-1.09,1.06),(-.82,.97),(-.73,.85),(-.64,.54),
                (-.41,.153),(-.54,.114),(-.78,.427),(-.89,.797),
                (-1.33,.948),(-2.12,1.09),(-2.81,1.282),(-3.12,1.56),(-3.28,1.81)]
    if m.far: sections = [sections[i] for i in (0,2,4,7,10,13,16,18,20,21)]
    m.lathe((0,0,0),sections,BRONZE,n,cap=False)
    for h,r in [(-2.68,1.46),(-1.15,1.086)]+([] if m.far else [(-3.176,1.96),(-2.59,1.42),(-1.06,1.064),(-.86,.999)]):
        m.lathe((0,0,h),[(0,r-.02),(.032,r+.028),(.073,r-.026)],BRASS,n,cap=False,wear=.67)
    m.cyl(-Z*.38,.33,.69,BLACK,m.lod(10,18,6),bevel=.024)
    if not m.far:
        for s in [-1,1]:
            m.pipe([(0,0,-.67),(.48*s,0,-.47),(.51*s,0,-.24),(.42*s,0,-.12),(0,0,-.15)],.068,BRASS,8)
        for j in range(m.lod(12,18,6)):
            angle = tau*j/m.lod(12,18,6)
            orient = rz(angle) @ rx(-.185)
            base = rz(angle) @ V((0,-1.204,-1.85))
            m.pipe([base+orient@V((x,0,z)) for x,z in [(0,-.45),(-.19,0),(0,.43),(.19,0),(0,-.45)]],.028,BRASS,m.lod(4,6,4))
            m.cyl(base,.071,.088,BRASS,6,orient@rx(pi/2),wear=.52)
    m.bake(sharp=35,reach=.27)
    m = Model('PR_Tongue',profile)
    m.lathe((0,0,0),[(-4.24,.108),(-4.19,.216),(-3.72,.117),(-3.59,.299),(-3.37,.369),
          (-3.19,.318),(-3.04,.144),(-2.96,.091),(-.44,.101)],BLACK,m.lod(12,20,6))
    if not m.far: m.cyl(-Z*3.35,.374,.09,BRONZE,18,bevel=.016)
    m.bake(reach=.24)
