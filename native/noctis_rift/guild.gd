extends RefCounted
## In the local frame of Market._roof. The two workshop walls stand at
## x=+/-12. There is a door on the north, with no bays across its reveal.
const M=preload("res://native/noctis_masonry.gd")
const COPPER=Color("54695d")
const LEAD=Color("313437")
const OAK=Color("704b37")
const WINDOWS=[Color("94623f"),Color("57707a"),Color("76534a")]

# Ashlar splay around a recess. Each frame has an actual sill, lintel,
# side returns and a shadow gap. Use the existing opaque trim sheet.
static func bay(m:M,at:Vector3,guild:int,index:int):
	var width:=1.36 if guild==0 else 1.18
	var height:=3.84 if guild!=2 else 3.22
	var lip:=at+Vector3(0,0,.143)
	m.box(lip,Vector3(2.*width+.68,.36,.48),M.ASHLAR)
	m.box(lip-Vector3.UP*.29,Vector3(2.*width+.22,.23,.3),M.SLATE)
	var head:=lip+Vector3.UP*height
	m.box(head,Vector3(2.*width+.51,.41,.45),M.ASHLAR)
	var shutter:=index==guild
	for side:int in [-1,1]:
		var heel:=lip+Vector3.RIGHT*side*(width+.09)
		m.box(heel+Vector3.UP*height*.5,Vector3(.24,height,.33),M.SLATE)
		m.box(heel+Vector3(0,height-.43,.04),Vector3(.39,.39,.42),M.BONE)
		m.beam(heel+Vector3.UP*(height+.2),head+Vector3(0,1.+guild*.16,.03),.21,.38,COPPER,M.METAL)
		var pane:=at+Vector3(side*width*.49,.21,.025)
		m.panel(pane+Vector3.UP*(height-.49)*.5,width*.92,height-.49,WINDOWS[(index+guild)%3],M.GLASS)
		if shutter and side==1:
			for j in 5:
				m.box(pane+Vector3(width*(j-2)*.18,(height-.49)*.5,.078),Vector3(width*.173,height-.52,.094),OAK,M.ASH)
			for h in [.52,height-1.04]:
				m.box(pane+Vector3(0,h,.144),Vector3(width*.88,.088,.044),LEAD,M.METAL)
		else:
			for j in range(1,5):
				m.box(pane+Vector3(0,(height-.49)*.2*j,.082),Vector3(width,.062,.114),LEAD,M.METAL)
	m.box(lip+Vector3.UP*height*.5,Vector3(.147,height,.22),M.ASHLAR)

static func returns(m:M,guild:int,far:bool):
	var saved:=m.pose
	for side:int in [-1,1]:
		m.pose=saved*Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3(12.012*side,0,-10.))
		# z 82/90 are existing pier centres. Clear both 1.13 m shoes.
		m.box(Vector3(0,7.61,.128),Vector3(18.,.38,.56),M.SLATE)
		for j in 2:
			var p:=Vector3((j*8.-3.)*side,1.99,0)
			if far: m.panel(p+Vector3.UP*1.85,2.68,3.61,WINDOWS[(guild+j)%3],M.GLASS)
			else: bay(m,p,guild,j)
		# Lead valley, eaves bend, socketed descending copper and outfall.
		m.box(Vector3(0,8.035,1.18),Vector3(22.18,.198,.23),COPPER,M.METAL)
		if not far:
			var p:=Vector3(7.86*side,0,.104)
			var head:=p+Vector3.UP*7.15
			m.beam(p+Vector3.UP*.24,head,.14,.14,COPPER,M.METAL)
			m.beam(head,head+Vector3(0,.9,1.1),.18,.18,COPPER,M.METAL)
			m.beam(p+Vector3.UP*.31,p+Vector3(0,-.014,.31),.18,.18,LEAD,M.METAL)
			for h in [.54,2.68,4.97,6.94]:
				m.box(p+Vector3(0,h,0),Vector3(.32,.092,.251),LEAD,M.METAL)
			for j in 6:
				m.box(p+Vector3((j-2.5)*.085,-.091,.36),Vector3(.06,.024,.37),LEAD,M.METAL)
	m.pose=saved
