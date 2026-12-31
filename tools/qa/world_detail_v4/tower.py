@model
def Bindery(p):
    merch(p,'books',BRASS,IRON)


@model
def Posting(p):
    p.beam(0,1.469,.08,1.448,1.757,.169,SLATE,.021)
    for s in [-1,1]:
        p.taper(.659*s,0,0,.324,.421,.249,.307,.38,STONE,.018)
        p.drum(.659*s,.367,0,.111,.087,2.118,IRON,8)
        p.drum(.659*s,2.437,0,.14,.013,.46,BRASS,7)
        rail(p,(.644*s,2.392),(0,2.828),0,.149,.281,SLATE,.016)
        p.beam(.641*s,1.482,.159,.099,1.837,.112,BRASS,.012)
    for y in [.65,2.293]:
        p.beam(0,y,.169,1.336,.091,.121,BRASS,.011)
    if not p.far:
        hoop(p,0,2.52,.18,.115,.079,.063,BRASS,12)
        for x in [-.551,.551]:
            for y in [.78,2.17]: tube(p,(x,y,.15),(x,y,.229),.047)


@model
def StoneRun(p):
    # Outer 14 cm is a concave drain following the old paving grade.
    for j in range(2):
        for i in range(1 if p.far else 5):
            w=3.992 if p.far else .791
            x=0 if p.far else i*.8-1.6
            p.taper(x,-.018,j*.407-.249,w,.401,w-.013,.392,.046-.004*((i+j)%2),STONE,0,.84+.07*((i+2*j)%3))
    for z in [.389,.584]:
        p.beam(0,.011,z,3.986,.055,.067,SLATE)
    p.beam(0,.002,.483,3.994,.014,.144,IRON)
    if not p.far:
        for j in range(16): p.beam(j*.25-1.875,.024,.483,.043,.034,.217,BRASS)


@model
def RailLock(p):
    p.taper(0,.0,0,.284,.288,.247,.251,.305,SLATE,.021)
    p.drum(0,.302,0,.083,.058,1.076,BRASS,8)
    p.drum(0,1.378,0,.114,.156,.213,IRON,8)
    collar(p,0,1.593,0,.167,.145,BRASS)
    if not p.far:
        for s in [-1,1]:
            rail(p,(0,.68),(s*.285,1.042),0,.073,.072,BRASS,.011)
            rail(p,(s*.285,1.042),(0,1.39),0,.082,.076,IRON,.011)


@model
def ForgeRib(p):
    p.arch(0,5.19,0,4.64,2.96,.531,1.164,SLATE,9 if p.far else 19)
    p.arch(0,5.19,.578,4.63,2.958,.19,.236,BRASS,9)
    for s in [-1,1]:
        p.taper(4.81*s,4.453,0,1.9,2.01,2.36,2.36,.74,IRON,.027)
        x=3.526*s
        if not p.far:
            for i in range(9):
                r=.196 if i%2 else .101
                hoop(p,x,7.622-i*.317,.115,r,r-.047,.068,IRON,8)
        p.drum(x,4.276,0,.162,.572,.557,BRASS,9)
        p.drum(x,4.827,0,.576,.593,.109,RED,9)
        tube(p,(4.53*s,4.716,0),(x,4.348,0),.106)
        p.drum(4.8*s,-.23,0,2.57,1.65,1.39,STONE,7)
