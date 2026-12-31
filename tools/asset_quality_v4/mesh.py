"""Small lossless GLB reader and indexed surface writer. Right handed, metres."""
import json,struct,copy,hashlib
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
R=Path(__file__).resolve().parents[2]
H=R/'assets/characters/hero_v4'
V=R/'assets/vehicles/hero_v4'
S=R/'assets/skins/v4'
C=R/'assets/characters/creatures_v4'
profiles=('mobile','pc','far')
dims={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
types={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def color(h):
    x=np.array(list(bytes.fromhex(h)))/255
    return np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4).tolist()
def rot(axis,radians):
    return Rotation.from_rotvec(unit(np.array(axis))*radians).as_matrix()

class Doc:
    def __init__(self,path=None):
        if path:
            raw=Path(path).read_bytes()
            n=struct.unpack_from('<I',raw,12)[0]
            self.g=json.loads(raw[20:20+n])
            self.buf=bytearray(raw[28+n:])
        else:
            self.g=dict(asset={'version':'2.0','generator':'negrWinter surface tools v4'},scene=0,
                        nodes=[],meshes=[],scenes=[dict(nodes=[])],accessors=[],bufferViews=[])
            self.buf=bytearray()
        self.g.setdefault('materials',[])
    def read(self,i):
        a=self.g['accessors'][i];v=self.g['bufferViews'][a['bufferView']]
        dt=np.dtype(types[a['componentType']]);w=dims[a['type']]
        t=np.ndarray((a['count'],w),dt,self.buf,v.get('byteOffset',0)+a.get('byteOffset',0),
                     (v.get('byteStride',dt.itemsize*w),dt.itemsize)).copy()
        if a.get('normalized'):t=t/np.iinfo(dt).max
        return t
    def put(self,data,tag=''):
        x=np.asarray(data)
        if x.ndim==1:x=x[:,None]
        code=5123 if tag=='JOINTS_0' else (5123 if x.max()<65536 else 5125) if tag=='indices' else 5126
        x=np.ascontiguousarray(x,types[code])
        self.buf+=bytes(-len(self.buf)%4)
        v=self.g['bufferViews'];a=self.g['accessors']
        v.append(dict(buffer=0,byteOffset=len(self.buf),byteLength=x.nbytes))
        self.buf+=x.tobytes()
        a.append(dict(bufferView=len(v)-1,componentType=code,count=len(x),type=list(dims)[list(dims.values()).index(x.shape[1])]))
        if tag=='POSITION':a[-1].update(min=x.min(0).tolist(),max=x.max(0).tolist())
        return len(a)-1
    def mat(self,name,tint='929494',rough=.72,metal=0,lit=0,alpha=1):
        for i,m in enumerate(self.g['materials']):
            if m['name']==name:return i
        m=dict(name=name,pbrMetallicRoughness=dict(baseColorFactor=color(tint)+[alpha],metallicFactor=metal,roughnessFactor=rough))
        if lit:m['emissiveFactor']=(np.array(color(tint))*lit).tolist()
        if alpha<1:m.update(alphaMode='BLEND',doubleSided=True)
        self.g['materials'].append(m)
        return len(self.g['materials'])-1
    def node(self,name,pos=(0,0,0),parent=None,**kwargs):
        i=len(self.g['nodes'])
        self.g['nodes'].append(dict(name=name,translation=list(pos),**kwargs))
        if parent is None:self.g['scenes'][0]['nodes'].append(i)
        else:self.g['nodes'][parent].setdefault('children',[]).append(i)
        return i
    def prim(self,attrs,idx,mat,morphs=None):
        p=dict(attributes={k:self.put(x,k) for k,x in attrs.items()},indices=self.put(idx.reshape(-1),'indices'),material=mat)
        if morphs:p['targets']=[{'POSITION':self.put(x,'POSITION')} for x in morphs.values()]
        return p
    def obj(self,name,prims,pos=(0,0,0),parent=None,**kwargs):
        j=len(self.g['meshes'])
        self.g['meshes'].append(dict(name=name,primitives=prims))
        return self.node(name,pos,parent,mesh=j,**kwargs)
    def pieces(self):
        for n in self.g['nodes']:
            if 'mesh' in n:
                for p in self.g['meshes'][n['mesh']]['primitives']:
                    yield n['name'],{k:self.read(v) for k,v in p['attributes'].items()},self.read(p['indices']).astype(int).reshape(-1,3)
    def save(self,p):
        p.parent.mkdir(exist_ok=True,parents=True)
        self.buf+=bytes(-len(self.buf)%4)
        self.g['buffers']=[{'byteLength':len(self.buf)}]
        data=json.dumps(self.g,separators=(',',':'),allow_nan=False).encode()
        data+=b' '*(-len(data)%4)
        p.write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(data)+len(self.buf)+28,len(data),b'JSON')+data+struct.pack('<I4s',len(self.buf),b'BIN\0')+self.buf)

def area(p,t):
    a,b,c=p[t].transpose(1,0,2)
    return np.linalg.norm(np.cross(b-a,c-a),axis=1)
def compact(a,t):
    t=t[area(a['POSITION'],t)>1e-10]
    used,inv=np.unique(t.flatten(),return_inverse=True)
    return {k:x[used] for k,x in a.items()},inv.reshape(-1,3)
class Draw:
    """Swept sections, bent profiles and indexed panels. One batch per finish."""
    def __init__(self,d):
        self.d=d
        self.groups={}
    def surface(self,mat,verts,tri,uv=None,norm=None):
        p=np.array(verts,dtype=float);t=np.array(tri,dtype=int).reshape(-1,3)
        if norm is None:
            normals=np.zeros_like(p)
            a,b,c=p[t].transpose(1,0,2)
            f=np.cross(b-a,c-a)
            for col in t.T:np.add.at(normals,col,f)
            norm=unit(normals)
        if uv is None:uv=p[:,[0,1]]
        self.groups.setdefault(mat,[]).append((p,np.array(norm),np.array(uv),t))
    def panel(self,mat,a,b,c,d,flip=False):
        self.surface(mat,[a,b,c,d],[[0,2,1],[2,0,3]] if flip else [[0,1,2],[2,3,0]],[[0,1],[1,1],[1,0],[0,0]])
    def block(self,mat,o,size,frame=np.eye(3)):
        p=np.array(o)+np.array([[x,y,z] for x in [-1,1] for y in [-1,1] for z in [-1,1]])*size/2@frame.T
        for f in [[0,1,3,2],[4,6,7,5],[0,4,5,1],[2,3,7,6],[0,2,6,4],[1,5,7,3]]:
            self.panel(mat,*p[f])
    def rod(self,mat,a,b,r,n=10,r2=None):
        a=np.array(a);b=np.array(b);axis=unit(b-a)
        u=unit(np.cross(axis,np.eye(3)[np.argmin(abs(axis))]));v=np.cross(axis,u)
        t=np.arange(n+1)[:,None]*np.pi*2/n
        q=np.cos(t)*u+np.sin(t)*v
        lo=a+q*r;hi=b+q*(r2 if r2 is not None else r)
        self.loft(mat,[lo,hi])
        for z,rev in [(lo,True),(hi,False)]:
            idx=np.array([[0,i,i+1] for i in range(1,n-1)])
            self.surface(mat,z[:-1],idx[:,::-1] if rev else idx, np.column_stack((q[:-1]@u,q[:-1]@v))*.5+.5)
    def loft(self,mat,sections,flip=False):
        w=len(sections[0]);h=len(sections)
        idx=[]
        for j in range(h-1):
            for i in range(w-1):
                a=j*w+i
                idx.extend([[a,a+1,a+w+1],[a+w+1,a+w,a]])
        self.surface(mat,np.vstack(sections),np.array(idx)[:,::-1] if flip else idx,
                     [(x/(w-1),1-y/(h-1)) for y in range(h) for x in range(w)])
    def turn(self,mat,profile,n=16,center=(0,0,0),frame=np.eye(3)):
        t=np.arange(n+1)*2*np.pi/n
        self.loft(mat,[np.column_stack((np.cos(t)*r, t*0+y, -np.sin(t)*r2))@frame.T+center for y,r,r2 in profile])
    def emit(self,name,**kwargs):
        parts=[]
        for mat,groups in self.groups.items():
            x,n,uv,i=zip(*groups);off=np.cumsum([0]+list(map(len,x)))
            attrs,t=compact(dict(POSITION=np.vstack(x),NORMAL=np.vstack(n),TEXCOORD_0=np.vstack(uv)),np.vstack([a+b for a,b in zip(i,off)]))
            parts.append(self.d.prim(attrs,t,mat))
        return self.d.obj(name,parts,**kwargs)
