"""Exchange liner and Xinhai rail fittings. Same invocation as rooms.py."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from rooms import Part, export, ring, ink, steel, bone, bulb, gold, teal, clay, X, Z, Matrix, pi
pearl=(2,'c5cec8')
lacquer=(2,'276077')
rubber=(2,'303744')
cue=(2,'f2ad4e')
pale=(5,'d9f1ec')


def shell(p):
    # All ribs sit inside the 1.96 m shoulder. Shell centreline is local y=0.
    p.stock((0,-1.39,0),(3.43,.06,10.04),rubber,.011)
    p.stock((0,1.464,0),(2.53,.102,9.97),pearl,.032)
    p.stock((0,1.389,0),(.766,.057,9.65),bone,.012)
    for s in [-1,1]:
        # A hollow soffit rolled down to the window reveal. Closed at both ends.
        half=[(1.23,1.416),(1.529,1.26),(1.699,1.084),(1.794,.878),
              (1.896,.878),(1.802,1.086),(1.678,1.276),(1.324,1.458),(1.23,1.51)]
        rings=[p.vertices([(s*x,y,z) for x,y in half[::s]]) for z in [-4.99,4.99]]
        p._loft(rings,pearl,(True,True),False,True)
        p.stock((s*.976,1.377,0),(.212,.092,9.69),ink,.025)
        p.stock((s*.976,1.326,0),(.164,.024,9.61),pale,.008)
        p.stock((s*1.783,.899,0),(.104,.151,9.775),lacquer,.019)
        p.stock((s*.749,-1.355,0),(.049,.008,9.89),cue)
        # Loading side has a pair of pocket doors. Opposite window is uninterrupted.
        for end in [-1,1]:
            lo=.915 if s<0 else 0.
            length=4.965-lo
            z=end*(lo+length*.5)
            p.stock((s*1.829,-.696,z),(.125,.614,length),pearl,.019)
            p.stock((s*1.832,-.398,z),(.18,.095,length),lacquer,.013)
            p.stock((s*1.714,-1.146,z),(.184,.43,length),ink,.018)
            p.stock((s*1.744,.769,end*2.98),(.079,.156,3.86),bone,.014)
            for k in range(1,4):
                zz=end*k*1.536
                p.beam((s*1.876,-.426,zz),(s*1.805,.967,zz),.11,.087,pearl,.012)
                p.beam((s*1.933,-.42,zz),(s*1.861,.979,zz),.128,.129,rubber,.009)
        if s<0:
            for sign in [-1,1]:
                p.stock((-1.831,-.246,sign*.974),(.181,2.29,.144),cue,.025)
                p.pipe([(-1.782,.665,sign*.988),(-1.648,.576,sign*.988),
                        (-1.648,-.402,sign*.988),(-1.813,-.476,sign*.988)],.024,steel)
            p.stock((-1.818,-1.377,0),(.347,.044,1.84),steel,.007)
            p.stock((-1.912,-1.352,0),(.067,.009,1.804),cue)
        else:
            p.stock((1.805,.188,0),(.112,1.284,.117),pearl,.007)
        # Insulated vestibule bulkhead, sealed staff door, inset route panel.
        p.stock((0,.021,s*4.97),(3.445,2.774,.102),pearl,.024)
        p.stock((0,-.246,s*4.902),(1.377,2.224,.061),rubber,.019)
        p.stock((0,-.266,s*4.859),(1.264,2.17,.058),lacquer,.025)
        p.stock((0,.193,s*4.817),(.931,.802,.052),ink,.014)
        p.stock((0,.193,s*4.783),(.816,.706,.032),teal,.009)
        p.stock((0,.93,s*4.802),(2.028,.367,.112),ink,.019)
        p.pipe([(.502,-.304,s*4.835),(.502,-.304,s*4.738),(.502,.067,s*4.738),(.502,.067,s*4.835)],.022,steel)
        # Station line on the transverse panel. Individual rivets and junction discs.
        p.stock((0,1.185,s*4.831),(2.433,.167,.083),rubber)
        p.stock((0,1.186,s*4.78),(2.182,.022,.017),cue)
        for x in [-1.08,-.57,-.21,.41,.83,1.08]:
            p.turn((x,1.186,s*4.753),[(-.021,.048),(.021,.048)],pale if x<0 else gold,9,Z)
        for j in range(9):
            p.stock((s*.55,1.397,j*1.043-4.17),(.162,.064,.877),ink,.009)
            for k in (-1,0,1): p.stock((s*.55+k*.046,1.359,j*1.043-4.17),(.017,.019,.821),steel)
            p.stock((0,1.351,j*1.043-4.17),(.729,.018,.018),ink)
        # Guarded air intake on the external brow aligns with the original roof hump.
        p.stock((s*.69,1.58,s*3.317),(.833,.17,1.56),steel,.051)
        for j in range(7):
            p.stock((s*.69,1.667,s*3.317+.183*(j-3)),(.728,.033,.126),ink,.006)


def bench(p):
    for s in [-1,1]:
        p.pipe([(s*.962,1.381,-4.61),(s*.962,1.013,-4.55),(s*.962,1.013,4.55),
                (s*.962,1.381,4.61)],.027,gold,9)
        for end in [-1,1]:
            p.stock((s*1.363,-1.177,end*2.95),(.509,.365,3.27),ink,.045)
            p.stock((s*1.349,-1.033,end*2.95),(.717,.107,3.305),steel,.017)
            for dz in [1.26,4.63]:
                p.pipe([(s*1.31,-1.359,end*dz),(s*1.31,-.668,end*dz),
                        (s*1.265,-.534,end*dz),(s*1.037,-.462,end*dz),
                        (s*.962,-.355,end*dz),(s*.962,1.358,end*dz)],.028,gold,8)
            for i in range(5):
                z=end*(1.62+.66*i)
                # The outer shell curls over a padded seat and inclined lumbar support.
                cross=[(1.024,-.931),(1.089,-.866),(1.275,-.883),(1.488,-.9),
                       (1.535,-.832),(1.568,-.635),(1.677,-.274),(1.729,-.241),
                       (1.774,-.287),(1.642,-.976),(1.07,-1.002)]
                grid=[]
                for dz,scale in [(-.308,.932),(-.265,1.),(.265,1.),(.308,.932)]:
                    grid.append(p.vertices([(s*(1.4+scale*(x-1.4)), -.62+scale*(y+.62),z+dz)
                                            for x,y in cross[::-s]]))
                padding=(4,'c86537' if i==0 else ('286c74' if end>0 else '36597d'))
                p._loft(grid,[ink,padding,ink],(True,True),False,True)
                p.pipe([(s*.962,1.018,z-.089),(s*.962,.792,z-.112),
                        (s*.962,.733,z-.076),(s*.962,.733,z+.076),
                        (s*.962,.792,z+.112),(s*.962,1.018,z+.089)],.016,ink,6)
                p.pipe([(s*.962,.733,z-.078),(s*.962,.733,z+.078)],.023,cue,8)


def express(p):
    # Keep the automated gates and their full swept envelope between the opposing racks.
    for s in [-1,1]:
        for end in [-1,1]:
            p.stock((s*1.149,2.156,end*3.075),(.594,.044,3.406),teal,.009)
            for bar in [.854,1.398]:
                p.pipe([(s*bar,2.266,end*1.38),(s*bar,2.266,end*4.77)],.021,gold)
            for z in [1.412,2.951,4.74]:
                p.pipe([(s*.862,2.143,end*z),(s*.862,2.277,end*z),
                        (s*1.335,2.639,end*z),(s*1.363,2.792,end*z)],.023,steel,8)
            z=end*(2.016 if s>0 else 3.77)
            p.stock((s*1.175,2.359,z),(.407,.36,.682),clay if s>0 else teal,.065)
            for edge in [-1,1]:
                p.stock((s*1.175,2.359,z+edge*.192),(.422,.376,.044),ink,.01)
            p.pipe([(s*1.178,2.529,z-.121),(s*1.178,2.604,z-.092),
                    (s*1.178,2.604,z+.082),(s*1.178,2.529,z+.12)],.019,steel)
            p.stock((s*.71,2.759,end*2.748),(.121,.08,3.965),bulb,.023)
        p.stock((0,2.765,s*2.56),(.748,.061,4.49),ink,.013)
        for i in range(15):
            p.stock((0,2.723,s*(.65+i*.266)),(.593,.037,.12),steel)
        p.stock((s*.582,.004,0),(.042,.006,9.4),gold)


if __name__=='__main__':
    liner=Part('Interurban','mobile')
    shell(liner)
    bench(liner)
    export(liner)
    rack=Part('ExpressRack','mobile')
    express(rack)
    export(rack)
