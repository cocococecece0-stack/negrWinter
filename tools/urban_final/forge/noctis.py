def archivolt(p,x,y,rise,radius,depth,w,mat,n):
    for side in (-1,1):
        def arc(i,t):
            h = i/n
            a = (1-h*h*.78)**.5
            return (x+side*(radius*(a-.46904)/.53096+t*(1-h*.8)),y+rise*h+t*h)
        p.prism([arc(i,0) for i in range(n+1)]+[arc(i,w) for i in reversed(range(n+1))],
                depth-.239,depth,mat)


@model
def PierCabinet(p):
    # Lower nave shrine on a weathered stepped corbel. The centreline
    # preserves the old pier lamp. The two pointed lights flank its slot.
    p.taper(0,.03,.02,1.74,.63,1.47,.54,.48,STONE,.018)
    p.taper(0,.51,.01,1.47,.54,1.74,.74,.16,SLATE,.016)
    for s in (-1,1):
        x=s*.47
        p.taper(x,.67,.0,.19,.42,.151,.39,2.499,STONE,.016)
        p.taper(x,3.12,.0,.191,.45,.293,.562,.242,IRON)
    archivolt(p,0,3.347,1.036,.469,.219,.167,STONE,4 if p.far else 9)
    if p.far:
        return
    for s in (-1,1):
        for y in [.71,2.935]:
            p.taper(s*.47,y,.03,.229,.51,.247,.536,.1,IRON,.011)
        p.taper(s*.657,.72,-.066,.135,.274,.082,.233,3.032,STONE)
        p.taper(s*.657,3.752,-.066,.14,.27,.043,.105,.617,SLATE,.011)
    archivolt(p,0,3.372,.922,.407,.278,.046,BRASS,7)
    for height in [.92,1.61,2.33]:
        for s in (-1,1):
            rail(p,(0,height),(s*.312,height+.34),.17,.037,.048,BRASS)
            rail(p,(s*.312,height+.34),(0,height+.68),.17,.037,.048,IRON)
    p.beam(0,3.067,.15,.941,.082,.144,IRON,.013)


@model
def BookButtress(p):
    # Recumbent slate covers protect three successive masonry offsets.
    for k,(w,h,d) in enumerate([(1.42,1.29,.71),(1.13,1.79,.522),(.79,1.57,.314)]):
        y = [0.,1.29,3.08][k]
        path = [(-.51,y),(d,y),(d,y+h-.25),(d-.216,y+h),(-.51,y+h)]
        slice_yz(p,path,-.5*w,.5*w,STONE,.022,.9)
        if not p.far:
            slice_yz(p,[(d-.26,y+h),(d+.038,y+h-.281),(d+.063,y+h-.195),
                        (d-.203,y+h+.084)],-.5*w-.057,.5*w+.057,SLATE,.016)
            for j in [1,2]:
                p.beam(0,y+.264*j,d,w+.036,.036,.051,IRON)
    if p.far:
        return
    p.taper(0,4.65,0,.795,.651,.24,.229,.57,SLATE,.012)
    for s in [-1.,1.]:
        p.taper(s*.534,1.41,.443,.148,.137,.121,.126,1.048,IRON,.014)
