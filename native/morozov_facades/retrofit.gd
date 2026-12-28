extends RefCounted
## Built in the existing face-local frame, before the opaque surface is tagged.
const Kit = preload("res://native/architecture_mesh.gd")
const STEEL := Color("384754")
const ALLOY := Color("818882")
const CAP := Color("d5e0e7")

static func lining(m: Kit, x: float, y: float, factory: bool, old: bool, edge: Color):
	# The six-bay shell opening spans .66 x .55 of each 3.333 x 3.15 bay.
	# Splayed inside faces terminate behind the existing sill lip.
	var d := .23 if old else .184 if factory else .128
	var a := Vector3(x-1.102,y+.748,-.009)
	var b := Vector3(x-1.183,y+.748,d)
	var rise := Vector3.UP*1.727
	var back := a+Vector3.RIGHT*2.204
	var front := b+Vector3.RIGHT*2.366
	var trim := STEEL if factory else edge.darkened(.19)
	m.face(b,a,a+rise,b+rise,trim,Kit.STONE)
	m.face(back,front,front+rise,back+rise,trim,Kit.STONE)
	m.face(a+rise,back+rise,front+rise,b+rise,trim.darkened(.28),Kit.STONE)

static func service(m: Kit, x: float, district: int, accent: Color):
	# Wall feeder with proper cap, rolled weather strip, latch and a pair
	# of conduits. No collision on this 22 cm-deep wall fitting.
	var p := Vector3(x,1.34,.112)
	m.jamb(p,Vector3(.688,.94,.23),STEEL,Kit.METAL)
	m.jamb(p+Vector3(0,.0,.126),Vector3(.62,.861,.034),accent,Kit.PAINT)
	m.box(p+Vector3(0,.491,.015),Vector3(.785,.055,.312),ALLOY,Kit.METAL)
	m.box(p+Vector3(.052,.538,.024),Vector3(.609,.059,.28),CAP,Kit.SNOW)
	for i in 3:
		m.jamb(p+Vector3(0,-.329+.05*i,.148),Vector3(.403,.022,.02),STEEL,Kit.OXIDE)
	m.jamb(p+Vector3(.203,.032,.16),Vector3(.047,.185,.052),ALLOY,Kit.METAL)
	for s in [-1.,1.]:
		m.taper(Vector3(x+s*.17,0,.138),.89,.035,.035,STEEL,Kit.METAL,6)
	if district in [2,3,6,7]:
		m.jamb(p+Vector3(0,.215,.149),Vector3(.364,.137,.019),Color("de9d3e"),Kit.PAINT)

static func vent(m: Kit, p: Vector3, industrial: bool):
	# Projecting weather hood and open louvres, readable in the roof silhouette.
	m.box(p+Vector3.UP*.49,Vector3(1.34,1.19,1.22),STEEL,Kit.METAL)
	for j in 3:
		m.box(p+Vector3.UP*(.65+j*.16),Vector3(1.47,.062,1.36),ALLOY,Kit.METAL)
	m.box(p+Vector3.UP*1.117,Vector3(1.68,.104,1.59),CAP,Kit.SNOW)
	if industrial:
		m.taper(p+Vector3.UP*1.16,1.22,.285,.261,STEEL,Kit.OXIDE,8)
		m.taper(p+Vector3.UP*2.37,.148,.453,.29,ALLOY,Kit.METAL,8)
