"""Original intercity construction in metres. Run via Blender --background -P.
+X east, -Y front, Z up. The surface indices address the existing wayside scans.
"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from fabrication import block,rod,tube,ring,export,Matrix,pi,sin,cos,wood,stone,steel,tile,paint,lamp

snow,glass,lime,clad=6,7,8,9

def pitch(x0,x1,z0,z1,y,width,k,t=.14):
    rod((x0,y,z0),(x1,y,z1),t,k,width)

def rot(a):
    return Matrix.Rotation(a,4,'Z')

def granary():
    # Open threshing floor and a failed sheet bay, rafters exposed through the break.
    for x in [-6,-3,0,3,6]:
        for y in [-3.7,3.7]:
            block((x,y,-.58),(.72,.72,2.1),tile)
            block((x,y,2.3),(.25,.27,4.3))
        block((x,0,4.33),(.28,8.5,.25))
        for s in [-1,1]:
            rod((x,0,7.04),(x,s*4.56,4.08),.22,wood)
            rod((x,s*2.95,4.4),(x,0,6.77),.14,wood)
        block((x,0,5.6),(.19,.21,2.6))
    for s in [-1,1]:
        block((s*6,0,1.89),(.15,7.4,4.4),clad)
        for y in [-3.45,-2.5,-1.5,-.5,.5,1.5,2.5,3.45]:
            h=6.76-.65*abs(y)
            block((s*6.11,y,h-1.18),(.14,.88,2.39),wood)
        block((s*4.52,-3.71,1.95),(3,.14,4.23),clad)
        block((s*3.97,-3.91,2.05),(2.86,.17,3.9),wood)
        for h in [.5,3.47]:
            block((s*3.97,-4.03,h),(2.88,.1,.18),lime)
        rod((s*2.54,-4.03,.55),(s*5.31,-4.03,3.4),.13,lime)
        for j in range(9):
            if s<0 and j in [5,6]: continue
            x=(j-4)*1.46
            b=.32 if j==7 and s<0 else 1.
            # Members are x-wide, installed in distinct courses.
            a=-s*.5746
            block((x,s*2.325*b,7.20-1.505*b),(1.455,5.54*b,.12),steel,Matrix.Rotation(a,4,'X'))
            if j not in [1,7]:
                block((x,s*1.79,6.18),(1.451,4.34+.19*sin(j),.17),snow,Matrix.Rotation(a,4,'X'))
        block((0,s*3.67,4.43),(12.85,.25,.24))
    block((0,3.72,1.94),(12,.16,4.43),clad)
    block((0,0,7.24),(13.44,.46,.21),paint)
    block((0,-3.92,4.17),(11.49,.13,.16),steel)
    export('threshing_floor')

def tower():
    # Riveted snow-covered header tank. Cross-bracing alternates by tier.
    for s in range(4):
        a=s*pi/2
        def v(x,y,z): return (cos(a)*x-sin(a)*y,sin(a)*x+cos(a)*y,z)
        rod(v(-1.94,-1.94,-1.5),v(-1.32,-1.32,9.4),.34,wood)
        block(v(-1.87,-1.87,-.39),(.87,.87,1.84),stone)
        for j in range(3):
            w=1.87-j*.171
            rod(v(-w,w,j*3),v(w,w,j*3),.22,wood)
            rod(v(-w,w,j*3),v(w-.17,w-.17,j*3+3),.175,wood)
        block(v(0,-2.01,10.23),(4.2,.13,.11),wood,rot(a))
        for x in [-1.97,0]:
            block(v(x,-2.01,9.7),(.12,.12,1.21),wood,rot(a))
    block((0,0,9.08),(4.5,4.5,.35))
    tube(0,0,9.23,1.72,1.77,3.34,clad,16)
    for z in [9.47,10.69,12.23]:tube(0,0,z,1.815,1.815,.16,steel,16)
    tube(0,0,12.55,2.23,.3,1.32,tile,16)
    tube(0,0,12.62,2.17,.29,1.35,snow,16)
    tube(0,0,13.9,.34,.34,.59,paint,8)
    tube(-1,1,-1,.18,.18,10,steel,10)
    export('header_tank')

def palisade():
    for j in range(7):
        x=2.48*(j-3)
        rod((x,0,-1.3),(x+.16*sin(j),0,1.32+.24*sin(2*j)),.18,wood)
        if j==6:continue
        for z in [.42,1.03]:
            rod((x,0,z+.17*sin(j)),(x+2.48,0,z+.17*sin(j+1)),.14,clad)
        for i in range(4):
            if (i+j*2)%7==2:continue
            x0=x+.32+i*.59
            rod((x0,-.11,-.48),(x0+.11*cos(x0),-.11,1.24+.19*cos(x0)),.183,wood)
    export('leaning_rail')

def keeper():
    # Leeward lee wall with stepped coping, manned signal arm and a winding drum.
    for j in range(-5,6):
        a=j*.185
        x,y=10.8*sin(a),10.8*cos(a)-10.8
        t=1.1+.27*cos(.91*j)
        block((x,y,t-1.68),(2,.94,3.36),tile,rot(-a))
        block((x,y,t+.08),(2.08,1.09,.22),stone,rot(-a))
        if not j%2:block((x,y,t-.88),(.49,1.28,2.9),tile,rot(-a))
    tube(0,-2,-1,.86,.74,1.62,stone,10)
    tube(0,-2,.56,.22,.112,11.52,wood,10)
    for h in [7.76,11.65]:
        block((0,-2,h),(5.6 if h<10 else 2.4,.19,.2),lime)
    for s in [-1,1]:
        rod((0,-2,5.55),(s*2.14,-2,7.79),.124,wood)
        rod((0,-2,11.96),(s*4.68,-2,-.25),.048,steel)
        rod((s*2.53,-2,7.76),(s*2.5,-2,4.35),.043,steel)
        for j in range(2+s):
            tube(s*2.5,-2,4.13+j*.93,.318,.32,.62,paint if s<0 else steel,8)
    for x in [-2.15,-1.15]:
        block((x,-2.83,.28),(.14,.84,1.96),steel)
    for i in range(6):
        rod((-2.31,-2.83+.25*cos(i*pi/3),.9+.25*sin(i*pi/3)),(-1.02,-2.83+.25*cos(i*pi/3),.9+.25*sin(i*pi/3)),.23,wood)
    export('signal_yard')

def radar():
    # Storm-proof generator gallery. Rear return walls, sloped concrete piers.
    block((0,0,.96),(13.4,6.65,6.4),stone)
    block((0,0,4.26),(14.2,7.26,.36),tile)
    for x in [-6.67,-2.23,2.23,6.67]:
        rod((x,-4.67,-2.51),(x,-3.69,4.03),.93,stone)
        block((x,-3.82,4.02),(1.22,1.64,.42),stone)
    for x in [-4.45,0,4.45]:
        block((x,-3.36,1.26),(3.48,.18,4.13),paint)
        for j in range(9):
            block((x,-3.5,.99+j*.23),(3.28,.25,.11),steel,Matrix.Rotation(-.44,4,'X'))
        block((x,-3.63,3.44),(3.73,.86,.17),steel)
        block((x,-3.46,3.28),(.61,.14,.12),lamp)
    for i in [-1,1]:
        tube(-4.9+i*.53,1.9,4.36,.36,.36,3.52+.54*i,steel,12)
        tube(-4.9+i*.53,1.9,7.56+.54*i,.48,.51,.35,paint,12)
    def v(i,j):
        r=1.3-j*.19
        return (3.74+r*cos(2*pi*i/3),r*sin(2*pi*i/3),4.38+j*3.15)
    for j in range(5):
        for i in range(3):
            rod(v(i,j),v(i,j+1),.178,paint if j%2 else lime)
            rod(v(i,j),v(i+1,j),.122,steel)
            rod(v(i,j),v(i+1,j+1),.097,steel)
    for j in [1,3,5]:
        block((3.74,0,v(0,j)[2]),(4.61,.188,.23),paint)
    tube(3.74,0,19.96,.175,.08,2.44,steel,8)
    tube(3.74,0,22.4,.16,.12,.31,lamp,8)
    export('relay_gallery')

def fishery():
    # One continuous walking surface underneath worn longitudinal framing.
    block((0,0,-.19),(19.92,2.45,.21),wood)
    for i in range(40):
        block(((i-19.5)*.497,0,-.043),(.493,2.63+.09*cos(i),.096),wood if i%8 else clad)
    for s in [-1,1]:
        block((0,s*1.04,-.38),(20.2,.26,.27))
        for j in range(-3,4):
            x=j*3
            tube(x,s*1.38,-5.,.16,.159,5.38+.73*(s==1),wood,8)
            if s>0 and j<3:
                rod((x,1.38,.94),(x+3,1.38,.94),.14,wood)
            if j<3: rod((x,s*1.38,-1.85),(x+3,s*1.38,-.32),.14,wood)
    for j in [-8,-4]:
        for y in [-1.42,1.42]:
            tube(j,y,-4,.13,.129,6.66,clad,8)
        block((j,0,2.61),(.21,3.92,.19))
        for s in [-1,1]:
            rod((j,0,3.72),(j,2.18*s,2.45),.17,wood)
            rod((j,1.46*s,1.87),(j,.75*s,2.56),.13,wood)
    for s in [-1,1]:
        block((-6,s*1.13,3.21),(5.27,2.58,.16),tile,Matrix.Rotation(-s*.53,4,'X'))
    block((-6,-1.43,1.56),(4.3,.19,.15))
    for n in range(7):
        rod((-7.71+n*.55,-1.43,1.55),(-7.78+n*.55,-1.44,.52+.35*cos(n)),.083,lime)
    # The end block of the deck now has a timber gangway. Its slope
    # connects to the existing gravel lip. Both sills sit below the
    # upper planks, so a small step cannot snag the player capsule.
    pitch(9.92,14.32,-.06,-.141,0.,2.18,wood,.127)
    for y in [-1.07,1.07]:
        pitch(9.80,14.32,-.10,-.181,y,.14,steel,.236)
        rod((10.3,y,-.07),(10.3,y,.96),.09,steel)
        rod((13.6,y,-.155),(13.6,y,.91),.09,steel)
        rod((10.29,y,.91),(13.61,y,.85),.086,paint)
    for i in range(11):
        x=10.21+.36*i
        block((x,0,.002-(x-9.92)*.0184),(.061,1.99,.012),steel)
    export('fish_stage')

def winch():
    # Tall cable headframe with two sheaves over a masonry mine entry.
    for s in [-1,1]:
        x=s*2.38
        block((x,0,1),(1.62,7.24,6.22),tile)
        for y in [-3.7,0,3.7]:
            rod((x+s*1.82,y,-2.6),(x+s*.79,y,4.43),1.11,stone)
        for y in [-2.56,2.56]:
            rod((x*1.06,y,4.19),(x*.58,y*.51,13.4),.34,paint)
        for h in range(3):
            z=4.41+h*3.
            a,b=2.49-h*.37,2.54-h*.41
            rod((s*a,b,z),(s*a,-b,z),.23,steel)
            rod((s*a,b,z),(s*(a-.37),.41-b,z+3.),.18,paint)
        block((x*.62,0,13.65),(.38,4.56,.35))
        pitch(0,s*2.36,16.46,15.31,0.,5.14,tile)
        for t in [-1,1]:
            rod((x*.62,t*1.67,13.5),(x*.62,t*1.67,15.61),.176,wood)
        def rim(i):
            return s*.79,1.34*cos(i*pi/9),12.07+1.34*sin(i*pi/9)
        for i in range(18):
            rod(rim(i),rim(i+1),.211,paint)
            if i%3==0:rod((s*.79,0,12.07),rim(i),.109,steel)
        rod(rim(0),(s*.79,1.34,.18),.067,steel)
    rod((-1.7,0,12.07),(1.7,0,12.07),.33,steel)
    for h in (4.2,13.4):
        block((0,0,h),((7.36 if h<6 else 4.32),(8.14 if h<6 else 4.56),.58),stone if h<6 else wood)
    for i in range(11):
        a,b=pi*i/11,pi*(i+1)/11
        rod((1.59*cos(a),-3.63,2.02+1.67*sin(a)),(1.59*cos(b),-3.63,2.02+1.67*sin(b)),.43,stone,.78)
    block((0,3.5,1.88),(3.72,.34,4.76),tile)
    for x in [-1.48,-.74,0,.74,1.48]:
        block((x,-2.77,1.31),(.113,.13,4.01),steel)
    for z in [.47,2.44]: block((0,-2.8,z),(3.54,.18,.16),paint)
    export('cable_pit')

def crib():
    # Battered bank revetment, individual stone ribs and a walkable top.
    for j in range(-2,3):
        x=3.45*j
        block((x,0,-.15),(3.44,1.54,4.45),tile)
        block((x,0,2.15),(3.46,1.94,.26),stone)
        rod((x,-2.23,-2.4),(x,-1.12,2.02),.87,stone)
        block((x,0,2.65),(.14,.14,1.18),steel)
    for z in [2.66,3.12]:block((0,0,z),(13.91,.12,.109),paint)
    export('battered_wall')

if '--fishery' in sys.argv:
    fishery()
else:
    granary()
    tower()
    palisade()
    keeper()
    radar()
    fishery()
    winch()
    crib()
