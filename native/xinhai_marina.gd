extends RefCounted
## A common ferry fit-out, plus site-specific exhibits in the four halls.
const Kit = preload("res://native/xinhai_joinery.gd")
const INK := Color("17394a")
const TEAK := Color("ad7248")
const GOLD := Color("d6a35d")
const IVORY := Color("e5d6b9")
const JADE := Color("276d65")
const WARM := Color("ffb961")
const ICE := Color("82c4e2")
var halls := {}
var cabin: ArrayMesh
var shade: ArrayMesh
var pier: ArrayMesh

func dress(port, roofs):
	if not cabin:
		cabin = _cabin()
		var roof := Kit.new()
		roof.box(Vector3(0,2.84,0),Vector3(4.13,.24,3.95),INK)
		shade = roof.bake(true)
	if not pier: pier = _pier(roofs)
	Kit.place(port.boat,cabin,"RiverCabin",79.,shade)
	Kit.place(port,pier,"WaitingRooms",83.)
	if not halls.has(port.index):
		halls[port.index] = _hall(port.index,port.PALETTE[port.index],roofs)
	var interior := Kit.place(port,halls[port.index],"Exhibit",54.)
	interior.position.z = 35.*port.bank
	if port.index==1: preload("res://native/xinhai_lantern_hall.gd").counters(interior)
	if port.bank<0.: interior.rotation.y = PI

func _cabin() -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .073
	preload("res://native/xinhai_transit_art.gd").ferry(m)
	for side in [-1.,1.]:
		# The arched roof rides with the boat. Both ends have an open centre.
		var e := Vector3.BACK*2.06
		for i in 5:
			var a := Vector3(side*i*.44,3.11-.015*i*i,0)
			var b := Vector3(side*(i+1)*.44,3.11-.015*(i+1)*(i+1),0)
			m.face(a-e,b-e,b+e,a+e,JADE,Kit.METAL)
			m.face(a+e,b+e,b-e,a-e,JADE,Kit.METAL)
			for end in [-1.,1.]: m.beam(a+e*end,b+e*end,.08,.13,GOLD)
		m.box(Vector3(side*1.88,.94,0),Vector3(.09,.58,3.38),TEAK,Kit.ASH)
		m.box(Vector3(side*1.9,1.26,0),Vector3(.13,.071,3.47),GOLD,Kit.METAL)
		m.box(Vector3(side*.88,2.49,0),Vector3(.12,.07,3.11),WARM,Kit.LIGHT)
		m.box(Vector3(side*1.63,.78,0),Vector3(.55,.13,3.14),INK,Kit.CLOTH)
		for end in [-1.,1.]:
			var p := Vector3(side*1.65,2.11,end*1.8)
			m.taper(p,.32,.15,.15,WARM,Kit.LIGHT,6)
			m.taper(p+Vector3.UP*.31,.12,.19,.065,INK,Kit.METAL,6)
			m.box(Vector3(side*1.85,-.34,end*1.27),Vector3(.28,.58,.42),INK,Kit.PAINT)
		m.fine_detail = true
		for j in 8:
			m.box(Vector3(.98*side,-.071,j*.51-1.79),Vector3(1.94,.044,.49),TEAK,Kit.ASH)
		m.fine_detail = false
	return m.bake()

func _pier(roofs) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .086
	for s in [-1.,1.]:
		var at := Vector3(0,3.31,s*11.93)
		m.box(at,Vector3(5.87,.19,2.87),JADE,Kit.PAINT)
		m.box(at+Vector3(0,-.11,1.46*s),Vector3(5.94,.096,.09),GOLD,Kit.METAL)
		for j in 12:
			m.box(at+Vector3(j*.48-2.64,.17,0),Vector3(.12,.21,3.04),INK,Kit.PAINT)
		for edge in [-1.,1.]:
			m.beam(at+Vector3(edge*2.3,-1.26,-.93*s),at+Vector3(edge*2.3,0,1.23*s),.14,.18,GOLD)
			roofs._lantern(m,at+Vector3(2.53*edge,-1.51,.82*s))
			for j in 8:
				m.box(Vector3(edge*1.68,.008,s*(10.8+j*.34)),Vector3(.4,.022,.12),INK,Kit.PAINT)
	return m.bake()

func _hall(index: int, paint: Color, roofs) -> ArrayMesh:
	var m := Kit.new()
	m.lod_error = .063
	preload("res://native/xinhai_ateliers.gd").exhibits(m,index)
	# A recessed timber ceiling and a light well around the moving machine.
	for j in 9:
		var z := (j-4)*2.16
		m.box(Vector3(0,5.12,z),Vector3(25.26,.29,.21),TEAK,Kit.ASH)
		if j%2: m.box(Vector3(0,4.96,z),Vector3(15,.045,.085),WARM,Kit.LIGHT)
	for k in 16:
		var a := Vector3(cos(TAU*k/16.),0,sin(TAU*k/16.))
		var b := Vector3(cos(TAU*(k+1)/16.),0,sin(TAU*(k+1)/16.))
		m.beam(a*3.32+Vector3.UP*4.75,b*3.32+Vector3.UP*4.75,.21,.28,GOLD)
		m.beam(a*3.34+Vector3.UP*4.59,b*3.34+Vector3.UP*4.59,.048,.14,WARM,Kit.LIGHT)
		m.strip(a*3.34-Vector3.UP*.071,b*3.34-Vector3.UP*.071,.14,Vector3.UP,GOLD)
	for s in [-1.,1.]:
		m.box(Vector3(4.6*s,4.96,0),Vector3(.34,.35,18.76),INK,Kit.METAL)
		m.box(Vector3(4.6*s,-.076,0),Vector3(.31,.02,18.92),paint,Kit.PAINT)
		m.box(Vector3(8*s,2.58,9.51),Vector3(7.8,3.7,.12),paint,Kit.INLAY)
		for j in 6:
			var z := j*3.-7.5
			var at := Vector3(s*12.43,2.31,z)
			m.box(at,Vector3(.19,3.89,2.71),TEAK if j%2 else INK,Kit.ASH)
			m.box(at-Vector3(s*.12,0,0),Vector3(.08,3.41,2.34),INK,Kit.GLASS)
			m.fine_detail = true
			for k in 4:
				m.box(at+Vector3(-s*.22,.74*k-1.17,0),Vector3(.22,.074,2.56),GOLD,Kit.METAL)
			m.fine_detail = false
		for j in 3:
			var at := Vector3(s*8,2.59,5*(j-1))
			match index:
				0: # Suspended pulley wheels
					for k in 10:
						var a := TAU*k/10.
						var v := Vector3(sin(a),cos(a),0)
						m.box(at+v*.8,Vector3(.5,.23,.31),GOLD,Kit.METAL,Basis(Vector3.FORWARD,a))
						if k%2==0: m.beam(at,at+v*.8,.072,.11,IVORY)
					m.box(at+Vector3.UP*1.21,Vector3(.09,2.52,.12),INK,Kit.METAL)
				1:
					for k in 3:
						var base := at+Vector3(k-1,.24+.39*(k%2),0)
						roofs._lantern(m,base)
						m.beam(base+Vector3.UP*1.3,Vector3(base.x,5.,base.z),.024,.024,TEAK)
				2: # Tilted orbital bands and a pearl
					for k in 12:
						var a := TAU*k/12.
						var v := Vector3(cos(a),sin(a),.29*cos(a))
						var w := Vector3(cos(a+PI/6.),sin(a+PI/6.),.29*cos(a+PI/6.))
						m.beam(at+v*.77,at+w*.77,.046,.064,ICE,Kit.LIGHT)
					m.taper(at-Vector3.UP*.3,.33,.05,.37,IVORY,Kit.METAL)
					m.taper(at+Vector3.UP*.03,.33,.37,.05,ICE,Kit.GLASS)
					m.beam(at-Vector3.UP*1.25,at,.07,.07,GOLD)
				3:
					for k in 5:
						var pipe := at+Vector3((k-2)*.62,-.58,0)
						var h := 2.97
						m.taper(pipe,h,.18,.18,JADE,Kit.METAL,6)
						m.taper(pipe,.22,.24,.24,GOLD,Kit.METAL,6)
						m.taper(pipe+Vector3.UP*1.8,.12,.24,.24,GOLD,Kit.METAL,6)
	return m.bake()
