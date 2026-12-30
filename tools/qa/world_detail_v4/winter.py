@model
def SnowHood(p):
    roof(p,2.986,3.62,1.18,IRON,True)
    rainpipe(p,2.986,1.18,1.548)


@model
def Boiler(p):
    for x in [-1.4,1.4]:
        p.taper(x,0,0,.561,.7,.39,.445,.4,CEMENT,.021)
        p.prism([(x-.21,.369),(x+.21,.369),(x+.102,1.278),(x-.102,1.278)],-.174,.174,CEMENT,.018)
        p.beam(x,1.27,0,.401,.102,1.131,IRON,.014)
    for z in [-.278,.278]:
        tube(p,(-2.,1.569,z),(2.,1.569,z),.242,IRON,12)
        for x in [-1.4,1.4]:
            tube(p,(x-.076,1.569,z),(x+.076,1.569,z),.268,RED,12)
        if not p.far:
            p.taper(0,1.786,z,3.99,.248,3.791,.089,.091,LIME,.017)
            tube(p,(-.081,1.569,z),(.081,1.569,z),.274,BRASS,12)


@model
def Waiting(p):
    for x in [-1.17,1.17]:
        p.taper(x,0,0,.414,.393,.23,.209,.162,STONE,.019)
        p.drum(x,.13,0,.076,.067,2.378,IRON,8)
    roof(p,2.53,2.99,.748,IRON,True)
    p.beam(0,1.69,0,2.32,.593,.11,IRON,.019)
    if not p.far:
        for x in [-.79,-.264,.264,.79]:
            p.beam(x,1.69,.069,.495,.472,.087,RED,.014)
            p.beam(x,1.796,.122,.349,.042,.051,SLATE)
            p.beam(x,1.824,.143,.382,.033,.092,BRASS)
            p.drum(x,1.546,.129,.037,.037,.079,IRON,6)


@model
def Oven(p):
    merch(p,'bread',BRASS,BRICK)


@model
def Teller(p):
    # Sealed exterior ATM. The steel rain hood and rear trim seat on the return.
    p.taper(0,0,.264,1.24,.631,1.188,.55,.185,STONE,.014)
    p.beam(0,1.056,.235,1.116,1.792,.529,IRON,.019)
    p.beam(0,1.993,.312,1.273,.434,.682,SLATE,.016)
    p.beam(0,2.229,.313,1.343,.068,.708,LIME,.015)
    for s in [-1,1]:
        p.beam(s*.565,1.017,.362,.094,1.704,.681,SLATE,.011)
    p.beam(-.037,1.357,.517,.791,.546,.072,BRASS,.012)
    p.beam(-.047,1.361,.553,.655,.432,.035,SLATE,.011)
    p.taper(0,.838,.514,1.056,.482,.969,.32,.161,IRON,.012)
    if p.far: return
    for i in range(4):
        for j in range(3):
            p.beam(-.163+j*.076,.999,.565-i*.054,.064,.014,.043,STONE,.005)
    for x,y,w in [(.313,.998,.217),(.0,.711,.526),(.304,1.667,.176)]:
        p.beam(x,y,.529,w,.077,.095,BRASS,.01)
        p.beam(x,y,.58,w*.83,.026,.01,SLATE)
    for j in range(8):
        p.beam(0,.225+j*.044,.502,.869,.022,.047,IRON,.006)


@model
def ServiceBoard(p):
    for x in [-1.11,1.11]:
        p.taper(x,-.081,0,.394,.406,.334,.361,.384,STONE,.013)
        p.drum(x,.284,0,.073,.073,2.327,IRON,9)
        for y in [1.01,2.065]:
            collar(p,x,y,0,.106,.094,BRASS)
            p.beam(x,y,.11,.122,.062,.209,IRON,.01)
    p.beam(0,1.539,.193,2.454,1.08,.111,IRON,.018)
    p.beam(0,2.539,.035,2.881,.144,.953,IRON,.018)
    p.taper(0,2.611,.035,2.871,.958,2.676,.836,.092,LIME,.019)
    for s in [-1,1]:
        tube(p,(1.113*s,2.127,.011),(1.113*s,2.485,.429),.035)


@model
def Riser(p):
    for z in [-.278,.278]:
        # The return continues below grade through a bolted sleeve.
        end=[(0,1.569,z),(.194,1.491,z),(.322,1.325,z),(.369,1.136,z),(.369,0,z)]
        bend(p,end,.246)
        p.drum(.369,0,z,.278,.279,.17,IRON,12)
        p.drum(.369,.547,z,.276,.276,.107,RED,12)
        if not p.far:
            for i in range(8):
                p.drum(.369+.248*sin(i*pi/4),.513,z+.248*cos(i*pi/4),.019,.019,.182,BRASS,6)
            tube(p,(.43,.798,z),(.841,.798,z),.046,BRASS)
            tube(p,(.807,.798,z-.153),(.807,.798,z+.153),.031,RED)
