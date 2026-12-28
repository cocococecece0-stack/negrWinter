extends RefCounted
## Podium joinery in the same coordinates as the two street-facing walls.
## All dimensions in metres on the 20 m module. No new collision owners.
const K = preload("res://native/architecture_mesh.gd")
const DARK := Color("253038")
const LIT := Color("ffe6b0")
const COLORS := [Color("203837"),Color("853720"),Color("25694e"),Color("184065")]

static func window(m: K, area: int, style: int, left: Vector3, right: Vector3, rise: Vector3):
	var start := m.vertices.size()
	m.face(left,right,right+rise,left+rise,Color(float(area)/3.,float(style)/3.,.19),K.GLASS)
	# One projection spans two panes. A single central mullion can occlude
	# the image, but the room coordinates remain continuous across it.
	for i in 4:
		m.finishes[start+i] = Vector2(13. if i in [1,2] else 12.,1. if i<2 else 0.)

static func transom(m: K, area: int, style: int, x: float, trim: Color):
	# Open arcade. A lightbox hung from its ceiling leaves 2.85 m clearance.
	var middle := Vector3(x,3.86,.267)
	m.box(middle,Vector3(2.55,1.82,.224),DARK,K.METAL)
	var left := middle+Vector3(-1.205,-.825,.119)
	window(m,area,style,left,left+Vector3.RIGHT*2.41,Vector3.UP*1.65)
	for s in [-1.,1.]:
		var p := middle+Vector3(s*.98,.99,0)
		m.box(p,Vector3(.067,.373,.073),trim,K.METAL)
		m.jamb(middle+Vector3(0,s*.867,.136),Vector3(2.54,.061,.052),trim,K.METAL)
	m.jamb(middle+Vector3(0,-.935,0),Vector3(2.62,.07,.33),trim,K.METAL)

static func portal(m: K, x: float, width: float, area: int, style: int, trim: Color):
	var timber := area==2 or area==1
	var stock := K.ASH if timber else K.METAL
	var finish := Color("905335") if timber else trim
	for s in [-1.,1.]:
		var edge := Vector3(x+s*(width*.5-.087),1.414,.214)
		m.jamb(edge,Vector3(.151,2.756,.405),finish,stock)
		m.jamb(edge+Vector3(-s*.043,.38,.207),Vector3(.029,1.72,.023),LIT,K.LIGHT)
		m.jamb(Vector3(x+s*width*.232,.181,.117),Vector3(width*.423,.245,.058),DARK,K.METAL)
	m.jamb(Vector3(x,2.812,.214),Vector3(width+.031,.168,.442),finish,stock)
	m.box(Vector3(x,2.929,.236),Vector3(width+.166,.075,.56),DARK,K.METAL)
	# Recessed hinge jambs and a district-specific head to the entrance.
	if area==0:
		for j in [-1.,0.,1.]:
			m.jamb(Vector3(x+j*.153,3.027,.409),Vector3(.117,.34-absf(j)*.13,.159),trim,K.METAL)
	elif area==2:
		for j in 6:
			m.jamb(Vector3(x+(j-2.5)*width*.167,3.4,.157),Vector3(.046,.853,.178),finish,stock)
	else:
		m.jamb(Vector3(x,3.056,.306),Vector3(width-.16,.046,.095),LIT,K.LIGHT)
	m.fine_detail = true
	# Card reader and transom dots sit outside the glass but inside the reveal.
	var pad := Vector3(x+width*.5-.087,1.238,.433)
	m.box(pad,Vector3(.103,.196,.054),DARK,K.METAL)
	m.jamb(pad+Vector3(0,.048,.029),Vector3(.075,.026,.007),Color("9beacc"),K.LIGHT)
	for i in 3+style:
		var at := Vector3(x+(float(i)-1.-.5*style)*.153,3.327,.134)
		m.jamb(at,Vector3(.072,.072,.065),trim,K.METAL)
	m.fine_detail = false

static func blade(m: K, at: Vector3, area: int, style: int, trim: Color):
	var original := m.pose
	m.box(at,Vector3(.145,.4,.187),DARK,K.METAL)
	m.box(at+Vector3(0,.045,.58),Vector3(.074,.093,1.23),trim,K.METAL)
	m.beam(at+Vector3(0,.41,.03),at+Vector3(0,.045,.886),.041,.042,DARK)
	for d in [.469,1.039]:
		m.box(at+Vector3(0,-.099,d),Vector3(.041,.237,.041),trim,K.METAL)
	var center := at+Vector3(0,-.647,.75)
	m.box(center,Vector3(.138,.913,.96),DARK,K.METAL)
	for s in [-1.,1.]:
		m.pose = original*Transform3D(Basis(Vector3.UP,s*PI*.5),center)
		m.jamb(Vector3(0,0,.073),Vector3(.914,.859,.019),trim,K.METAL)
		m.jamb(Vector3(0,0,.084),Vector3(.847,.792,.012),COLORS[area],K.PAINT)
		# Both sides of the projecting sign are readable from the sidewalk.
		var monogram: String = [["A","EX","G","C"],["R","W","M","C"],["B","A","G","V"],["B","P","S","H"]][area][style]
		m.lettering(monogram,Vector3(0,.037,.098),.684,.422,LIT)
		m.jamb(Vector3(0,-.26,.101),Vector3(.47,.025,.011),trim,K.METAL)
	m.pose = original

static func pipe(m: K, x: float, arcade: bool, trim: Color):
	var z := -.438 if arcade else .284
	var top := 4.89 if arcade else 4.33
	var base := Vector3(x,.163,z)
	m.taper(base,top-.163,.069,.069,trim,K.METAL,8)
	for h in [.29,1.63,3.23,top-.17]:
		var at := Vector3(x,h,z)
		m.taper(at,.083,.089,.089,DARK,K.METAL,8)
		m.jamb(at+Vector3(0,.043,-.167),Vector3(.085,.047,.323),trim,K.METAL)
	m.beam(base,base+Vector3(0,-.072,.167),.116,.116,DARK)
	m.box(Vector3(x,top,.5*z),Vector3(.146,.14,absf(z)+.172),DARK,K.METAL)
