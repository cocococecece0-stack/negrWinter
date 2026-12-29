"""Furniture in local game metres. Model, bake corner occlusion and export each resident alone.
blender -b -t 2 --factory-startup --python-exit-code 1 -P tools/world_quality/rooms.py
"""
import sys
from pathlib import Path
from math import cos, sin, tau, pi
import bpy
from mathutils import Matrix
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent/'interior_world'))
import build as base
from geometry import Part, X, Z
from casework import clock, volume, BOOKS
from build import wood, oak, iron, gold, bone, bulb
out = HERE.parents[1]/'assets/world_quality'
ink, steel, teal = (1,'364454'), (1,'a2acb1'), (2,'367370')
clay, jade, wine = (2,'be613f'), (2,'87a599'), (0,'842f29')
char, russet = (0,'50342e'), (4,'a74336')
styles = [
    ['Study','Scullery','Bakehouse','Repair'],
    ['Vault','Roastery','Orangery','Salon'],
    ['Foundry','Porcelain','Meridian','Cordage','TeaCourt'],
    ['Wick','Escapement','Folio']]


def export(part):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    low = bpy.data.collections.new('LOW')
    bpy.context.scene.collection.children.link(low)
    base.mat = bpy.data.materials.new('Joinery')
    base.mat.use_nodes = True
    t = base.mat.node_tree
    attr = t.nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Col'
    t.links.new(attr.outputs['Color'],t.nodes.get('Principled BSDF').inputs['Base Color'])
    base.finish(part, low)
    bpy.ops.export_scene.gltf(filepath=str(out/(part.name+'.glb')), export_format='GLB',
                              export_tangents=True, export_yup=True, export_extras=False)
    print('MODEL', part.name, sum(len(f)-2 for f in part.faces), flush=True)


def ring(p, at, radius, tube, metal, n=20, tilt=0):
    x,y,z = at
    p.pipe([(x+radius*cos(a), y+radius*sin(a)*cos(tilt), z+radius*sin(a)*sin(tilt))
            for a in (tau*i/n for i in range(n+1))], tube, metal, p.steps(5,8,4), (False,False))


def vessel(p,x,y,z,h,color,shape=0):
    curves = [[(0,.19),(.08,.22),(.42,.36),(.67,.32),(.86,.14),(.94,.14),(1,.18)],
              [(0,.26),(.07,.29),(.1,.49),(.8,.6),(.92,.62),(1,.6)],
              [(0,.3),(.06,.35),(.18,.36),(.76,.36),(.88,.28),(.93,.2),(1,.22)]]
    path = curves[shape]
    if p.far: path = [path[i] for i in [0,2,-2,-1]]
    path = [(a*h,b*h) for a,b in path]
    path.extend([(h,path[-1][1]*.8),(h*.73,path[-1][1]*.71)])
    p.turn((x,y,z),path,[color]*(len(path)-3)+[gold,ink],p.steps(12,18,6))


def wheel(p,x,y,z,r,n,gear=True):
    ring(p,(x,y,z),r,.018,gold if gear else clay,p.steps(24,32,10))
    for i in range(n):
        a = tau*i/n
        if gear and not p.far:
            p.stock((x+r*cos(a),y+r*sin(a),z),(.062,.033,.033),gold,0,Matrix.Rotation(a,3,'Z'))
        if i%3==0:
            p.beam((x,y,z),(x+r*cos(a),y+r*sin(a),z),.023,.021,gold if gear else clay)
    p.turn((x,y,z-.121),[(0,.025),(.11,.026),(.115,.053),(.15,.053),(.161,.031)],iron,9,Z)


def stock(p, kind, x, y, z):
    """Each unit has an actual bearing plane, from loaf trays to the print cases."""
    if kind=='bread':
        p.stock((x,y+.017,z),(.83,.034,.41),wood,.006)
        for i in range(4):
            xx=x-.293+i*.195
            p.turn((xx,y+.081,z),[(-.174,.02),(-.145,.068),(-.084,.081),(.09,.081),
                   (.148,.062),(.174,.027)],(2,['dd914d','cb7135','e2a354'][i%3]),p.steps(9,14),Z)
            if not p.far:
                for j in (-1,0,1):
                    p.beam((xx-.042,y+.147,z+j*.065-.012),(xx+.042,y+.147,z+j*.065+.012),.016,.012,bone)
        p.stock((x,y+.052,z+.2),(.83,.07,.024),oak)
        p.stock((x+.16,y+.058,z+.214),(.134,.052,.009),bone)
    elif kind=='records':
        for i in range(6):
            h=.25+.05*sin(i*7+y*11)
            xx=x-.318+i*.125
            p.stock((xx,y+h*.5,z),(.118,h,.214),BOOKS[(i+int(y*6))%4],.007)
            p.stock((xx,y+h*.65,z+.11),(.078,.043,.008),bone)
            if not p.far: p.stock((xx,y+.04,z+.11),(.116,.01,.009),gold)
    elif kind=='pots':
        for i in range(3):
            vessel(p,x+(i-1)*.264,y,z,.27+.061*sin(i*3+y),[bone,jade,teal][i],i%2*2)
    elif kind=='lockers':
        for j in range(3):
            for i in range(2):
                xx,yy=x+(j-1)*.274,y+i*.167+.082
                p.stock((xx,yy,z),(.265,.156,.31),ink,.004)
                p.stock((xx,yy,z+.159),(.169,.051,.01),gold)
                p.turn((xx+.061,yy,z+.16),[(0,.019),(.019,.014)],iron,7,Z)
    elif kind=='press':
        for i in range(4):
            p.stock((x+.02*sin(i*5),y+.036+i*.073,z),(.58,.068,.32),bone,.004)
            p.stock((x,y+.011+i*.073,z),(.63,.015,.35),BOOKS[i])
    elif kind=='lanterns':
        for i in (-1,1):
            xx=x+i*.213
            p.turn((xx,y,z),[(0,.13),(.043,.12),(.074,.092),(.247,.137),(.271,.151),
                   (.296,.117),(.346,.033)], [iron,gold,bulb,gold,iron,iron],8)
            for j in range(4):
                a=j*pi*.5
                p.beam((xx+.09*cos(a),y+.065,z+.09*sin(a)),(xx+.129*cos(a),y+.251,z+.129*sin(a)),.013,.013,iron)
    elif kind=='tools':
        for i in range(5):
            xx=x-.315+.153*i
            p.turn((xx,y,z),[(0,.037),(.069,.043),(.174,.033),(.191,.016),(.28,.013)],
                   [iron,clay if i%2 else teal,iron,steel],7)
            p.stock((xx,y+.296,z),(.135,.049,.046),steel,.009)
        p.stock((x,y+.081,z+.066),(.813,.052,.048),iron)
    elif kind=='garden':
        for i in (-1,1):
            xx=x+i*.209
            vessel(p,xx,y,z,.176,clay,1)
            for j in range(7):
                a=tau*j/7.
                p.turn((xx,y+.15,z),[(0,.006,.006),(.104,.038,.014),(.216,.004,.003)],
                       (2,'497846' if j%2 else '659353'),5,(cos(a)*.85,1.+.38*sin(j*5.),sin(a)*.85))


def machine(p, kind, x, y, z):
    if kind in ('Scullery','Roastery'):
        p.stock((x,y+.042,z),(.795,.084,.452),steel,.023)
        p.stock((x,y+.264,z-.131),(.75,.444,.17),ink,.031)
        p.stock((x,y+.435,z),(.817,.189,.436),clay if kind=='Roastery' else bone,.037)
        for side in (-1,1):
            a=x+.19*side
            p.turn((a,y+.32,z+.058),[(0,.036),(.033,.061)],steel)
            p.turn((a,y+.421,z+.207),[(0,.053),(.032,.047),(.046,.035)],iron,12,Z)
            p.pipe([(a,y+.31,z+.047),(a,y+.292,z+.159),(a+side*.063,y+.292,z+.217)],.016,ink)
            vessel(p,a,y+.084,z+.05,.128,bone,1)
        if kind=='Roastery':
            p.turn((x+.234,y+.529,z),[(0,.059),(.073,.06),(.173,.113),(.241,.113),(.257,.12)],char,12)
    elif kind in ('Foundry','Repair'):
        for i in (-1,1):
            p.pipe([(x+i*.265,y-.058,z-.095),(x+i*.265,y+.454,z-.095),(x+i*.221,y+.52,z-.095),
                    (x+i*.143,y+.56,z-.095),(x,y+.56,z-.095)],.051,steel,9)
            p.turn((x+i*.265,y+.16,z-.095),[(0,.074),(.044,.074)],ink,10)
        p.turn((x,y+.285,z-.146),[(0,.175),(.135,.199),(.18,.162)],teal,16,Z)
        wheel(p,x,y+.285,z+.115,.209,12,False)
    elif kind in ('Meridian','Salon'):
        p.turn((x,y,z),[(0,.241),(.049,.241),(.073,.185),(.141,.053)],gold,14)
        for a in (0,.91,-.91,pi*.5): ring(p,(x,y+.374,z),.242,.014,gold,22,a)
        p.turn((x,y+.374,z),[(-.103,.016),(-.08,.068),(0,.108),(.08,.068),(.103,.016)],teal,12)
        p.pipe([(x,y+.084,z),(x,y+.702,z)],.011,gold)
    else:
        stock(p,kind,x,y,z)

# Wing direction, base height, contents, upper deck. No floating exhibits.
plans = {
    'Study':(-1,.64,'records','records','press'),
    'Scullery':(1,.87,'Scullery','pots','pots'),
    'Bakehouse':(-1,.41,'bread','bread','bread'),
    'Repair':(1,.83,'Repair','tools','tools'),
    'Vault':(-1,.73,'lockers','lockers','lockers'),
    'Roastery':(1,.91,'Roastery','pots','press'),
    'Orangery':(-1,.53,'garden','garden','garden'),
    'Salon':(1,.77,'Salon'),
    'Foundry':(1,.71,'Foundry','tools'),
    'Porcelain':(-1,.52,'pots','pots','pots'),
    'Meridian':(1,.89,'Meridian'),
    'Cordage':(-1,.78,'tools','records'),
    'TeaCourt':(-1,.34,'pots','pots','lanterns'),
    'Wick':(1,.69,'lanterns','lanterns','lanterns'),
    'Escapement':(1,.86,'tools','records'),
    'Folio':(1,.46,'press','press','records'),
}


def assemble(city,name,tier):
    p=base.bench(city,tier)
    p.name=name+('Far' if p.far else '')
    side,h,*shelves=plans[name]
    x=side*1.5
    frame=[oak,ink,wine,char][city]
    trim=[steel,gold,gold,gold][city]
    panel=[teal,bone,char,oak][city]
    # Preserve real left cabinet, knuckles, reach and swing. Free central bay for each craft.
    for xp in (-.91,-.38):
        p.stock((xp,1.42,-.329),(.053,1.14,.082),frame,.009)
        p.stock((xp,1.753,-.209),(.04,.5,.27),frame,.006)
    p.stock((-.645,1.75,-.343),(.52,.5,.03),char)
    for y in (1.49,2.01):
        p.stock((-.645,y,-.217),(.596,.043,.298),frame,.008)
    vessel(p,-.636,1.512,-.206,.286,bone,2)
    # Sideboard. All plans stay inside [1.0,2.0] with a free front aisle.
    p.stock((x,.052,0),(.87,.104,.535),ink,.01)
    p.stock((x,h*.5,0),(.896,h-.052,.562),frame,.014)
    for j in range(2):
        a=x+.219*(j*2-1)
        p.stock((a,h*.5+.027,.292),(.418,h-.154,.034),panel,.007)
        p.beam((a-.102,h-.129,.331),(a+.102,h-.129,.331),.027,.045,trim,.004)
    first=h
    for k,kind in enumerate(shelves):
        p.stock((x,h-.026,0),(.981,.052,.636),panel if k==0 else frame,.009)
        machine(p,kind,x,h,0)
        h += .89 if kind in styles[city] else (.31 if kind=='bread' else .484)
    if len(shelves)>1:
        for xx in [x-.46,x+.46]:
            p.stock((xx,(h+first)*.5,-.22),(.054,h-first,.074),frame,.009)
            for zz in (-.22,.22):
                p.stock((xx,(h+first)*.5,zz),(.041,h-first,.05),trim)
        p.stock((x,h,-.013),(.997,.064,.622),frame,.012)
        if city==3 or name=='Bakehouse':
            for s in [-1,1]:
                p.beam((x+s*.48,h+.03,-.08),(x,h+.232,-.08),.055,.26,frame,.009)
    # Real fitted top, anchored through the rear edge. Different structural families.
    if name in ['Study','Folio','Escapement','Repair','Foundry','Cordage','Vault']:
        top=2.31 if name=='Escapement' else 2.08
        p.stock((.286,(top+.85)*.5,-.352),(1.292,top-.85,.059),panel,.012)
        p.stock((.931,(top+.85)*.5,-.257),(.057,top-.85,.273),frame,.006)
        p.stock((.277,top,-.226),(1.412,.057,.345),trim,.008)
        if name=='Escapement':
            for a,b,r,n in [(-.058,1.694,.208,18),(.34,1.9,.217,21),(.701,1.681,.186,15)]:
                wheel(p,a,b,-.211,r,n)
            p.beam((.363,1.84,-.142),(.363,1.14,-.142),.012,.017,gold)
            p.turn((.363,1.16,-.154),[(0,.109),(.04,.109)],gold,15,Z)
        elif name in ['Study','Folio']:
            p.stock((.29,1.49,-.222),(1.226,.044,.314),frame,.005)
            for j in range(9):
                volume(p,-.243+j*.132,.34+.064*sin(j*4.2),.12,j)
            if name=='Folio':
                for j in range(9):
                    for k in [0,1]:
                        p.stock((-.238+j*.132,1.198+k*.079,-.278),(.122,.072,.111),wood)
                        p.stock((-.238+j*.132,1.198+k*.079,-.217),(.065,.025,.016),iron)
        elif name=='Vault':
            for i in range(2): stock(p,'lockers',.287,1.337+i*.345,-.163)
            for j in range(16): p.stock((-.745+j*.099,.28,.277),(.064,.533,.081),gold,.01)
        else:
            for j in range(7):
                a=-.212+j*.163
                ln=.37+.21*cos(1.13*j)
                p.beam((a,1.926,-.3),(a,1.926-ln,-.3),.039,.035,wood if j%2 else steel,.006)
                p.stock((a,1.925,-.282),(.124,.07,.079),ink,.01)
                if not p.far: ring(p,(a,1.93-ln,-.301),.038,.012,steel,9)
            if name=='Cordage':
                for i in range(5): ring(p,(.415,1.633,-.235+.037*i),.232,.018,bone)
    elif city==2 or name=='Wick':
        for a in (-.938,.938):
            p.turn((a,.892,-.319),[(0,.063),(.074,.057),(.15,.029),(1.229,.036),
                   (1.318,.07),(1.424,.056)],frame,9)
            p.beam((a,1.903,-.319),(a*.658,2.252,-.319),.047,.071,trim,.006)
        p.stock((0,2.261,-.261),(2.145,.112,.203),frame,.009)
        if name=='Meridian':
            ring(p,(.287,1.666,-.281),.47,.034,gold)
            for i in range(8):
                a=i*pi*.25
                p.beam((.287,1.666,-.281),(.287+.48*cos(a),1.666+.48*sin(a),-.281),.015,.02,frame)
        else:
            for j in range(3):
                a=-.116+j*.36
                y=1.456+.097*cos(j*pi)
                p.pipe([(a,2.226,-.207),(a,y+.5,-.207)],.011,iron)
                p.turn((a,y,-.207),[(0,.061),(.04,.079),(.14,.135),(.368,.135),(.453,.079),(.51,.058)],
                       [gold,bulb,russet if city==2 else bulb,bulb,gold],12)
                if not p.far:
                    for dy in [.142,.254,.362]: ring(p,(a,y+dy,-.207),.136,.006,frame,12,pi*.5)
    elif name=='Salon':
        for a in [-.18,.075,.33,.585,.84]:
            p.beam((a,.85,-.346),(a,2.1+.284*cos(7*a),-.346),.121,.076,gold,.02)
            p.stock((a,1.485,-.299),(.111,.314,.022),ink)
    else:
        p.stock((.92,1.445,-.28),(.069,1.19,.124),frame,.009)
        p.stock((.29,1.57,-.221),(1.264,.051,.32),frame,.01)
        stock(p,{'Bakehouse':'bread','Orangery':'garden'}.get(name,'pots'),.311,1.596,-.17)
        if name=='Bakehouse':
            for j in range(10):
                p.stock((-.812+j*.181,2.127,-.075),(.181,.062,.62),[russet,bone][j%2],.008)
                p.turn((-.812+j*.181,2.061,.229),[(0,.091),(.026,.091)],[russet,bone][j%2],10,Z)
        else:
            p.stock((.29,2.063,-.221),(1.39,.069,.374),trim,.008)
    return p


if __name__=='__main__':
    for city,types in enumerate(styles):
        for style in types:
            for tier in ['mobile','mobile_far']: export(assemble(city,style,tier))
