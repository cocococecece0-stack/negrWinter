"""Hutches above the writing surface. Door pivot on the outer left knuckle."""
import math
from geometry import Part, Z

OAK = (0,"a06a48")
BONE = (2,"e7cfa7")
BRASS = (1,"e2b580")
INK = (1,"48464b")
BOOKS = [(4,"ab5645"),(0,"657855"),(4,"486384"),(0,"bd7847")]


def shutter(tier):
    p = Part("Shutter",tier)
    p.stock((.23,.222,0),(.46,.444,.026),OAK,.005)
    p.stock((.23,.222,.014),(.396,.386,.021),BOOKS[1],.005)
    for x in [.041,.419]:
        p.stock((x,.222,.027),(.026,.409,.014),BRASS,.003)
    for y in [.046,.398]:
        p.stock((.23,y,.026),(.374,.018,.017),BRASS,.002)
        p.turn((0,y-.031,0),[(0,.018),(.061,.018)],BRASS)
    p.turn((.36,.223,.021),[(0,.027),(.012,.026),(.018,.012),(.031,.011),(.044,.022),(.057,.012)],BRASS,axis=Z)
    return p


def clock(p):
    center = (0,1.738,-.336)
    p.turn(center,[(0,.183),(.041,.185),(.048,.18),(.049,.16),(.05,.158)],
           [INK,BRASS,BRASS,BONE],p.steps(24,36,12),Z)
    if not p.far:
        for j in range(12):
            a = math.pi*j/6
            p.turn((math.sin(a)*.132,center[1]+math.cos(a)*.132,-.288),
                   [(0,.011 if j%3==0 else .006),(.006,.006)],INK,5,Z)
    p.beam((0,1.738,-.279),(.068,1.812,-.279),.015,.005,INK)
    p.beam((0,1.738,-.274),(-.094,1.665,-.274),.009,.005,INK)
    p.turn((0,1.738,-.286),[(0,.017),(.022,.012)],BRASS,8,Z)


def volume(p,x,h,w,k):
    y = 1.512
    p.stock((x,y+h*.5,-.236),(w,h,.184),BOOKS[k%4],.005)
    if p.far: return
    p.stock((x,y+h-.002,-.238),(w-.012,.003,.154),BONE)
    for v in [.052,h-.035]:
        p.stock((x,y+v,-.143),(w-.008,.014,.007),BRASS)
    p.stock((x,y+h*.617,-.142),(w-.02,h*.112,.007),BONE)


def hutch(p,i,tier):
    trim = [INK,BRASS,OAK,INK][i]
    for side in [-1,1]:
        x = side*.89
        if i==3:
            p.turn((x,.85,-.311),[(0,.049),(.054,.05),(.102,.026),(.524,.029),
                   (.574,.047),(.616,.043)],OAK,p.steps(9,14,6))
            p.beam((x,1.204,-.312),(x*.72,1.471,-.312),.039,.067,BRASS,.006)
        else:
            p.stock((x,1.157,-.335),(.056,.614,.072),trim,.008)
            p.beam((x,1.233,-.331),(x,1.47,-.094),.028,.023,trim,.005)
    p.stock((0,1.488,-.241),(1.895,.048,.309),OAK,.007)
    p.stock((0,1.751,-.354),(1.833,.483,.035),[BOOKS[1],INK,BOOKS[0],OAK][i],.005)
    for x in [-.9,-.38,.381,.9]:
        p.stock((x,1.751,-.227),(.042,.48,.26),trim,.005)
    p.stock((0,2.013,-.239),(1.913,.044,.313),OAK,.007)
    if i==1:
        for j in range(5):
            p.stock((.633,1.544+.067*j,-.227),(.46,.06,.2),INK,.003)
            p.stock((.633,1.55+.067*j,-.125),(.114,.027,.011),BONE)
    elif i==2:
        for j in range(2):
            p.turn((.537+.2*j,1.512,-.224),[(0,.07),(.026,.086),(.205,.091),
                   (.226,.065),(.259,.068),(.274,.075),(.29,.074),(.305,.022)],
                   [BRASS,BOOKS[j],BOOKS[j],BRASS,BRASS,INK,BRASS],p.steps(12,16))
        for side in [-1,1]:
            p.beam((side*.865,2.034,-.308),(side*.977,2.123,-.308),.037,.128,OAK,.005)
    elif i==0:
        for j in range(3):
            x = .49+.142*j
            p.turn((x,1.512,-.203),[(0,.058),(.018,.065),(.172,.065),(.19,.053),
                (.212,.056),(.239,.058)],[INK,BOOKS[2],INK,INK,BRASS],p.steps(10,14))
    else:
        for j in range(5):
            volume(p,.454+j*.091,.29+(j*3%5)*.03,.087,j)
        for x in [-.87,-.374,.374,.87]:
            p.turn((x,2.035,-.212),[(0,.046),(.046,.056),(.144,.006)],BRASS,7)
    for j in range(4):
        volume(p,-.825+j*.119,.29+.034*((j+2*i)%4),.101,j+i)
    clock(p)
    return p


def pigeonholes(tier):
    p = Part("Post",tier)
    faded = (1,'829989')
    for x in [-.45,.45]:
        p.stock((x,.345,0),(.052,.69,.057),INK,.005)
        p.stock((x,.015,0),(.12,.03,.185),INK,.005)
    p.stock((0,1.012,-.064),(1.126,.707,.029),INK,.006)
    for x in [-.561,-.187,.187,.561]:
        p.stock((x,1.012,0),(.022,.695,.162),faded,.003)
    for y in [.67,1.012,1.354]:
        p.stock((0,y,0),(1.161,.022,.174),faded,.004)
    for k in range(6):
        x = (k%3-1)*.374
        y = .841+.342*(k//3)
        if k==4:
            p.stock((x,y-.133,.009),(.223,.041,.1),BONE,.003)
            continue
        p.stock((x,y,.089),(.347,.31,.016),faded if k%2 else (1,'66867f'),.004)
        p.stock((x,y+.077,.098),(.264,.032,.004),INK)
        p.stock((x,y+.096,.105),(.275,.011,.023),BRASS,.003)
        p.stock((x-.051,y-.063,.099),(.133,.058,.006),BONE,.001)
        p.turn((x+.108,y-.061,.094),[(0,.022),(.012,.022),(.017,.015)],BRASS,8,Z)
        if not p.far:
            p.stock((x+.108,y-.061,.112),(.004,.024,.003),INK)
            for j in range(2):
                p.stock((x-.056,y-.054-.017*j,.103),(.091-.017*j,.004,.002),INK)
    return p


def mailbox(tier):
    p = Part("PostFlap",tier)
    p.stock((0,.155,0),(.347,.31,.016),(1,'bd8962'),.004)
    p.stock((0,.232,.01),(.264,.032,.005),INK)
    p.stock((0,.251,.019),(.275,.011,.026),BRASS,.002)
    p.pipe([(-.068,.121,0),(-.068,.121,.035),(.068,.121,.035),(.068,.121,0)],.008,BRASS,7)
    return p


def swivel(tier):
    """Counter stool. Split profile at the column so highlights follow the two collars."""
    p = Part("Swivel",tier)
    profile = [(0,.203),(.012,.211),(.023,.206),(.038,.114),(.068,.045),
               (.081,.044),(.089,.031),(.344,.031),(.354,.064),(.369,.074),
               (.379,.177),(.391,.213),(.405,.215),(.414,.209),(.441,.205),(.455,.189)]
    p.turn((0,0,0),profile,[INK,INK,BRASS,BRASS,BRASS,INK,INK,BRASS,BRASS,
                            INK,INK,BRASS,BOOKS[2],BOOKS[2],BOOKS[2]],p.steps(14,19,7))
    return p
