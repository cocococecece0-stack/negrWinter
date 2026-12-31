"""Original mechanical assets. Neutral wings are built in the Courier bind space.
All motion is local to explicit pivots. No baked-in collision or light nodes.
"""
from mesh import *
from math import sin,cos,pi

def palette(tier):
    global d,brass,steel,night,fire,n,far
    d=Doc()
    n=dict(pc=22,mobile=12,far=6)[tier];far=tier=='far'
    brass=d.mat('Burnished','bf8649',.34,.83)
    steel=d.mat('Gunmetal','5d6a73',.39,.76)
    night=d.mat('Blackened','292d32',.57,.49)
    fire=d.mat('Filament','ffac56',.38,.08,.85)

def pin(m,p,r,length):
    p=np.array(p)
    for z,h,q,mat in [(0,length,r,night),(length*.49,length*.18,r*.79,brass),(-length*.49,length*.18,r*.79,brass),(length*.58,length*.1,r*.45,steel)]:
        if far and z!=0: continue
        m.rod(mat,p+[0,0,z-h*.5],p+[0,0,z+h*.5],q,n)

def stay(m,a,b,r):
    a=np.array(a);b=np.array(b)
    m.rod(steel,a,b,.56*r,n//2)
    if not far:
        m.rod(night,a,a+(b-a)*.56,r,n//2)
        for x in [.05,.46]:
            m.rod(brass,a+(b-a)*x,a+(b-a)*(x+.072),r*1.12,n//2)

def wings(tier):
    palette(tier)
    cloth=d.mat('Sail','9d6242',.79)
    stripe=d.mat('Reef','d2bd90',.81)
    for j in [cloth,stripe]:d.g['materials'][j]['doubleSided']=True
    m=Draw(d)
    for side,s in [('L',-1),('R',1)]:
        p=np.array([s*.134,1.299,.277])
        pin(m,p,.055,.119)
        m.rod(steel,[0,1.18,.19],p,.028,n)
        m.rod(brass,[0,1.41,.159],p,.021,n)
        parent=d.node('Shoulder'+side,p.tolist(),extras={'socket':'wing_'+side.lower()})
        for k in range(2):
            w=Draw(d)
            length=[.768,1.034][k]
            if k:parent=d.node('Elbow'+side,[s*.768,.136,.089],parent)
            # Panel camber is physical and the plated second spar nests behind the first.
            def surface(u,v):
                chord=(.362-.304*u if k else .094+.306*sin(u*2.44)**1.85)
                y=(.03*u-.16*u*u if k else .136*u)-chord*v
                return np.array([s*length*u,y,-.057*sin(pi*v)*sin(.29+u*2.263)])
            cuts=(4 if k else 3) if far else (7 if k else 5)
            for j in range(cuts):
                rows=[np.array([surface(u,v) for v in np.linspace(0,1,3 if far else 8)]) for u in np.linspace(j/cuts,(j+1)/cuts,2 if far else 4)]
                w.loft(stripe if j==cuts-2 else cloth,rows,s<0)
                a=j/cuts;b=(j+1)/cuts
                w.rod(night,surface(a,0),surface(b,0),.021-.009*a,6)
                if not far:
                    w.rod(brass,surface(a,1),surface(b,1),.005,5)
                    for l,r in zip(rows[0],rows[0][1:]):w.rod(steel,l,r,.006,5)
            if k==0:
                w.rod(steel,[s*.768,.136,0],[s*.768,.136,.089],.027,n)
                stay(w,[s*.068,-.046,.021],[s*.639,.101,.021],.021)
            else:
                pin(w,[0,0,0],.043,.068)
                stay(w,[0,-.19,.013],[s*.39,-.023,.013],.015)
                d.node('Tip'+side,surface(1,0).tolist(),parent)
            w.emit(('Outer' if k else 'Inner')+side,parent=parent)
    m.emit('Harness')
    d.save(C/tier/'wings.glb')

def stone(m,mat,p,scale,seed,facets=7):
    # Fractured octagonal strata, inset cap and foot, facets with hard normals.
    rows=[]
    for y,r,twist in [(-1,.05,.04),(-.86,.76,0),(-.53,.94,-.04),(.51,1.,.06),(.91,.78,.1),(1,.025,.093)]:
        ring=[]
        for j in range(facets):
            a=j*2*pi/facets+twist
            f=r*(1+.114*sin(seed+17*j))
            ring.append(np.array([cos(a)*f,y+.075*r*sin(seed+j),-sin(a)*f])*scale+p)
        rows.append(ring)
    for lo,hi in zip(rows,rows[1:]):
        for j in range(facets):m.panel(mat,lo[j-1],lo[j],hi[j],hi[j-1])

def arc(m,mat,a,b,r,y,z,t,w,count):
    # Sweep a chamfered octagonal section around Z.
    poly=[(-.8,-1),(.8,-1),(1,-.8),(1,.8),(.8,1),(-.8,1),(-1,.8),(-1,-.8)]
    rings=[]
    for u in np.linspace(a,b,count+1):
        rings.append([[cos(u)*(r+i*t),y+sin(u)*(r+i*t),z+j*w] for i,j in poly])
    for j in range(8):m.loft(mat,[[row[j-1],row[j]] for row in rings],True)
    idx=np.array([[0,i,i+1] for i in range(1,7)])
    for row,t in [(rings[0],idx),(rings[-1],idx[:,::-1])]:m.surface(mat,row,t,np.array(poly)*.5+.5)

def sentinel(tier):
    palette(tier)
    rock=d.mat('Gneiss','747076',.83);m=Draw(d)
    stone(m,rock,[0,.04,.38],[2.31,2.86,1.31],.73,9)
    for s in [-1,1]:
        stone(m,rock,[s*1.35,1.12,-.5],[.97,1.81,1.12],8*s)
        stone(m,rock,[s*.88,-2.07,0],[.78,1.48,.93],22*s)
        for j in range(3 if not far else 1):
            x=1.77-j*.305
            m.rod(brass,[s*x,1.78,-1.37],[s*(x-.41),.29,-1.75],.129,7)
            m.rod(brass,[s*(x-.41),.29,-1.75],[s*x,-1.53,-1.29],.103,7)
        wing=d.node('Guard'+('L' if s<0 else 'R'),[2.03*s,1.23,0])
        arm=Draw(d)
        pin(arm,[0,0,0],.749,1.64)
        stone(arm,rock,[1.14*s,-.123,0],[1.07,1.48,1.2],3*s)
        stay(arm,[s*.738,-.282,-.96],[s*1.99,-1.846,-.99],.267)
        pin(arm,[s*1.96,-1.693,0],.67,1.504)
        arm.emit('Spaulder'+str(s),parent=wing)
        hand=d.node('Wrist'+('L' if s<0 else 'R'),[s*1.96,-1.693,0],wing)
        f=Draw(d)
        for j in range(2 if far else 3):
            stone(f,rock,[s*(j*.56-.526),-1.49,.12*j],[.396,1.582-.16*j,.778],s*j+4,5)
            if j and not far:
                f.rod(fire,[s*(j*.56-.782),-.472,-.553],[s*(j*.56-.782),-1.967,-.57],.037,6)
        f.emit('Digits'+str(s),parent=hand)
        d.node('Pulse'+str(s),[0,-2.88,0],hand)
    for a in np.linspace(0,pi*2,9)[:-1]:
        arc(m,brass,a+.044,a+.739,1.027,0,-1.86,.13,.164,2 if far else 5)
        if not far:m.rod(fire,[1.15*cos(a),1.15*sin(a),-1.865],[1.474*cos(a+.08),1.492*sin(a+.08),-1.644],.04,5)
    stone(m,night,[0,2.586,-.87],[.828,1.081,.724],17)
    m.emit('Bastion')
    q=Draw(d);stone(q,fire,[0,0,0],[.817,.926,.653],1,9)
    q.emit('Kernel',pos=[0,0,-1.683])
    d.node('Target');d.node('CoreLight',[0,0,-2.306])
    cover=Draw(d);stone(cover,brass,[0,0,0],[.592,.783,.146],78,5)
    cover.emit('Spall',pos=[0,-1.949,-1.104])
    d.save(C/tier/'sentinel.glb')

gate_ids=['rime','harbor','canal','noctis']
def gate(tier,id):
    palette(tier)
    m=Draw(d)
    mat=d.mat('Pier',['93a0ab','867d74','5f726e','514953'][id],.84)
    metal=[steel,night,brass,brass][id]
    # Socket origin at the top of the existing 19 m platform. No threshold.
    for s in [-1,1]:
        x=s*4.39
        m.turn(mat,[(0,1.088,1.192),(.17,1.088,1.192),(.312,.965,1.018),(.664,.939,.944),(.81,.756,.891)],8,(x,0,0))
        for j in range(3):
            h=.791+.911*j
            m.turn(mat,[(h,.72,.81),(h+.06,.779,.849),(h+.846,.779,.849),(h+.905,.716,.81)],8,(x,0,0))
        for y in [.798,3.484]:
            m.turn(metal,[(y-.1,.726,.782),(y-.067,.811,.905),(y+.077,.811,.905),(y+.115,.754,.832)],8,(x,0,0))
            if not far:
                for z in [-.94,.94]:pin(m,[x,y,z],.087,.097)
        if id==0:
            for j in range(3):
                h=4.19-.694*j
                m.rod(steel,[x+s*(1+j*.27),.092,0],[x+s*.433,h,0],.177,6)
                m.rod(d.mat('Frost','abbcc6',.89),[x+.438*s,h+.27,0],[x+.438*s,h-.921,0],.182,7,.009)
        if id==1:
            for z in [-1,1]:
                m.rod(night,[x,.16,z*1.195],[x,1.5,z*1.195],.323,8,.21)
                m.rod(metal,[x,1.45,z*1.195],[x,1.61,z*1.195],.39,8)
                for k in range(2 if far else 4):m.rod(brass,[x,.824+.104*k,z*1.195],[x,.908+.104*k,z*1.195],.301,9)
        if id==2:
            for j in range(3):
                p=[x+s*(1.034+.231*j),0,0]
                m.rod(brass,np.add(p,[0,.028,0]),np.add(p,[0,3.574+.286*j,0]),.097,8)
                stay(m,np.add(p,[0,3.554+.286*j,0]),[x,4.66+.34*j,0],.131)
                for y in [.77,2.686]:m.rod(night,np.add(p,[0,y,0]),np.add(p,[0,y+.18,0]),.146,8)
        if id==3:
            for j in range(3):
                p=[x+s*(.39+.616*j),0,0]
                h=6.6-1.347*j
                m.turn(mat,[(0,.46,.53),(h-.94,.346,.426),(h-.794,.49,.542),(h-.712,.421,.462),(h+.87,.014,.014)],6,p)
                m.rod(brass,np.add(p,[0,h-.73,0]),[0,8.836,0],.104,6)
    for j in range(13):
        arc(m,mat,j*pi/13+.002,(j+1)*pi/13-.002,4.228,3.5,0,.584 if j!=6 else .607,.731 if j!=6 else .898,1 if far else n//3)
    for z in [-.776,.776]:
        arc(m,metal,0,pi,3.787,3.5,z,.08,.103,16 if far else 42)
        if not far:
            arc(m,metal,0,pi,4.622,3.5,z,.083,.078,43)
            for j in range(13):
                u=pi*(j+.5)/13
                pin(m,[4.175*cos(u),3.5+4.175*sin(u),z],.133,.159)
    if id==3:
        arc(m,brass,0,2*pi,.438,8.414,0,.063,.116,18)
    m.emit('Masonry')
    d.node('VFX',[0,3.5,0],extras={'radius_m':3.44})
    for s in [-1,1]:d.node('Foot'+('L' if s<0 else 'R'),[4.39*s,0,0])
    d.save(C/tier/(gate_ids[id]+'.glb'))

if __name__=='__main__':
    for tier in profiles:
        wings(tier);sentinel(tier)
        for i in range(4):gate(tier,i)
