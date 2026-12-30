extends RefCounted
## Folded sections in the same 20 m construction frame as morozov_rooflines.
## No buried soffits, ornaments, punctual lights or shadow passes.
const Kit = preload("res://native/architecture_mesh.gd")
const ICE := Color("dce7eb")
const ZINC := Color("526878")
const BRICK := Color("904b36")
const STONE := Color("afa391")
const GLASS := Color("3d5964")
const GILT := Color("b08a60")

static func slope(m: Kit, a: Vector2, b: Vector2, half: float, tint: Color, kind: int):
	var p := Vector3(a.x,a.y,half)
	var q := Vector3(b.x,b.y,half)
	var run := Vector3.FORWARD*2.*half
	m.face(p,q,q+run,p+run,tint,kind)
	# Gable ends stop on the eaves plate. Never fold a sheet back on itself.
	m.face(Vector3(p.x,-.12,half),Vector3(q.x,-.12,half),q,p,ZINC,Kit.METAL)
	m.face(Vector3(q.x,-.12,-half),Vector3(p.x,-.12,-half),p+run,q+run,ZINC,Kit.METAL)

static func crown(area: int) -> ArrayMesh:
	var m := Kit.new()
	match area:
		0:
			m.box(Vector3(-1.6,1.37,0),Vector3(9.6,2.92,5.25),STONE)
			m.box(Vector3(-1.6,2.91,0),Vector3(10.,.29,5.66),ICE,Kit.SNOW)
			for x: float in [-4.,-2.6]: m.taper(Vector3(x,2.9,0),1.93,.46,.4,ZINC,Kit.METAL,4)
		1:
			slope(m,Vector2(-10.68,.02),Vector2(0,3.84),10.62,ICE,Kit.SNOW)
			slope(m,Vector2(0,3.84),Vector2(10.68,.02),10.62,ICE,Kit.SNOW)
			m.box(Vector3(3.7,2.14,-4.6),Vector3(1.04,4.4,1.2),BRICK)
		2:
			for j in 3:
				var x := -10.35+j*6.9
				slope(m,Vector2(x,.06),Vector2(x+6.53,3.85),10.42,ICE,Kit.SNOW)
				slope(m,Vector2(x+6.53,3.85),Vector2(x+6.9,.06),10.42,GLASS,Kit.GLASS)
		3,7:
			var height := 5.2 if area==7 else 3.65
			var prev := Vector2(-10.35,.045)
			for j in range(1,7):
				var a := j*PI/6.
				var next := Vector2(-10.35*cos(a),.045+height*sin(a))
				slope(m,prev,next,10.36,ICE,Kit.SNOW)
				prev = next
		4:
			slope(m,Vector2(-8.,.12),Vector2(-3.,3.58),6.,ICE,Kit.SNOW)
			slope(m,Vector2(-3.,3.58),Vector2(5.,2.44),6.,GLASS,Kit.GLASS)
			slope(m,Vector2(5.,2.44),Vector2(5.3,.12),6.,ZINC,Kit.METAL)
			m.box(Vector3(6.74,.74,3.),Vector3(2.35,1.8,4.8),ZINC,Kit.METAL)
		5:
			m.taper(Vector3.ZERO,2.6,6.3,4.1,ZINC,Kit.METAL,6)
			m.box(Vector3(0,2.66,0),Vector3(8.4,.23,8.4),ICE,Kit.SNOW)
		6:
			for x: float in [-5.,5.]:
				var h := 4.28 if x<0 else 2.92
				m.taper(Vector3(x,0,3.),h,1.72,1.24,BRICK,Kit.PAINT,6)
				m.taper(Vector3(x,h,3.),h,1.24,.78,STONE,Kit.PAINT,6)
				m.taper(Vector3(x,0,-4.),2.64,2.1,1.3,ZINC,Kit.METAL,5)
	preload("res://native/urban_art/roofscape.gd").winter(m,area,false)
	return m.bake()

# A single trussed bay, oriel or structural return per street elevation.
# The edges project above the first floor. No extrusion at doors or ramps.
static func elevation(zone: int) -> ArrayMesh:
	var m := Kit.new()
	for side in 2:
		m.pose = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		# This module runs from the first clear storey to the parapet.
		match zone:
			0,1:
				var x := 5. if zone==0 else -5.
				m.jamb(Vector3(x,5.,10.34),Vector3(2.96,10.,.71),STONE)
				m.jamb(Vector3(x,5.,10.72),Vector3(2.45,9.64,.12),GLASS,Kit.GLASS)
				for edge: float in [-1.,1.]:
					m.jamb(Vector3(x+edge*1.44,5.,10.47),Vector3(.23,10.,.98),ZINC,Kit.METAL)
				m.box(Vector3(x,9.92,10.42),Vector3(3.4,.22,1.23),ICE,Kit.SNOW)
			2,3,6,7:
				for x: float in [-6.65,6.65]:
					m.jamb(Vector3(x,5.,10.22),Vector3(.81,10.,.52),ZINC,Kit.METAL)
					m.jamb(Vector3(x,5.,10.52),Vector3(.47,10.,.12),BRICK if zone in [2,6] else STONE,Kit.PAINT)
				m.beam(Vector3(-6.65,6.25,10.49),Vector3(0,9.7,10.49),.34,.35,ZINC)
				m.beam(Vector3(0,9.7,10.49),Vector3(6.65,6.25,10.49),.34,.35,ZINC)
			4,5:
				for j in 2:
					var x := 6.66+j*.61 if zone==4 else -6.66-j*.59
					m.jamb(Vector3(x,5.,10.35),Vector3(.35,10.,.84),STONE if j==0 else ZINC,Kit.METAL)
				m.jamb(Vector3(0,9.86,10.2),Vector3(19.96,.32,.51),ICE,Kit.SNOW)
			8,9,10,11:
				var finish := [GILT,BRICK,STONE,ZINC][zone-8] as Color
				var w := .83 if zone==9 else .38
				for x: float in [-8.15,8.15]:
					m.jamb(Vector3(x,5.,10.24),Vector3(w,10.,.59),finish,Kit.STONE if zone==9 else Kit.METAL)
					if zone==8: m.jamb(Vector3(x*.91,5.19,10.13),Vector3(.23,9.62,.44),ZINC,Kit.METAL)
				m.jamb(Vector3(0.,9.9,10.12),Vector3(20.,.21,.44),finish,Kit.METAL)
				if zone==11:
					m.beam(Vector3(-7.98,.1,10.45),Vector3(0,9.85,10.45),.27,.22,ZINC)
					m.beam(Vector3(0,9.85,10.45),Vector3(7.98,.1,10.45),.27,.22,ZINC)
	return preload("res://native/urban_art/returns.gd").finish(m,zone,0)
