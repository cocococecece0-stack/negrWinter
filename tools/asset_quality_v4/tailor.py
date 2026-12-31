"""Split the existing licensed MakeHuman portraits at connected pattern seams.
Body frame is the expedition's -Z forward rig. No animation or inventory code.
"""
from mesh import *
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

cuts=['frost','harbor','monsoon','vesper','aviator']
dyes=['50584c','4b706f','b47734','493646','343b40']
people={0:'north12',1:'bakery',2:'relay',4:'broker',5:'barista',6:'gallery',8:'docks',9:'garden',10:'dispatch',12:'smith',13:'market',14:'archive'}
sides=[('l',-1),('r',1)]
def load(tier,index=16):
    root='human_v3/mobile_far' if tier=='far' else 'people_v4/'+tier
    return Doc(R/'assets'/root/('%02d.glb'%index))

def setup():
    template=load('mobile')
    d=Doc();d.g['nodes']=copy.deepcopy(template.g['nodes'][:13])
    skin=template.g['skins'][0]
    ids=skin['joints'][:]
    ip=template.read(skin['inverseBindMatrices'])
    poses=list(np.linalg.inv(ip.reshape(-1,4,4)).transpose(0,2,1))
    d.g['scenes'][0]['nodes']=[12]
    bones={d.g['nodes'][j]['name']:i for i,j in enumerate(ids)}
    def add(name,parent,p):
        x=poses[bones[parent]].copy();x[:3,3]=p
        tr=np.linalg.inv(poses[bones[parent]])@x
        ids.append(d.node(name,tr[:3,3].tolist(),ids[bones[parent]]))
        bones[name]=len(poses);poses.append(x)
    for side,s in sides:
        add('hand_'+side,'fore_'+side,[s*.28,.839,-.037])
        for f,n in enumerate(['thumb','index','middle','ring','little']):
            par='hand_'+side
            for i in range(3):
                name=n+'_'+str(i+1)+'_'+side
                add(name,par,[s*(.242 if not f else .271-.004*i),(.798 if not f else .755)-.032*i,-.085+.023*max(0,f-1)-.004*i])
                par=name
        add('scapula_'+side,'chest',[s*.134,1.299,.177])
        add('wing_'+side,'scapula_'+side,[s*.134,1.299,.277])
        for name,z in [('hem',.16),('belt',-.162)]:
            for j in range(3):
                par='chest' if not j else name+'_'+side+str(j-1)
                add(name+'_'+side+str(j),par,[s*.104,1.31-j*.31,z+j*.046])
    for i in range(4):
        add('scarf_'+str(i),'chest' if i==0 else 'scarf_'+str(i-1),[-.098,1.465-.132*i,-.167-.016*i])
    for n,par,p in [('eyes','head',(0,1.633,-.116)),('tow','chest',(0,1.28,.277)),('pack','chest',(0,1.25,.166)),('watch','fore_l',(-.324,.867,-.035))]:
        add(n,par,p)
    matrices=np.linalg.inv(poses).transpose(0,2,1).reshape(-1,16)
    d.g['skins']=[dict(joints=ids,inverseBindMatrices=d.put(matrices),name='CourierBind',skeleton=12)]
    return d,bones,np.array(poses)
rig,bones,poses=setup()
def write_rig():
    mapping={'Hips':'hips','Spine':'chest','Head':'head'}
    for label,side in [('Left','l'),('Right','r')]:
        for target,source in zip(['UpperArm','LowerArm','Hand','UpperLeg','LowerLeg','Foot'],['arm','fore','hand','thigh','shin','boot']):
            mapping[label+target]=source+'_'+side
        for f in ['Thumb','Index','Middle','Ring','Little']:
            for i,section in enumerate(['Proximal','Intermediate','Distal'] if f!='Thumb' else ['Metacarpal','Proximal','Distal']):
                mapping[label+f+section]=f.lower()+'_'+str(i+1)+'_'+side
    j=rig.g['skins'][0]['joints']
    rows=[]
    for name,i in bones.items():
        par=next((n['name'] for n in rig.g['nodes'] if j[i] in n.get('children',[])),None)
        rows.append(dict(name=name,parent=par,world=poses[i].round(6).tolist()))
    (H/'rig.json').write_text(json.dumps(dict(profile='SkeletonProfileHumanoid',version='nw4.1',rest=rows,map=mapping,order='row-major',units='m',max_weights=4),indent=2)+'\n')
    lines=['[gd_resource type="BoneMap" load_steps=2 format=3]','','[sub_resource type="SkeletonProfileHumanoid" id="H"]','','[resource]','profile = SubResource("H")']
    for label,name in mapping.items():lines.append('bone_map/'+label+' = &"'+name+'"')
    (H/'humanoid.tres').write_text('\n'.join(lines)+'\n')

def influences(p,kind):
    if isinstance(kind,str):return [bones[kind]]*len(p)
    return [bones[kind(v)] for v in p]

def wear(g,draw,name,fn):
    node=draw.emit(name,skin=0)
    mesh=g.g['meshes'][-1]
    for part in mesh['primitives']:
        a=part['attributes'];p=g.read(a['POSITION'])
        ids=np.zeros((len(p),4),int);w=np.zeros_like(ids,float)
        canonical=influences(p,fn)
        order=[g.g['nodes'][j]['name'] for j in g.g['skins'][0]['joints']]
        lookup={b:order.index(k) for k,b in bones.items() if k in order}
        ids[:,0]=[lookup[j] for j in canonical];w[:,0]=1
        a.update(JOINTS_0=g.put(ids,'JOINTS_0'),WEIGHTS_0=g.put(w))

def shapes(a):
    uv=a['TEXCOORD_1'];x,y,z=a['POSITION'].T
    eye=(uv[:,0]>.001)&(uv[:,0]<.5)
    mouth=(uv[:,0]>.5)&(uv[:,0]<.99)
    blink=np.zeros_like(a['POSITION']);jaw=blink.copy()
    blink[eye,1:]=(uv[eye]-[.25,.5])/12.
    jaw[mouth,1:]=(uv[mouth]-[.75,.5])/5.04
    lip=np.exp(-((y-1.558)/.023)**2-((z+.113)/.034)**2-(x/.047)**4)
    smile=jaw*.08;smile[:,1]+=.006*lip*np.clip(abs(x)/.026,0,1);smile[:,0]+=.003*lip*np.sign(x)
    oh=jaw*.61;oh[:,2]-=lip*.005;oh[:,0]-=.22*lip*x
    press=jaw*-.09;press[:,2]-=.002*lip
    return {'Blink':blink,'Smile':smile,'AA':jaw*.88,'OH':oh,'MBP':press}

def primitive(g,name,attrs,t,face=False,finish=None):
    a,t=compact(attrs,t)
    morphs=shapes(a) if face else None
    m=g.mat('Wardrobe','a28771') if finish is None else finish
    g.obj(name,[g.prim(a,t,m,morphs)],skin=0)
    if face:g.g['meshes'][-1].update(extras=dict(targetNames=list(morphs)),weights=[0]*len(morphs))

def eyes(g,attrs,lane):
    # Separate lash strip and tear catch on each original eye. Blink follows
    # the same target as the eyelid; no full translucent head overlay.
    m=Draw(g)
    for _,s in sides:
        pts=attrs['POSITION'][(lane==4)&(attrs['POSITION'][:,0]*s>0)]
        c=(pts.min(0)+pts.max(0))*.5
        z=pts[:,2].min()-.001
        for j in range(10):
            x0=-.012+j*.0024;x1=x0+.0024
            f=lambda x:[c[0]+x,c[1]+.0043-.003*(x/.012)**2,z+.004*(x/.012)**2]
            m.rod(g.mat('Lashes','251a19',.74),f(x0),f(x1),.00075,5)
        m.rod(g.mat('Tear','bdcfcd',.075,.1),[c[0]-.002,c[1]+.002,z],[c[0]-.002,c[1]+.002,z-.0009],.00125,8)
    wear(g,m,'Waterline','head')
    mesh=g.g['meshes'][-1]
    mesh.update(extras=dict(targetNames=['Blink']),weights=[0])
    for q in mesh['primitives']:
        p=g.read(q['attributes']['POSITION'])
        q['targets']=[{'POSITION':g.put(np.tile([0,-.007,.004],(len(p),1)),'POSITION')}]

def paths(a,t):
    v,w=np.unique(a['POSITION'].round(4),axis=0,return_inverse=True)
    q=w.ravel()[t]
    graph=coo_matrix((np.ones(q.size),(q.ravel(),np.roll(q,1,axis=1).ravel())),shape=(len(v),len(v)))
    _,labels=connected_components(graph,directed=False)
    return labels[w.ravel()]

def anatomy(tier):
    src=load(tier);_,a,t=next(src.pieces())
    names=[src.g['nodes'][i]['name'] for i in src.g['skins'][0]['joints']]
    a['JOINTS_0']=np.array([bones[name] for name in names])[a['JOINTS_0']]
    u=(a['TEXCOORD_0'][:,0]//2).astype(int);lane=u[t[:,0]]
    cloth=t[lane==0]
    labels=paths(a,cloth)
    pants=np.isin(labels[cloth[:,0]],labels[(u==0)&(a['POSITION'][:,1]<.58)])
    d=copy.deepcopy(rig)
    primitive(d,'Portrait',a,t[np.isin(lane,[1,4])],tier!='far')
    if tier!='far':eyes(d,a,u)
    d.save(H/tier/'courier.glb')
    d=copy.deepcopy(rig)
    primitive(d,'HairCards',a,t[lane==2]);d.save(H/tier/'hair.glb')
    d=copy.deepcopy(rig)
    primitive(d,'Downward',a,np.vstack([cloth[pants],t[lane==3]]))
    d.save(H/tier/'lower.glb')
    return a,t,lane,cloth[~pants]

def accessory(tier,a,t,lane,kind,index):
    d=copy.deepcopy(rig);m=Draw(d);n={'mobile':14,'pc':24,'far':7}[tier]
    metal=d.mat('OxidisedBrass','b7894a',.37,.77)
    piping=d.mat('Welt','393332',.52)
    if kind=='pack':
        mat=d.mat('Canvas','354f52' if index else '704933',.86)
        r=.165-.028*index
        m.turn(mat,[(.975,r*.75,.071),(1.02,r,.099),(1.313,r,.101),(1.377,r*.79,.081),(1.381,.01,.01)],n,(0,0,.211))
        m.turn(piping,[(1.064,r+.003,.102),(1.079,r+.003,.102)],n,(0,0,.211))
        for s in [-1,1]:
            m.block(piping,[.07*s,1.18,.304],[.029,.32,.016])
            m.block(metal,[.07*s,1.202,.318],[.04,.046,.013])
            path=[[.115*s,1.304,.246],[.139*s,1.459,.102],[.15*s,1.482,-.055],
                  [.15*s,1.362,-.148],[.15*s,1.184,-.185],[.179*s,1.052,-.152],[.153*s,1.007,.15]]
            for u,v in zip(path,path[1:]):
                l=np.array([.022,0,0])
                m.panel(piping,u-l,u+l,v+l,v-l)
                if tier!='far':m.rod(mat,u+l,v+l,.004,6)
            m.block(metal,[s*.149,1.184,-.19],[.049,.026,.011])
        d.g['materials'][piping]['doubleSided']=True
        if index:m.rod(mat,[-.181,1.372,.221],[.181,1.372,.221],.065,n)
        else:
            web=d.mat('Webbing','51473d',.94)
            d.g['materials'][web]['doubleSided']=True
            for h in [1.26,1.055]:
                for sign in (-1,1):
                    m.panel(web,[0,h-.012,-.178],[sign*.148,h-.012,-.154],
                            [sign*.148,h+.012,-.154],[0,h+.012,-.178],sign<0)
                if tier!='far':m.block(metal,[0,h,-.182],[.032,.024,.006])
            # Canvas flap and pocket stay against the rear of the bag.
            m.turn(mat,[(1.026,.085,.022),(1.051,.108,.034),(1.172,.108,.033),
                        (1.192,.100,.026)],n,(0,0,.307))
            if tier!='far':
                for sign in (-1,1):m.rod(web,[sign*.079,1.052,.342],[sign*.079,1.177,.342],.0025,6)
        wear(d,m,'Pack','chest')
    elif kind=='scarf':
        warm=d.mat('Wool','783538' if not index else 'a88351',.96)
        # One folded neck wrap with turned-under edges. The loose end
        # tucks inside the return, then swings clear of the parka pockets.
        trim=Draw(d)
        loops=[]
        for y,rx,rz in [(1.391,.118,.142),(1.402,.162,.155),(1.414,.172,.161),
                         (1.438,.169,.158),(1.45,.163,.155),(1.454,.168,.16),
                         (1.48,.151,.152),(1.498,.142,.148),(1.503,.121,.134),
                         (1.485,.111,.122),(1.419,.109,.126)]:
            loops.append([[rx*np.cos(u),y+.022*np.cos(u-.42)-.009*np.sin(2*u)-.005*np.sin(6*u),
                           -.033-rz*np.sin(u)] for u in np.linspace(0,2*np.pi,n*2+1)])
        trim.loft(warm,loops)
        wear(d,trim,'KnitLoop','scarf_0')
        rings=[]
        for j in range(16):
            u=j/15
            y=1.477-u*(.437 if not index else .326)
            rings.append([[-.069-.027*u+.056*i+.009*np.sin(j*.54),y+.011*i-.006*np.cos(4*i),
                           -.146-.09*np.sin(min(u*4.,1.57))+.009*np.cos(i*5+j*.36)+.011*i*i]
                           for i in np.linspace(-1,1,9)])
        m.loft(warm,rings)
        d.g['materials'][warm]['doubleSided']=True
        if tier!='far':
            for j,p in enumerate(rings[-1]):
                m.rod(warm,p,np.add(p,[.003,-.026-.004*(j%2),.006]),.004,5)
            for j in (12,13):
                m.loft(d.mat('Selvedge','72463d',.94),[np.array(rings[j])+[0,0,-.001],
                    np.array(rings[j])+[0,-.005,-.002]])
        wear(d,m,'ScarfCloth',lambda p:'scarf_'+str(int(np.clip(round((1.465-p[1])/.132),0,3))))
    elif kind=='visor':
        glass=d.mat('Visor','e8ab61' if index else 'b3b8a2',.11,.19,0,.29)
        sections=[]
        for y in [1.595,1.669]:
            r=[[.09*np.sin(x),y+.012*abs(x),-.139+.09*(1-np.cos(x))] for x in np.linspace(-1.51,1.51,n)]
            sections.append(r)
            for a0,b in zip(r,r[1:]):m.rod(metal if index else piping,a0,b,.0046,6)
        m.loft(glass,sections)
        for s in [-1,1]:m.rod(piping,[s*.09,1.646,-.058],[s*.083,1.636,.039],.008,6)
        wear(d,m,'FlightShield','head')
    else:
        gloves=t[lane==8]
        a={k:v.copy() for k,v in a.items()}
        p=a['POSITION']
        for side,s in sides:
            mask=np.flatnonzero((p[:,0]*s>0)&(p[:,1]<.85))
            pts=p[mask]
            fingers=[k for k in bones if k.endswith('_'+side) and k[-3].isdigit()]
            joint=np.array([bones[k] for k in fingers]+[bones['hand_'+side]])
            dist,near=cKDTree(poses[joint,:3,3]).query(pts,k=2)
            w=np.exp(-(dist-dist[:,0:1])/.011)
            a['JOINTS_0'][mask,:2]=joint[near];a['WEIGHTS_0'][mask,:2]=w/w.sum(1,keepdims=True)
            a['WEIGHTS_0'][mask,2:]=0
            m.turn(piping,[(.818,.052,.052),(.842,.049,.047),(.856,.052,.048)],n,(s*.282,0,-.04))
            if index:
                m.turn(piping,[(.741,.042,.056),(.758,.043,.057),(.782,.043,.053)],n,(s*.269,0,-.05))
                m.block(metal,[s*.323,.838,-.042],[.007,.025,.046])
        primitive(d,'Gloves',a,gloves,False,None if not index else d.mat('Oilskin','764b34',.46))
        wear(d,m,'Fasteners',lambda p:'fore_'+('l' if p[0]<0 else 'r'))
    d.save(S/tier/(kind+str(index)+'.glb'))

def coat(tier,i,a,t):
    g=copy.deepcopy(rig);m=Draw(g);n={'far':8,'pc':32,'mobile':18}[tier]
    col=dyes[i];skin=g.mat('RainShell' if i==4 else 'Outer',col,[.94,.83,.65,.89,.82][i])
    bind=g.mat('Stitch','b59d79' if i==4 else '2f3434',.69)
    brass=g.mat('Brass','616868' if i==4 else '887450',.46,.62)
    a={k:v.copy() for k,v in a.items()}
    p=a['POSITION'];h=p[:,1]
    # Ease out the outer layer over identical shoulder, wrist and belt points.
    edge=np.clip((1.5-h)*6,0,1)*np.clip((h-.8)*7,0,1)
    p[:,2]*=1.+edge*[.098,.027,.05,.067,.012][i]
    p[:,0]*=1.+edge*[.039,.008,.021,.03,.006][i]
    # Extend the source hem with its pockets and folds. Leave cuffs
    # and the articulated wrist out of the garment-length adjustment.
    waist=np.clip((1.08-h)/.219,0,1)*np.clip((.24-abs(p[:,0]))/.038,0,1)
    p[:,0]*=1+waist*[.037,.065,0.,.091,.037][i]
    p[:,1]-=waist*[.105,.183,.021,.246,.16][i]
    primitive(g,'Jacket',a,t)
    top=[1.472,1.518,1.516,1.483,1.46][i]
    collar=[]
    for y,r in [(1.388,.149),(1.417,.136),(top-.008,.112),(top,.111),(top+.003,.105),(top-.018,.102)]:
        collar.append([[r*np.cos(u),y-.026*max(0,np.sin(u))**6+.005*np.cos(4*u),
                        -.028-r*1.06*np.sin(u)] for u in np.linspace(0,2*np.pi,n+1)])
    m.loft(skin,collar)
    if i in (1,2,3,4):
        # A second face tape on the high marine collar.
        m.loft(bind,[np.array(collar[2])*[1.012,1.,1.012],np.array(collar[3])*[1.012,1.,1.012]])
    if i==2:
        # Fitted hood conceals hair only, never the face.
        hood=[]
        for y,x,z in [(1.405,.161,.142),(1.58,.119,.151),(1.709,.111,.146),(1.774,.088,.128),(1.81,.012,.022)]:
            hood.append([[x*np.sin(v),y,-.043+z*np.cos(v)] for v in np.linspace(-2.21,2.21,n)])
        m.loft(skin,hood);g.g['materials'][skin]['doubleSided']=True
        for j in (0,-1):
            for u,v in zip(hood,hood[1:]):m.rod(bind,u[j],v[j],.006,6)
    if i==3:
        sections=[]
        for j in range(10):
            v=j/9
            sections.append([[(.196+.152*v)*np.sin(x),1.426-v*1.016,.023+(.181+.118*v)*np.cos(x)+.014*np.cos(x*12)] for x in np.linspace(-1.36,1.36,n)])
        m.loft(skin,sections,True);g.g['materials'][skin]['doubleSided']=True
        for side in [-1,1]:
            m.rod(brass,[.095*side,1.38,-.161],[.095*side,1.38,-.181],.029,n)
    if tier!='far':
        # Centre placket shaped to the nearest frontmost fabric each 42 mm.
        q=p[np.unique(t)]
        line=[]
        for y in np.linspace([.78,.7,.86,.64,.73][i],1.38,16):
            r=q[(abs(q[:,1]-y)<.042)&(abs(q[:,0])<.084)]
            line.append([.017 if i!=1 else .05,y,(r[:,2].min() if len(r) else -.166)-.004])
        for j,(u,v) in enumerate(zip(line,line[1:])):
            edge=np.array([.012,0,0])
            m.panel(bind,u+edge,u-edge,v-edge,v+edge)
            if i in (1,3,4):m.rod(brass,u,v,.002,5)
        for u in line[::3]:m.rod(brass,u,np.add(u,[0,0,-.003]),.0045,8)
    if i==4:
        for s in [-1,1]:
            path=[[s*.124,1.125,.181],[s*.146,1.37,.163],[s*.151,1.461,.101],[s*.145,1.479,-.067],
                  [s*.117,1.335,-.178],[s*.084,1.147,-.217],[s*.131,.965,-.206]]
            m.rod(brass,[s*.125,1.287,.18],[s*.125,1.287,.196],.018,n)
            m.rod(brass,[s*.086,1.167,-.212],[s*.086,1.167,-.219],.014,n)
            for u,v in zip(path,path[1:]):
                delta=np.array([.022,0,0]);m.panel(bind,u-delta,u+delta,v+delta,v-delta)
            m.block(brass,[s*.088,1.156,-.222],[.030,.020,.006])
        web=g.mat('Webbing','484744',.90)
        for h,width in [(1.284,.014),(1.008,.019)]:
            for s in (-1,1):
                m.panel(web,[0,h-width,-.190],[s*.137,h-width,-.174],
                        [s*.137,h+width,-.174],[0,h+width,-.190],s<0)
            if tier!='far':m.block(brass,[0,h,-.194],[.040,.025,.006])
        g.g['materials'][bind]['doubleSided']=True
        g.g['materials'][web]['doubleSided']=True
    def follow(p):
        side='l' if p[0]<0 else 'r'
        if i==3 and p[2]>.035 and p[1]<1.31:return 'hem_'+side+str(int(np.clip((1.31-p[1])/.31,0,2)))
        if i==4 and p[2]<-.12 and p[1]<1.31:return 'belt_'+side+str(int(np.clip((1.31-p[1])/.31,0,2)))
        return 'chest' if p[1]>.975 else 'hips'
    wear(g,m,'Tailoring',follow)
    cuff=Draw(g)
    for _,s in sides:
        cuff.turn(bind,[(.823,.052,.06),(.84,.059,.068),(.895,.067,.076)],n,(s*.284,0,-.031))
        cuff.turn(skin,[(.848,.061,.071),(.857,.063,.073)],n,(s*.284,0,-.031))
    wear(g,cuff,'Cuffs',lambda p:'fore_l' if p[0]<0 else 'fore_r')
    g.save(S/tier/(cuts[i]+'.glb'))

def partner_finish(a,index):
    # Soft contour pass on the existing individualized faces. No new head,
    # bone, skin UV or expression channel is introduced.
    p=a['POSITION'];x,y,z=p.T;lane=(a['TEXCOORD_0'][:,0]//2).astype(int)
    face=(lane==1)&(y>1.47)&(z<.028)
    jaw=np.exp(-((y-1.548)/.045)**2)*np.clip((-.025-z)/.07,0,1)*face
    cheek=np.exp(-((y-1.615)/.028)**2)*np.clip((abs(x)-.025)/.04,0,1)*face
    soften={0:.10,6:.085,10:.027,14:.08}[index]
    p[:,0]*=1-soften*jaw+.025*cheek
    nose=np.exp(-((y-1.616)/.027)**2-(x/.024)**2)*np.clip((-.09-z)/.045,0,1)*face
    p[:,2]+=(.0025 if index!=10 else .0006)*nose

def partner_hair(d,tier,index):
    donor_id={0:5,6:1,14:13}[index]
    source=load(tier,donor_id);_,a,t=next(source.pieces())
    lane=(a['TEXCOORD_0'][:,0]//2).astype(int)
    hair=(lane[t[:,0]]==2)&(a['TEXCOORD_0'][t[:,0],1]<.5)
    a,t=compact(a,t[hair]);p=a['POSITION'];x,y,z=p.T
    if index==0:
        # A real licensed bob under the beanie, not a painted hair outline.
        loose=np.clip((1.68-y)/.13,0,1)
        p[:,1]-=.067*loose;p[:,2]+=.012*loose
        p[:,0]*=1-.10*np.clip((y-1.674)/.07,0,1)
    elif index==6:
        # The bob donor has a smaller cranium. Align in the shared head
        # frame, not just the visible side locks. Leave +3 mm clearance
        # at the brow and cover the crown (target skin extends to 1.753 m).
        p[:,0]*=1.10
        p[:,1]=1.59+1.25*(y-1.59)
        p[:,2]=-.027+1.52*(z+.022)
    else:
        # Keep the dark long hairstyle gathered inside the hood, with its
        # frontal strands outside the target's slightly longer cranium.
        p[:,1]=np.maximum(y,1.36+(y-1.36)*.25)
        p[:,0]*=1.02;p[:,2]=-.028+1.10*(z+.022)
    order=[d.g['nodes'][j]['name'] for j in d.g['skins'][0]['joints']]
    a['JOINTS_0'][:]=0;a['JOINTS_0'][:,0]=order.index('head')
    a['WEIGHTS_0'][:]=0;a['WEIGHTS_0'][:,0]=1
    primitive(d,'PartnerLocks',a,t)

def crowd(tier,i,key):
    src=load(tier,i);_,a,t=next(src.pieces())
    u=(a['TEXCOORD_0'][:,0]//2).astype(int)
    partner=i in (0,6,10,14)
    if partner:partner_finish(a,i)
    if i in (0,6,14):
        hair=(u[t[:,0]]==2)&(a['TEXCOORD_0'][t[:,0],1]<.5)
        t=t[~hair]
    if i==0:
        # 00 shares a piping lane between the old hat and the scarf.
        cap=(u[t[:,0]]==5)&(a['POSITION'][t,1].min(1)>1.58)
        assert cap.any()
        t=t[~cap]
    mask=u[t[:,0]]==7
    # Separate the cloche from the atlas lane and give it a dark knitted hem.
    mats=src.g['materials'];hero=i==0 and tier!='far'
    if hero:
        d=copy.deepcopy(rig)
        primitive(d,'North12',a,t,True);eyes(d,a,u)
    else:
        d=src
        prim=src.g['meshes'][0]['primitives'][0]
        prim['material']=d.mat('Wardrobe','9a8376')
        if partner:
            prim['attributes']['POSITION']=d.put(a['POSITION'],'POSITION')
            prim['indices']=d.put(t.ravel(),'indices')
        if mask.any():
            prim['indices']=d.put(t[~mask].ravel(),'indices')
            b,j=compact(a,t[mask])
            d.g['meshes'][0]['primitives'].append(d.prim(b,j,d.mat('Heather','372f33',.899)))
    if i in (0,6,14):partner_hair(d,tier,i)
    size=(12 if tier=='far' else 24 if tier=='mobile' else 36) if partner else (8 if tier=='far' else 18 if tier=='mobile' else 26)
    m=Draw(d)
    trim=d.mat('Twill',{0:'4b5041',6:'38454d',10:'4c483f',14:'303239'}.get(i,['623d31','375456','464851','58343b'][i//4]),.90)
    bronze=d.mat('Brass','806b4a' if partner else 'b38e58',.49 if partner else .38,.50 if partner else .72)
    if i==0:
        # Fitted slouch beanie: sewn knit ribs live in the textile shader,
        # not giant rods and a brass plate protruding from the forehead.
        cap=d.mat('KnitCap','292b2b',.96)
        sections=[]
        for y,rx,rz in [(1.647,.093,.111),(1.655,.101,.118),(1.675,.104,.123),
            (1.711,.102,.119),(1.739,.091,.106),(1.768,.073,.088),(1.792,.041,.054),(1.802,.003,.003)]:
            row=[]
            for phi in np.linspace(0,2*np.pi,size+1):
                rib=.0014*np.cos(36*phi)*max(0,1-abs(y-1.695)/.11)
                row.append([(rx+rib)*np.cos(phi),y+.005*np.cos(phi-.45),-.022-(rz+rib)*np.sin(phi)])
            sections.append(row)
        m.loft(cap,sections)
        wear(d,m,'Brim','head');m=Draw(d)
        # Thick wool collar fits the existing neck. Keep the chin and face.
        scarf=d.mat('KnitScarf','343236',.97)
        m.turn(scarf,[(1.393,.142,.137),(1.415,.164,.151),(1.448,.147,.144),(1.469,.126,.124),
            (1.474,.113,.113),(1.427,.111,.111)],size,(0,0,-.022))
        wear(d,m,'PartnerScarf','chest');m=Draw(d)
    elif i==14:
        # An open fitted hood, behind the face; the two edges are soft cloth.
        hood=d.mat('KnitScarf','303039',.95)
        sections=[]
        # The opening follows the cheeks and then closes into a sewn crown;
        # the old constant opening left an exposed scalp above the hairline.
        for y,rx,rz,opening in [(1.421,.157,.151,1.72),(1.53,.136,.151,1.72),
            (1.643,.12,.145,1.83),(1.69,.114,.137,2.28),(1.738,.108,.126,np.pi),
            (1.785,.081,.101,np.pi),(1.806,.039,.048,np.pi),(1.815,.002,.002,np.pi)]:
            sections.append([[rx*np.sin(q),y-.008*abs(np.sin(q)),.002+rz*np.cos(q)] for q in np.linspace(-opening,opening,size)])
        m.loft(hood,sections,True);d.g['materials'][hood]['doubleSided']=True
        wear(d,m,'Brim','head');m=Draw(d)
        scarf=d.mat('KnitScarf','2b2931',.96)
        m.turn(scarf,[(1.393,.142,.137),(1.415,.153,.148),(1.455,.142,.139),(1.474,.115,.121),(1.48,.103,.113),(1.422,.102,.111)],size,(0,0,-.022))
        wear(d,m,'PartnerScarf','chest');m=Draw(d)
    elif i in [2,8]:
        # Three different brims and the archivist's layered hood.
        x={2:.119,8:.105}[i]
        m.turn(trim,[(1.674,x,.125),(1.689,x+.003,.129),(1.724,x,.121),
                     (1.789,x*.84,.097),(1.819,.047,.055),(1.827,.002,.002)],size,(0,0,-.018))
        m.turn(trim,[(1.681,x+.018,.161),(1.692,x+.018,.158)],size,(0,0,-.031))
        wear(d,m,'Brim','head')
        m=Draw(d)
    if i in [1,5,9,12,13]:
        bottom={1:.69,5:.746,9:.9,12:.543,13:.672}[i]
        front=[]
        for h,r in [(bottom,.174),(.94,.18),(1.046,.175),(1.266,.105)]:
            front.append([[r*v,h,-.192+.06*v*v-.008*np.cos(v*9)] for v in np.linspace(-1,1,size)])
        m.loft(trim,front,True)
        d.g['materials'][trim]['doubleSided']=True
        for sign in [-1,1]:
            m.rod(trim,[sign*.096,1.255,-.135],[sign*.121,1.419,-.103],.014,7)
        if tier!='far':
            m.rod(bronze,[-.098,1.173,-.155],[-.098,1.173,-.173],.014,9)
    elif i in [0,2,8,14]:
        edge={0:.677,2:.857,8:.798,14:.515}[i]
        m.turn(trim,[(edge,.249,.195),(edge+.042,.245,.191),(.993,.194,.161)],size,(0,0,-.022))
        if tier!='far' and i not in (0,14):
            m.turn(bronze,[(.9,.216,.177),(.913,.216,.178)],size,(0,0,-.023))
    else:
        # Exchange lapel, gallery badge or dock shoulder sling.
        path={4:[[-.047,1.425,-.123],[0,1.33,-.163],[.012,1.108,-.178]],
              6:[[-.157,1.401,-.081],[-.129,1.319,-.153],[-.11,1.239,-.156]],
              10:[[-.143,1.434,-.085],[-.072,1.318,-.177],[.164,.919,-.175]]}[i]
        if i==6:
            # Coastal coat lapels, broad cloth rather than metal piping.
            for sign in (-1,1):
                m.panel(trim,[sign*.051,1.449,-.124],[sign*.135,1.424,-.116],
                        [sign*.108,1.225,-.169],[sign*.019,1.329,-.168],sign>0)
                if tier!='far':m.rod(trim,[sign*.051,1.449,-.127],[sign*.019,1.329,-.171],.002,5)
        elif i==10:
            # The mechanic keeps her real ponytail and a restrained pocket seam.
            for l,r in zip(path,path[1:]):m.rod(trim,l,r,.010,7)
            m.block(trim,[.104,1.171,-.158],[.106,.067,.009])
            if tier!='far':
                m.rod(bronze,[.055,1.185,-.165],[.158,1.185,-.165],.002,6)
        else:
            for l,r in zip(path,path[1:]):m.rod(trim,l,r,.015,7)
            m.block(bronze,path[1],[.035,.023,.013])
    wear(d,m,'Workwear',lambda p:'chest' if p[1]>.966 else 'hips')
    d.save(S/'citizens' /tier/(key+'.glb'))

if __name__=='__main__':
    write_rig()
    for tier in profiles:
        a,t,lane,top=anatomy(tier)
        for i in range(5):coat(tier,i,a,top)
        for kind in ['gloves','pack','scarf','visor']:
            for i in range(2):accessory(tier,a,t,lane,kind,i)
        for i,key in people.items():crowd(tier,i,key)
        print(tier,len(top),len(bones))
