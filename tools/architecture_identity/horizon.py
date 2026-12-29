"""Xinhai ticket halls and express trestles. Author in metres, +Z out.
Run via build.py -- horizon. Finish 6 in this kit is recessed glazing.
"""
# The arches spring inside the existing 5.4 m ground floor. Discrete reveals
# and edge lips keep contact at oblique views. No coplanar coloured panels.
GLASS = LIME

def enclosure(o, fan):
    o.beam(0,2.72,.022,3.25,5.44,.07,BRICK,ao=.86)
    o.beam(0,.33,.105,3.25,.66,.23,STONE,.017,.77)
    o.beam(0,2.46,.073,2.46,3.49,.024,GLASS,ao=.89)
    if fan:
        o.arch(0,3.59,.189,1.16,.68,.175,.31,STONE,6 if o.far else 12)
        o.prism([(-1.22,4.247),(1.22,4.247),(1.22,4.54),(-1.22,4.54)],.055,.105,BRICK,ao=.69)
    else:
        o.beam(0,4.273,.224,2.81,.235,.405,RED,.012,.84)
        o.taper(0,4.45,.31,3.25,.54,3.25,.55,.13,SLATE,shift=-.18)
    for s in (-1,1):
        o.beam(1.4375*s,2.86,.132,.375,4.41,.29,BRICK,ao=.9)
        o.beam(1.215*s,2.17,.171,.108,3.09,.251,RED)
    o.beam(0,5.20,.185,3.25,.29,.425,STONE,.021,.86)
    o.beam(0,3.55,.165,2.38,.128,.205,RED)
    if o.far:
        o.beam(0,2.09,.146,.095,2.94,.147,RED)
        return
    o.beam(0,.701,.192,3.25,.145,.402,STONE,.02,.95)
    o.beam(0,.125,.215,3.25,.245,.13,IRON,.013,.69)
    o.beam(0,5.006,.196,3.25,.122,.239,RED)
    o.beam(0,5.39,.244,3.25,.105,.41,SLATE)
    for s in [-1,1]:
        x = s*1.438
        o.beam(x,1.07,.225,.338,.57,.215,STONE,.021,.83)
        o.beam(x,3.584,.212,.372,.173,.314,STONE,.015,.93)
        o.beam(x,4.498,.227,.372,.856,.251,BRICK,ao=.86)
        if not fan:
            o.taper(x,4.069,.305,.24,.27,.33,.46,.326,RED,shift=.077)
        o.beam(s*1.124,2.14,.153,.058,2.84,.159,BRASS)
        o.beam(s*.593,2.109,.112,.053,2.805,.084,IRON)
    o.beam(0,2.116,.143,.098,2.824,.17,RED,.008)
    o.beam(0,1.057,.137,2.28,.062,.092,BRASS)
    o.beam(0,3.007,.156,2.283,.064,.118,BRASS)
    if fan:
        o.arch(0,3.59,.151,1.098,.628,.055,.136,BRASS,12)
        for j in range(1,6):
            a = j*pi/6
            x,y = 1.132*cos(a),.647*sin(a)
            o.prism([(-.02,3.584),(.02,3.584),(x+.02,y+3.584),(x-.02,y+3.584)],.093,.142,IRON)
        o.prism([(-.135,4.06),(.135,4.06),(.19,4.572),(-.19,4.572)],.118,.374,STONE,.009)
    else:
        for j in range(-3,4):
            x=j*.317
            o.beam(x,3.888,.152,.04,.577,.087,RED)
            if j%2:
                o.arch(x,3.884,.17,.146,.165,.028,.069,BRASS,4,2*pi)
        o.beam(0,4.675,.21,3.25,.125,.32,SLATE)
    # Drip pipe, collar and offset shoe along a single joint per bay.
    o.drum(1.46,.273,.417,.062,.061,4.71,IRON,7)
    for y in [.51,1.37,3.74,4.76]:
        o.drum(1.46,y,.417,.079,.079,.073,BRASS,7)
        o.beam(1.46,y+.036,.316,.088,.072,.176,IRON)
    o.drum(1.46,4.875,.417,.064,.129,.217,IRON,7)
    o.beam(1.46,.295,.455,.157,.144,.195,IRON)

@model
def CustomsFan(o):
    enclosure(o,True)

@model
def GuildScreen(o):
    enclosure(o,False)

@model
def GuideBent(o):
    # 840 mm structural core remains the sole collider, twin existing bearing
    # axes at +/-1 m. The wash band and the steel shoe wrap all four faces.
    o.taper(0,0,0,1.167,1.16,.94,.94,1.23,STONE,.024,.85)
    o.taper(0,1.20,0,.934,.933,.881,.881,4.27,CEMENT,.019)
    o.taper(0,5.41,0,.912,.91,3.18,1.03,1.305,IRON,.018)
    o.beam(0,6.93,0,3.662,.56,1.056,IRON,.022)
    if o.far:return
    o.beam(0,.135,0,1.223,.32,1.221,IRON,.017,.81)
    for y in [1.17,5.422,6.656]:
        o.beam(0,y,0,1.011 if y<6 else 3.37,.132,1.114,BRASS,.012,.87)
    for s in [-1,1]:
        o.beam(s,7.208,0,.78,.044,.914,SLATE)
        for k in [-1,1]:
            o.prism([(s*.34,5.32),(s*.45,5.32),(s*1.663,6.597),(s*1.448,6.597)],k*.513-.085,k*.513+.085,BRASS,.013)
            o.beam(s*.299,3.32,k*.46,.057,4.025,.048,IRON)
            o.beam(s*1.53,6.934,k*.55,.242,.39,.056,RED)
            o.beam(s*1.14,6.954,k*.55,.24,.39,.056,STONE)
