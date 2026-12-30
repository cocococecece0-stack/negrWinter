extends RefCounted
## Supplementary architectural orders in the existing 20 m lot frame.
## No ground occupancy, survey RNG, extra lighting or per-building node.
const K = preload("res://native/architecture_mesh.gd")
const ICE = Color("dce6ea")
const STEEL = Color("49606b")
const STONE = Color("b6ad9a")
const CERAMIC = Color("8e5242")
const GOLD = Color("c59660")
const DARK = Color("2a3748")

static func head(seed: int) -> int:
	# One mast per several service roofs. Keep the same choice on every tier.
	if ((seed>>7)&15)==0: return 0
	return 1+posmod(seed>>11,3)

static func mount(index: int) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .16
	match index:
		0: # A trussed red and zinc transmitter above the existing plinth.
			for i in 3:
				var p := Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))
				m.beam(p*1.63,p*.22+Vector3.UP*6.9,.18,.18,CERAMIC)
				m.fine_detail = true
				m.beam(p*1.61,-p*.52+Vector3.UP*4.1,.12,.12,STONE)
				m.fine_detail = false
			m.taper(Vector3.UP*6.4,3.,.29,.086,STEEL,K.METAL,6)
			m.box(Vector3.UP*9.4,Vector3(.32,.42,.32),Color("ff532c"),K.LIGHT)
		1: # Banks of air handlers with weather hoods and inset intake screens.
			for i in [-1.,1.]:
				var p := Vector3(1.93*i,0,1.07*i)
				m.box(p+Vector3.UP*1.32,Vector3(3.21,2.56,5.61),STEEL,K.METAL)
				m.box(p+Vector3.UP*2.62,Vector3(3.65,.26,6.21),ICE,K.SNOW)
				m.fine_detail = true
				for j in 4: m.jamb(p+Vector3(0,.62+.43*j,2.81),Vector3(2.8,.25,.17),DARK,K.METAL)
				m.fine_detail = false
		2: # Octagonal radome over the switching room.
			m.taper(Vector3.ZERO,1.12,3.19,3.19,STEEL,K.METAL,8)
			m.taper(Vector3.UP*1.12,2.16,2.58,3.14,STONE,K.STONE,8)
			m.taper(Vector3.UP*3.28,2.37,3.14,2.27,ICE,K.SNOW,8)
			m.taper(Vector3.UP*5.65,1.11,2.27,.29,ICE,K.SNOW,8)
		3: # Two offset exhaust flues behind a stair head.
			m.box(Vector3(-.8,1.36,.72),Vector3(5.,2.64,4.07),CERAMIC,K.STONE)
			m.box(Vector3(-.8,2.75,.72),Vector3(5.4,.24,4.52),ICE,K.SNOW)
			for x in [0.,2.74]:
				var y: float = 3.88+x*.84
				m.taper(Vector3(x,0,-2.32),y,.84,.66,STEEL,K.METAL,5)
				m.taper(Vector3(x,y,-2.32),.5,.91,.93,STONE,K.METAL,5)
	return m.bake()

static func order(zone: int) -> ArrayMesh:
	var m := K.new()
	m.lod_error = .093
	for side in 2:
		m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		match zone:
			0,1,4,5:
				# Corner stacks leave a full bay clear at the original service entrance.
				var accent: Color = [STONE,CERAMIC,STEEL,STONE][[0,1,4,5].find(zone)]
				var x := [-8.31,1.67,8.31,1.67][[0,1,4,5].find(zone)] as float
				m.box(Vector3(x,5.,10.29),Vector3(3.08,10.,.65),accent,K.STONE)
				m.jamb(Vector3(x,5.,10.66),Vector3(2.51,9.82,.16),DARK,K.GLASS)
				for edge in [-1.,1.]:
					m.jamb(Vector3(x+edge*1.45,5.,10.74),Vector3(.228,10.,.72),accent)
				var bands := 5 if zone==5 else 3
				for i in bands:
					m.jamb(Vector3(x,(i+.5)*10./bands,10.79),Vector3(2.68,.091,.148),STEEL,K.METAL)
				m.box(Vector3(x,9.955,10.5),Vector3(3.35,.165,1.363),ICE,K.SNOW)
			2,3,6,7:
				# Braced lateral frame and clerestory above the loading level.
				var steel := CERAMIC if zone in [2,6] else STEEL
				m.jamb(Vector3(0,8.56,10.16),Vector3(19.46,1.34,.367),DARK,K.GLASS)
				for x in [-8.7,0.,8.7]:
					m.jamb(Vector3(x,5.,10.37),Vector3(.39,10.,.82),steel,K.METAL)
				for sign_x in [-1.,1.]:
					m.beam(Vector3(.09,1.,10.6),Vector3(8.65*sign_x,7.71,10.6),.244,.291,steel)
				m.jamb(Vector3(0,7.8,10.44),Vector3(19.69,.256,.988),steel,K.METAL)
			8,9,10,11:
				var stone: Color = [GOLD,CERAMIC,STONE,STEEL][zone-8]
				var finish := K.STONE if zone==9 else K.METAL
				var height := 9.94
				for x in [-5.6,-4.9,4.9,5.6]:
					m.jamb(Vector3(x,height*.5,10.35),Vector3(.312,height,.88),stone,finish)
				if zone in [8,11]:
					for i in 3:
						var y := i*3.33
						var sign_x := 1. if i%2 else -1.
						m.beam(Vector3(-4.93*sign_x,y,10.42),Vector3(4.93*sign_x,y+3.33,10.42),.238,.275,stone)
				else:
					for i in 4:
						m.jamb(Vector3(0,2.38+i*2.47,10.35),Vector3(19.5,.145,1.01),stone,finish)
	return preload("res://native/urban_art/returns.gd").finish(m,zone,1)
