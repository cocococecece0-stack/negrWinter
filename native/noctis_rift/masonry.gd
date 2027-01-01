extends RefCounted
## All seats in metres from Noctis.HUB. The moving spans are NOT part of
## this mesh. Their parent still owns the visual and physical switch.
const M=preload("res://native/noctis_masonry.gd")
const Arc=preload("res://native/noctis_architecture.gd")
const Plan=preload("res://native/horizon/parcel.gd")
const B=Vector3(150,0,21.5)
const DARK=Color("36373f")
const OPUS=Color("625f63")
const TILE=Color("43505b")
const COPPER=Color("527269")

# Octagonal arrises rather than coincident stacked boxes. Open top:
# this wall always meets the existing collision deck or the next course.
static func course(m:M,p:Vector3,w:float,d:float,height:float,batter:float,c:Color,cut:=1.5):
	var corners:=[Vector2(w-cut,d),Vector2(-w+cut,d),Vector2(-w,d-cut),
		Vector2(-w,-d+cut),Vector2(-w+cut,-d),Vector2(w-cut,-d),Vector2(w,-d+cut),Vector2(w,d-cut)]
	for j in 8:
		var a:Vector2=corners[j]
		var b:Vector2=corners[(j+1)%8]
		var u:=Vector3(a.x,0,a.y)
		var v:=Vector3(b.x,0,b.y)
		m.face(p+v+v.sign()*batter,p+u+u.sign()*batter,p+u+Vector3.UP*height,p+v+Vector3.UP*height,c if j%2==0 else c.lerp(M.ASHLAR,.23),M.STONE)

static func plinth(m:M,p:Vector3,w:float,d:float,foot:float):
	var q:=p-Vector3.UP*2.04
	course(m,q-Vector3.UP*foot,w-.92,d-.92,foot-1.3,2.65,DARK)
	course(m,q-Vector3.UP*1.32,w-.23,d-.23,.91,-.8,OPUS)
	course(m,q-Vector3.UP*.42,w-.22,d-.22,.43,0.,M.ASHLAR)
	# The narrow gap between a coursed wall and the slab is real undercut.
	# Only the spandrels and the weathering run out beyond the face.
	m.fine_detail=true
	for side in [-1,1]:
		var n:=maxi(2,roundi((w-2.)/5.))
		var span:=(w-2.)/n
		for j in n:
			var start:=q+Vector3((2*j+1-n)*span,-6.45,side*(d-.87))
			m.box(start+Vector3(0,1.91,.13*side),Vector3(1.05,4.4,.86),OPUS)
			m.box(start+Vector3(0,3.91,.19*side),Vector3(1.62,.36,1.06),M.ASHLAR)
			m.beam(start+Vector3(0,-2.5,side*1.3),start+Vector3(0,2.6,0),1.38,1.28,DARK,M.STONE)
			for s in [-1,1]:
				m.beam(start+Vector3(0,2.4,.19*side),start+Vector3(1.76*s,5.24,.27*side),.63,.77,OPUS,M.STONE)
	m.fine_detail=false

static func vault(m:M,at:Vector3,half:float,rise:float,width:float):
	# Build across a permanent gap in local Z. The crown enters the
	# underside of the existing slab without breaking its upper surface.
	var old:=m.pose
	m.pose=Transform3D(Basis(Vector3.UP,PI*.5),at)
	Arc._rib(m,Vector3(0,-rise-.77,0),half,rise,.96,width,OPUS,M.STONE,7)
	for sign_x in [-1.,1.]:
		for i in 1 if half<10. else 4:
			var x:float=(i+1)*half/(2. if half<10. else 5.)*sign_x
			var dx:=maxf(.35*half,(rise*rise-half*half)/(2.*half))
			var h:=rise*(1.-sqrt(1.-absf(x)*(absf(x)+2.*dx)/(half*(half+2.*dx))))
			m.box(Vector3(x,-.78-h*.5,0),Vector3(.75,h+.2,width*.8),DARK)
	m.pose=old

# A pointed service light belongs to the outside face. The short return
# and mullion replace the full leaded-window kit on these inaccessible walls.
static func splay(m:M,base:Vector3,w:float,h:float,tint:Color):
	var lip:=Vector3.BACK*.26
	var x:=Vector3.RIGHT*w*.5
	var y:=Vector3.UP*(h-w*.66)
	var tip:=base+Vector3.UP*h
	m.face(base-x,base+x,base+x+y,base-x+y,tint,M.GLASS)
	m.face(base-x+y,base+x+y,tip+x*.03,tip-x*.03,tint,M.GLASS)
	for side:int in [-1,1]:
		var a:=base+x*side
		var b:=a+y
		var d:=x*.17*side
		if side<0: m.face(a,b,b+lip,a+lip,M.BASALT,M.STONE)
		else: m.face(b,a,a+lip,b+lip,M.BASALT,M.STONE)
		m.strip(a+lip,b+lip,d.length(),Vector3.BACK,M.ASHLAR,M.STONE)
		m.strip(b+lip,tip+lip,d.length(),Vector3.BACK,M.ASHLAR,M.STONE)
	m.strip(base+lip,tip+lip,.115,Vector3.BACK,M.IRON)
	m.strip(base-x*1.3+lip,base+x*1.3+lip,.23,Vector3.BACK,M.BONE,M.STONE)

static func terrace()->ArrayMesh:
	var m:=M.new()
	m.lod_error=.19
	for i in 3:
		var p:=Vector3.RIGHT*(100.*i)
		plinth(m,p+Vector3(0,0,23),19.,23.,28.)
		plinth(m,p+Vector3(0,0,80),28.,20.,52.)
		plinth(m,p+Vector3(0,0,-31),9.,8.,16.)
		vault(m,p+Vector3(9,-.69,53),8.,4.7,5.)
		for s in [-1,1]:
			# Each lateral stair ends in a newel house. Six in total; the
			# west entrance at z=20 and the lift approach stay open.
			var stair:=p+Vector3(32.*s,0,21.5+17.*s)
			var y:=26.+i*3.+(5. if s>0 else 0.)
			m.taper(stair+Vector3.DOWN*56.,55.,6.85,4.78,DARK)
			m.taper(stair-Vector3.UP,y+1.,4.78,4.22,OPUS)
			m.taper(stair+Vector3.UP*y,.84,4.23,4.93,M.ASHLAR)
			m.taper(stair+Vector3.UP*(y+.84),6.6+2.4*i,4.93,.025,TILE,M.ROOF)
			for z in [5.,16.,27.,38.]:
				var root:=p+Vector3(21.*s,-1.32,z)
				m.taper(root+Vector3.DOWN*26.,26.2,3.12,2.13,DARK,M.STONE,6)
			var rear:=p+Vector3(s*6.7,-11,-43)
			m.taper(rear-Vector3.UP*23.,23.01,4.72,3.61,OPUS)
			m.fine_detail=true
			for j in 4:
				m.pose=Transform3D(Basis(Vector3.UP,j*PI*.5),stair)
				m.box(Vector3(0,y-1.42,4.12),Vector3(3.5,.41,.58),M.ASHLAR)
				splay(m,Vector3(0,y-6.4,4.08),1.91,4.6,M.PANES[i].darkened(.28))
			m.pose=Transform3D.IDENTITY
			m.fine_detail=false
	# A single belfry precinct with a deep apse under each upper hall.
	plinth(m,B,13.,13.,22.)
	for side in [-1,1]:
		var p:=B+Vector3(0,0,64*side)
		# Keep 3 m free between the drum and the market crossing at z=70.
		course(m,p-Vector3.UP*63.,10.6,9.35,75.,1.76,DARK,3.5)
		course(m,p+Vector3.UP*12.,11.58,10.12,12.,-1.,OPUS,3.5)
		course(m,p+Vector3.UP*24.,13.78,13.78,5.96,-2.32,M.SLATE,3.5)
		for s in [-1,1]:
			for v in [-1,1]:
				var shaft:=p+Vector3(9.3*s,0,8.*v)
				m.taper(shaft+Vector3.DOWN*60.,85.,3.74,1.87,OPUS,M.STONE,6)
				m.taper(shaft+Vector3.UP*25.,5.,1.87,3.71,M.ASHLAR,M.STONE,6)
		vault(m,B+Vector3(0,31.47,32.5*side),22.3,17.1,3.87)
		m.fine_detail=true
		for q in 4:
			m.pose=Transform3D(Basis(Vector3.UP,q*PI*.5),p)
			var r:=10.55 if q%2 else 9.3
			for h in [3.,11.64,22.86]:
				m.box(Vector3(0,h,r+(.91 if h>20 else .18)),Vector3(16.4,.51,.66),M.ASHLAR)
			# Follow the slight flare of the drum; keep the entire reveal
			# 4 cm ahead of the ashlar plane even at its upper end.
			m.pose=m.pose*Transform3D(Basis(Vector3.RIGHT,atan(1./12.)),Vector3(0,12.,r+(.07 if q%2 else -.14)))
			for x in [-4.,0.,4.]:
				splay(m,Vector3(x,1.12,0),2.85,8.91,TILE)
		m.pose=Transform3D.IDENTITY
		m.fine_detail=false
	return m.bake()

# Tops for the approach chart. Share positions, heights and roof typology
# with production. There is no cross-court or seal bridge in this proxy.
static func city_shell()->ArrayMesh:
	var m:=M.new()
	for i in 3:
		var p:=Vector3.RIGHT*100.*i
		m.pose=Transform3D(Basis.IDENTITY,p)
		Arc.ridge(m,i)
		m.box(Vector3(0,-1.1,23),Vector3(38,2,46),OPUS)
		m.box(Vector3(0,-1.1,80),Vector3(56,2,40),OPUS)
		m.box(Vector3(0,-1.1,-31),Vector3(18,2,16),OPUS)
		m.box(Vector3(9,-.55,53),Vector3(6,.9,14),M.SLATE)
		m.box(Vector3(0,4,89),Vector3(24,8,18),OPUS)
		m.taper(Vector3(0,8,89),6.,18.,6.,TILE,M.ROOF,4)
		for s in [-1,1]:
			for j in 4:
				var lot:=Plan.pier(i,s,j)
				m.taper(lot.base,lot.extent.y,2.47,2.09,OPUS,M.STONE,6)
				m.taper(lot.base+Vector3.UP*lot.extent.y,7.9,2.76,.06,TILE,M.ROOF,6)
			var pylon:=Vector3(6.7*s,0,-43)
			var h:=16.+4.*i+(7. if i==2 and s>0 else 0.)
			m.taper(pylon-Vector3.UP*11,h+11.,3.7,3.5,OPUS,M.STONE,4)
			m.taper(pylon+Vector3.UP*h,9.+2.*i,4.,.03,TILE,M.ROOF,6)
	return m.bake()

static func tower_shell()->ArrayMesh:
	var m:=M.new()
	m.box(B+Vector3.UP*22.,Vector3(26,45,26),OPUS)
	m.box(B+Vector3(-22,-.55,0),Vector3(18,.9,5),M.SLATE)
	m.taper(B+Vector3.UP*44.,10.,19.8,9.9,TILE,M.ROOF,4)
	m.taper(B+Vector3.UP*54.,9.,9.9,17.,OPUS,M.STONE,4)
	m.box(B+Vector3.UP*63.,Vector3(26,2,26),M.SLATE)
	for s in [-1,1]:
		for t in [-1,1]:
			var foot:=B+Vector3(s*11.85,0,t*11.85)
			m.taper(foot,44.5,3.14,1.92,OPUS,M.STONE,6)
			m.taper(foot+Vector3.UP*44.5,16.4,2.53,.03,TILE,M.ROOF,6)
		var p:=B+Vector3(0,32,s*64)
		m.box(p+Vector3.UP*5.5,Vector3(28,15.2,28),OPUS)
		m.box(p+Vector3(0,-.5,-32.5*s),Vector3(5,.8,37),M.SLATE)
		if s<0:
			m.taper(p+Vector3.UP*13.,11.,20.5,.1,TILE,M.ROOF,4)
		else:
			m.taper(p+Vector3.UP*13.,8.,14.,10.,COPPER,M.METAL)
			m.taper(p+Vector3.UP*21.,4.,10.,1.,COPPER,M.METAL)
	return m.bake()
