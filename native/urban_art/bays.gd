extends RefCounted
## Opaque projecting stair bays, loading towers and winter gardens. One
## account per building, reused by the overview, streets and distance cut.
const K=preload("res://native/architecture_mesh.gd")
const P=preload("res://native/horizon/parcel.gd")
const BRICK=12
const WIND=Color("638794")
const DARK=Color("364854")
const ICE=Color("d5e1e4")
const BRASS=Color("b59362")
const MARL=Color("c1b79e")
const OXIDE=Color("904d38")
const TIMBER=Color("623e32")
const JADE=Color("395b57")
const TONE=[ICE,OXIDE,DARK,Color("567685"),MARL,WIND,Color("878075"),ICE,BRASS,
	Color("aa6e54"),JADE,WIND,OXIDE,JADE,DARK]

# A street run follows the same section for 2–5 blocks. The service face
# points out of the block, above the ground floor, clear of all entrances.
static func bay(key:Vector2i,corner:int,kind:int,at:Vector3,size:Vector3) -> Array:
	if kind>P.Use.ARCADE or size.y<8.9: return []
	var a:=P.district(key)
	if a>9 or key==P.CENTERS[a]: return []
	if a==0 and key.x==0 and key.y in [0,1]: return []
	if a==8 and key in P.Business.ANCHORS: return []
	var section:=a
	if a==8: section+=P.zone(key)
	if a==9: section=12+preload("bund.gd").zone(key.y)
	var block:=hash(Vector3i(floori(key.x*.25),floori(key.y*.33),section))
	var side:=(key.x+key.y*3+(block>>4))&3
	var offset:=(corner-side)&3
	if offset>int((block&7)>1) and not (a==9 and offset==2): return []
	var east:=(block&16)!=0
	var bearing:=Vector3(signf(at.x-key.x*100),0,0) if east else Vector3(0,0,signf(at.z-key.y*100))
	var axis:=Basis(Vector3.UP,atan2(bearing.x,bearing.z))
	var span:=size.z if east else size.x
	var depth:=size.x if east else size.z
	var width:float=minf(span*.56,[5.8,4.2,5.3,6.8,8.2,4.4,3.6,7.7,5.6,4.5,7.1,5.,6.,5.5,4.3][section])
	var dist:=1.38 if a in [0,1,8] else 1.68
	var bottom:=6.24 if a>=8 else 4.49
	var lift:float=[2.6,2.85,6.8,4.1,3.75,8.9,10.5,3.8,11.6,2.8,4.25,13.5,4.85,3.68,6.6][section]
	var h:=size.y+lift*(.68+.16*((block>>2)&3))-bottom
	var seat:=at+bearing*(depth*.5-.14)+axis.x*(span*.19*(1 if offset==0 else -1))+Vector3.UP*bottom
	return [section,Transform3D(axis.scaled_local(Vector3(width/6.,h/15.,dist/1.6)),seat)]

# Clipped corners return onto the original wall. Positive Z faces outward.
static func course(m:K,bottom:float,top:float,w:float,depth:float,cut:float,tone:Color,finish:int):
	var pts:=[Vector3(-w,0,0),Vector3(-w,0,depth-cut),Vector3(-w+cut,0,depth),
		Vector3(w-cut,0,depth),Vector3(w,0,depth-cut),Vector3(w,0,0)]
	var a:=Vector3.UP*bottom
	var b:=Vector3.UP*top
	for i in 6:
		m.face(pts[i-1]+a,pts[i]+a,pts[i]+b,pts[i-1]+b,tone,finish)
	for j in [1,3]:
		m.face(pts[0]+b,pts[j]+b,pts[j+1]+b,pts[j+2]+b,tone,finish)
		m.face(pts[0]+a,pts[j+2]+a,pts[j+1]+a,pts[j]+a,tone,finish)

static func mesh(section:int) -> ArrayMesh:
	var m:=K.new()
	m.lod_error=.135
	var tint:Color=TONE[section]
	var factory:=section in [2,3,6,7,14]
	var merchant:=section in [1,9,12,13]
	var fins:=section in [5,8,11]
	var cut:=.73 if fins else .31
	var skin:=BRICK if section in [1,9] else (K.ASH if section in [12,13] else K.METAL)
	var edge:=ICE if section<8 else BRASS if section<12 else JADE
	course(m,0,.34,3.09,1.67,cut,DARK,K.METAL)
	course(m,.34,12.9,3.,1.51,cut,DARK if factory else WIND,K.PAINT if factory else K.GLASS)
	for sign_x in [-1.,1.]:
		m.jamb(Vector3((2.85-cut)*sign_x,6.7,1.53),Vector3(.34,12.86,.34),tint,skin)
	if factory:
		# Riveted transfer house with a tapered hood and inclined outside braces.
		course(m,12.82,14.45,3.21,1.81,.18,tint,K.PAINT)
		course(m,14.45,15.,2.85,1.52,.36,edge,K.METAL)
		m.fine_detail=true
		for j in 4:
			var s:=1. if j%2==0 else -1.
			m.beam(Vector3(-2.42*s,.5+j*3.,1.6),Vector3(2.42*s,3.5+j*3.,1.6),.14,.12,tint)
		for j in 5: m.jamb(Vector3(0,13.08+j*.27,1.85),Vector3(4.7,.11,.18),DARK,K.METAL)
	elif merchant:
		# Tiled hoods and progressively narrower upper rooms.
		course(m,12.85,14.54,2.77,1.59,.14,tint,skin)
		var decks:=[13.,14.54] if section>=12 else [14.54]
		for y:float in decks:
			course(m,y,y+.19,3.52,2.,.2,edge,K.TILE)
			for s in [-1.,1.]:
				m.beam(Vector3(s*2.69,y+.14,1.89),Vector3(s*3.84,y+.44,1.86),.21,.19,BRASS)
		m.fine_detail=true
		for j in 4: course(m,2.37+j*3.12,2.59+j*3.12,3.12,1.76,.32,tint,skin)
		for x in [-1.,1.]: m.jamb(Vector3(x,6.5,1.55),Vector3(.15,12.3,.22),TIMBER,K.ASH)
	elif fins:
		course(m,12.87,14.35,2.39,1.36,.44,DARK,K.METAL)
		course(m,14.35,15.,1.64,1.14,.25,tint,skin)
		for j in range(-2,3):
			var h:=14.9-absf(j)*.93
			m.box(Vector3(j*.82,h*.5,1.47),Vector3(.19,h,.52),tint,skin)
		m.fine_detail=true
		for j in 6: m.jamb(Vector3(0,1.+j*2.22,1.54),Vector3(4.66,.09,.13),edge,K.METAL)
	else:
		course(m,12.84,14.77,3.,1.51,.35,tint,K.STONE)
		course(m,14.77,15.,3.23,1.8,.33,edge,K.SNOW if section<8 else K.METAL)
		for j in 3: course(m,3.28+j*3.2,3.71+j*3.2,3.12,1.74,.32,tint,K.STONE)
		m.fine_detail=true
		for j in [-1.,0.,1.]: m.jamb(Vector3(j*1.3,6.66,1.54),Vector3(.15,12.5,.19),DARK)
	for x in [-1.95,1.95]: m.beam(Vector3(x,-.89,0),Vector3(x,.03,1.34),.24,.21,DARK)
	return m.bake()
