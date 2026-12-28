"""Cold-climate utility estate. Continuous flanks around the two open wheel tubs."""
from math import sin, cos, pi, tau
from geometry import Part, Vector, Matrix, X, Z, BLACK, DARK, ZINC, FROST, PANE, SIGNAL, DISTRICT, PAINT, STEEL

red = (PAINT,'a12721')
crystal = (STEEL,'b2c5bd')
tyre = (7,'191e22')

def rim(m,s,z):
    n = m.steps(16,32,8)
    direction = X*s
    at = Vector((.749*s,.32,z))
    # All radial sections share the same unloaded tyre radius.
    rings = [(-.103,.32),(.103,.32)] if m.far else [
        (-.108,.271),(-.091,.312),(-.072,.32),(.074,.32),(.102,.303),(.116,.241),(.108,.196)]
    m.turn(at,rings,tyre,n,direction)
    m.turn(at,[(.11,.194),(.127,.192)] if m.far else
           [(.102,.198),(.124,.2),(.133,.187),(.111,.163),(.131,.103),(.133,.066)],ZINC,n,direction)
    if m.far: return
    m.turn(at,[(.133,.069),(.15,.062)],DARK,n,direction)
    for i in range(10):
        a = tau*i/10
        radial = Vector((0,sin(a),cos(a)))
        m.turn(at+.147*radial,[(.111,.029),(.123,.028)],BLACK,7,direction)
        if m.pc and i%2==0:
            m.turn(at+.082*radial,[(.126,.011),(.146,.011)],ZINC,6,direction)
    if m.pc:
        for i in range(28):
            a = tau*i/28
            for h in [-1,1]:
                rot = Matrix.Rotation(-a,3,'X') @ Matrix.Rotation(.46*h,3,'Z')
                m.stock(at+Vector((.044*h,.32*sin(a),.32*cos(a))),(.086,.045,.007),tyre,0,rot)

def build(profile):
    m = Part('estate',profile)
    n = m.steps(11,18,5)
    sections = [(-2.13,.234),(-1.999,.18)]
    for z in [-1.316,1.298]:
        sections += [(z-.39,.167)]
        sections += [(z-.377*cos(pi*i/n),.324+.377*sin(pi*i/n)) for i in range(n+1)]
        sections += [(z+.39,.167)]
        if z<0: sections += [(-.724,.146),(-.23,.146),(.612,.146)]
    sections += [(1.977,.213),(2.139,.247)]
    def shoulder(z):
        return .87-.064*max(0,abs(z)-1.611)-.021*max(0,z)
    def hood(z):
        return .884-.039*z-.131*max(0,z-1.425)
    def face(points,normal,key,smooth=False):
        a,b,c = map(Vector,points[:3])
        ids = m.vertices(points)
        m.face(ids if (b-a).cross(c-a).dot(normal)>0 else ids[::-1],key,smooth=smooth)
    def strip(a,b,normal,keys):
        for i,key in enumerate(keys):
            face([a[i],a[i+1],b[i+1],b[i]],normal,key,True)
    m.stock((0,.37,0),(1.202,.421,3.891),BLACK)
    for s in [-1,1]:
        prev = None
        for z,y in sections:
            w = shoulder(z)
            h = hood(z)
            cross = [(s*x,v,z) for x,v in [(w-.156,y+.023),(w-.016,y),(w+.022,y+.026),
                    (w+.023,h-.068),(w-.019,h-.016),(w-.064,h),(w*.63,h+.016),(0,h+.028)]]
            if prev: strip(prev,cross,s*X+Vector((0,.8,0)),[BLACK]+[DISTRICT]*6)
            prev = cross
        for z in [-1.316,1.298]:
            rim(m,s,z)
            if m.far: continue
            trim = [(z-.381*cos(pi*i/n),.326+.38*sin(pi*i/n)) for i in range(n+1)]
            m.pipe([(s*(shoulder(u)+.021),v,u) for u,v in trim],.017,BLACK,7)
            m.stock((s*.778,.165,z-.346),(.19,.166,.036),BLACK,.011)
        # Extended D-pillar, wraparound quarter light and separate roof gutters.
        rows = [(-2.068,.968,.769),(-1.952,1.192,.75),(-1.781,1.421,.692),
                (-1.647,1.477,.662),(-1.53,1.486,.658),(-.94,1.505,.655),
                (-.874,1.507,.655),(-.174,1.497,.661),(-.088,1.493,.663),
                (.381,1.441,.672),(.481,1.39,.691),(1.063,.893,.762)]
        prev = None
        for i,(z,y,w) in enumerate(rows):
            a,h = shoulder(z)-.059,hood(z)+.012
            # Narrow the seals as the windscreen meets the scuttle. Every
            # station stays ordered even where the aperture goes to zero.
            lip = i in [0,len(rows)-1]
            if lip:
                h = hood(z)-.012
                y,w = h+.042,a-.038
            roof = [(s*x,v,z) for x,v in [(a,h),(a-.011,h+(.004 if lip else .026)),
                   (w+.01,h+.009 if lip else y-.061),
                   (w,y-.027),(w-.039,y),(w*.81,y+.019),(0,y+.043)]]
            side = PANE if i in [5,7,9,10] else DISTRICT
            top = PANE if i in [1,2,11] else DISTRICT
            if prev: strip(prev,roof,s*X+Vector((0,1,0)),[BLACK,side,BLACK,DISTRICT,top,top])
            prev = roof
        m.stock((s*.877,.245,-.008),(.044,.092,1.837),BLACK,.012)
        if not m.far:
            for z in [-.778,.038]:
                m.stock((s*(shoulder(z)+.024),hood(z)-.098,z),(.045,.047,.174),BLACK,.017)
                m.stock((s*(shoulder(z)+.048),hood(z)-.09,z),(.02,.021,.142),ZINC,.009)
            for z in [-.902,-.122,.815]:
                m.pipe([(s*(shoulder(z)+.023),y,z) for y in [.297,hood(z)-.082]],.007,BLACK,4)
            m.pipe([(s*.83,.907,.699),(s*.96,1.028,.747),(s*1.016,1.042,.719)],.025,BLACK)
            m.stock((s*.997,1.081,.736),(.214,.122,.172),DISTRICT,.05)
            m.stock((s*.997,1.082,.648),(.173,.083,.015),PANE,.006)
            m.pipe([(s*.578,1.471,-1.6),(s*.578,1.589,-1.335),(s*.578,1.59,.04),(s*.578,1.48,.227)],.023,DARK)
            m.beam((-.686,1.613,-.71+s*.53),(.686,1.613,-.71+s*.53),.049,.039,ZINC,.01)
            m.beam((s*.621,.91,1.075),(s*.133,1.079,.877),.021,.017,BLACK)
            m.pipe([(s*.576,hood(u)+.019,u) for u in [1.126,1.43,1.75,2.023]],.008,DARK)
        for end in [-1,1]:
            front = end>0
            z = 2.139 if front else -2.13
            w,h = shoulder(z),hood(z)
            last = None
            for u in [0,.541,.898,1.]:
                row = [(s*w*u,v,z+end*(.043*(1-u*u)+d)) for v,d in
                       [(.237,-.02),(.396,.008),(.51,-.011),(h-.069,.004),(h+.028*(1-u*u),0)]]
                if last: strip(last,row,Z*end,[DISTRICT,BLACK,DISTRICT,DISTRICT])
                last = row
            m.stock((s*.61,.573 if front else .686,z+end*.034),(.407,.197 if front else .32,.094),BLACK,.029)
            m.stock((s*.648,.583 if front else .684,z+end*.087),(.344,.141 if front else .277,.052),crystal if front else red,.022)
            m.stock((s*.782,.573 if front else .746,z+end*.118),(.071,.123 if front else .064,.025),SIGNAL,.007)
            if m.pc and front:
                for x in [.536,.667]:
                    m.turn((s*x,.586,z+.112),[(0,.064),(.013,.062),(.019,.051)],ZINC,18,Z)
                    m.turn((s*x,.586,z+.132),[(0,.049),(.013,.037)],crystal,18,Z)
        if not m.far:
            m.turn((s*.515,.313,2.191),[(0,.057),(.026,.049)],crystal,12,Z)
    for end in [-1,1]:
        m.stock((0,.347,2.171*end),(1.687,.164,.132),DARK,.049)
        m.stock((0,.367 if end>0 else .58,2.248*end),(.466,.105,.027),crystal,.009)
    m.stock((0,.573,2.192),(.794,.228,.06),BLACK,.017)
    for j in range(m.steps(5,8,2)):
        m.stock((0,.487+j*.172/(m.steps(5,8,2)-1),2.229),(.76,.011,.021),ZINC)
    if not m.far:
        m.pipe([(.468,.965,-2.079),(.09,1.103,-2.018),(-.271,1.224,-1.934)],.012,BLACK)
        m.turn((-.511,.199,-2.11),[(-.161,.041),(.182,.041)],DARK,12,Z)
        m.stock((0,1.554,-.67),(1.035,.039,1.476),FROST,.018)
    return m
