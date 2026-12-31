# Sockets are y-up in profile space. A slightly buried return (-.19)
# catches the wall behind deep cornices; keep everything above 3.25 m.
@model
def Loggia(p):
    for y in [0,2.65]:
        p.taper(0,y,.42,3.68,1.48,3.61,1.41,.181,CEMENT,.022)
    for x in [-1.697,1.697]:
        slice_yz(p,[(-.15,.18),(1.071,.18),(.899,2.65),(-.15,2.65)],x-.09,x+.09,CEMENT,.017)
    p.beam(0,.652,1.04,3.27,.837,.116,SLATE,.014)
    p.beam(0,1.195,1.043,3.284,.061,.076,IRON,.011)
    for x in [-.82,0,.82]:
        p.beam(x,1.441,1.018,.057,2.433,.067,IRON,.008)
    if not p.far:
        for j in range(12):
            p.beam(.264*(j-5.5),.66,1.103,.046,.77,.039,CEMENT,.008)
        slice_yz(p,[(-.16,2.83),(-.16,2.94),(.72,2.911),(1.12,2.873),(1.11,2.83)],-1.77,1.74,LIME)

@model
def VentStack(p):
    # Roof exhaust hood, cap and gravity louvers.
    p.taper(0,-.37,0,2.48,1.78,2.37,1.66,.79,STONE,.024)
    p.taper(0,.42,0,2.16,1.45,2.1,1.38,1.35,SLATE,.021)
    for s in [-1,1]:
        for i in range(2 if p.far else 6):
            y=.55+i*(.89 if p.far else .207)
            slice_yz(p,[(.73*s,y),(.931*s,y-.11),(.931*s,y-.05),(.73*s,y+.07)],-1.06,1.06,IRON,.012)
        p.drum(s*.746,1.77,0,.372,.362,.67,IRON)
        p.drum(s*.746,2.425,0,.498,.25,.176,SLATE)
    p.taper(0,1.768,0,2.52,1.84,2.42,1.754,.18,IRON,.022)

@model
def Sawtooth(p):
    slice_yz(p,[(-1.623,-.34),(1.71,-.34),(1.581,.44),(-.793,2.52)],-2.27,2.27,SLATE,.021)
    for j in [-1,1]:
        slice_yz(p,[(-1.701,-.14),(1.82,-.14),(1.716,.46),(-.843,2.67)],2.21*j-.08,2.21*j+.08,BRICK,.013)
    for j in range(5 if p.far else 9):
        x=(j/(4 if p.far else 8)-.5)*4.31
        tube(p,(x,.1,-1.545),(x,2.558,-.811),.068,IRON)
    tube(p,(-2.37,2.557,-.81),(2.37,2.557,-.81),.104,IRON)

@model
def Finial(p):
    p.taper(0,-.23,0,2.74,2.74,2.53,2.53,.78,STONE,.025)
    for j in range(3):
        w=2.16-j*.44
        p.taper(0,.55+j*1.27,0,w,w,w-.132,w-.132,1.27,SLATE,.021)
        for s in [-1,1]:
            p.beam(0,1.13+j*1.27,w*.5*s,.23,1.65,.19,BRASS,.019)
            p.beam(w*.5*s,1.13+j*1.27,0,.19,1.65,.23,BRASS,.019)
    p.drum(0,4.36,0,.613,.184,1.275,BRASS,8)

@model
def ExchangeFan(p):
    # Fluted fan overhang terminating on the stone returns.
    for j in range(-4,5):
        dy=abs(j)*.093
        rail(p,(j*.094,.04),(j*.423,.91-dy),.189,.108,.343,BRASS if j%2 else STONE,.013)
    for s in [-1,1]:
        p.taper(s*1.628,-.738,0,.397,.46,.51,.818,1.028,STONE,.013)
        tube(p,(s*1.66,-.42,.124),(s*1.66,.128,1.03),.074,BRASS)
    p.beam(0,.163,.609,4.05,.151,1.712,SLATE,.018)
    p.beam(0,.141,1.478,4.21,.114,.089,BRASS,.013)

@model
def Ladder(p):
    p.beam(0,0,.63,3.873,.108,1.61,IRON,.016)
    for h in [.595,1.12]: tube(p,(-1.92,h,1.391),(1.92,h,1.391),.047,IRON)
    for s in [-1,1]:
        tube(p,(1.9*s,1.12,-.11),(1.9*s,1.12,1.39),.051)
        tube(p,(1.8*s,-.85,-.12),(1.8*s,0,1.326),.061)
    for j in range(5 if p.far else 17):
        x=3.8*(j/(4 if p.far else 16)-.5)
        tube(p,(x,0,1.39),(x,1.12,1.39),.031)
    for x in [1.22,1.81]:
        tube(p,(x,.02,.633),(x,3.18,.633),.048)
    if not p.far:
        for j in range(10):
            y=.24+j*.307
            tube(p,(1.22,y,.633),(1.81,y,.633),.02)

@model
def Lattice(p):
    for s in [-1,1]:
        for j in range(3):
            p.beam(1.287*s,.21*j,.18,.221,.18,.88+j*.317,RED,.016)
            p.beam(1.287*s,.54+j*.106,.431,.36+j*.342,.095,.366,BRASS,.01)
        tube(p,(1.29*s,-.514,-.101),(1.29*s,.457,.749),.085,RED)
        tube(p,(1.69*s,.712,1.048),(2.16*s,1.065,1.09),.098,BRASS,7,.047)
    slice_yz(p,[(-.17,1.02),(-.17,1.188),(.367,.94),(1.103,.858),(1.103,.706),(.61,.731)],-1.884,1.884,SLATE,.013)
    p.beam(0,.624,.933,3.87,.17,.161,RED,.015)
    if not p.far:
        for j in range(-7,8):
            tube(p,(j*.238,.985,.353),(j*.238,.881,1.163),.076,SLATE)

@model
def Shrine(p):
    for s in [-1,1]:
        p.taper(.731*s,-.47,.134,.514,.54,.291,.53,.672,STONE,.018)
        p.drum(.731*s,.201,.185,.149,.136,1.123,STONE)
        p.drum(.731*s,1.324,.185,.174,.271,.196,BRASS)
        rail(p,(.73*s,1.52),(.478*s,2.117),.187,.217,.58,STONE,.019)
        rail(p,(.478*s,2.117),(0,2.584),.187,.195,.58,STONE,.019)
    p.beam(0,-.426,.185,2.021,.18,.812,STONE,.02)
    hoop(p,0,1.62,.229,.447,.347,.115,BRASS,8 if p.far else 16)
    if not p.far:
        for i in range(4):
            a=i*pi*.5
            hoop(p,.182*cos(a),1.62+.182*sin(a),.275,.174,.133,.055,IRON,10)
