# Authored replacement states for small, fictional game scenery.
# Socket centre is on the backing plane; no boolean cuts at runtime.
def repair(p):
    for s in [-1,1]:
        tube(p,(s*.92,-.13,.336),(s*.92,1.88,.336),.052,IRON)
        for y in [.17,1.48]:
            tube(p,(s*.92,y,-.146),(s*.92,y,.35),.048)
    for i in range(4):
        p.beam(0,.171+i*.397,.294,1.94,.146,.076,RED,.014)
    rail(p,(-.865,-.035),(.882,1.55),.409,.147,.067,BRASS,.01)

def cracks(p,y,z):
    path=[(-.55,y+.313),(-.31,y+.107),(-.363,y+.02),(-.08,y-.209),(.014,y-.427)]
    for a,b in zip(path,path[1:]): rail(p,a,b,z,.024,.019,SLATE)
    rail(p,path[2],(-.65,y-.183),z,.019,.026,SLATE)

def Cabinet(p,n):
    # Storm sash and recessed panel. Missing pieces reveal the host, not a portal.
    for s in [-1,1]:
        p.beam(s*.814,.78,.071,.14,1.66,.404,STONE,.017)
    p.taper(0,-.076,.094,1.997,.561,1.94,.504,.16,STONE,.016)
    if n!=3:
        p.beam(0,1.637,.051,1.974,.123,.491,IRON,.021)
        p.beam(.011,.802,.128,.071,1.47,.14,BRASS,.011)
    for j in range(2):
        for k in range(2):
            if n in [2,3] and j+k<=(n-2): continue
            x,y=(-.365 if j==0 else .398),.451+.74*k
            p.beam(x,y,.032,.708,.733,.103,SLATE,.012)
            if not p.far:
                p.beam(x,y-.355,.126,.707,.052,.113,BRASS if n==5 else IRON)
                tube(p,(x-.294,y-.301,.132),(x+.282,y+.292,.132),.018,IRON)
    if n==1: cracks(p,.528,.153)
    if n in [2,3]:
        p.prism([(-.728,.086),(-.723,.72),(-.526,.346),(-.354,.454),(-.19,.157),(-.064,.265),(-.038,.086)],.05,.123,IRON)
        for x in [-.368,-.171,.163]:
            p.prism([(x,.086),(x+.042,.156),(x+.131,.086)],.176,.226,BRASS)
    if n==4: repair(p)
    if n==5: p.beam(-.54,.317,.212,.317,.118,.052,BRASS,.009)

def Parapet(p,n):
    for s in [-1,1]:
        p.taper(s*.855,-.283,0,.244,.264,.208,.226,.57,STONE,.015)
        p.drum(s*.855,.284,0,.081,.061,.902,IRON)
        p.drum(s*.855,1.18,0,.107,.062,.094,BRASS)
        if n in [2,3]:
            tip=.48 if n==3 else .196
            tube(p,(s*.854,1.124,0),(s*tip,.59,0),.056,IRON)
        else:
            tube(p,(s*.855,1.124,0),(0,1.124,0),.056,IRON)
    if n!=3:
        p.beam(0,.362,0,1.72,.092,.106,IRON,.014)
        for j in range(-3,4):
            if n==2 and abs(j)<3: continue
            h=.574 if n in [1,2] else 1.11
            tube(p,(j*.213,.392,0),(j*.213,h,0),.027,BRASS if n==5 else IRON)
    if n==1: tube(p,(-.66,1.09,0),(.67,.6,0),.049,IRON)
    if n==4: repair(p)

def Lantern(p,n):
    p.taper(0,-.62,0,.494,.421,.322,.367,1.,STONE,.022)
    h=[2.705,2.705,1.751,.643,2.705,2.705][n]
    p.drum(0,.38,0,.106,.074,h-.38,SLATE)
    if n!=3:
        p.drum(0,h,0,.138,.322,.19,BRASS,6)
        p.drum(0,h+.19,0,.264,.286,.505,LIME if n in [0,5] else SLATE,6)
        p.drum(0,h+.695,0,.367,.072,.215,IRON,6)
        for j in range(6):
            x,z=.274*sin(j*pi/3),.274*cos(j*pi/3)
            tube(p,(x,h+.167,z),(x,h+.714,z),.022,IRON)
    if n==4:
        for j in range(5): collar(p,0,.71+j*.215,0,.146,.091,RED)
    if n==5: collar(p,0,1.19,0,.131,.24,BRASS)

def Floe(p,n):
    # Seats on an existing ice plate only. It never opens a physical hole in a lake.
    for j in range(9):
        if n in [2,3] and j in ([2,3] if n==2 else [1,2,3,6,7]): continue
        a=j*2*pi/9
        b=(j+1)*2*pi/9
        r=[.03,.117,.32,.62,.56,.07][n]
        s=1.12+.131*cos(j*6.19)
        ring=[(sin(x)*y,cos(x)*y) for x,y in [(a,r),(a,s),((a+b)*.5,s+.072),(b,s),(b,r)]]
        course(p,ring,-.038,.074+.006*cos(j),STONE if n==4 else LIME)
    if n==4:
        for i in range(3): p.beam(i*.32-.32,.074,0,.267,.082,1.812,RED,.014)

for craft in [Cabinet,Parapet,Lantern,Floe]:
    for i,stage in enumerate(["Whole","Chip","Breach","Lost","Works","Patch"]):
        def part(p,f=craft,n=i): f(p,n)
        part.__name__=craft.__name__+stage
        model(part)
