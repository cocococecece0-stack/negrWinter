extends RefCounted
## Projecting secondary structure. The 20 x 10 frame is fitted by Sector.make
## between the first uninterrupted storey and the lot's existing cornice.
const K = preload("res://native/architecture_mesh.gd")
const STONE = Color("bcb8ad")
const MORTAR = Color("d7cbb8")
const SLATE = Color("314355")
const TILE = Color("41697a")
const IRON = Color("44515c")
const BRASS = Color("ad7644")
const OXIDE = Color("954b36")
const ICE = Color("d6e0e2")
const JADE = Color("507265")
const WINDOW = Color("354e60")

# Each facet runs from the actual wall, with returned cheeks at both ends.
# No hidden wall across the opening behind the cantilever.
static func folded(m: K, line: Array, low: float, high: float, col: Color, finish: int):
	for i in range(1,line.size()):
		var a := Vector3(line[i-1].x,low,line[i-1].y)
		var b := Vector3(line[i].x,low,line[i].y)
		var u := Vector3.UP*(high-low)
		m.face(a,b,b+u,a+u,col,finish)

static func oriel(m: K, x: float, half: float, depth: float, bands: int, col: Color):
	var left := x-half
	var right := x+half
	var z := 10.+depth
	var section := [Vector2(left,9.97),Vector2(left+.37,z),Vector2(right-.37,z),Vector2(right,9.97)]
	folded(m,section,.07,9.95,WINDOW,K.GLASS)
	for p: Vector2 in [section[1],section[2]]:
		m.jamb(Vector3(p.x,5.,p.y),Vector3(.19,10.,.23),col,K.METAL)
	for j in bands+1:
		var y := j*9.87/bands
		folded(m,[Vector2(left-.09,9.98),Vector2(left+.29,z+.09),Vector2(right-.29,z+.09),Vector2(right+.09,9.98)],y,y+.13,col,K.PAINT)
	for y in [.035,9.97]:
		m.box(Vector3(x,y,10.+depth*.5),Vector3(half*2.,.075,depth+.06),col,K.METAL)

static func winter(area: int, second: bool) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .11
	for side in 2:
		m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		var mirror := second!=(side==0)
		match area:
			0: # Return stairwell versus paired, deep gallery ends.
				if mirror:
					oriel(m,-1.67,1.48,1.13,4,TILE if second else STONE)
				else:
					for x in [-6.66,0.,6.66]:
						m.jamb(Vector3(x,5.,10.57),Vector3(.32,10.,1.25),STONE)
					for y in [2.42,4.94,7.46,9.92]:
						m.jamb(Vector3(-3.33 if second else 3.33,y,10.48),Vector3(6.97,.145,1.06),TILE,K.PAINT)
			1: # Railway warehouse pilasters with a stepped brick attic.
				var span := 3.33 if mirror else 6.66
				for s in [-1.,1.]:
					m.jamb(Vector3(s*span,5.,10.29),Vector3(.59,10.,.76),OXIDE)
					m.beam(Vector3(s*span,9.33,10.61),Vector3(0,10.34,10.61),.32,.32,MORTAR,K.STONE)
				m.box(Vector3(0,9.43,10.27),Vector3(20.27,.33,.83),MORTAR)
				if not mirror: oriel(m,0.,1.61,.81,2,OXIDE)
			2,3,6,7:
				# Transverse truss at the door head. A mill has sawteeth,
				# the jetty a projecting crane rail, heat works paired risers.
				var steel := OXIDE if area in [2,6] else TILE
				var y := 8.16 if mirror else 9.06
				var step := 3.3 if area!=7 else 2.475
				var n := 6 if area!=7 else 8
				m.jamb(Vector3(0,y,10.22),Vector3(19.8,1.51,.53),WINDOW,K.GLASS)
				for t in [-.76,.76]:
					m.box(Vector3(0,y+t,10.52),Vector3(20.17,.18,1.21 if area==3 else .79),steel,K.METAL)
				for j in n:
					var x := -9.9+j*step
					var d := -.7 if j%2 else .7
					m.beam(Vector3(x,y+d,10.68),Vector3(x+step,y-d,10.68),.14,.14,truss_colour(area))
				if area==6:
					for x in [-7.02,-6.28]:
						m.taper(Vector3(x,0,10.65),10.,.3,.3,BRASS,K.OXIDE,6)
				elif second:
					for x in [-6.66,6.66]:
						m.jamb(Vector3(x,4.14,10.5),Vector3(.38,8.28,1.06),IRON,K.METAL)
			4: # Cantilevered lecture hall or recessed glazed library strip.
				if mirror: oriel(m,0.,3.05,1.28,3,STONE)
				else:
					for x in [-7.,-6.4,.0,6.4,7.]:
						m.jamb(Vector3(x,5.,10.5),Vector3(.23,10.,1.03),MORTAR)
					m.box(Vector3(0,7.95,10.57),Vector3(18.87,.51,1.39),JADE,K.PAINT)
			5: # Studio slot, projecting service core, paired acoustic blades.
				oriel(m,-8.23 if mirror else 8.23,1.52,1.18,6 if second else 4,IRON)
				for x in [-.36,.36]:
					m.jamb(Vector3(x,5.,10.46),Vector3(.235,10.,1.14),IRON if second else STONE,K.METAL)
				if mirror:
					m.jamb(Vector3(0,9.71,10.46),Vector3(19.8,.39,1.07),TILE,K.PAINT)
	return m.bake()

static func truss_colour(area: int) -> Color:
	return STONE if area in [3,7] else IRON
