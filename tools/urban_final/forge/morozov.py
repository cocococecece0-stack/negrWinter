@model
def ColdPorch(p):
    # Fractured precast cheeks with a sheltered 2.12 m clear entrance.
    # The old door and canopy occupy Z=.31 and Y=2.65 respectively.
    for s in (-1,1):
        path = [(s*x,z) for x,z in [(1.08,-.04),(1.38,-.04),(1.38,.87),
                                      (1.27,1.18),(1.16,1.18),(1.08,.56)]]
        course(p,path,.01,2.63,CEMENT,.021,.78)
        if p.far:
            continue
        course(p,[(x+s*.016,z+.029) for x,z in path],.012,.34,SLATE,.012)
        p.beam(1.212*s,1.35,1.205,.085,1.99,.06,RED,.012)
        p.beam(1.15*s,2.42,.84,.163,.12,.93,IRON,.012)
        p.beam(1.227*s,2.488,.836,.184,.068,.92,LIME,.014)
    if p.far:
        return
    # Cast sill with a ribbed, recessed boot scraper, entry fob and speaker.
    p.taper(0,.0,.747,2.3,1.16,2.19,1.09,.064,CEMENT,.012)
    p.beam(0,.064,.8,1.57,.012,.59,SLATE)
    for j in range(9):
        p.beam(0,.074,.56+j*.061,1.49,.012,.024,IRON)
    p.beam(-1.213,1.43,1.25,.189,.438,.092,IRON,.014)
    for j in range(4):
        p.beam(-1.213,1.489+j*.032,1.302,.119,.012,.014,SLATE)
    p.beam(-1.213,1.342,1.304,.099,.104,.02,BRASS,.008)


@model
def ServicePipe(p):
    # Two different insulated circuits, six-metre run, common steel rack.
    # Axes are either side of the panel joint, recessed packing behind.
    for x,r in [(-.184,.158),(.163,.109)]:
        p.drum(x,0,.367,r,r,6.3,IRON if x<0 else RED,6 if p.far else 12)
        if p.far:
            continue
        for y in [.62,3.79]:
            collar(p,x,y,.367,r+.029,.136,SLATE,10)
            p.drum(x,y+.077,.367,r+.037,r+.037,.018,BRASS,10)
    for y in [1.44,5.68]:
        p.beam(0,y,.088,1.,.193,.291,SLATE,.016,.6)
        if p.far:
            continue
        for s in [-1,1]:
            p.beam(.412*s,y,.314,.065,.087,.62,IRON)
        p.beam(0,y,.59,.93,.09,.074,RED,.012)
    if not p.far:
        p.beam(0,2.322,.026,.71,.92,.1,SLATE,.017,.58)
        for i in range(6):
            slice_yz(p,[(.07,0),(.17,-.056),(.17,-.03),(.07,.026)],-.341,.341,IRON)
            # Translate the new folded louvre to its own bearing.
            for k in range(len(p.v)-8,len(p.v)):
                x,z,h=p.v[k]
                p.v[k]=(x,z,h+2.04+i*.124)


@model
def CourtCut(p):
    # Six-metre service apron. Origin at the dropped sett, street on -Z.
    # Cast panels flare into the 7.08 m kerb gap. Surface 16 mm above snow.
    runs = [(0.,3.48),(1.67,2.48),(4.19,2.39),(6.12,2.33)]
    for (a,x),(b,y) in zip(runs,runs[1:]):
        gap = .0 if p.far else .008
        course(p,[(-x,a+gap),(x,a+gap),(y,b-gap),(-y,b-gap)],
               -.022,.038,CEMENT,0,.77+.021*a)
    for s in (-1,1):
        # The scraped ribbon is compressed by the snowplough at the
        # two shoulders. Follow the flare, taper to grade at each end.
        lo = [(s*x,y,z) for x,y,z in [(3.44,-.012,.18),(2.43,-.02,1.72),
                (2.33,-.02,4.05),(2.32,-.02,5.96)]]
        hi = [(s*x,y,z) for x,y,z in [(3.61,.036,.34),(2.77,.167,1.85),
                (2.59,.126,4.21),(2.45,.031,5.94)]]
        for i in range(3):
            def section(k):
                x,y,z = hi[k]
                return [lo[k],(x,y,z),(x+s*.21,y*.7,z),(x+s*.49,-.024,z)]
            p.solid(section(i),section(i+1),LIME,0,.71 if i==1 else .82)
    if p.far:
        return
    # Inlet at low point and paired inspection eyes. Grate bars run
    # transverse to the tyres. The long edges sit inside the apron.
    p.beam(0,.016,.474,4.05,.013,.326,SLATE)
    for j in range(4):
        x = (j-1.5)*1.007
        for z in (.346,.474,.602):
            p.beam(x,.025,z,.982,.012,.029,IRON)
        for side in (-1,1):
            p.beam(x+.478*side,.026,.474,.032,.012,.309,IRON)
    for s in (-1,1):
        p.drum(s*1.994,.016,3.679,.156,.156,.01,IRON,10)
        p.drum(s*1.994,.026,3.679,.129,.129,.006,SLATE,10)
