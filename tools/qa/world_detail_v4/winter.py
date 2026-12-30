@model
def SnowHood(p):
    roof(p,2.986,3.62,1.18,IRON,True)
    rainpipe(p,2.986,1.18)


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
