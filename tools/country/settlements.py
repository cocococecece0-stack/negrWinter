"""Original metre-scale compound extensions. Run in Blender 4.3+
blender -b -t 2 --factory-startup --python-exit-code 1 -P tools/country/settlements.py
Keep the PR107 building origins, walls and original interactable apertures.
"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from fabrication import *
snow,glass,lime,clad=range(6,10)
def fence(x,y,end,axis=1):
    for i in range(end+1):
        a=x+(i*2 if axis else 0)
        b=y+(0 if axis else i*2)
        block((a,b,.41),(.16,.16,1.81))
        if i:
            for h in [.29,.83]:
                block((a-axis,b-(1-axis),h),((2 if axis else .083),(.083 if axis else 2),.16),clad)
def truss(x,y,z,rise,span,depth,k):
    for hand in (-1,1):
        rod((x,y,z+rise),(x+hand*span,y,z),.13,k,depth)
        for end in [-1,1]:
            b=y+end*(depth*.5-.04)
            rod((x,b,z+rise-.11),(x+hand*span,b,z-.11),.14,wood)
    block((x,y,z+rise),(.22,depth+.16,.19),steel)
def weatherboard(side):
    # Gable returns and apron flashing with a drip edge.
    for z in range(13):
        block((side*4.11,0,.13+z*.219),(.07,5.68,.197),clad)
    for y in [-2.78,2.78]:
        block((side*4.215,y,1.54),(.085,.2,3.09),lime)
    tube(side*4.45,2.73,.18,.064,.064,2.61,steel,8)
    rod((side*4.46,-3.61,2.81),(side*4.46,3.61,2.81),.116,steel)
    rod((side*4.45,2.73,.26),(side*4.83,2.75,.13),.13,steel)
    for y in [-3.074,3.074]:
        for x in (1.49,3.06):
            block((side*x,y*1.022,1.7),(.148,.083,1.68),lime)
        block((side*2.275,y*1.024,2.562),(1.9,.14,.13),lime)
        block((side*2.275,y*1.055,.894),(1.98,.27,.153),clad)
        for x in [1.18,3.38]:
            block((side*x,y*1.022,1.707),(.416,.08,1.399),clad)
        block((side*2.275,y,1.71),(1.406,.022,1.343),glass)
def cabin(kind):
    for s in [-1,1]:
        weatherboard(s)
        if kind!=2:
            # Settled powder follows the two roof slopes, but leaves the metal edge exposed.
            rod((0,0,4.84),(s*4.51,0,3.12),.114,snow,7.16)
            for j in range(5):
                width=.42+.28*cos(j*2.4)
                block((4.52*s,j*1.43-2.81,3.077),(.19,width+.41,.116),snow)
        else:
            for j in range(-3,4):rod((0,j,4.847),(s*4.49,j,3.14),.055,steel)
    # Porches keep a 1.8 m clear opening with no collision floor across it.
    if kind==0:
        truss(0,-4.23,2.5,.83,1.78,2.64,snow)
        for x in [-1.29,1.29]:
            block((x,-5.15,1.23),(.18,.19,2.6),lime)
            rod((x,-5.15,1.94),(x,-4.43,2.5),.12,wood)
            block((x,-4.21,.66),(.13,2.1,.16),clad)
            for j in range(4):block((x,-3.51-.4*j,.36),(.08,.08,.69),wood)
        fence(-6,-5,5,0)
        fence(6,-5,5,0)
        for x in [-5.18,5.18]:
            block((x,1.4,.37),(.72,2.8,.89),wood)
            block((x,1.4,.85),(.8,2.83,.12),snow)
    if kind==1:
        # Open-ended winter fuel shed, staggered stacked log ends.
        for side in [-2.69,2.69]:
            block((6.61,side,1.11),(.21,.22,2.84),wood)
            rod((6.61,side,1.43),(5.8,side,2.6),.11,wood)
        rod((4.,0,2.91),(7.12,0,2.28),.215,snow,6.38)
        for i in range(5):
            for j in range(5-i//2):
                y=-2.12+j*.46+i*.1
                rod((4.24,y,.27+i*.31),(6.42+.19*cos(i+j),y,.27+i*.31),.32,wood)
        for x in [-2.23,2.23]:
            block((x,-3.58,.45),(1.79,.68,1.02),clad)
            block((x,-3.58,.98),(1.86,.71,.085),snow)
        fence(-6,-5,4,0)
    if kind==2:
        # Enclosed lateral bay of the keeper / weather service house.
        rod((-4,0,2.94),(-6.82,0,2.58),.148,steel,6.12)
        block((-6.36,0,.64),(.16,5.36,1.6),lime)
        block((-6.36,0,1.99),(.09,5.19,1.14),glass)
        for i in range(7):block((-6.39,i*.86-2.58,1.31),(.178,.119,2.77),clad)
        for y in [-2.64,2.64]:block((-5.23,y,1.21),(2.29,.16,2.94),lime)
        for j in range(3):
            tube(5.23,1.18*j-1.2,-.1,.43,.43,1.17,steel,10)
        tube(3.82,2.85,.02,.053,.04,7.88,steel,8)
        for h in [6.62,7.18,7.78]:
            block((3.82,2.85,h),(1.84,.038,.041),steel)
    export(['winter_porch','fuel_shed','keeper'][kind])
for k in range(3):cabin(k)

# Part of the drowned settlement survived on piles. Skewed davit and abandoned
# fishing gantry. The direction alternates with the original house bearings.
for k in range(2):
    for j in range(4):
        y=-4.6+3.1*j
        for x in [-5.61,5.61]:
            tube(x,y,-3,.17,.14,5.7+.7*cos(x+y),wood,9)
        block((0,y,1.77),(11.66,.25,.29),wood)
    for side in [-1,1]:
        block((side*5.,0,2.),(2.1,10.41,.19),clad)
        rod((side*5.6,-4.6,2.01),(side*5.6,4.65,3.47),.14,wood)
    if k==0:
        for x in [-5.55,5.55]:
            block((x,-4.61,3.72),(.18,.16,3.83),paint)
            rod((x,-4.61,3.68),(.57*x,-4.61,5.44),.22,wood)
        block((0,-4.61,5.43),(11.94,.3,.22),wood)
        truss(0,-4.62,5.38,1.4,6.33,1.38,tile)
    else:
        rod((5.18,0,1.48),(5.18,.62,8.64),.25,wood)
        rod((5.18,.54,6.7),(7.44,.54,8.19),.17,steel)
        rod((5.18,.62,8.64),(7.77,.62,8.11),.19,wood)
        rod((7.71,.62,8.11),(7.71,.62,3.06),.032,steel)
        for i in range(7):block((-5.44,2.6,.91+i*.29),(.71,.11,.079),wood)
    export(['warehouse_pier','davit'][k])

# Masonry landing and keeper's gallery. Interrupted arc at the door.
for j in range(18):
    a=j*pi/9
    x,y=cos(a),sin(a)
    mat=Matrix.Rotation(a,4,'Z')
    block((x*5.23,y*5.23,.19),(1.62,1.87,.43),stone,mat)
    if 12<=j<=15: continue
    block((x*5.84,y*5.84,.94),(.084,.084,1.13),steel,mat)
    if j==11:continue
    for h in [.95,1.53]:rod((x*5.84,y*5.84,h),(cos(a+pi/9)*5.84,sin(a+pi/9)*5.84,h),.079,steel)
for x in [-1.52,1.52]:
    block((x,-5.48,1.74),(.21,.23,2.77),paint)
    rod((x,-5.48,2.37),(x,-4.61,3.),.12,wood)
block((0,-3.86,1.7),(2.46,.42,2.54),clad)
truss(0,-4.61,3.09,.78,2.1,2.77,paint)
for j in range(4):block((0,-6.21-.32*j,.17-.061*j),(3.61,.37,.45),stone)
for j in range(10):
    a=j*pi/5
    rod((cos(a)*2.17,sin(a)*2.17,21.98),(cos(a)*3.85,sin(a)*3.85,24.81),.22,steel)
export('watch_platform')

# Counterweight station, catwalks and ring feed.
for z in [3.95,8.31,13.91]:
    for s in [-1,1]:
        block((s*3,0,z),(.91,6.69,.18),steel)
        block((0,s*3,z),(5.2,.91,.18),steel)
        for u in [-3.,0.,3.]:block((3.35*s,u,z+.55),(.11,.11,1.14),paint)
        block((s*3.35,0,z+1.07),(.094,6.5,.09),paint)
        block((0,s*3.22,z+1.07),(6.72,.082,.086),steel)
for i in range(20):block((2.89,2.69,.47+i*.398),(.66,.084,.068),steel)
for x in [2.56,3.22]:block((x,2.69,4.21),(.076,.087,8.22),steel)
for j in range(3):
    x=4.46+j*.83
    tube(x,1.31,-.5,.38,.36,3.34,steel,10)
    tube(x,1.31,2.81,.17,.17,.38,paint,10)
    rod((x,1.31,3.16),(3,1.31,3.87),.12,steel)
for z,r in [(9,1.22),(12,1.21),(15,1.36)]:
    ring(0,0,z,r,paint,.163,10)
export('receiver')

# Inclined stone wing walls and exposed piers along the ravine mouth.
for side in [-1,1]:
    for end in [-1,1]:
        x=side*8.9
        y=end*6.38
        for j in range(6):
            z=5.52-.85*j
            block((x+j*side*.58,y+j*.96*end,z*.5-1.48),(1.63,1.19,z+3.1),stone)
            block((x+j*side*.58,y+j*.96*end,z+.109),(1.77,1.29,.25),tile)
        for j in range(4):
            block((x,y,.12+j*1.16),(1.28,1.11,.89),tile)
    for j in range(4):
        block((side*(8.72-j*.77),0,5.13+j*.93),(.28,12.88,.24),steel)
export('cutwater')
