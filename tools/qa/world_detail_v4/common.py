from mathutils import Vector

def tube(p,a,b,r,mat=IRON,sides=8,end=None):
    axis=(Vector(b)-Vector(a)).normalized()
    v=axis.orthogonal().normalized()
    w=axis.cross(v)
    n=4 if p.far else sides
    def ring(c,k):
        return [tuple(Vector(c)+k*(v*cos(j*2*pi/n)+w*sin(j*2*pi/n))) for j in range(n)]
    p.solid(ring(a,r),ring(b,r if end is None else end),mat)


def bend(p,points,r,mat=IRON):
    for a,b in zip(points,points[1:]):
        tube(p,a,b,r,mat)


def roof(p,y,width,reach,mat,snow):
    for s in [-1,1]:
        x=s*(width/2-.13)
        tube(p,(x,y-.67,0),(x,y-.1,reach*.84),.042)
        p.beam(x,y-.33,.041,.124,.81,.118,IRON,.012)
    profile=[(-.02,y),(reach,y-.175),(reach,y-.054),(-.02,y+.078)]
    slice_yz(p,profile,-width/2,width/2,mat,.017)
    if snow:
        slice_yz(p,[(0,y+.077),(reach,y-.055),(reach-.078,y+.031),
                    (reach*.46,y+.128),(0,y+.135)],-width*.49,width*.49,LIME,.018)
    if not p.far:
        for i in range(7):
            x=(i-3)*width/7
            tube(p,(x,y,.0),(x,y-.167,reach),.019,IRON,5)
        p.beam(0,y-.17,reach,width+.06,.102,.087,IRON,.011)


def rainpipe(p,h,reach,x):
    bend(p,[(x,h-.15,reach),(x,h-.46,reach),(x,h-.94,.178),
            (x,.302,.178),(x,.135,.43)],.077)
    if p.far: return
    for j in range(int(h/1.43)):
        y=.504+1.43*j
        collar(p,x,y,.178,.099,.095,BRASS)
        p.beam(x,y+.041,.071,.072,.064,.16,IRON,.009)
    p.taper(x,0,.481,.58,.653,.545,.595,.034,SLATE,.009)
    for j in range(8):
        p.beam(x+(j-3.5)*.064,.039,.481,.035,.014,.532,IRON)


def merch(p,trade,metal,wood):
    # A 3.42 m shop bay. The frontage is Z=2.04. Keep a 740 mm work aisle.
    p.beam(0,.091,1.01,3.42,.182,2.08,STONE,.019)
    p.beam(0,2.745,1.01,3.52,.186,2.16,wood,.02)
    p.beam(0,1.435,.041,3.35,2.56,.113,wood)
    for s in [-1,1]:
        p.beam(s*1.647,1.432,1.044,.127,2.58,2.046,wood,.017)
        p.beam(s*1.578,1.429,2.054,.146,2.6,.126,metal,.012)
    p.taper(0,.162,1.48,2.795,.463,2.871,.59,.736,wood,.022)
    p.beam(0,.932,1.48,3.,.077,.663,metal,.014)
    if p.far: return
    p.beam(0,1.44,2.061,.056,2.58,.069,metal,.012)
    p.beam(0,2.285,2.064,3.2,.069,.081,metal,.01)
    for x in [-1.36,-.446,.446,1.36]:
        p.beam(x,1.34,.261,.069,2.336,.395,metal,.009)
    for i in range(4):
        y=.487+.513*i
        p.beam(0,y,.254,2.795,.059,.366,wood,.01)
        for j in range(3):
            x=(j-1)*.914
            if trade=='books':
                for k in range(4):
                    p.beam(x+.172*(k-1.5),y+.168,.267,.146,.28+.054*((k+i)%3),.226,[RED,BRASS,SLATE][(k+j)%3])
            elif trade=='bread':
                p.taper(x,y+.03,.25,.728,.28,.79,.317,.109,wood)
                for k in [-1,0,1]:
                    p.drum(x+.21*k,y+.118,.273,.105,.052,.115,BRASS,7)
            else:
                p.drum(x,y+.029,.251,.128,.17,.201,metal,9)
                p.drum(x,y+.23,.251,.17,.071,.106,metal,9)
                p.drum(x,y+.336,.251,.074,.079,.049,BRASS,8)
    for s in [-1,1]:
        tube(p,(s*.748,2.65,1.31),(s*.748,2.29,1.31),.022)
        p.drum(s*.748,2.08,1.31,.223,.056,.226,metal,10)
        p.drum(s*.748,2.064,1.31,.167,.157,.029,BRASS,10)
    for i in range(8):
        z=.58+i*.176
        p.beam(-1.533+.032*(i%2),1.59,z,.069,2.1,.19,RED)
    for i in range(3):
        p.taper(.415+i*.274,.968,1.52,.194,.264,.141,.212,.25+.068*(i%2),BRICK if i!=1 else BRASS,.01)
