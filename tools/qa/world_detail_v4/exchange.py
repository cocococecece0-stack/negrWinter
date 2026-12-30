@model
def Granite(p):
    # Colonnettes saddle on a continuous granite plinth.
    p.taper(0,-.103,0,3.991,.68,3.984,.54,.366,STONE,.016)
    p.taper(-1.775,.262,0,.372,.452,.264,.364,.839,STONE,.023)
    p.taper(-1.775,1.098,0,.45,.502,.403,.458,.109,BRASS,.016)
    p.beam(.225,.968,0,3.571,.129,.133,IRON,.017)
    p.beam(.225,.359,0,3.571,.081,.089,IRON)
    for j in range(4 if p.far else 8):
        x=-1.511+j*(.875 if p.far else .438)
        p.drum(x,.388,0,.031,.031,.548,BRASS,6)
        if not p.far:
            p.drum(x,.713,0,.073,.029,.12,IRON,6)


@model
def Capstan(p):
    p.taper(0,-.051,0,.91,.91,.86,.823,.21,STONE,.022)
    p.drum(0,.16,0,.342,.238,.16,IRON,12)
    p.drum(0,.32,0,.216,.16,.413,IRON,12)
    tube(p,(-.385,.666,0),(.385,.666,0),.107,IRON,10)
    p.drum(0,.724,0,.24,.248,.078,BRASS,12)
    if not p.far:
        for i in range(4):
            a=i*1.571+.79
            p.drum(.393*cos(a),.158,.393*sin(a),.038,.04,.038,IRON,6)
        for i in range(3):
            collar(p,0,.319+i*.062,0,.237,.061,BRASS,12)


@model
def Coffee(p):
    merch(p,'pots',BRASS,IRON)


@model
def Bistro(p):
    p.drum(0,0,0,.315,.245,.071,IRON,12)
    p.drum(0,.069,0,.091,.054,.647,IRON,8)
    p.drum(0,.714,0,.46,.466,.058,BRASS,16)
    for s in (-1,1):
        for t in (-1,1):
            for a in (-1,1):
                tube(p,(.804*s+.219*a,0,.226*t),(.804*s+.142*a,.472,.198*t),.024)
            tube(p,(s*.972,.415,.198*t),(s*1.04,.899,.198*t),.022)
        p.beam(s*.804,.481,0,.43,.061,.486,RED,.019)
        for j in range(2):
            p.beam(s*1.031,.754+j*.096,0,.056,.076,.47,BRASS,.013)
        if not p.far:
            p.drum(.231*s,.775,0,.068,.085,.086,STONE,10)
            p.drum(.231*s,.86,0,.074,.074,.003,SLATE,10)


@model
def Rack(p):
    for j in (-1,0,1):
        x=j*.733
        bend(p,[(x,0,-.329),(x,.655,-.329),(x,.811,-.18),(x,.811,.18),(x,.655,.329),(x,0,.329)],.041,IRON)
        if not p.far:
            for s in [-1,1]:
                p.drum(x,0,s*.329,.124,.098,.047,BRASS)
