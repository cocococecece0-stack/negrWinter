def pod(p,a,b,r,mat):
    d=Vector(b)-Vector(a)
    points=[Vector(a)+d*t for t in [0,.26,.61,1]]
    for x,y,i,j in zip(points,points[1:],[.24,.86,1],[.86,1,.23]):
        tube(p,x,y,r*i,mat,7,r*j)


def bird(p,coat,wing,flying=False):
    pod(p,(0,.147,-.164),(0,.192,.094),.071,coat)
    pod(p,(0,.188,.045),(0,.277,.092),.047,coat)
    tube(p,(0,.248,.106),(0,.236,.184),.019,BRASS,6,.004)
    tube(p,(0,.147,-.103),(0,.122,-.232),.039,wing,5,.022)
    for s in [-1,1]:
        if flying:
            a=(s*.267,.331,.061)
            tube(p,(s*.041,.17,0),a,.071,wing,6,.049)
            tube(p,a,(s*.588,.289,-.099),.051,wing,6,.008)
        else:
            pod(p,(s*.043,.159,.05),(s*.052,.152,-.149),.038,wing)
            bend(p,[(s*.033,.109,0),(s*.037,.012,-.023),(s*.038,.009,.057)],.008)
        if not p.far:
            tube(p,(0,.257,.093),(.046*s,.257,.093),.008,IRON)


@model
def Gull(p):
    bird(p,LIME,STONE,True)


@model
def Crow(p):
    bird(p,IRON,SLATE)


@model
def Sparrow(p):
    bird(p,BRICK,BRASS)


@model
def Vixen(p):
    pod(p,(0,.343,-.373),(0,.412,.308),.121,BRICK)
    pod(p,(0,.39,.169),(0,.49,.42),.102,BRICK)
    tube(p,(0,.47,.378),(0,.424,.547),.071,BRICK,8,.023)
    tube(p,(0,.424,.53),(0,.425,.56),.025,IRON)
    pod(p,(0,.335,-.292),(0,.147,-.746),.083,BRICK)
    tube(p,(0,.163,-.709),(0,.154,-.85),.048,LIME,6,.016)
    for s in [-1,1]:
        tube(p,(s*.056,.529,.331),(s*.07,.652,.318),.041,BRICK,6,.003)
        for z in [-.204,.156]:
            x=s*.069
            knee=(x,.169,z+.084*s)
            tube(p,(x,.364,z),knee,.055,BRICK,7,.028)
            tube(p,knee,(x,.021,z+.126*s),.027,IRON,6,.014)
