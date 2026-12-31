"""First-person parts in the existing glove space, +Z up the sleeve."""
from mesh import *
from tailor import cuts,dyes

for tier in profiles[:2]:
    src=Doc(R/'assets/human_v3'/tier/'palms.glb')
    d=Doc()
    for k,a,t in src.pieces():
        if not k.startswith('Sleeve'):
            d.obj(k,[d.prim(a,t,d.mat('Leather','2b2625',.48))])
    m=Draw(d);n=36 if tier=='pc' else 22
    band=d.mat('Band','46362b',.55)
    brass=d.mat('Brushed','aa854e',.31,.81)
    rim=d.mat('Steel','585759',.31,.78)
    frame=rot([1,0,0],np.pi/2)
    m.turn(band,[(-.011,.072,.061),(-.008,.076,.066),(.039,.076,.066),(.042,.072,.062)],n,(0,-.024,0),frame)
    m.turn(brass,[(.04,.036,.034),(.045,.038,.038),(.05,.036,.036),(.051,.03,.03),(.048,.029,.029)],n)
    for i in range(12):
        a=2*i*np.pi/12;p=np.array([np.cos(a),0,np.sin(a)])*.032
        m.rod(rim,p+[0,.05,0],p+[0,.052,0],.0015,6)
    m.rod(brass,[.033,.045,0],[.042,.045,0],.004,9)
    m.emit('Chrono')
    panel=Draw(d);glass=Draw(d)
    panel.rod(d.mat('UnboundDisplay','0f1618',.32),[0,.044,0],[0,.047,0],.03,n)
    panel.emit('DisplayMask')
    glass.rod(d.mat('Crystal','aacbc4',.083,.04,0,.17),[0,.0478,0],[0,.0485,0],.0295,n)
    glass.emit('Glass')
    for k in ['Left','Right']:d.node('Grip'+k,(0,-.026,-.106))
    d.save(H/tier/'hands.glb')
    for i,key in enumerate(cuts):
        d=Doc()
        for k,a,t in src.pieces():
            if not k.startswith('Sleeve'):continue
            s=-1 if k.endswith('Left') else 1
            a['POSITION'][:,:2]*=[1.064,1.022,1.,1.082,.996][i]
            d.obj(k,[d.prim(a,t,d.mat('Outer',dyes[i],[.82,.7,.41,.86,.63][i]))])
            m=Draw(d)
            m.turn(d.mat('Binding','30353a',.8),[(.041,.078,.068),(.057,.079,.072),(.061,.078,.069)],n,(0,-.024,0),frame)
            m.turn(d.mat('Facing',dyes[i],.65),[(.063,.078,.069),(.071,.079,.071)],n,(0,-.024,0),frame)
            if i==4:
                m.block(d.mat('Buckle','9e733f',.32,.8),[s*.016,.05,.074],[.045,.006,.029])
            m.emit('Welt'+k)
        d.save(S/tier/(key+'_fp.glb'))
