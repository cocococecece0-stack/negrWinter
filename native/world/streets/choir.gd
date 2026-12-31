extends RefCounted
## All coordinates are local to the owning nave, bridge or tower. No new
## lights, ticking nodes or collision across the 38 m workshop approach.
const M=preload("res://native/noctis_masonry.gd")
const Plan=preload("res://native/horizon/parcel.gd")
const COPPER=Color("50675f")
const GUNMETAL=Color("393d46")
const UMBER=Color("855d3d")

# Build the shoulder from the surveyed top, not an average 4-storey ledge.
# Chutes run down the outside rear corner, inside the existing flying ribs.
static func aisles(m:M,court:int):
	for side:int in [-1,1]:
		for bay in 4:
			var pier:=Plan.pier(court,side,bay)
			var crest:=pier.base+Vector3.UP*pier.extent.y
			m.pose=Transform3D(Basis(Vector3.UP,-side*PI*.5),crest)
			m.taper(Vector3.DOWN*.29,.57,1.83,2.11,M.ASHLAR,M.STONE,8)
			if court==0:
				# Squat slate caps and pairs of swept rain spouts.
				m.taper(Vector3.UP*.28,1.51,2.16,.62,M.SLATE,M.ROOF,8)
				m.taper(Vector3.UP*1.79,.33,.62,.57,COPPER,M.METAL,8)
				for hand:float in [-1.,1.]:
					var p:=Vector3(hand*1.16,-.16,1.13)
					m.beam(p,p+Vector3(.25*hand,-.35,1.34),.26,.29,UMBER)
					m.beam(p-Vector3.UP*1.31,p+Vector3(.21*hand,-.4,1.01),.24,.21,M.SLATE,M.STONE)
			elif court==1:
				# Bell founders' open drying cages, with raked louvres
				# instead of a second copy of the market timepiece.
				var h:=3.2+1.43*(bay%2)
				for x:float in [-.84,.84]:
					for z:float in [-.84,.84]:
						m.taper(Vector3(x,.21,z),h,.27,.15,M.BASALT,M.STONE,6)
				m.fine_detail=true
				for j in 5:
					m.box(Vector3(0,.64+j*(h-.91)*.25,.87),Vector3(1.67,.12,.67),COPPER,M.METAL,Basis(Vector3.RIGHT,.65))
				m.fine_detail=false
				m.taper(Vector3.UP*(h+.17),.3,1.61,1.84,UMBER,M.METAL,8)
				m.taper(Vector3.UP*(h+.47),2.41,1.91,.19,M.BASALT,M.ROOF,8)
			else:
				# Keep the two missing spans open on the rift. Even a
				# truncated stringer ends on a pier, never in the void.
				var cut:=bay==int(side>0) or bay==int(side>0)+1
				for x:float in [-.88,.88]:
					var h:=.72 if cut else 2.25+.65*x*side
					m.taper(Vector3(x,.24,0),h,.82,.49,M.BASALT,M.STONE,5)
					m.taper(Vector3(x,h+.24,0),.48 if cut else 3.45,.61,.11,COPPER,M.ROOF,5)
			m.fine_detail=true
			var shoe:=Vector3(1.27,.34-pier.extent.y,-1.62)
			m.taper(shoe,pier.extent.y-.45,.092,.093,COPPER,M.METAL,6)
			m.beam(shoe,shoe+Vector3(0,-.34,-.52),.17,.17,GUNMETAL)
			for j in ceili(pier.extent.y/3.):
				var p:=shoe+Vector3.UP*(j*3.+.36)
				m.beam(p-Vector3.BACK*.08,p+Vector3.BACK*.27,.226,.117,UMBER)
			m.fine_detail=false
	m.pose=Transform3D.IDENTITY

# Bridge stringers already have a circular intrados. Cross tie opposite
# haunches at the same sampled stations without introducing a lower floor.
static func underside(m:M,side:int):
	for j in range(-6,7,2):
		var z:=j*37./14.
		var depth:=1.04+8.*(1.-sqrt(1.-j*j/49.))
		var p:=Vector3(-2.48,-depth,z)
		var q:=Vector3(2.48,-depth,z)
		m.beam(p,q,.32,.36,M.SLATE,M.STONE)
		for foot:Vector3 in [p,q]:
			m.beam(foot,Vector3(0,-depth-.91,z),.21,.22,COPPER if side==1 else UMBER)
		m.fine_detail=true
		m.taper(Vector3(0,-depth-1.46,z),1.57,.094,.35,UMBER,M.METAL,6)
		m.fine_detail=false

# Five splayed abat-sons per face on the sloping collar of the upper
# lantern. The z return follows the actual tower from 7 to 12 m radius.
static func soundboard(m:M,far:bool):
	for q in 4:
		m.pose=Transform3D(Basis(Vector3.UP,q*PI*.5),Vector3.ZERO)
		for i in range(-2,3):
			var foot:=Vector3(2.23*i,54.25,7.17)
			var crown:=Vector3(3.89*i,62.76,11.98)
			m.beam(foot,crown,.43,.71,COPPER)
			if absi(i)==2: m.beam(crown,Vector3(0,62.76,11.98),.38,.53,GUNMETAL)
			if far: continue
			m.fine_detail=true
			for j in 6:
				var p:=foot.lerp(crown,(j+.5)/6.)
				m.box(p+Vector3.BACK*.33,Vector3(1.81+.26*j,.13,.85),UMBER if j==0 else GUNMETAL,M.METAL,Basis(Vector3.RIGHT,.45))
			m.fine_detail=false
	m.pose=Transform3D.IDENTITY
