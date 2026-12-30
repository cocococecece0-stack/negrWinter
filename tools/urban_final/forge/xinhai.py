@model
def LaneHood(p):
    # Six-section ceramic rain hood on the return of the timber street.
    # Mortises at the wall, scarfed foot under each swept end.
    for i in range(6):
        a,b = i*.72-2.16,i*.72-1.44
        path=[(-.13,.52),(.32,.32),(.83,.16),(1.35,.09),(1.72,.16),
              (1.78,.27),(1.34,.226),(.77,.33),(.22,.51),(-.13,.68)]
        # Lifting the eaves at the tips keeps the corner silhouette intact.
        def lip(x):
            return [(x,y+.066*x*x*max(0,z)/1.78,z) for z,y in path]
        p.solid(lip(a),lip(b),SLATE)
    for s in [-1,1]:
        x=s*1.64
        slice_yz(p,[(-.09,-.62),(.14,-.61),(.42,-.34),(.81,-.19),
                    (1.46,-.018),(1.46,.199),(-.09,.29)],x-.091,x+.091,RED,.014)
        if not p.far:
            for j in range(3):
                p.beam(x,-.424+j*.18,.253+j*.28,.36+.17*j,.113,.548,RED,.013,.82)
                p.beam(x,-.413+j*.18,.54+j*.28,.145,.085,.074,BRASS)
    if p.far:
        return
    for i in range(-3,4):
        x=i*.72
        y=.27+.066*x*x
        p.beam(x,y,1.735,.101,.113,.139,BRASS,.012)
        slice_yz(p,[(.03,.61),(.45,.46),(.99,.317+.032*x*x),
                    (1.73,y),(1.73,y+.055),(.99,.366+.032*x*x),(.45,.51),(.03,.664)],
                 x-.036,x+.036,SLATE)
    # Openwork grille suspended between the two outriggers.
    for h in [-.18,.098]:
        p.beam(0,h,1.098,3.41,.063,.091,RED)
    for i in range(-4,5):
        rail(p,(i*.36-.161,-.177),(i*.36,.1),1.094,.041,.046,BRASS)
        rail(p,(i*.36,.1),(i*.36+.161,-.177),1.094,.041,.046,BRASS)


@model
def WharfLeader(p):
    # End of a gutter, rain leader and a sediment box on the last
    # colonnade post. Rear face of saddle bears on the column at z=0.
    p.drum(0,.24,.085,.084,.084,4.21,IRON,6 if p.far else 10)
    p.taper(0,4.45,.085,.158,.145,.432,.397,.279,IRON,.012)
    p.taper(0,.002,.077,.411,.33,.302,.306,.311,SLATE,.014)
    if p.far:
        return
    p.beam(0,4.74,.06,.46,.073,.401,BRASS,.011)
    for y in [.32,1.47,3.14,4.321]:
        collar(p,0,y,.085,.108,.096,BRASS,8)
        p.beam(0,y+.04,-.034,.267,.079,.143,IRON)
    p.beam(0,.013,.499,.554,.023,.582,IRON,.01)
    for j in range(7):
        p.beam(0,.028,.284+j*.068,.483,.014,.039,BRASS)
    for s in [-1,1]:
        p.beam(s*.25,.029,.489,.025,.019,.498,IRON)
