extends "res://native/facades/builder.gd"
## Work in the tower's local axes. Sills and balcony guards never stretch
## with the building. Widths and story pitch match plan.gdshaderinc.
const PITCH := [2.6,2.,3.25,2.36,2.89,2.17]
const LEDGE := [Vector2(0,-.133),Vector2(.168,-.125),Vector2(.232,-.043),Vector2(.232,.023),Vector2(0,.058)]
const ALLOY := Color("576163")
const BRASS := Color("986f43")
const SLATE := Color("52524c")
const CAST := Color("a49b89")
const TEAL := Color("25464c")
const SHADE := Color("43372f")
const RAIL := Color("394944")

static func _side(index: int, shift: float) -> Transform3D:
	var rotation := Basis(Vector3.UP,index*PI*.5)
	return Transform3D(rotation,Vector3(0,0,shift)+rotation.z*(10. if index%2==0 else 13.))

static func returns(m, plan: int, open: bool, right: bool, wall: Color, layer: int):
	# A seam at the return and separate rear service elevation replace the
	# previous red and gold generic highrise skin shared with other cities.
	for side in [1,2,3]:
		m.pose = _side(side,-10.)
		var width := 26. if side==2 else 20.
		var half := width*.5
		var bays := roundi(width/PITCH[plan])
		var main: bool = side==(1 if right else 3)
		var bottom := 6.3 if open else 0.
		var piers := 2 if plan in [1,2,3] else 3
		for i in range(bays+1):
			var edge: bool = i==0 or i==bays
			if not edge and (i%piers!=0 or not main): continue
			var x := (float(i)/bays-.5)*width
			var depth := .326 if edge else .189
			var w := .327 if edge else .191
			m.jamb(Vector3(x,6.3+bottom*.5,.431*depth),Vector3(w,12.6-bottom,depth),
				CAST if edge and plan==3 else wall,STONE if edge and plan==3 else layer)
		for y in [6.3,12.6]:
			m.strip_course(-half,half,y,.0,LEDGE,CAST if plan%2 else ALLOY,STONE if plan%2 else METAL)
		if open: continue
		m.jamb(Vector3(0,.319,.057),Vector3(width,.638,.153),SLATE,STONE)
		m.strip_course(-half,half,.653,.01,LEDGE,CAST,STONE)
		if not main: continue
		for i in bays:
			var x := (i+.5)*width/bays-half
			var span := width/bays
			# Projecting lintels over recessed shop windows. The service
			# spine remains exposed on the opposite (outward) elevation.
			m.fine_detail = i%2==1
			m.strip_course(x-span*.47,x+span*.47,2.957,.026,LEDGE,wall,layer)
			m.fine_detail = true
			m.strip_course(x-span*.46,x+span*.46,3.77,.014,LEDGE,CAST,STONE)
			if plan in [1,2,5]:
				for j in 4:
					var h := 5.487+.115*j
					var a := Vector3(x-span*.43,h,.051)
					var b := a+Vector3.RIGHT*span*.86
					m.face(a,b,b+Vector3(0,-.067,.217),a+Vector3(0,-.067,.217),ALLOY,METAL)
			m.fine_detail = false
		# Narrow drain follows the back of the street pier. Its straps fit
		# inside the stone return and do not cross a shop door.
		var pipe := Vector3((half-.318)*(1. if right else -1.),.16,.112)
		m.taper(pipe,12.42,.067,.067,ALLOY,METAL,8)
		m.fine_detail = true
		for y in [.44,2.91,5.74,8.5,11.44]:
			m.taper(pipe+Vector3.UP*y,.069,.084,.084,BRASS,BRONZE,8)
		m.fine_detail = false
	m.pose = Transform3D.IDENTITY

func _loggia(x: float, y: float, plan: int, glazed: bool):
	# Folded cast slab with a chamfered bottom, poured edge and metal drip.
	var a := Vector3(x-2.846,y,10.)
	var b := Vector3(x+2.846,y,10.)
	var c := b+Vector3.BACK*1.522
	var d := a+Vector3.BACK*1.522
	var down := Vector3.DOWN*.18
	var lip := down+Vector3.FORWARD*.143
	face(a,d,c,b,SLATE,STONE)
	face(a+down,b+down,c+lip,d+lip,Color("756f5d"),STONE)
	face(d+lip,c+lip,c,d,CAST,STONE)
	face(a+down,d+lip,d,a,CAST,STONE)
	face(c+lip,b+down,b,c,CAST,STONE)
	# Ceramic end cheeks remain visible in the second index set.
	for s: float in [-1.,1.]:
		var j := Vector3(x+2.802*s,y+.559,10.74)
		var end := Vector3(.088,1.125,1.483)
		box(j,end,TEAL if glazed else SLATE,GLASS if glazed else STONE)
		fine_detail = true
		jamb(j+Vector3(0,.056,.75),Vector3(.105,1.297,.091),ALLOY,METAL)
		fine_detail = false
	var front := Vector3(x,y+.609,11.366)
	jamb(front,Vector3(5.61,1.17,.092),TEAL if glazed else CAST,GLASS if glazed else STONE)
	if glazed:
		fit("Balustrade",Vector3(x,y-.02,10.713))
	else:
		strip_course(x-2.83,x+2.83,y+1.19,11.289,LEDGE,SLATE,STONE)
	fine_detail = true
	strip(d+Vector3.DOWN*.035,c+Vector3.DOWN*.035,.039,Vector3.BACK,BRASS,BRONZE)
	# Projecting slender supports, not an emissive line from street to roof.
	for side: float in [-1.,1.]:
		var foot := Vector3(x+side*2.73,y,11.335)
		jamb(foot+Vector3.UP*1.49,Vector3(.094,2.99,.109),RAIL,METAL)
		beam(foot+Vector3.UP*2.87,foot+Vector3(0,2.87,-1.375),.083,.117,ALLOY)
		if plan==4:
			beam(foot+Vector3.UP*2.21,foot+Vector3(0,2.85,-.691),.091,.091,SHADE,ASH)
	fine_detail = false

func build(plan: int, levels: int, palette) -> ArrayMesh:
	lod_error = .091
	var h := levels*3.15
	var count := maxi(1,ceili(levels/4.))
	for s: float in [-1.,1.]:
		var x := s*(8.96-(plan%3)*1.265)
		var runner := Vector3(x,h*.5,10.137)
		jamb(runner,Vector3(.321,h,.364),SLATE if plan==3 else ALLOY,METAL)
		fine_detail = true
		jamb(runner+Vector3(.172*s,0,.135),Vector3(.053,h,.163),BRASS,BRONZE)
		fine_detail = false
		for i in count:
			var level := i*4+int(s>0. and plan%2==1)
			if level>=levels: break
			var y := level*3.15+.095
			var mid := x-s*2.695
			_loggia(mid,y,plan,(i+plan)%3!=2)
			if i==0 and s<0 and plan!=4:
				preload("res://native/xinhai_craft.gd").plant(self,Vector3(mid-1.691,y+2.18,10.37),.84)
	# Two staggered depths of vertical fins and horizontal slab bands,
	# aligned with the window grid, all the way around the block.
	for side in 4:
		pose = _side(side,0.)
		var w := 26. if side%2==0 else 20.
		var bays := roundi(w/PITCH[plan])
		if side==2:
			preload("res://native/facades/street_trade.gd").cooling(self,plan,levels,bays,w)
		if plan in [1,3,4,5]:
			for i in range(1,bays,2 if plan==1 else 3):
				var x := (float(i)/bays-.5)*w
				var edge := Vector3(x,h*.5,.084)
				jamb(edge,Vector3(.121,h,.211),BRASS if plan==1 else CAST,BRONZE if plan==1 else STONE)
		for i in range(3 if plan%2==0 else 5, levels, 4 if plan%2==0 else 6):
			var height := i*3.15
			fine_detail = true
			strip_course(-w*.5,w*.5,height,0.,LEDGE,CAST,STONE)
			fine_detail = false
			strip(Vector3(-w*.5,height,.239),Vector3(w*.5,height,.239),.123,Vector3.BACK,ALLOY,METAL)
	pose = Transform3D.IDENTITY
	return exterior(palette)
