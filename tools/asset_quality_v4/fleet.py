"""Repack the pinned fleet without touching production paths or kinematics."""
from mesh import *
import re
from scipy.spatial import ConvexHull
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image,ImageDraw
from collections import Counter

base=R/'assets/transport'
keys='pacific saloon courier country swiftlet livery porter vector'.split()
def spec(key):
    text=(R/'native/transport/garage'/('coach.gd' if key=='pacific' else 'catalog.gd')).read_text()
    row=text.split('"key":"'+key+'"')[1].split('}')[0]
    def get(k):
        s=row.split('"'+k+'":')[1]
        if s.startswith('Vector3'):return list(map(float,s[8:].split(')')[0].split(',')))
        return float(s.split(',')[0])
    return {k:get(k) for k in 'track front rear radius hinge width column eye blade slope nose seat extent'.split()}

def source(k):
    return base/('pacific' if k=='pacific' else 'road/'+('v3/' if keys.index(k)>=4 else '')+k)

def glyphs():
    # Original condensed strokes. No registration data or fonts.
    lines={'M':'06 00 23 40 46','X':'00 46/40 06','K':'00 06/40 03 46',
           '4':'30 05 45/30 36','8':'10 30 41 42 33 13 02 01 10/13 04 05 16 36 45 44 33',
           '1':'02 20 26/06 46','5':'40 00 03 33 44 45 36 16 05'}
    im=Image.new('RGB',(2048,512),'#dcdcd2');g=ImageDraw.Draw(im)
    g.rounded_rectangle([13,12,2035,500],41,outline='#262930',width=14)
    g.line((1544,15,1544,495),'#292d31',14)
    for c,x in zip('M481XK51',[95,365,609,854,1102,1335,1608,1815]):
        last=x>1544
        for path in lines[c].split('/'):
            g.line([(x+int(p[0])*(39 if last else 42), (110 if last else 77)+int(p[1])*(45 if last else 59)) for p in path.split()],'#16212a',width=39,joint='curve')
    im.resize((512,128),Image.Resampling.LANCZOS).save(V/'M481.png')

def clean(attrs,tri,paint=False):
    p=attrs['POSITION'];n=attrs['NORMAL']
    # Keep authored hard splits. Merge shading at duplicated smooth seam edges.
    _,ids=np.unique(np.round(p,5),axis=0,return_inverse=True);ids=ids.ravel()
    _,which=np.unique(np.sort(ids[tri],axis=1),axis=0,return_index=True)
    tri=tri[np.sort(which)]
    if paint:
        avg=np.zeros_like(n)
        np.add.at(avg,ids,n)
        blend=unit(avg[ids])
        mask=(blend*n).sum(1)>.978
        n[mask]=blend[mask]
    a,b,c=p[tri].transpose(1,0,2)
    bad=(np.cross(b-a,c-a)*n[tri].mean(1)).sum(1)<0
    tri[bad]=tri[bad,::-1]
    if 'TANGENT' in attrs:
        t=attrs['TANGENT'][:,:3]
        t[:]=unit(t-n*(t*n).sum(1,keepdims=True))
    return compact(attrs,tri)

def clearance(a,t,origin,fascia):
    # Clear every triangle touching the wheel/knuckle cylinder, not just
    # vertices inside it. Only modify the forward cabin, never the seats.
    p=a['POSITION']
    xyz=p-origin
    z=xyz[:,2]
    lo=xyz[t].min(1);hi=xyz[t].max(1)
    near=(np.linalg.norm(np.maximum(np.maximum(lo[:,:2],-hi[:,:2]),0),axis=1)<.228)
    near&=(hi[:,2]>-.148)&(lo[:,2]<.192)
    near&=hi[:,1]>-.188
    touched=np.unique(t[near]); touched=touched[z[touched]>-.148]
    if fascia:
        # Keep the full-width fascia, lip and vent slats together. Moving just
        # one side of a long pair of triangles leaves a diagonal across the rim.
        _,w=np.unique(p.round(5),axis=0,return_inverse=True)
        w=w.ravel();q=w[t]
        graph=coo_matrix((np.ones(q.size),(q.ravel(),np.roll(q,1,axis=1).ravel())))
        _,labels=connected_components(graph,directed=False)
        island=labels[w]
        for j in np.unique(island):
            row=np.flatnonzero(island==j)
            if xyz[row,1].max()<.125:
                p[row,2]=origin[2]-.207+.43*z[row]
            elif xyz[row,1].min()<.08:
                # Sweep the foot of both A-pillars to the new glazing return.
                p[row,2]-=.166*np.clip((.26-xyz[row,1])/.22,0.,1.)
        touched=np.flatnonzero(abs(p[:,2]-origin[2]-z)>.00001)
    else:
        p[touched,2]=origin[2]-.149+.025*np.tanh((z[touched]+.148)*2.)-.025
    # Re-establish split normals only in the reshaped region.
    v,w,x=p[t].transpose(1,0,2)
    face=np.cross(w-v,x-v)
    n=np.zeros_like(p)
    for i in t.T:np.add.at(n,i,face)
    ok=touched[np.linalg.norm(n[touched],axis=1)>1e-9]
    a['NORMAL'][ok]=unit(n[ok])
    return len(touched)
def parts(d,k,tier,specs):
    path=source(k)/(tier+'.glb')
    pieces=list(Doc(path).pieces())
    if tier!='far' and k in keys[4:]:
        pieces+= [row for row in Doc(base/'road/v3/voyage'/(tier+'.glb')).pieces() if row[0]=='Reveal_'+k]
    cabin=d.mat('Upholstery','434348',.83)
    mat={'Coach':d.mat('Enamel','435667',.32,.52),'Panes':d.mat('Laminated','4f6867',.14,0,0,.21),
        'Beam':d.mat('Lens','dbcaa0',.21,.22),'Tail':d.mat('TailLens','981612',.26,.17),
        'Trim':cabin,'Steer':d.mat('Grip','24242b',.58),'Rim':d.mat('Tread','202329',.846),
        'Hub':d.mat('Alloy','737777',.35,.79)}
    for n in ['L','R']:
        mat.update({'Leaf'+n:mat['Coach'],'Inner'+n:cabin,'Light'+n:mat['Panes']})
    changed={}; bounds={}
    for label,a,t in pieces:
        if label=='Plate':continue
        p=a['POSITION']
        if k=='vector' and label in ['Trim','Reveal_vector']:
            changed[label]=clearance(a,t,np.array(specs['column']),label=='Reveal_vector')
        if k=='porter' and label=='Panes' and tier!='far':
            pane=p[(p[:,2]<-1.55)&(p[:,1]>1.32)]
            outline=pane[ConvexHull(pane[:,:2]).vertices]
            trim=Draw(d)
            gasket=d.mat('EPDM','1c2429',.81)
            for j,x in enumerate(outline):
                trim.rod(gasket,outline[j-1]+[0,0,.014],x+[0,0,.014],.022,8)
            trim.emit('Weatherseal')
        if k=='porter' and label=='Reveal_porter':
            # Original reveal consisted of two crossing tubes per side.
            # Remove the inner parallel strip before fitting the continuous seal.
            _,w=np.unique(p.round(5),axis=0,return_inverse=True)
            w=w.ravel();q=w[t]
            graph=coo_matrix((np.ones(q.size),(q.ravel(),np.roll(q,1,axis=1).ravel())))
            count,labels=connected_components(graph,directed=False)
            island=labels[w]; omit=[]
            for i in range(count):
                v=p[island==i]
                if np.ptp(v[:,1])>.45 and v[:,1].max()<1.837:omit.append(i)
            assert len(omit)==2,omit
            t=t[~np.isin(island[t[:,0]],omit)]
        if label.startswith('Rim'):
            # Preserve contact vertices and donor wheel width, split by bead radius.
            r=np.linalg.norm(p[:,1:],axis=1)/specs['radius']
            hub=r[t].max(1)<.733
            if hub.any():
                aa,ii=clean(a,t[hub]);d.obj('Hub'+label[-1],[d.prim(aa,ii,mat['Hub'])])
                t=t[~hub]
        a,t=clean(a,t,label.startswith(('Coach','Leaf')))
        d.obj(label,[d.prim(a,t,mat.get(label,cabin))])
        bounds[label]=[p.min(0).tolist(),p.max(0).tolist()]
    if tier!='far':
        # Mount the fictitious plate to the centre bumper, outside its front
        # and rear faces, keeping the datum of the original Pacific plate.
        shell=np.vstack([a['POSITION'] for key,a,_ in pieces if key in ('Coach','Trim')])
        pilot=Draw(d); frame=Draw(d)
        for side in [-1,1]:
            y=.54 if k not in ['courier','porter','country'] else .667
            pts=shell[(abs(shell[:,0])<.335)&(abs(shell[:,1]-y)<.161)]
            if not len(pts):pts=shell
            z=side*((pts[:,2]*side).max()+.017)
            frame.block(mat['Rim'],(0,y,z),(.464,.127,.026))
            for x in [-.223,.223]:
                frame.rod(mat['Hub'],[x,y,z],[x,y,z+side*.019],.005,8)
            z+=side*.014
            pilot.panel(d.mat('Registration','e2e2dd',.48),[-.216*side,y-.054,z],[.216*side,y-.054,z],[.216*side,y+.054,z],[-.216*side,y+.054,z])
        pilot.emit('Plate');frame.emit('PlateSurround')
    return dict(input=str(path.relative_to(R)),sha256=digest(path),changed_vertices=changed)

if __name__=='__main__':
    glyphs()
    report={}
    for k in keys:
        s=spec(k)
        report[k]=dict(contract=s,candidates={})
        for tier in profiles:
            d=Doc();row=parts(d,k,tier,s)
            d.node('DriverEye',s['eye']);d.node('ColumnDatum',s['column'])
            for side,sign in [('L',-1),('R',1)]:
                d.node('Hinge'+side,np.array(s['hinge'])*[sign,1,1])
            out=V/k/(tier+'.glb');d.save(out)
            row.update(file='res://'+str(out.relative_to(R)),sha256_v4=digest(out))
            report[k]['candidates'][tier]=row
        print(k,report[k]['candidates']['mobile']['changed_vertices'])
    (V/'fleet.json').write_text(json.dumps(report,indent=2)+'\n')
