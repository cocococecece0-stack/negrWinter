"""Double-sided exhibition case. Dimensions include the 8 cm floor offset."""
from math import pi
from forms import (Model, rx, rz, STONE, BRASS, DARK, BRONZE, TINT, ROSE, WOOD,
                   CHERRY, LOTUS_GILT, INK, LACQUER, HIDE)

# The shader knows the four physical mounting points on a display insert.
DISPLAY = 96
PANEL = (TINT+CHERRY, 'fff7e4')
BOARD = (STONE, 'eee3cb')
RIM = (ROSE, '683e29')


def lid(m):
    # Stop the frame just below the inlay. No coplanar duplicate planks.
    m.box((0,0,.768),(4.012,1.214,.096),RIM,.012,wear=.67)
    m.box((0,0,.803),(4.10,1.30,.058),WOOD,.012,wear=.87)
    m.box((0,0,.834),(3.996,1.196,.012),BOARD,.004,wear=.28)
    # Give only the horizontal inset the special contact coordinates.
    mat,_,wear,smooth = m.data[-1]
    m.data[-1] = ((DISPLAY+mat[0],mat[1]),
                  [(m.v[i].x,m.v[i].y) for i in m.f[-1]],wear,smooth)
    for face in (-1,1):
        m.box((0,face*.637,.834),(4.07,.026,.011),BRASS,.003,wear=.76)
        m.box((face*2.037,0,.834),(.026,1.245,.011),BRASS,.003,wear=.75)
        if not m.far:
            m.box((0,.608*face,.752),(4.016,.01,.013),BRONZE)
            for s in (-1,1):
                m.box((s*1.954,face*.647,.8),(.172,.007,.046),BRONZE)
                m.box((s*2.047,face*.551,.8),(.008,.179,.046),BRONZE)
                if m.pc:
                    for x in (1.898,2.012):
                        m.cyl((s*x,face*.654,.8),.008,.01,BRASS,8,rx(pi/2),bevel=.002)


def case(m):
    # Pairs of mortised feet enter a recessed kickboard and a solid carcase.
    m.box((0,0,.415),(3.94,1.094,.595),RIM)
    m.box((0,0,.139),(3.99,1.17,.087),DARK,.011,wear=.32)
    m.box((0,0,.673),(4.,1.195,.094),PANEL,.009,wear=.47)
    m.box((0,0,.064),(3.73,.948,.177),DARK)
    for s in (-1,1):
        for e in (-1,1):
            p = s*1.886,e*.493
            m.box((*p,.014),(.182,.175,.179),WOOD,.01,wear=.47)
            if not m.far:
                m.box((*p,-.027),(.19,.18,.081),BRONZE,.008,wear=.59)
        m.box((s*1.973,0,.4),(.045,1.087,.42),PANEL,.009,wear=.15)
        m.box((s*1.999,0,.412),(.012,.87,.32),WOOD,.004)
        if not m.far:
            m.box((s*2.008,0,.412),(.294,.294,.01),LOTUS_GILT,0.,
                  rz(s*pi*.5) @ rx(pi*.5),chart=True)
        for i in range(4):
            x = (i-1.5)*.972
            m.box((x,s*.561,.404),(.958,.044,.423),PANEL,.009,wear=.28)
            if m.far:
                m.box((x,s*.592,.439),(.163,.028,.115),BRONZE)
                continue
            m.box((x,s*.585,.405),(.815,.012,.309),RIM,.004)
            m.box((x,s*.593,.405),(.795,.01,.285),PANEL)
            m.box((x,s*.603,.427),(.189,.189,.013),LOTUS_GILT,0.,rx(-s*pi/2),chart=True)
            m.cyl((x,s*.624,.438),.031,.041,BRONZE,10,rx(pi/2),bevel=.005)
            m.ring((x,s*.641,.388),.057,.009,BRASS,m.lod(12,20,6),
                   rx(pi/2),sides=m.lod(5,7,4),wear=.95)
            for sign in (-1,1):
                m.box((x+sign*.448,s*.587,.403),(.012,.01,.395),WOOD)
                m.box((x,s*.599,.404+sign*.15),(.821,.011,.009),BRONZE)
                if m.pc:
                    for k in (-1,1):
                        m.box((x+sign*.328,s*.603,.406+k*.093),(.131,.012,.013),WOOD)
                        m.box((x+sign*.27,s*.603,.404+k*.062),(.017,.012,.062),WOOD)
                    m.cyl((x+sign*.11,s*.608,.433),.009,.013,BRASS,8,rx(pi/2))


def build(profile):
    for name in ('MarbleLid','ExhibitionCase'):
        m = Model(name,profile)
        lid(m)
        if name=='ExhibitionCase':
            case(m)
        m.bake(reach=.14)
