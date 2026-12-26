"""Bake original branch architecture into native glTF meshes.
CC0 Poly Haven photographic textures are credited in assets/environment/SOURCES.json.
Only used for authoring; the game does not need Python, JS or a runtime generator.
"""
from pathlib import Path
import struct, math, json, random
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
D=ROOT/'assets/environment'
Y=np.array([0.,1.,0.])
def v(x,y,z):return np.array([x,y,z],float)
def norm(p):return p/max(1e-8,np.linalg.norm(p))
def rot(a):return v(math.cos(a),0,math.sin(a))
def frame(t):
    a=norm(np.cross(t,Y if abs(t[1])<.92 else v(1,0,0)))
    return a,np.cross(t,a)

class Geometry:
    def __init__(self):self.v=[];self.i=[]
    def vertex(self,p,n,uv,shade=1.):
        self.v.append([*p,*n,*uv,shade,shade,shade,1.]);return len(self.v)-1
    def tube(self,points,radii,sides,seed):
        rng=random.Random(seed);base=len(self.v);length=0.
        ridge=[rng.uniform(.82,1.18) for _ in range(sides)]
        for j,p in enumerate(points):
            t=norm(points[min(j+1,len(points)-1)]-points[max(j-1,0)])
            a,b=frame(t)
            if j:length+=np.linalg.norm(points[j]-points[j-1])
            for i in range(sides+1):
                angle=math.tau*i/sides; N=norm(a*math.cos(angle)+b*math.sin(angle))
                self.vertex(p+N*radii[j]*ridge[i%sides],N,(i/sides,length*.65),.78 if j==0 else 1.)
        for j in range(len(points)-1):
            for i in range(sides):
                a=base+j*(sides+1)+i;b=a+sides+1
                self.i.extend([a,a+1,b,a+1,b+1,b])
    def leaf(self,start,tip,width,rotation,shade,crop=0):
        t=norm(tip-start);a,b=frame(t)
        u=(a*math.cos(rotation)+b*math.sin(rotation))*width*.5
        n=norm(np.cross(u,t)+Y*.46)
        j=len(self.v);u0=crop/4.;u1=(crop+1)/4.
        self.vertex(start-u,n,(u0,1),shade)
        self.vertex(start+u,n,(u1,1),shade)
        self.vertex(tip+u,n,(u1,0),shade)
        self.vertex(tip-u,n,(u0,0),shade)
        self.i.extend([j,j+1,j+2,j,j+2,j+3])

def tree(seed,broad,far):
    r=random.Random(seed);bark=Geometry();leaf=Geometry()
    H=10.;bend=v(r.uniform(-.6,.6),0,r.uniform(-.6,.6))
    trunk=[v(0,0,0),bend*.18+Y*1.6,bend*.5+Y*4.1,bend*.8+Y*6.8,bend+Y*9.8]
    bark.tube(trunk,[.40,.26,.19,.115,.009],8 if far else 12,seed)
    for i in range(4 if far else 7):
        base=rot(math.tau*i/7.+r.uniform(-.3,.3))
        bark.tube([base*.8+Y*.02,base*.43+Y*.12,Y*.46],[.055,.14,.23],5,seed+i)
    if broad:
        # Uneven spreading broadleaf crown: major forks, tapered side limbs,
        # smaller twigs and hanging photographically masked compound leaves.
        for n in range(11 if far else 18):
            h=2.45+5.1*n/(11 if far else 18)
            angle=n*2.399+r.uniform(-.2,.2)
            d=rot(angle);s=np.cross(d,Y)
            extent=(1.4+2.9*math.sin(math.pi*min(1.,(h-1.4)/8.5)))*r.uniform(.76,1.12)
            p=Y*h+bend*(h/10);mid=p+d*extent*.43+Y*r.uniform(.48,.85)
            tip=p+d*extent+Y*r.uniform(.63,1.57)+s*r.uniform(-.6,.6)
            bark.tube([p,mid,tip],[.16*(1-h/13),.07,.009],5 if far else 8,n+seed)
            for j in range(3 if far else 6):
                turn=(-1)**j
                f=.30+.68*j/(3 if far else 6)
                root=mid*(1-f)+tip*f
                end=root+d*r.uniform(.42,.97)+s*r.uniform(.55,1.38)*turn+Y*r.uniform(.2,.85)
                bark.tube([root,(root+end)*.5+Y*.15,end],[.046,.023,.006],4 if far else 6,n*27+j)
                for k in range(5 if far else 10):
                    t=r.uniform(.0,1.)
                    origin=root*(1-t)+end*t
                    a=rot(r.uniform(0,math.tau))
                    a=norm(a+Y*r.uniform(-.56,.7))
                    length=r.uniform(.65,1.12)*(1.20 if far else 1.)
                    leaf.leaf(origin,origin+a*length,length*.60,r.uniform(0,math.tau),r.uniform(.73,1.15),r.randrange(4))
    else:
        for n in range(7 if far else 13):
            h=1.8+7.6*n/(7 if far else 13)
            radius=(3.25*(1-h/10)+.16)*r.uniform(.82,1.15)
            for j in range(5 if far else 7):
                d=rot(j*math.tau/(5 if far else 7)+n*2.399+r.uniform(-.18,.18))
                s=np.cross(d,Y);p=Y*h+bend*(h/10)
                trunk_tip=p+d*radius*.40-Y*radius*.16
                branch_tip=p+d*radius+Y*.12
                bark.tube([p,trunk_tip,branch_tip],[radius*.038,radius*.025,.002],4 if far else 6,j+13*n)
                for k in range(2 if far else 5):
                    f=.35+.60*k/(2 if far else 5)
                    start=trunk_tip.lerp(branch_tip,f) if hasattr(trunk_tip,'lerp') else trunk_tip*(1-f)+branch_tip*f
                    size=radius*(.66-.20*f)
                    for side in [-1,1]:
                        end=start+d*size*.62+s*size*.63*side-Y*size*.14
                        leaf.leaf(start,end,size*.9,r.uniform(-1.2,1.2)+math.pi*.5,r.uniform(.74,1.13),r.randrange(4))
                        if not far:
                            leaf.leaf(start,end+Y*.23,size*.78,r.uniform(-.4,.4),r.uniform(.8,1.14),r.randrange(4))
        for j in range(5):
            a=rot(j*math.tau/5.)
            leaf.leaf(Y*8.9,Y*10.2+a*.38,.76,j,1.,j%4)
    return bark,leaf

def save(path,parts):
    data=bytearray();views=[];access=[];prims=[]
    for g in parts:
        A=np.asarray(g.v,dtype='<f4')
        def stream(arr,typ,component=5126,target=34962):
            offset=len(data);raw=arr.tobytes();data.extend(raw);data.extend(b'\0'*(-len(data)%4))
            views.append({'buffer':0,'byteOffset':offset,'byteLength':len(raw),'target':target})
            ac={'bufferView':len(views)-1,'componentType':component,'count':len(arr),'type':typ}
            if typ=='VEC3':ac.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
            access.append(ac);return len(access)-1
        attr={k:stream(A[:,st:en].copy(),typ) for k,st,en,typ in [('POSITION',0,3,'VEC3'),('NORMAL',3,6,'VEC3'),('TEXCOORD_0',6,8,'VEC2'),('COLOR_0',8,12,'VEC4')]}
        index=stream(np.asarray(g.i,dtype='<u4'),'SCALAR',5125,34963)
        prims.append({'attributes':attr,'indices':index,'material':len(prims)})
    js={'asset':{'version':'2.0','generator':'negrWinter native forest authoring'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':path.stem,'mesh':0}],'meshes':[{'primitives':prims}],'materials':[{'name':'Wood'},{'name':'Foliage','doubleSided':True}],'buffers':[{'byteLength':len(data)}],'bufferViews':views,'accessors':access}
    b=json.dumps(js,separators=(',',':')).encode();b+=b' '*(-len(b)%4)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(b)+len(data))+struct.pack('<I4s',len(b),b'JSON')+b+struct.pack('<I4s',len(data),b'BIN\0')+data)
    print(path.name,sum(len(g.i)//3 for g in parts),'triangles')

if __name__=='__main__':
    for broad,kind in [(True,'broadleaf'),(False,'silver_fir')]:
        for variant in range(2):
            for far in [False,True]:
                save(D/f'{kind}_{variant}_{"far" if far else "near"}.glb',tree(4813+variant*113,broad,far))
