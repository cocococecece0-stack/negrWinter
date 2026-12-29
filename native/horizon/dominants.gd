extends RefCounted
## Profiles surveyed from morozov_landmarks, including each structure's
## mounting offset. No signs, lamps, small details or collision on this tier.
const Kit = preload("res://native/architecture_mesh.gd")
const INK = Color("304353")
const STEEL = Color("637987")
const IVORY = Color("d6cbb0")
const RED = Color("9b3b2b")
const BLUE = Color("3e637b")
const GOLD = Color("ba8750")
const ICE = Color("deeaf1")

static func relay(id: int) -> ArrayMesh:
	var m := Kit.new()
	match id:
		0,1,4:
			var market := id==0
			var garden := id==4
			var y := 9.78 if garden else 6.
			var span := 25.8 if garden else 29.8
			var count := 8 if garden else 6
			m.pose.origin = Vector3(21.5,0.,9. if market else (12. if garden else 9.95))
			for j in count:
				m.box(Vector3((j-(count-1)*.5)*(3. if garden else 5.),y*.5,0),Vector3(.58,y,.58),IVORY)
			m.box(Vector3(0,y,0),Vector3(span,.59,5.1),ICE,Kit.SNOW)
			if garden:
				m.box(Vector3(0,y-.5,0),Vector3(span,.97,4.8),BLUE,Kit.GLASS)
				m.taper(Vector3.UP*y,3.48,3.85,.52,BLUE,Kit.GLASS,8)
			elif not market:
				m.box(Vector3(0,y+1.6,0),Vector3(6.35,3.51,4.6),RED)
				m.box(Vector3(0,y+3.42,0),Vector3(6.7,.23,4.83),ICE,Kit.SNOW)
		2,6:
			for j in 3:
				var h := 36.+j*4.
				m.pose.origin = Vector3(15.+9.*j,0,12)
				for s in 3:
					var tint := (RED if s==1 else IVORY) if id==6 else (RED if s<2 else INK)
					m.taper(Vector3.UP*h*s/3.,h/3.,1.96-.288*s,1.672-.288*s,tint,Kit.PAINT,6)
				for level: float in [.39,.78]:
					m.taper(Vector3.UP*level*h,.35,2.27,2.27,STEEL,Kit.METAL,6)
				m.taper(Vector3.UP*h,.41,1.27,1.28,INK,Kit.METAL,6)
			m.box(Vector3(-9,6.12,0),Vector3(18.,.72,1.35),STEEL,Kit.OXIDE)
		3:
			for side: float in [-1.,1.]:
				m.pose = Transform3D(Basis(Vector3.UP,side*.083),Vector3(18.*side,0,-12))
				for s: float in [-1.,1.]:
					m.beam(Vector3(1.68*s,0,0),Vector3(.76*s,24.,0),.71,.85,GOLD)
				m.box(Vector3(0,24.44,-1.7),Vector3(2.47,2.26,3.8),BLUE,Kit.GLASS)
				m.box(Vector3(0,24.28,8.),Vector3(2.3,3.1,3.72),INK)
				m.box(Vector3(0,25.75,-6.51),Vector3(1.91,.5,32.),GOLD,Kit.PAINT)
				m.box(Vector3(0,27.74,-6.51),Vector3(.36,.41,32.),GOLD)
				for j in 6:
					var parity := -1. if j&1 else 1.
					m.beam(Vector3(0,26.75-parity,9.49-j*5.33),Vector3(0,26.75+parity,9.49-(j+1)*5.33),.32,.46,GOLD)
				m.box(Vector3(0,19.88,-19.),Vector3(.25,12.,.25),INK,Kit.METAL)
				m.box(Vector3(0,13.97,-19.),Vector3(3.25,.53,1.95),RED,Kit.PAINT)
		5:
			m.pose.origin = Vector3(12,0,12)
			m.taper(Vector3.ZERO,6.25,3.72,3.91,BLUE,Kit.GLASS,8)
			m.taper(Vector3.UP*6.25,36.,2.03,1.32,STEEL,Kit.METAL,6)
			m.taper(Vector3.UP*42.,1.86,1.68,5.89,RED,Kit.PAINT)
			m.taper(Vector3.UP*43.86,2.52,5.35,5.76,BLUE,Kit.GLASS)
			m.taper(Vector3.UP*46.38,.84,6.03,5.95,RED,Kit.PAINT)
			m.taper(Vector3.UP*47.22,.78,5.95,1.13,ICE,Kit.SNOW)
			m.taper(Vector3.UP*48.,15.96,1.14,.17,RED,Kit.PAINT,5)
			for j in 2: m.taper(Vector3.UP*(49.+j*4.),.38,3.12-j*.78,3.12-j*.78,STEEL,Kit.METAL,6)
			m.box(Vector3.UP*64.,Vector3(.46,.5,.46),RED,Kit.LIGHT)
		7:
			m.pose.origin = Vector3(23,0,21)
			m.taper(Vector3.ZERO,20.49,2.82,1.92,IVORY,Kit.STONE)
			m.taper(Vector3.UP*20.49,2.26,1.92,5.44,INK,Kit.METAL)
			m.taper(Vector3.UP*22.75,3.28,4.39,5.48,BLUE,Kit.GLASS)
			m.taper(Vector3.UP*26.03,.76,5.79,5.84,IVORY,Kit.STONE)
			m.taper(Vector3.UP*26.79,.15,5.84,.32,ICE,Kit.SNOW)
			m.box(Vector3.UP*28.5,Vector3(.45,3.21,.45),STEEL,Kit.METAL)
			m.box(Vector3.UP*30.,Vector3(6.4,.49,.48),RED,Kit.PAINT)
	return m.bake()

# Non-occupiable crowns sit on the street corners of the lower terraces.
# Keep the centre clear for the existing plant rooms and the four Summits.
static func parapet(zone: int) -> ArrayMesh:
	var m := Kit.new()
	match zone:
		0: # fluted stepped corner, staggered bronze shoulders
			for j in 3:
				var height := 4.52-1.26*j
				var offset := 7.91-1.12*j
				m.box(Vector3(offset,.5*height-.25,7.87),Vector3(1.11,height,.54),GOLD if j==0 else STEEL,Kit.METAL)
				if j>0: m.box(Vector3(7.87,.5*height-.25,offset),Vector3(.54,height,1.11),STEEL,Kit.METAL)
		1: # paired terracotta chimney pots on a projecting masonry breast
			m.box(Vector3(6.7,1.,7.17),Vector3(2.65,2.22,1.5),RED)
			m.box(Vector3(6.7,2.14,7.17),Vector3(2.94,.35,1.85),IVORY)
			for x: float in [6.,7.4]: m.taper(Vector3(x,2.25,7.17),1.03,.49,.38,INK,Kit.OXIDE,5)
		2: # sloped screens over terrace planting
			for x: float in [-5.,4.4]:
				m.box(Vector3(x,1.15,7.61),Vector3(.31,2.54,.34),IVORY,Kit.METAL)
			m.box(Vector3(-.3,2.41,7.25),Vector3(10.5,.26,1.89),Color("53766c"),Kit.METAL,Basis(Vector3.RIGHT,.23))
		3: # triangular folded sun baffle
			m.beam(Vector3(-7.86,0,7.8),Vector3(7.85,4.64,7.8),.47,.51,IVORY)
			m.box(Vector3(7.85,2.19,7.8),Vector3(.49,4.99,.54),STEEL,Kit.METAL)
			m.beam(Vector3(7.85,4.65,7.8),Vector3(7.85,0,-2.6),.48,.58,IVORY)
	return m.bake()
